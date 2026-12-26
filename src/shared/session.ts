/**
 * What a session does around its clock: who is on the roster and who is here,
 * the break vote's picks, each member's place on the call, the track lengths,
 * and when the session next wakes on its own.
 *
 * `handle` takes what the session holds, one thing that happened, and the time,
 * and answers with the rows to write and when to wake next. It reads no storage
 * and no clock of its own, so the session's Durable Object and anything that
 * stands in for it run the same rules. docs/state-machines.md has the rules
 * under "Being in a session".
 */

import { apply, type Clock, clockOf, type Command, freshClock } from './clock'
import {
	CLOCK_ROW_ID,
	type ClockRow,
	type CommandRequest,
	type Member,
	type MemberRequest,
	type Track,
	type Voice,
	type VoteRequest,
} from './schema'
import type { Vote } from './vote'

/**
 * How long a member who has gone stays on the roster. Long enough to cover a
 * reload, a crashed browser, and a break spent away from the desk; short
 * enough that an afternoon carried on alone looks like one.
 */
export const GONE_AFTER_MS = 10 * 60_000

/** What the session holds that one event can depend on. */
export type SessionStateServer = {
	clock: ClockRow | null
	members: Member[]
	/**
	 * The track rows the event names: for a `track` request, the one with its id
	 * if the session has learned it. Every other event needs none.
	 */
	tracks: Track[]
	/** When the last socket closed, while nobody has come back. */
	emptySince: number | null
	/**
	 * The member id each open socket carries, or null for a socket that carries
	 * none. Taken after the socket event: it counts a socket that is opening and
	 * leaves out one that is closing.
	 */
	sockets: (string | null)[]
}

/** One thing that happened to the session. */
export type SessionEventServer =
	| { type: 'command'; request: CommandRequest }
	| { type: 'member'; request: MemberRequest }
	| { type: 'vote'; request: VoteRequest }
	| { type: 'voice'; request: Voice }
	| { type: 'track'; request: Track }
	| { type: 'open'; memberId: string | null }
	| { type: 'close'; memberId: string | null }
	| { type: 'alarm' }

/** One change to one row. A delete names the row by its key alone. */
export type Write<T> =
	| { type: 'insert' | 'update'; value: T }
	| { type: 'delete'; value: { id: string } }

/** Changes to one table, written together. */
export type Batch =
	| { channel: 'clock'; ops: Write<ClockRow>[] }
	| { channel: 'members'; ops: Write<Member>[] }
	| { channel: 'tracks'; ops: Write<Track>[] }

export type Outcome = {
	/** The batches to write, in order. */
	writes: Batch[]
	emptySince: number | null
	/** When the session next wakes on its own, or null for never. */
	alarmAt: number | null
	/** The last clock row written, or null: what a command is answered with. */
	row: ClockRow | null
}

/** How long an empty session keeps going: one full work phase plus one break. */
const graceOf = (clock: Clock) => clock.durations.work + clock.durations.break

/** Applies a table's writes to its rows, so the next step reads what this one wrote. */
function written<T extends { id: string }>(rows: T[], ops: Write<T>[]): T[] {
	let next = rows
	for (const op of ops) {
		const { id } = op.value
		if (op.type === 'delete') next = next.filter((row) => row.id !== id)
		else if (op.type === 'insert') next = [...next, op.value]
		else next = next.map((row) => (row.id === id ? op.value : row))
	}
	return next
}

/** One member's say in the vote, for each member who is here. */
const votesOf = (members: Member[]): Vote[] =>
	members.filter((m) => m.here).map((m) => m.vote)

/** When the member away longest is forgotten, which is the next one to be. */
function forgetAt(members: Member[]): number | null {
	const away = members.filter((m) => !m.here).map((m) => m.seenAt)
	return away.length === 0 ? null : Math.min(...away) + GONE_AFTER_MS
}

/**
 * One alarm covers every job the session wakes for: the end of a running phase,
 * the moment the member away longest is forgotten, and the end of an empty
 * session.
 */
function nextAlarm(state: SessionStateServer): number | null {
	const clock = state.clock ? clockOf(state.clock) : null
	const times = [
		clock?.endsAt ?? null,
		forgetAt(state.members),
		state.emptySince !== null && clock ? state.emptySince + graceOf(clock) : null,
	].filter((t): t is number => t !== null)
	return times.length === 0 ? null : Math.min(...times)
}

