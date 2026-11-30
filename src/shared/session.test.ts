import { describe, expect, it } from 'vitest'

import { apply, type Clock, freshClock, type MemberCommand } from './clock'
import { CLOCK_ROW_ID, type ClockRow, type Member } from './schema'
import {
	type Batch,
	GONE_AFTER_MS,
	handle,
	type Outcome,
	type SessionEventServer,
	type SessionStateServer,
} from './session'

const T = 1_000_000
const MIN = 60_000
const MIC = { sessionId: 'sfu-session', trackName: 'mic' }
const short = { work: 5 * MIN, break: 1 * MIN }

const session = (state: Partial<SessionStateServer> = {}): SessionStateServer => ({
	clock: null,
	members: [],
	tracks: [],
	emptySince: null,
	sockets: [],
	...state,
})

const member = (id: string, details: Partial<Member> = {}): Member => ({
	id,
	name: id,
	intention: '',
	here: true,
	seenAt: T,
	vote: null,
	onCall: false,
	listening: false,
	muted: false,
	mic: null,
	...details,
})

const rowOf = (clock: Clock, revision = 1): ClockRow => ({
	id: CLOCK_ROW_ID,
	...clock,
	revision,
	actor: 'Ana',
	stampedAt: T,
	command: 'durations',
	deltaMs: 0,
	commandId: 'c0',
})

/** A clock of five-minute work and one-minute breaks, running from T. */
const running = () => rowOf(apply(freshClock(short), { type: 'start' }, T)!)

const command = (command: MemberCommand): SessionEventServer => ({
	type: 'command',
	request: { id: 'c1', actor: 'Ana', command },
})

/** The member rows an outcome writes, by the kind of write. */
const memberWrites = (outcome: Outcome, type: 'insert' | 'update' | 'delete') =>
	outcome.writes
		.filter((b): b is Extract<Batch, { channel: 'members' }> => b.channel === 'members')
		.flatMap((b) => b.ops)
		.filter((op) => op.type === type)
		.map((op) => op.value)

describe('presence', () => {
	it('puts nobody on the roster for a socket alone', () => {
		const outcome = handle(
			session({ sockets: ['ana'] }),
			{ type: 'open', memberId: 'ana' },
			T,
		)
		expect(outcome.writes).toEqual([])
	})

	it('puts a member on the roster with their first details, here while a socket is open', () => {
		const here = handle(
			session({ sockets: ['ana'] }),
			{ type: 'member', request: { id: 'ana', name: 'Ana', intention: 'write' } },
			T,
		)
		expect(memberWrites(here, 'insert')).toEqual([
			member('ana', { name: 'Ana', intention: 'write' }),
		])
		const away = handle(
			session(),
			{ type: 'member', request: { id: 'ana', name: 'Ana', intention: '' } },
			T,
		)
		expect(memberWrites(away, 'insert')).toMatchObject([{ id: 'ana', here: false }])
	})

	it('puts a member on the roster with a pick or a place on the call too', () => {
		const picked = handle(
			session({ sockets: ['ana'] }),
			{ type: 'vote', request: { id: 'ana', vote: 'yap' } },
			T,
		)
		expect(memberWrites(picked, 'insert')).toMatchObject([
			{ id: 'ana', name: '', here: true, vote: 'yap' },
		])
		const placed = handle(
			session(),
			{
				type: 'voice',
				request: { id: 'ben', onCall: false, listening: false, muted: true, mic: null },
			},
			T,
		)
		expect(memberWrites(placed, 'insert')).toMatchObject([
			{ id: 'ben', here: false, muted: true },
		])
	})

	it('writes nothing for details, a pick or a place on the call that have not changed', () => {
		const state = session({ members: [member('ana', { vote: 'yap', muted: true })] })
		const same: SessionEventServer[] = [
			{ type: 'member', request: { id: 'ana', name: 'ana', intention: '' } },
			{ type: 'vote', request: { id: 'ana', vote: 'yap' } },
			{
				type: 'voice',
				request: { id: 'ana', onCall: false, listening: false, muted: true, mic: null },
			},
		]
		for (const event of same) expect(handle(state, event, T + MIN).writes).toEqual([])
	})

	it('marks a member here again when a socket opens', () => {
		const state = session({ members: [member('ana', { here: false })], sockets: ['ana'] })
		const outcome = handle(state, { type: 'open', memberId: 'ana' }, T + MIN)
		expect(memberWrites(outcome, 'update')).toEqual([
			member('ana', { here: true, seenAt: T + MIN }),
		])
	})

	it('keeps a member here while another of their sockets is open', () => {
		const state = session({ members: [member('ana')], sockets: ['ana'] })
		expect(handle(state, { type: 'close', memberId: 'ana' }, T + MIN).writes).toEqual([])
	})

	it('marks a member away when their last socket closes, takes them off the call, and keeps their mute', () => {
		const ana = member('ana', { onCall: true, muted: true, mic: MIC })
		const outcome = handle(
			session({ members: [ana], sockets: ['ben'] }),
			{ type: 'close', memberId: 'ana' },
			T + MIN,
		)
		expect(memberWrites(outcome, 'update')).toEqual([
			{ ...ana, here: false, seenAt: T + MIN, onCall: false, mic: null },
		])
	})

	it('drops a member who arrived away, once ten minutes pass', () => {
		const arrived = handle(
			session(),
			{ type: 'member', request: { id: 'ana', name: 'ana', intention: '' } },
			T,
		)
		expect(arrived.alarmAt).toBe(T + GONE_AFTER_MS)
		const state = session({ members: memberWrites(arrived, 'insert') as Member[] })
		const outcome = handle(state, { type: 'alarm' }, T + GONE_AFTER_MS)
		expect(memberWrites(outcome, 'delete')).toEqual([{ id: 'ana' }])
		expect(outcome.alarmAt).toBeNull()
	})

	it('keeps a member who has been away under ten minutes when the alarm runs', () => {
		const state = session({
			members: [member('ana', { here: false, seenAt: T }), member('ben')],
		})
		const early = handle(state, { type: 'alarm' }, T + 5 * MIN)
		expect(early.writes).toEqual([])
		expect(early.alarmAt).toBe(T + 10 * MIN)
	})
})

describe('an empty session', () => {
	it('notes when the last socket closes, and not before', () => {
		const state = session({ sockets: [null] })
		expect(handle(state, { type: 'close', memberId: null }, T).emptySince).toBeNull()
		expect(handle(session(), { type: 'close', memberId: null }, T).emptySince).toBe(T)
	})

	it('forgets it when a socket opens again', () => {
		const state = session({
			clock: rowOf(freshClock(short)),
			emptySince: T,
			sockets: [null],
		})
		const outcome = handle(state, { type: 'open', memberId: null }, T + 3 * MIN)
		expect(outcome).toEqual({ writes: [], emptySince: null, alarmAt: null, row: null })
	})

	it('ends when nobody is back within one work phase plus one break, and clears the roster', () => {
		const state = session({
			clock: rowOf(freshClock(short), 4),
			members: [member('ana', { here: false, seenAt: T + 1 * MIN })],
			emptySince: T,
		})
		expect(handle(state, { type: 'alarm' }, T + 6 * MIN - 1).writes).toEqual([])

		const outcome = handle(state, { type: 'alarm' }, T + 6 * MIN)
		expect(outcome.row).toMatchObject({
			phase: 'work',
			endsAt: null,
			remainingMs: 5 * MIN,
			actor: 'the clock',
			command: 'end',
			commandId: null,
			revision: 5,
		})
		expect(memberWrites(outcome, 'delete')).toEqual([{ id: 'ana' }])
		expect(outcome).toMatchObject({ emptySince: null, alarmAt: null })
	})

	it('carries on while a socket is open, however long ago it went empty', () => {
		const state = session({
			clock: rowOf(freshClock(short)),
			emptySince: T,
			sockets: [null],
		})
		expect(handle(state, { type: 'alarm' }, T + 60 * MIN).writes).toEqual([])
	})

	it('rolls the phase over before it ends, writing each change in turn', () => {
		// work started at T + 1 minute, so it ends just as the grace runs out
		const clock = rowOf(apply(freshClock(short), { type: 'start' }, T + MIN)!, 2)
		const state = session({
			clock,
			members: [member('ana', { here: false })],
			emptySince: T,
		})
		const outcome = handle(state, { type: 'alarm' }, T + 6 * MIN)
		expect(outcome.writes.map((b) => [b.channel, b.ops[0]!.type])).toEqual([
			['clock', 'update'],
			['clock', 'update'],
			['members', 'delete'],
		])
		const [rollover, end] = outcome.writes.map((b) => b.ops[0]!.value)
		expect(rollover).toMatchObject({ command: 'rollover', phase: 'break', revision: 3 })
		expect(end).toMatchObject({ command: 'end', phase: 'work', revision: 4 })
	})
})