/** What the session does when one thing happens at `now`. */
export function handle(
	start: SessionStateServer,
	event: SessionEventServer,
	now: number,
): Outcome {
	let state = start
	const writes: Batch[] = []
	let row: ClockRow | null = null

	const write = (batch: Batch) => {
		if (batch.ops.length === 0) return
		writes.push(batch)
		if (batch.channel === 'clock') {
			const last = batch.ops.at(-1)!
			row = last.type === 'delete' ? null : last.value
			state = { ...state, clock: row }
		} else if (batch.channel === 'members')
			state = { ...state, members: written(state.members, batch.ops) }
		else state = { ...state, tracks: written(state.tracks, batch.ops) }
	}

	const memberOf = (id: string) => state.members.find((m) => m.id === id) ?? null

	/** A member is here while any of their devices has a socket open. */
	const isHere = (id: string) => state.sockets.includes(id)

	/** A member the session has heard of but holds no details for yet. */
	const blankMember = (id: string): Member => ({
		id,
		name: '',
		intention: '',
		here: isHere(id),
		seenAt: now,
		vote: null,
		onCall: false,
		listening: false,
		muted: false,
		mic: null,
	})

	const writeMember = (previous: Member | null, member: Member) =>
		write({
			channel: 'members',
			ops: [{ type: previous ? 'update' : 'insert', value: member }],
		})

	/**
	 * Writes one clock change and does what that change calls for: it takes
	 * everyone off the call when the call closes, and clears the roster when the
	 * session ends. Every change to the clock comes through here, so a new
	 * consequence goes here rather than into each command. A pick is not one of
	 * them: it stands from one pomo to the next until its member changes it.
	 */
	const settle = (
		before: Clock,
		next: Clock,
		change: { actor: string; command: Command; commandId: string | null },
	) => {
		const previous = state.clock
		const clockRow: ClockRow = {
			id: CLOCK_ROW_ID,
			...next,
			revision: (previous?.revision ?? 0) + 1,
			actor: change.actor,
			stampedAt: now,
			command: change.command.type,
			deltaMs: 'deltaMs' in change.command ? change.command.deltaMs : 0,
			commandId: change.commandId,
		}
		write({
			channel: 'clock',
			ops: [{ type: previous ? 'update' : 'insert', value: clockRow }],
		})
		if (before.callOpen && !next.callOpen)
			write({
				channel: 'members',
				ops: state.members
					.filter((m) => m.onCall)
					.map((m) => ({
						type: 'update',
						value: { ...m, onCall: false, listening: false, mic: null },
					})),
			})
		if (change.command.type === 'end')
			write({
				channel: 'members',
				ops: state.members.map((m) => ({ type: 'delete', value: { id: m.id } })),
			})
	}

	/** Marks a member here or away from their sockets, once they are on the roster. */
	const markPresence = (id: string) => {
		const member = memberOf(id)
		if (!member) return // their first details will arrive through a request
		const here = isHere(id)
		if (here === member.here) return
		// A member who has gone comes off the call with them: their mic has stopped,
		// and anyone still pulling it would sit on a track that never speaks again.
		writeMember(
			member,
			here
				? { ...member, here, seenAt: now }
				: { ...member, here, seenAt: now, onCall: false, listening: false, mic: null },
		)
	}

	/**
	 * Takes the long gone off the roster. Away holds a member's place through a
	 * reload or a walk to the kettle; past `GONE_AFTER_MS` it stops meaning that,
	 * and a session carried on alone should look like one.
	 */
	const forgetTheGone = () =>
		write({
			channel: 'members',
			ops: state.members
				.filter((m) => !m.here && m.seenAt <= now - GONE_AFTER_MS)
				.map((m) => ({ type: 'delete', value: { id: m.id } })),
		})

	const rollOver = () => {
		if (!state.clock) return
		const command: Command = { type: 'rollover' }
		const before = clockOf(state.clock)
		const next = apply(before, command, now, votesOf(state.members))
		if (next) settle(before, next, { actor: 'the clock', command, commandId: null })
	}

	/** Everyone left and stayed away for a full work phase plus a break: the session is over. */
	const endIfEmpty = () => {
		const { emptySince, clock, sockets } = state
		if (emptySince === null || !clock || sockets.length > 0) return
		const before = clockOf(clock)
		if (now < emptySince + graceOf(before)) return
		state = { ...state, emptySince: null }
		const command: Command = { type: 'end' }
		const next = apply(before, command, now)
		if (next) settle(before, next, { actor: 'the clock', command, commandId: null })
	}

	switch (event.type) {
		case 'command': {
			const { id, actor, command } = event.request
			const before = state.clock ? clockOf(state.clock) : freshClock()
			const next = apply(before, command, now, votesOf(state.members))
			if (next) settle(before, next, { actor, command, commandId: id })
			break
		}
		case 'member': {
			const update = event.request
			const member = memberOf(update.id)
			if (member && member.name === update.name && member.intention === update.intention)
				break
			const base = member ?? blankMember(update.id)
			writeMember(member, { ...base, ...update, here: isHere(update.id), seenAt: now })
			break
		}
		case 'vote': {
			const { id, vote } = event.request
			const member = memberOf(id)
			if (member?.vote === vote) break
			writeMember(member, { ...(member ?? blankMember(id)), vote })
			break
		}
		case 'voice': {
			const { id, onCall, listening, muted, mic } = event.request
			const member = memberOf(id)
			if (
				member &&
				member.onCall === onCall &&
				member.listening === listening &&
				member.muted === muted &&
				JSON.stringify(member.mic) === JSON.stringify(mic)
			)
				break
			writeMember(member, {
				...(member ?? blankMember(id)),
				onCall,
				listening,
				muted,
				mic,
				seenAt: now,
			})
			break
		}
		case 'track': {
			const track = event.request
			const known = state.tracks.some((t) => t.id === track.id)
			if (known || !(track.durationMs > 0)) break
			write({ channel: 'tracks', ops: [{ type: 'insert', value: track }] })
			break
		}
		case 'open':
			state = { ...state, emptySince: null }
			if (event.memberId) markPresence(event.memberId)
			break
		case 'close':
			if (event.memberId) markPresence(event.memberId)
			if (state.sockets.length === 0) state = { ...state, emptySince: now }
			break
		case 'alarm':
			// Before the rollover, so settling it does not write to member rows this
			// is about to delete.
			forgetTheGone()
			rollOver()
			endIfEmpty()
			break
	}

	return { writes, emptySince: state.emptySince, alarmAt: nextAlarm(state), row }
}