describe('the call', () => {
	it('takes everyone off it when starting work closes it, and keeps their mute', () => {
		const state = session({
			members: [
				member('ana', { onCall: true, muted: true, mic: MIC }),
				member('ben', { onCall: true, listening: true }),
				member('cat', { muted: true }),
			],
		})
		const outcome = handle(state, command({ type: 'start' }), T)
		expect(outcome.row).toMatchObject({ phase: 'work', callOpen: false })
		expect(memberWrites(outcome, 'update')).toEqual([
			member('ana', { muted: true }),
			member('ben'),
		])
	})

	it('takes everyone off it when a yap break rolls over to work', () => {
		const yap: Clock = {
			...freshClock(short),
			phase: 'break',
			breakKind: 'yap',
			callOpen: true,
			endsAt: T + MIN,
			remainingMs: MIN,
		}
		const state = session({
			clock: rowOf(yap),
			members: [member('ana', { onCall: true, mic: MIC })],
			sockets: ['ana'],
		})
		const outcome = handle(state, { type: 'alarm' }, T + MIN)
		expect(outcome.row).toMatchObject({ phase: 'work', callOpen: false })
		expect(memberWrites(outcome, 'update')).toEqual([member('ana')])
	})

	it('leaves everyone on it through a change that keeps it open', () => {
		const state = session({ members: [member('ana', { onCall: true, mic: MIC })] })
		const outcome = handle(state, command({ type: 'nudge', deltaMs: MIN }), T)
		expect(outcome.row).toMatchObject({ callOpen: true })
		expect(outcome.writes.map((b) => b.channel)).toEqual(['clock'])
	})
})

describe('a command', () => {
	it('answers with the row it made, stamped with server time and who sent it', () => {
		const outcome = handle(
			session({ clock: running() }),
			command({ type: 'pause' }),
			T + MIN,
		)
		expect(outcome.row).toMatchObject({
			endsAt: null,
			remainingMs: 4 * MIN,
			revision: 2,
			actor: 'Ana',
			stampedAt: T + MIN,
			command: 'pause',
			commandId: 'c1',
		})
		expect(outcome.writes).toEqual([
			{ channel: 'clock', ops: [{ type: 'update', value: outcome.row }] },
		])
	})

	it('inserts the clock row when the session has none yet', () => {
		const outcome = handle(session(), command({ type: 'start' }), T)
		expect(outcome.writes[0]).toMatchObject({
			channel: 'clock',
			ops: [{ type: 'insert', value: { revision: 1 } }],
		})
	})

	it('answers with no row and writes nothing when it changes nothing', () => {
		const outcome = handle(session(), command({ type: 'pause' }), T)
		expect(outcome).toEqual({ writes: [], emptySince: null, alarmAt: null, row: null })
	})

	it('records a jump with how far it went', () => {
		const outcome = handle(session(), command({ type: 'nudge', deltaMs: -MIN }), T)
		expect(outcome.row).toMatchObject({ command: 'nudge', deltaMs: -MIN })
	})
})

describe('the rollover', () => {
	it('flips the phase at the end time and takes the break vote from the members who are here', () => {
		const state = session({
			clock: running(),
			members: [
				member('ana', { vote: 'dance' }),
				member('ben'),
				member('cat', { vote: 'yap', here: false }),
				member('dan', { vote: 'yap', here: false }),
			],
		})
		const outcome = handle(state, { type: 'alarm' }, T + 5 * MIN)
		expect(outcome.row).toMatchObject({
			phase: 'break',
			endsAt: T + 6 * MIN,
			breakKind: 'dance',
			tally: { bank: { dance: 0, yap: 0 }, lastLoser: 'yap' },
			actor: 'the clock',
			command: 'rollover',
			commandId: null,
			revision: 2,
		})
		expect(outcome.alarmAt).toBe(T + 6 * MIN)
	})

	it('leaves every pick standing into the next pomo', () => {
		const state = session({
			clock: running(),
			members: [member('ana', { vote: 'yap' }), member('ben', { vote: 'yap' })],
		})
		const outcome = handle(state, { type: 'alarm' }, T + 5 * MIN)
		expect(outcome.row).toMatchObject({ breakKind: 'yap' })
		expect(outcome.writes.map((b) => b.channel)).toEqual(['clock'])
	})

	it('writes nothing when the alarm runs before the end time', () => {
		expect(
			handle(session({ clock: running() }), { type: 'alarm' }, T + MIN).writes,
		).toEqual([])
	})
})

describe('the alarm', () => {
	it('is due at the end of a running phase when that comes first', () => {
		const state = session({
			clock: running(),
			members: [member('ana')],
		})
		// ana comes off the roster at 12 minutes, and the empty session ends at 8
		expect(handle(state, { type: 'close', memberId: 'ana' }, T + 2 * MIN).alarmAt).toBe(
			T + 5 * MIN,
		)
	})

	it('is due when the member away longest comes off the roster, when that comes first', () => {
		const state = session({
			clock: rowOf(apply(freshClock(), { type: 'start' }, T)!),
			members: [
				member('ana', { here: false, seenAt: T + MIN }),
				member('ben', { here: false, seenAt: T + 3 * MIN }),
			],
			sockets: ['cat'],
		})
		expect(handle(state, { type: 'alarm' }, T + 3 * MIN).alarmAt).toBe(T + 11 * MIN)
	})

	it('is due at the end of an empty session when that comes first', () => {
		const state = session({
			clock: rowOf(freshClock(short)),
			members: [member('ana')],
		})
		// ana comes off the roster at 11 minutes
		const outcome = handle(state, { type: 'close', memberId: 'ana' }, T + MIN)
		expect(outcome.alarmAt).toBe(T + 7 * MIN)
	})

	it('is not due when there is nothing to wake for', () => {
		const outcome = handle(
			session({ clock: running() }),
			command({ type: 'pause' }),
			T + MIN,
		)
		expect(outcome.alarmAt).toBeNull()
	})
})

describe('tracks', () => {
	it('records a video length the first time anyone learns it', () => {
		const outcome = handle(
			session(),
			{ type: 'track', request: { id: 'v1', durationMs: 3 * MIN } },
			T,
		)
		expect(outcome.writes).toEqual([
			{
				channel: 'tracks',
				ops: [{ type: 'insert', value: { id: 'v1', durationMs: 3 * MIN } }],
			},
		])
	})

	it('ignores a length already known, and one that is not above zero', () => {
		const state = session({ tracks: [{ id: 'v1', durationMs: 3 * MIN }] })
		const known = { type: 'track', request: { id: 'v1', durationMs: 4 * MIN } } as const
		const zero = { type: 'track', request: { id: 'v2', durationMs: 0 } } as const
		expect(handle(state, known, T).writes).toEqual([])
		expect(handle(state, zero, T).writes).toEqual([])
	})
})
