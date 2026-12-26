import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

import { apply, type Clock, type Command, freshClock } from '../../shared/clock'
import {
	afterClockChange,
	afterJoin,
	askedPomo,
	byStart,
	closeAbandoned,
	dayTotals,
	draftError,
	draftOf,
	formatDuration,
	isThrowaway,
	type LedgerState,
	loadLedger,
	newPomo,
	openPomo,
	pastDays,
	pauseWork,
	type Pomo,
	pomoFromDraft,
	pomoNumberOf,
	pressFinished,
	pressOnTask,
	readPomos,
	resolveDay,
	resumeWork,
	saveAskingId,
	saveDay,
	saveEdit,
	saveIntention,
	saveLastAskedId,
	saveNextIntention,
	savePomos,
	straddlesRollover,
	switchDay,
	toLocalInput,
	typeIntention,
	typeNextIntention,
	workDayOf,
	workedOf,
} from './ledger'

// Lifted from pomodance.

const WORK_MS = 25 * 60_000

const pomoAt = (
	start: number,
	lengthMs: number | null,
	extra: Partial<Pomo> = {},
): Pomo => ({
	id: String(start),
	day: workDayOf(new Date(start)),
	start: new Date(start).toISOString(),
	end: lengthMs === null ? null : new Date(start + lengthMs).toISOString(),
	intention: 'ship the thing',
	note: '',
	confirmed: false,
	...extra,
})

describe('workDayOf', () => {
	it('rolls the day over at 4am local time', () => {
		expect(workDayOf(new Date(2026, 8, 8, 3, 59))).toBe('2026-09-07')
		expect(workDayOf(new Date(2026, 8, 8, 4, 0))).toBe('2026-09-08')
	})
})

describe('straddlesRollover', () => {
	const pomo = (day: string, end: Date): Pomo => ({
		id: '1',
		day,
		start: new Date(end.getTime() - 25 * 60_000).toISOString(),
		end: end.toISOString(),
		intention: '',
		note: '',
		confirmed: false,
	})
	const fiveAm = new Date(2026, 8, 8, 5, 0)

	it('asks when the last pomo on the old day was recent', () => {
		const pomos = [pomo('2026-09-07', new Date(2026, 8, 8, 3, 30))]
		expect(straddlesRollover('2026-09-07', pomos, fiveAm.getTime())).toBe(true)
	})
	it('does not ask after a long gap or when the day already matches', () => {
		const stale = [pomo('2026-09-07', new Date(2026, 8, 7, 22, 0))]
		expect(straddlesRollover('2026-09-07', stale, fiveAm.getTime())).toBe(false)
		expect(straddlesRollover('2026-09-08', [], fiveAm.getTime())).toBe(false)
		expect(straddlesRollover(null, [], fiveAm.getTime())).toBe(false)
	})
})

describe('resolveDay', () => {
	const pomo = (day: string, end: Date): Pomo => ({
		id: '1',
		day,
		start: new Date(end.getTime() - 25 * 60_000).toISOString(),
		end: end.toISOString(),
		intention: '',
		note: '',
		confirmed: false,
	})
	const fiveAm = new Date(2026, 8, 8, 5, 0).getTime()

	it('starts a new day when the saved one is behind', () => {
		const yesterday = [pomo('2026-09-07', new Date(2026, 8, 7, 22, 0))]
		expect(resolveDay('2026-09-07', yesterday, fiveAm)).toBe('2026-09-08')
		expect(resolveDay(null, [], fiveAm)).toBe('2026-09-08')
	})
	it('keeps the saved day while a late-night session is still going', () => {
		const stillUp = [pomo('2026-09-07', new Date(2026, 8, 8, 3, 30))]
		expect(resolveDay('2026-09-07', stillUp, fiveAm)).toBe('2026-09-07')
	})
})

describe('pastDays and dayTotals', () => {
	const pomo = (id: string, day: string, hour: number, minutes: number | null): Pomo => ({
		id,
		day,
		start: new Date(`${day}T${String(hour).padStart(2, '0')}:00:00.000Z`).toISOString(),
		end:
			minutes === null
				? null
				: new Date(
						Date.parse(`${day}T${String(hour).padStart(2, '0')}:00:00.000Z`) +
							minutes * 60_000,
					).toISOString(),
		intention: '',
		note: '',
		confirmed: false,
	})

	it('groups the other days newest first, each in start order', () => {
		const pomos = [
			pomo('a', '2026-09-06', 11, 25),
			pomo('b', '2026-09-08', 9, 25),
			pomo('c', '2026-09-07', 14, 25),
			pomo('d', '2026-09-06', 9, 25),
		]
		expect(pastDays(pomos, '2026-09-08').map((d) => d.day)).toEqual([
			'2026-09-07',
			'2026-09-06',
		])
		expect(pastDays(pomos, '2026-09-08')[1].pomos.map((p) => p.id)).toEqual(['d', 'a'])
	})
	it('leaves out the day being worked on, and every day when that is the only one', () => {
		expect(pastDays([pomo('a', '2026-09-08', 9, 25)], '2026-09-08')).toEqual([])
	})
	it('counts every pomo but only totals the finished ones', () => {
		const pomos = [pomo('a', '2026-09-06', 9, 25), pomo('b', '2026-09-06', 10, null)]
		expect(dayTotals(pomos)).toEqual({ count: 2, minutes: 25 })
		expect(dayTotals([])).toEqual({ count: 0, minutes: 0 })
	})
})

describe('formatDuration', () => {
	it('reads out hours only once there are some', () => {
		expect(formatDuration(0)).toBe('0m')
		expect(formatDuration(45)).toBe('45m')
		expect(formatDuration(60)).toBe('1h')
		expect(formatDuration(125)).toBe('2h 05m')
	})
})

describe('closeAbandoned', () => {
	const now = Date.now()

	it('ends an open pomo at the earlier of now and its full length', () => {
		const [short, long] = closeAbandoned(
			[pomoAt(now - 5 * 60_000, null), pomoAt(now - 90 * 60_000, null)],
			WORK_MS,
			false,
			now,
		)
		expect(short.end).toBe(new Date(now).toISOString())
		expect(long.end).toBe(new Date(now - 90 * 60_000 + 25 * 60_000).toISOString())
	})
	it('leaves the last open pomo running when the timer survived the reload', () => {
		const pomos = closeAbandoned(
			[pomoAt(now - 3 * 3_600_000, null), pomoAt(now - 5 * 60_000, null)],
			WORK_MS,
			true,
			now,
		)
		expect(pomos[0].end).not.toBe(null)
		expect(pomos[1].end).toBe(null)
	})
})

describe('editing a filed pomo', () => {
	const noon = new Date(2026, 8, 7, 12, 0).getTime()
	const pomo = pomoAt(noon, 25 * 60_000, { note: 'wrote the tests' })

	it('round-trips through the form without changing anything', () => {
		expect(pomoFromDraft(pomo, draftOf(pomo))).toEqual(pomo)
	})
	it('reads and writes the local clock, to the minute', () => {
		expect(toLocalInput(pomo.start)).toBe('2026-09-07T12:00')
		const moved = pomoFromDraft(pomo, { ...draftOf(pomo), start: '2026-09-07T09:30' })
		expect(toLocalInput(moved.start)).toBe('2026-09-07T09:30')
	})
	it('puts a pomo back in progress when the end is cleared', () => {
		expect(pomoFromDraft(pomo, { ...draftOf(pomo), end: '' }).end).toBe(null)
	})
	it('refuses a draft it cannot file', () => {
		expect(draftError(draftOf(pomo))).toBe(null)
		expect(draftError({ ...draftOf(pomo), day: 'yesterday' })).toMatch(/work day/)
		expect(draftError({ ...draftOf(pomo), start: '' })).toMatch(/start time/)
		expect(draftError({ ...draftOf(pomo), end: 'noon' })).toMatch(/end time/)
		expect(draftError({ ...draftOf(pomo), end: '2026-09-07T11:00' })).toMatch(
			/before it started/,
		)
	})
	it('will not reopen a pomo while another one is in progress', () => {
		const reopened = { ...draftOf(pomo), end: '' }
		expect(draftError(reopened)).toBe(null)
		expect(draftError(reopened, true)).toMatch(/already in progress/)
		// an edit that leaves the pomo finished is unaffected by the open one
		expect(draftError(draftOf(pomo), true)).toBe(null)
	})
	it('gives, changes and takes back both answers, and works confirmed out again', () => {
		const answered = pomoFromDraft(pomo, {
			...draftOf(pomo),
			finished: false,
			onTask: 'mostly',
		})
		expect(answered).toMatchObject({ finished: false, onTask: 'mostly', confirmed: true })
		const half = pomoFromDraft(answered, { ...draftOf(answered), finished: undefined })
		expect(half.finished).toBeUndefined()
		expect(half).toMatchObject({ onTask: 'mostly', confirmed: true })
		const none = pomoFromDraft(half, { ...draftOf(half), onTask: undefined })
		expect(none.onTask).toBeUndefined()
		expect(none.confirmed).toBe(false)
	})
	it.each([true, false])(
		'leaves confirmed at %s when the answers were not changed',
		(confirmed) => {
			const old = { ...pomo, confirmed }
			const edited = pomoFromDraft(old, { ...draftOf(old), note: 'fixed a typo' })
			expect(edited).toEqual({ ...old, note: 'fixed a typo' })
		},
	)
	it('sorts a moved pomo back into the ledger by when it started', () => {
		const earlier = pomoAt(noon - 3 * 3_600_000, 25 * 60_000)
		expect([pomo, earlier].sort(byStart).map((p) => p.id)).toEqual([earlier.id, pomo.id])
	})
})

describe('isThrowaway', () => {
	const now = Date.now()

	it('drops a pomo that barely ran', () => {
		expect(isThrowaway(pomoAt(now - 20_000, null), now)).toBe(true)
		expect(isThrowaway(pomoAt(now - 5 * 60_000, null), now)).toBe(false)
	})
	it('keeps one that has a note, however short it ran', () => {
		expect(isThrowaway(pomoAt(now - 20_000, null, { note: 'a start' }), now)).toBe(false)
	})
	it('keeps one that has been answered, however short it ran', () => {
		expect(isThrowaway(pomoAt(now - 20_000, null, { confirmed: true }), now)).toBe(false)
	})
})

describe('worked time', () => {
	const t0 = Date.parse('2026-09-14T20:00:00Z')

	it('counts only while the clock runs', () => {
		let pomo = resumeWork(pomoAt(t0, null), t0)
		pomo = pauseWork(pomo, t0 + 10 * 60_000)
		pomo = resumeWork(pomo, t0 + 15 * 60_000)
		expect(workedOf(pomo, t0 + 20 * 60_000)).toBe(15 * 60_000)
		pomo = pauseWork(pomo, t0 + 20 * 60_000)
		expect(workedOf(pomo, t0 + 99 * 60_000)).toBe(15 * 60_000)
	})

	it('falls back to start and end for a pomo without it', () => {
		expect(workedOf(pomoAt(t0, 25 * 60_000))).toBe(25 * 60_000)
	})

	it('banks what ran when a closed tab left the pomo open', () => {
		const open = resumeWork(pomoAt(t0, null, { workedMs: 0 }), t0 + 60_000)
		const [closed] = closeAbandoned([open], WORK_MS, false, t0 + 90 * 60_000)
		expect(closed.end).toBe(new Date(t0 + WORK_MS).toISOString())
		expect(workedOf(closed)).toBe(WORK_MS - 60_000)
	})

	it('keeps the worked time through an edit that leaves the times alone', () => {
		const pomo = { ...pomoAt(t0, 30 * 60_000), workedMs: 20 * 60_000, runningSince: null }
		expect(workedOf(pomoFromDraft(pomo, { ...draftOf(pomo), note: 'done' }))).toBe(
			20 * 60_000,
		)
		const later = toLocalInput(new Date(t0 + 40 * 60_000).toISOString())
		expect(workedOf(pomoFromDraft(pomo, { ...draftOf(pomo), end: later }))).toBe(
			40 * 60_000,
		)
	})

	it('keeps the time a hand-edited pomo had when the clock starts again', () => {
		const resumed = resumeWork(pomoAt(t0, null), t0 + 20 * 60_000)
		expect(workedOf(resumed, t0 + 21 * 60_000)).toBe(21 * 60_000)
	})

	it('leaves a pause out of the worked time after the start was edited by hand', () => {
		const paused = pauseWork(pomoAt(t0, null), t0 + 25 * 60_000)
		const resumed = resumeWork(paused, t0 + 85 * 60_000)
		expect(workedOf(resumed, t0 + 86 * 60_000)).toBe(26 * 60_000)
	})

	it('drops a pomo that ran under a minute, however long it sat paused', () => {
		const paused = pauseWork(resumeWork(pomoAt(t0, null), t0), t0 + 30_000)
		expect(isThrowaway(paused, t0 + 20 * 60_000)).toBe(true)
	})
})

describe('pomoNumberOf', () => {
	const morning = new Date(2026, 8, 16, 9, 0).getTime()
	const day = workDayOf(new Date(morning))

	it('counts the open pomo among its own day', () => {
		const pomos = [pomoAt(morning, WORK_MS), pomoAt(morning + 2 * WORK_MS, null)]
		expect(pomoNumberOf(pomos, day)).toBe(2)
	})

	it('gives the next number when nothing is open', () => {
		const pomos = [pomoAt(morning, WORK_MS), pomoAt(morning + 2 * WORK_MS, WORK_MS)]
		expect(pomoNumberOf(pomos, day)).toBe(3)
	})

	it('counts an open pomo filed under another day within that day', () => {
		const yesterday = morning - 24 * 3_600_000
		const pomos = [
			pomoAt(yesterday, WORK_MS),
			pomoAt(yesterday + 2 * WORK_MS, null),
			pomoAt(morning, WORK_MS),
		]
		expect(pomoNumberOf(pomos, day)).toBe(2)
	})
})

const T = new Date(2026, 10, 27, 10).getTime()
const today = workDayOf(new Date(T))
const MIN = 60_000

const empty: LedgerState = {
	pomos: [],
	day: today,
	intention: 'ship it',
	askingId: null,
	lastAskedId: null,
	nextIntention: '',
	askDay: false,
}

const start: Command = { type: 'start' }
const pause: Command = { type: 'pause' }
const skip: Command = { type: 'skip' }
const rollover: Command = { type: 'rollover' }
const jump = (minutes: number): Command => ({ type: 'nudge', deltaMs: minutes * MIN })

/** A clock and the ledger that follows it, at one moment. */
type Moment = { ledger: LedgerState; clock: Clock; now: number }

const morning: Moment = { ledger: empty, clock: freshClock(), now: T }

/** Commands pressed one after another, each `afterMin` minutes after the last. */
function play(from: Moment, ...presses: [afterMin: number, command: Command][]): Moment {
	return presses.reduce(({ ledger, clock, now }, [afterMin, command]) => {
		const at = now + afterMin * MIN
		const after = apply(clock, command, at)
		if (!after) throw new Error(`${command.type} changed nothing`)
		const change = { before: clock, after, command }
		return {
			ledger: afterClockChange(ledger, change, { now: at, id: `pomo at ${at - T}` }),
			clock: after,
			now: at,
		}
	}, from)
}

/** What the person does to the ledger between two commands. */
const doing = (from: Moment, ...steps: ((ledger: LedgerState) => LedgerState)[]) => ({
	...from,
	ledger: steps.reduce((ledger, step) => step(ledger), from.ledger),
})

const inFirstBreak = play(morning, [0, start], [25, rollover])
const firstPomo = inFirstBreak.ledger.pomos[0]

describe('afterClockChange', () => {
	it('opens a pomo when work starts running', () => {
		const { ledger } = play(morning, [0, start])
		expect(ledger.pomos).toEqual([
			newPomo({
				id: 'pomo at 0',
				day: today,
				intention: 'ship it',
				now: T,
				running: true,
			}),
		])
		expect(ledger.askDay).toBe(false)
	})

	it('follows pauses and starts within work, without opening another', () => {
		const paused = play(morning, [0, start], [10, pause])
		expect(paused.ledger.pomos).toHaveLength(1)
		expect(paused.ledger.pomos[0]).toMatchObject({
			workedMs: 10 * MIN,
			runningSince: null,
		})
		const resumed = play(paused, [10, start])
		expect(resumed.ledger.pomos).toHaveLength(1)
		expect(resumed.ledger.pomos[0]).toMatchObject({
			workedMs: 10 * MIN,
			runningSince: T + 20 * MIN,
		})
	})

	it('closes the open pomo when work ends, and asks about it', () => {
		const working = play(morning, [0, start])
		const { ledger } = play(working, [25, rollover])
		expect(ledger.pomos).toEqual([
			{
				...working.ledger.pomos[0],
				end: new Date(T + 25 * MIN).toISOString(),
				workedMs: 25 * MIN,
				runningSince: null,
			},
		])
		expect(askedPomo(ledger)).toBe(ledger.pomos[0])
		expect(ledger.intention).toBe('ship it')
		expect(ledger.nextIntention).toBe('')
	})

	it('drops a pomo that barely ran instead of filing it, and asks about nothing', () => {
		const { ledger } = play(inFirstBreak, [5, rollover], [0.5, skip])
		expect(ledger.pomos).toEqual([firstPomo])
		expect(ledger.askingId).toBeNull()
	})

	it('asks which day a pomo belongs to when it opens across 4am', () => {
		const late = new Date(2026, 10, 28, 2).getTime()
		const filed = pomoAt(late, WORK_MS)
		const now = new Date(2026, 10, 28, 4, 30).getTime()
		const lateNight = {
			clock: freshClock(),
			now,
			ledger: { ...empty, pomos: [filed], day: filed.day },
		}
		const { ledger } = play(lateNight, [0, start])
		expect(ledger.askDay).toBe(true)
		expect(ledger.pomos[1]).toMatchObject({ end: null, day: filed.day })

		const newDay = workDayOf(new Date(now))
		const switched = switchDay(ledger, newDay)
		expect(switched).toMatchObject({ day: newDay, askDay: false })
		expect(switched.pomos.map((p) => p.day)).toEqual([filed.day, newDay])
	})

	it('hands back the same ledger for a change that touches no pomo', () => {
		expect(play(inFirstBreak, [1, pause]).ledger).toBe(inFirstBreak.ledger)
	})
})

describe('the work day when a pomo opens', () => {
	const at = (day: number, hour: number, minute = 0) =>
		new Date(2026, 10, day, hour, minute).getTime()
	const friday = '2026-11-27'
	const saturday = '2026-11-28'
	const lastNight = pomoAt(at(27, 22), WORK_MS)
	const stillUp = pomoAt(at(28, 2), WORK_MS)
	/** A tab open since Friday, with work stopped. */
	const openTab = (now: number, ...pomos: Pomo[]): Moment => ({
		clock: freshClock(),
		now,
		ledger: { ...empty, pomos },
	})

	it('is the new day, with no question, once the last pomo is long past', () => {
		const { ledger } = play(openTab(at(28, 9), lastNight), [0, start])
		expect(ledger).toMatchObject({ day: saturday, askDay: false, intention: 'ship it' })
		expect(ledger.pomos[0]).toBe(lastNight)
		expect(ledger.pomos[1]).toMatchObject({ day: saturday, intention: 'ship it' })
		expect(pomoNumberOf(ledger.pomos, ledger.day)).toBe(1)
	})

	it('is the day being worked on, with the question, soon after the last pomo', () => {
		const { ledger } = play(openTab(at(28, 4, 30), stillUp), [0, start])
		expect(ledger).toMatchObject({ day: friday, askDay: true })
		expect(ledger.pomos.map((p) => p.day)).toEqual([friday, friday])
	})

	it('does not change before 4am, however long the gap', () => {
		const { ledger } = play(openTab(at(28, 3, 59), lastNight), [0, start])
		expect(ledger).toMatchObject({ day: friday, askDay: false })
		expect(ledger.pomos[1].day).toBe(friday)
	})

	it('is today for the first pomo ever, in a tab left open since yesterday', () => {
		const { ledger } = play(openTab(at(28, 9)), [0, start])
		expect(ledger).toMatchObject({ day: saturday, askDay: false })
		expect(ledger.pomos[0].day).toBe(saturday)
	})

	it('drops a question nobody answered once the new day starts', () => {
		const asked = play(openTab(at(28, 4, 30), stillUp), [0, start], [25, rollover])
		const { ledger } = play(asked, [1, pause], [5 * 60, skip])
		expect(ledger).toMatchObject({ day: saturday, askDay: false })
		expect(ledger.pomos.map((p) => p.day)).toEqual([friday, friday, saturday])
	})

	it('starts the new day from a break, on the line under "Next up"', () => {
		const night = play(openTab(at(27, 22)), [0, start], [25, rollover], [1, pause])
		const typed = doing(night, (l) => typeNextIntention(l, 'write docs'))
		const morningAfter = play(typed, [10 * 60, skip])
		expect(morningAfter.ledger).toMatchObject({
			day: saturday,
			intention: 'write docs',
			nextIntention: '',
			askingId: null,
		})
		expect(morningAfter.ledger.pomos[0]).toBe(night.ledger.pomos[0])

		const backInBreak = play(morningAfter, [0.2, jump(-1)])
		expect(backInBreak.ledger).toMatchObject({ day: saturday, askingId: null })
		expect(backInBreak.ledger.pomos).toEqual(night.ledger.pomos)
	})

	it.each([
		['the new day, with no question,', at(28, 9), lastNight, saturday, false],
		['the day being worked on, with the question,', at(28, 4, 30), stillUp, friday, true],
	])('is %s on joining too', (_which, now, pomo, day, askDay) => {
		const { clock } = play(openTab(now), [0, start])
		const { ledger } = openTab(now, pomo)
		const joined = afterJoin(ledger, { clock, changedAt: now }, { now, id: 'joined' })
		expect(joined).toMatchObject({ day, askDay })
		expect(joined.pomos[0]).toBe(pomo)
		expect(joined.pomos[1]).toMatchObject({ id: 'joined', day })
	})
})

describe('the answers', () => {
	const press = (...steps: ((l: LedgerState) => LedgerState)[]) =>
		askedPomo(doing(inFirstBreak, ...steps).ledger)!

	it('saves an answer on the press, and takes it back when pressed again', () => {
		const stillGoing = (l: LedgerState) => pressFinished(l, false)
		expect(press(stillGoing)).toMatchObject({ finished: false, confirmed: true })
		expect(press(stillGoing, stillGoing).finished).toBeUndefined()
		expect(press(stillGoing, stillGoing).confirmed).toBe(false)

		const mostly = (l: LedgerState) => pressOnTask(l, 'mostly')
		expect(press(mostly)).toMatchObject({ onTask: 'mostly', confirmed: true })
		expect(press(mostly, (l) => pressOnTask(l, 'fully')).onTask).toBe('fully')
		expect(press(mostly, mostly).onTask).toBeUndefined()
		expect(press(mostly, mostly).confirmed).toBe(false)
	})

	it('stays confirmed while either question is still answered', () => {
		const both = press(
			(l) => pressFinished(l, true),
			(l) => pressOnTask(l, 'barely'),
			(l) => pressFinished(l, true),
		)
		expect(both.finished).toBeUndefined()
		expect(both).toMatchObject({ onTask: 'barely', confirmed: true })
	})

	it('changes nothing when no pomo is being asked about', () => {
		expect(pressFinished(empty, true)).toBe(empty)
		expect(pressOnTask(empty, 'fully')).toBe(empty)
	})
})

describe('the next intention', () => {
	const stillGoing = (l: LedgerState) => pressFinished(l, false)
	const finished = (l: LedgerState) => pressFinished(l, true)
	const typing = (line: string) => (l: LedgerState) => typeNextIntention(l, line)
	const workStarts: [number, Command] = [5, rollover]

	it('is filled in by Still going, and carries into the next pomo', () => {
		const answered = doing(inFirstBreak, stillGoing)
		expect(answered.ledger.nextIntention).toBe('ship it')
		const { ledger } = play(answered, workStarts)
		expect(ledger).toMatchObject({
			intention: 'ship it',
			nextIntention: '',
			askingId: null,
		})
		expect(openPomo(ledger.pomos)?.intention).toBe('ship it')
	})

	it('keeps a typed line when Still going is pressed', () => {
		const { ledger } = doing(inFirstBreak, typing('write docs'), stillGoing)
		expect(ledger.nextIntention).toBe('write docs')
	})

	it('is empty after Still going then Finished, and so is the next pomo', () => {
		const answered = doing(inFirstBreak, stillGoing, finished)
		expect(answered.ledger.nextIntention).toBe('')
		const { ledger } = play(answered, workStarts)
		expect(ledger.intention).toBe('')
		expect(openPomo(ledger.pomos)?.intention).toBe('')
	})

	it('keeps a different typed line when Finished is pressed, and work starts on it', () => {
		const answered = doing(inFirstBreak, typing('write docs'), finished)
		expect(answered.ledger.nextIntention).toBe('write docs')
		expect(answered.ledger.intention).toBe('ship it')
		const { ledger } = play(answered, workStarts)
		expect(ledger).toMatchObject({ intention: 'write docs', nextIntention: '' })
		expect(openPomo(ledger.pomos)?.intention).toBe('write docs')
		expect(ledger.pomos[0].intention).toBe('ship it')
	})

	it('leaves the intention and the pomo as they were when the card goes unanswered', () => {
		const { ledger } = play(inFirstBreak, workStarts)
		expect(ledger.intention).toBe('ship it')
		expect(ledger.askingId).toBeNull()
		expect(ledger.pomos[0]).toBe(firstPomo)
		expect(firstPomo).toMatchObject({ confirmed: false })
		expect(firstPomo.finished).toBeUndefined()
		expect(firstPomo.onTask).toBeUndefined()
	})

	it('counts a line of only spaces as not typed', () => {
		const { ledger } = play(doing(inFirstBreak, typing('  '), finished), workStarts)
		expect(ledger.intention).toBe('')
	})

	it('still becomes the intention when the pomo asked about was deleted', () => {
		const deleted = doing(inFirstBreak, typing('write docs'), (l) => ({
			...l,
			pomos: [],
		}))
		expect(play(deleted, workStarts).ledger.intention).toBe('write docs')
	})

	it.each<[string, Command]>([
		['a skip', skip],
		['a jump past the end', jump(5)],
		['the session ending', { type: 'end' }],
	])('becomes the intention when %s ends the break', (_name, command) => {
		const typed = doing(inFirstBreak, typing('write docs'), finished)
		const { ledger, clock } = play(typed, [1, command])
		expect(clock.phase).toBe('work')
		expect(ledger).toMatchObject({
			intention: 'write docs',
			nextIntention: '',
			askingId: null,
		})
		expect(ledger.pomos[0]).toMatchObject({ finished: true, confirmed: true })
	})

	it('opens no pomo when the session ends in a break', () => {
		const { ledger } = play(inFirstBreak, [1, { type: 'end' }])
		expect(ledger.pomos).toEqual([firstPomo])
	})
})

describe('typing the intention', () => {
	it('changes the open pomo with it, and no closed one', () => {
		const working = play(inFirstBreak, [5, rollover])
		const typed = typeIntention(working.ledger, 'write docs')
		expect(typed.intention).toBe('write docs')
		expect(typed.pomos.map((p) => p.intention)).toEqual(['ship it', 'write docs'])
	})
})

describe('a jump back into work', () => {
	const answered = doing(
		inFirstBreak,
		(l) => pressFinished(l, true),
		(l) => pressOnTask(l, 'fully'),
		(l) =>
			saveEdit(l, askedPomo(l)!, { ...draftOf(askedPomo(l)!), note: 'wrote the tests' }),
	)

	it('reopens the answered pomo with its answers cleared and its note kept', () => {
		const { ledger, now } = play(answered, [1, jump(-5)])
		expect(ledger.pomos).toHaveLength(1)
		expect(ledger.pomos[0]).toMatchObject({
			id: firstPomo.id,
			note: 'wrote the tests',
			confirmed: false,
			end: null,
			workedMs: 25 * MIN,
			runningSince: now,
		})
		expect(ledger.pomos[0].finished).toBeUndefined()
		expect(ledger.pomos[0].onTask).toBeUndefined()
		expect(ledger.askingId).toBeNull()
	})

	it('reopens it paused when the clock is stopped', () => {
		const { ledger } = play(inFirstBreak, [0.5, pause], [0.5, jump(-5)])
		expect(ledger.pomos).toEqual([
			{ ...firstPomo, end: null, runningSince: null, workedMs: 25 * MIN },
		])
		expect(ledger.askingId).toBeNull()
	})

	it('keeps the line under "Next up" for the break that follows', () => {
		const typed = doing(inFirstBreak, (l) => typeNextIntention(l, 'write docs'))
		const back = play(typed, [1, jump(-5)])
		expect(back.ledger).toMatchObject({
			intention: 'ship it',
			nextIntention: 'write docs',
		})
		const { ledger } = play(back, [4, rollover])
		expect(ledger).toMatchObject({ askingId: firstPomo.id, nextIntention: 'write docs' })
	})

	it('drops the line Still going filled in, so a retyped intention carries on', () => {
		const stillGoing = doing(inFirstBreak, (l) => pressFinished(l, false))
		const back = play(stillGoing, [1, jump(-5)])
		expect(back.ledger.nextIntention).toBe('')
		const retyped = doing(back, (l) => typeIntention(l, 'write docs'))
		const { ledger } = play(retyped, [4, rollover], [5, rollover])
		expect(ledger.intention).toBe('write docs')
	})

	it('does not bring back the old wording of a pomo renamed in the break', () => {
		const renamed = doing(inFirstBreak, (l) =>
			saveEdit(l, firstPomo, { ...draftOf(firstPomo), intention: 'ship it today' }),
		)
		const { ledger } = play(renamed, [1, jump(-5)])
		expect(ledger).toMatchObject({ intention: 'ship it today', nextIntention: '' })
	})

	it('keeps a short pomo with a note when work ends again', () => {
		const short = doing(play(morning, [0, start]), (l) =>
			saveEdit(l, l.pomos[0], {
				...draftOf(l.pomos[0]),
				note: 'a start',
				finished: false,
			}),
		)
		const { ledger } = play(short, [0.3, skip], [0.1, jump(-5)], [0.1, skip])
		expect(ledger.pomos).toHaveLength(1)
		expect(ledger.pomos[0]).toMatchObject({ note: 'a start', confirmed: false })
	})

	it('keeps the worked time of a pomo whose times were edited by hand', () => {
		const { workedMs: _worked, runningSince: _since, ...byHand } = firstPomo
		const edited = doing(inFirstBreak, (l) => ({ ...l, pomos: [byHand] }))
		const { ledger } = play(edited, [1, jump(-5)], [0.5, skip])
		expect(ledger.pomos).toHaveLength(1)
		expect(workedOf(ledger.pomos[0])).toBe(25.5 * MIN)
	})

	it('opens no second pomo while another is open', () => {
		const other = pomoAt(T - 60 * MIN, null)
		const both = doing(inFirstBreak, (l) => ({ ...l, pomos: [other, ...l.pomos] }))
		const { ledger } = play(both, [1, jump(-5)])
		expect(ledger.pomos.filter((p) => p.end === null).map((p) => p.id)).toEqual([
			other.id,
		])
	})
})

describe('a jump back out of work', () => {
	const secondPomo = play(
		doing(
			inFirstBreak,
			(l) => typeNextIntention(l, 'write docs'),
			(l) => pressFinished(l, true),
		),
		[5, rollover],
	)
	const droppedByJump = play(secondPomo, [0.5, jump(-1)])

	it('drops a pomo that barely ran and asks about the one before it again', () => {
		const { ledger } = droppedByJump
		expect(ledger.pomos.map((p) => p.id)).toEqual([firstPomo.id])
		expect(askedPomo(ledger)).toMatchObject({ id: firstPomo.id, finished: true })
		expect(ledger.nextIntention).toBe('write docs')
		expect(play(droppedByJump, [1, skip]).ledger.intention).toBe('write docs')
	})

	it('then back into work gives the reopened pomo its own intention, and keeps the line', () => {
		const { ledger } = play(droppedByJump, [0, jump(-5)])
		expect(openPomo(ledger.pomos)).toMatchObject({ id: firstPomo.id })
		expect(ledger).toMatchObject({ intention: 'ship it', nextIntention: 'write docs' })
	})

	it('then back into work never overwrites a newer typed line', () => {
		const typed = doing(droppedByJump, (l) => typeNextIntention(l, 'call Em'))
		const { ledger } = play(typed, [0, jump(-5)])
		expect(ledger).toMatchObject({ intention: 'ship it', nextIntention: 'call Em' })
	})

	it('then back into work leaves a cleared "Next up" empty', () => {
		const cleared = doing(droppedByJump, (l) => typeNextIntention(l, ''))
		const { ledger } = play(cleared, [0, jump(-5)])
		expect(ledger).toMatchObject({ intention: 'ship it', nextIntention: '' })
	})

	it('asks about the pomo before it again when stopped work had opened none', () => {
		const stoppedWork = play(inFirstBreak, [1, pause], [0, jump(5)])
		expect(stoppedWork.ledger.askingId).toBeNull()
		const backInBreak = play(stoppedWork, [0, jump(-1)])
		expect(backInBreak.ledger.askingId).toBe(firstPomo.id)
		const { ledger } = play(backInBreak, [0, jump(-5)], [0, start])
		expect(ledger.pomos.map((p) => p.id)).toEqual([firstPomo.id])
	})

	it.each([
		['earlier the same day', T - 60 * MIN],
		['yesterday', T - 20 * 60 * MIN],
	])('never asks about a pomo from %s that no break here asked about', (_when, at) => {
		const older = pomoAt(at, WORK_MS, { finished: true, confirmed: true })
		const newVisit = { ...morning, ledger: { ...empty, pomos: [older] } }
		const dropped = play(newVisit, [0, start], [0.5, jump(-1)])
		expect(dropped.ledger.askingId).toBeNull()
		expect(play(dropped, [0, jump(-5)]).ledger.pomos[0]).toBe(older)
	})

	it('asks about nothing once the ledger has moved to another day', () => {
		const nextDay = doing(secondPomo, (l) => switchDay(l, '2026-11-28'))
		expect(play(nextDay, [0.5, jump(-1)]).ledger.askingId).toBeNull()
	})

	it('asks about nothing when the pomo before it was deleted', () => {
		const deleted = doing(secondPomo, (l) => ({ ...l, pomos: l.pomos.slice(1) }))
		expect(play(deleted, [0.5, jump(-1)]).ledger.askingId).toBeNull()
	})

	it('still finds the pomo before two short ones in a row, and opens no second one', () => {
		const { ledger } = play(
			secondPomo,
			[0.2, skip], // drops the second
			[0.2, skip], // opens a third
			[0.2, jump(-1)], // drops it
			[0, jump(-5)],
		)
		expect(ledger.pomos.map((p) => p.id)).toEqual([firstPomo.id])
	})

	it('files a pomo that ran a minute or more, and asks about it', () => {
		const ran = play(secondPomo, [0.7, jump(-0.5)], [0.7, jump(-1)])
		expect(ran.clock.phase).toBe('break')
		expect(ran.ledger.pomos).toHaveLength(2)
		expect(ran.ledger.askingId).toBe(ran.ledger.pomos[1].id)
	})
})

describe('saving the edit form', () => {
	it('keeps a pomo closed that work ending closed while the form was open', () => {
		const working = play(morning, [0, start], [20, pause], [0, start])
		const opened = working.ledger.pomos[0]
		const draft = { ...draftOf(opened), note: 'wrote the tests' }
		const { ledger } = play(working, [5, rollover])
		const saved = saveEdit(ledger, opened, draft)
		expect(saved.pomos).toEqual([{ ...ledger.pomos[0], note: 'wrote the tests' }])
		expect(saved.pomos[0]).toMatchObject({ workedMs: 25 * MIN, runningSince: null })
		expect(saved.pomos[0].end).not.toBeNull()
	})

	it('keeps a pomo open that a jump back reopened while the form was open', () => {
		const answered = doing(inFirstBreak, (l) => pressFinished(l, true))
		const opened = answered.ledger.pomos[0]
		const draft = { ...draftOf(opened), note: 'wrote the tests' }
		const { ledger } = play(answered, [1, jump(-5)])
		const saved = saveEdit(ledger, opened, draft)
		expect(saved.pomos).toEqual([{ ...ledger.pomos[0], note: 'wrote the tests' }])
		expect(saved.pomos[0].finished).toBeUndefined()
	})

	it('changes the start alone when work ended while the form was open', () => {
		const working = play(morning, [0, start])
		const opened = working.ledger.pomos[0]
		const earlier = new Date(T - 5 * MIN).toISOString()
		const draft = { ...draftOf(opened), start: toLocalInput(earlier) }
		const { ledger } = play(working, [25, rollover])
		const [saved] = saveEdit(ledger, opened, draft).pomos
		expect(saved).toMatchObject({ start: earlier, end: ledger.pomos[0].end })
		expect(workedOf(saved)).toBe(30 * MIN)
	})

	it('does not bring back a pomo that is gone', () => {
		expect(saveEdit(empty, firstPomo, { ...draftOf(firstPomo), note: 'hm' })).toBe(empty)
	})

	it('treats "Did you finish?" as the card does for the pomo being asked about', () => {
		const { ledger } = inFirstBreak
		const stillGoing = saveEdit(ledger, firstPomo, {
			...draftOf(firstPomo),
			finished: false,
		})
		expect(stillGoing.nextIntention).toBe('ship it')
		const answered = stillGoing.pomos[0]
		const finished = saveEdit(stillGoing, answered, {
			...draftOf(answered),
			finished: true,
		})
		expect(finished.nextIntention).toBe('')
	})

	const reopenFirst = (l: LedgerState) =>
		saveEdit(l, l.pomos[0], { ...draftOf(l.pomos[0]), end: '' })

	it('puts a pomo’s intention in the box when it is reopened', () => {
		const older = pomoAt(T - 60 * MIN, WORK_MS, { intention: 'write docs' })
		const { ledger } = doing(
			{ ...morning, ledger: { ...empty, pomos: [older] } },
			reopenFirst,
		)
		expect(openPomo(ledger.pomos)?.id).toBe(older.id)
		expect(ledger.intention).toBe('write docs')
	})

	it('moves the box with the open pomo’s intention, and for no closed one', () => {
		const { ledger } = play(inFirstBreak, [5, rollover])
		const [closed, open] = ledger.pomos
		const renamed = (p: Pomo) => ({ ...draftOf(p), intention: 'write docs' })
		expect(saveEdit(ledger, open, renamed(open)).intention).toBe('write docs')
		expect(saveEdit(ledger, closed, renamed(closed)).intention).toBe('ship it')
	})

	it('leaves the intention as it was when the open pomo is closed by hand', () => {
		const { ledger, now } = play(morning, [0, start], [10, pause])
		const [open] = ledger.pomos
		const draft = {
			...draftOf(open),
			intention: 'write docs',
			end: toLocalInput(new Date(now).toISOString()),
		}
		const saved = saveEdit(ledger, open, draft)
		expect(saved.pomos[0]).toMatchObject({ intention: 'write docs' })
		expect(openPomo(saved.pomos)).toBeNull()
		expect(saved.intention).toBe('ship it')
	})

	it('carries a pomo reopened in a break into work with its own intention', () => {
		const reopened = doing(
			inFirstBreak,
			(l) => typeNextIntention(l, 'write docs'),
			(l) => pressFinished(l, true),
			reopenFirst,
		)
		const working = play(reopened, [5, rollover])
		expect(working.ledger.pomos).toHaveLength(1)
		expect(openPomo(working.ledger.pomos)?.intention).toBe('ship it')
		expect(working.ledger).toMatchObject({
			intention: 'ship it',
			nextIntention: 'write docs',
		})
		const { ledger } = play(working, [25, rollover], [5, rollover])
		expect(ledger.intention).toBe('write docs')
	})

	it('drops a filled-in "Next up" when the reopened pomo carries on into work', () => {
		const reopened = doing(inFirstBreak, (l) => pressFinished(l, false), reopenFirst)
		expect(play(reopened, [5, rollover]).ledger.nextIntention).toBe('')
	})

	it('leaves "Next up" alone for any other pomo, or when that answer did not change', () => {
		const { ledger } = inFirstBreak
		const notAsked = { ...ledger, askingId: null }
		const draft = { ...draftOf(firstPomo), finished: false }
		expect(saveEdit(notAsked, firstPomo, draft).nextIntention).toBe('')

		const cleared = typeNextIntention(pressFinished(ledger, false), '')
		const answered = cleared.pomos[0]
		const noted = saveEdit(cleared, answered, { ...draftOf(answered), note: 'hm' })
		expect(noted.nextIntention).toBe('')
	})
})

describe('afterJoin', () => {
	const joining = (from: Moment, afterMin: number, changedAt = from.now) => {
		const now = from.now + afterMin * MIN
		const at = { now, id: 'opened on joining' }
		return {
			...from,
			now,
			ledger: afterJoin(from.ledger, { clock: from.clock, changedAt }, at),
		}
	}
	/** The room's clock moves on while this device is away and its ledger does not. */
	const away = (from: Moment, ...presses: [number, Command][]): Moment => ({
		...play(from, ...presses),
		ledger: from.ledger,
	})
	const working = play(morning, [0, start])
	const typedAndFinished = doing(
		inFirstBreak,
		(l) => typeNextIntention(l, 'write docs'),
		(l) => pressFinished(l, true),
	)

	it('carries on with the pomo the work phase is still running for', () => {
		const { ledger } = joining(working, 10)
		expect(ledger.pomos).toEqual(working.ledger.pomos)
		expect(workedOf(ledger.pomos[0], T + 10 * MIN)).toBe(10 * MIN)
	})

	it('stops the worked time where the clock was paused while the device was away', () => {
		const { ledger } = joining(away(working, [10, pause]), 5)
		expect(ledger.pomos).toHaveLength(1)
		expect(ledger.pomos[0]).toMatchObject({
			end: null,
			workedMs: 10 * MIN,
			runningSince: null,
		})
	})

	it('files under the day of the pomo it carries on', () => {
		const newDay = doing(working, (l) => ({ ...l, day: '2026-11-28' }))
		expect(joining(newDay, 1).ledger.day).toBe(today)
	})

	it('puts the intention of the pomo it carries on back in the box', () => {
		const newDay = doing(working, (l) => ({ ...l, day: '2026-11-28', intention: '' }))
		expect(joining(newDay, 1).ledger.intention).toBe('ship it')
	})

	it('closes a pomo whose work phase is over at its full length, and asks about nothing', () => {
		const { ledger } = joining(away(working, [25, rollover]), 2)
		expect(ledger.pomos).toHaveLength(1)
		expect(ledger.pomos[0]).toMatchObject({
			end: new Date(T + 25 * MIN).toISOString(),
			workedMs: 25 * MIN,
			confirmed: false,
		})
		expect(ledger.askingId).toBeNull()
	})

	it('asks about nothing after closing a pomo that was reopened by hand in the break', () => {
		const byHand = doing(inFirstBreak, (l) =>
			saveEdit(l, firstPomo, { ...draftOf(firstPomo), end: '' }),
		)
		expect(openPomo(byHand.ledger.pomos)?.id).toBe(byHand.ledger.askingId)
		const { ledger } = joining(byHand, 2)
		expect(ledger.pomos[0].end).not.toBeNull()
		expect(ledger.askingId).toBeNull()
	})

	it('closes a pomo whose work phase ended early now', () => {
		const { ledger, now } = joining(away(working, [10, skip]), 2)
		expect(ledger.pomos[0].end).toBe(new Date(now).toISOString())
		expect(ledger.askingId).toBeNull()
	})

	it('brings the card back in a break, with its answers and the next intention', () => {
		expect(joining(typedAndFinished, 2).ledger).toEqual(typedAndFinished.ledger)
	})

	it('sets the intention when work started while the device was away', () => {
		const { ledger } = joining(away(typedAndFinished, [5, rollover]), 3)
		expect(ledger).toMatchObject({
			intention: 'write docs',
			nextIntention: '',
			askingId: null,
		})
		expect(ledger.pomos).toHaveLength(2)
		expect(ledger.pomos[1]).toMatchObject({
			id: 'opened on joining',
			intention: 'write docs',
		})
		const again = joining({ ...typedAndFinished, ledger, clock: freshClock() }, 60)
		expect(again.ledger.intention).toBe('write docs')
	})

	it('sets the intention when the session ended while the device was away', () => {
		const { ledger } = joining(away(typedAndFinished, [2, { type: 'end' }]), 60)
		expect(ledger).toMatchObject({ intention: 'write docs', askingId: null })
		expect(ledger.pomos).toHaveLength(1)
	})

	it('opens a pomo when work is running and none is open', () => {
		const { ledger, now } = joining({ ...working, ledger: empty }, 5)
		expect(ledger.pomos).toEqual([
			newPomo({
				id: 'opened on joining',
				day: today,
				intention: 'ship it',
				now,
				running: true,
			}),
		])
	})

	it('opens nothing when the clock is stopped at the top of work', () => {
		expect(joining(morning, 5).ledger).toEqual(empty)
	})

	it('decided: a jump back into the work of a pomo closed on joining opens a second pomo', () => {
		const joined = joining(away(working, [25, rollover]), 1)
		const { ledger } = play(joined, [0, jump(-5)])
		expect(ledger.pomos).toHaveLength(2)
		expect(ledger.pomos[0].end).not.toBeNull()
		expect(ledger.pomos[1].end).toBeNull()
	})

	it('decided: a jump back into work while the device is away opens a second pomo', () => {
		const { ledger } = joining(away(inFirstBreak, [1, jump(-5)]), 1)
		expect(ledger.pomos).toHaveLength(2)
		expect(ledger.pomos[0]).toEqual(firstPomo)
		expect(ledger.pomos[1]).toMatchObject({ id: 'opened on joining', end: null })
	})

	it('reopens the same pomo when a jump goes back past work that started while away', () => {
		const joined = joining(away(typedAndFinished, [5, rollover]), 0.2)
		const { ledger } = play(joined, [0.2, jump(-1)], [0, jump(-5)])
		expect(ledger.pomos.map((p) => p.id)).toEqual([firstPomo.id])
		expect(ledger.pomos[0].end).toBeNull()
	})

	it('forgets the pomo asked about before one it closes on joining', () => {
		const second = play(inFirstBreak, [5, rollover], [2, pause])
		const { ledger } = joining({ ...second, clock: freshClock() }, 60)
		expect(ledger).toMatchObject({ askingId: null, lastAskedId: null })
	})

	it('known limit: rejoining in a later work phase carries on with the old pomo', () => {
		const later = away(working, [25, rollover], [5, rollover])
		const { ledger, now } = joining(later, 10)
		expect(ledger.pomos).toEqual(working.ledger.pomos)
		expect(workedOf(ledger.pomos[0], now)).toBe(40 * MIN)
	})
})

describe('every pomo that ran a minute or more is in the ledger exactly once', () => {
	/** The filed pomos, as the start minute and minutes worked of each. */
	const filed = ({ ledger }: Moment) =>
		ledger.pomos.map((p) => [(Date.parse(p.start) - T) / MIN, workedOf(p) / MIN])

	it('across work, breaks, jumps back and jumps forward', () => {
		const end = play(
			morning,
			[0, start],
			[25, rollover], // files the first
			[1, jump(-5)], // reopens it with 4 minutes left
			[4, rollover], // files it again
			[5, rollover], // opens the second
			[0.5, jump(-1)], // drops it, back in the break
			[0.5, jump(5)], // opens it again
			[10, pause],
			[3, start],
			[2, jump(20)], // files it, into the break
			[0, jump(-10)], // reopens it
			[2, skip], // files it again
			[1, skip], // opens the third
			[0.2, skip], // drops it
		)
		expect(end.ledger.pomos.every((p) => p.end !== null)).toBe(true)
		expect(filed(end)).toEqual([
			[0, 29],
			[36, 14],
		])
		expect(new Set(end.ledger.pomos.map((p) => p.id)).size).toBe(2)
	})

	it('across every short run of commands, with never two open and never one lost', () => {
		const commands = [start, pause, skip, jump(-1), jump(-5), jump(26), rollover]
		const presses = [0.4, 2].flatMap((afterMin) =>
			commands.map((command): [number, Command] => [afterMin, command]),
		)
		const idsOf = ({ ledger }: Moment) => ledger.pomos.map((p) => p.id)
		const reopens = (from: Moment, to: Moment, command: Command) =>
			command.type === 'nudge' &&
			command.deltaMs < 0 &&
			from.clock.phase === 'break' &&
			to.clock.phase === 'work' &&
			from.ledger.askingId !== null

		const walk = (from: Moment, depth: number) => {
			if (depth === 0) return
			for (const [afterMin, command] of presses) {
				const now = from.now + afterMin * MIN
				if (!apply(from.clock, command, now)) continue
				const to = play(from, [afterMin, command])
				const ids = idsOf(to)
				const ranAMinute = from.ledger.pomos.filter((p) => workedOf(p, now) >= MIN)
				expect(ids).toEqual(expect.arrayContaining(ranAMinute.map((p) => p.id)))
				expect(new Set(ids).size).toBe(ids.length)
				expect(to.ledger.pomos.filter((p) => p.end === null).length).toBeLessThan(2)
				const { intention } = to.ledger
				expect(openPomo(to.ledger.pomos)?.intention ?? intention).toBe(intention)
				expect(ids).toEqual(reopens(from, to, command) ? idsOf(from) : ids)
				walk(to, depth - 1)
			}
		}
		walk(morning, 4)
	})
})

describe('the ledger on the device', () => {
	const stored = new Map<string, string>()
	beforeEach(() => {
		stored.clear()
		vi.stubGlobal('localStorage', {
			getItem: (key: string) => stored.get(key) ?? null,
			setItem: (key: string, value: string) => stored.set(key, value),
		})
	})
	afterEach(() => {
		vi.unstubAllGlobals()
	})

	/** Pomos exactly as the app saved them before the answers existed. */
	const SAVED_BEFORE_ANSWERS =
		'[{"id":"a","day":"2026-09-14","start":"2026-09-14T09:00:00.000Z","end":"2026-09-14T09:25:00.000Z","intention":"ship the thing","note":"- done\\n- **mostly**","confirmed":true},' +
		'{"id":"b","day":"2026-09-14","start":"2026-09-14T09:30:00.000Z","end":"2026-09-14T09:55:00.000Z","intention":"","note":"","confirmed":false},' +
		'{"id":"c","day":"2026-11-27","start":"2026-11-27T09:00:00.000Z","end":"2026-11-27T09:27:12.345Z","intention":"café ☕","note":"café ☕","confirmed":true,"workedMs":1500000,"runningSince":null},' +
		'{"id":"d","day":"2026-11-27","start":"2026-11-27T09:32:12.345Z","end":null,"intention":"write docs","note":"","confirmed":false,"workedMs":0,"runningSince":1795771932345}]'

	it('reads pomos saved before the answers existed as not answered, and writes them back unchanged', () => {
		stored.set('pomoduo:pomos', SAVED_BEFORE_ANSWERS)
		const { pomos } = loadLedger(T)
		expect(pomos).toHaveLength(4)
		for (const pomo of pomos) {
			expect(pomo.finished).toBeUndefined()
			expect(pomo.onTask).toBeUndefined()
		}
		savePomos(pomos)
		expect(stored.get('pomoduo:pomos')).toBe(SAVED_BEFORE_ANSWERS)
	})

	it('leaves the older pomos byte for byte the same through a whole work and break', () => {
		stored.set('pomoduo:pomos', SAVED_BEFORE_ANSWERS)
		const ledger = afterJoin(
			loadLedger(T),
			{ clock: freshClock(), changedAt: T },
			{ now: T, id: 'unused' },
		)
		const after = play({ ...morning, ledger }, [0, start], [25, rollover], [5, rollover])
		savePomos(after.ledger.pomos)
		const older: unknown[] = JSON.parse(stored.get('pomoduo:pomos')!).slice(0, 3)
		const before: unknown[] = JSON.parse(SAVED_BEFORE_ANSWERS).slice(0, 3)
		expect(JSON.stringify(older)).toBe(JSON.stringify(before))
	})

	const save = (ledger: LedgerState) => {
		savePomos(ledger.pomos)
		saveDay(ledger.day)
		saveIntention(ledger.intention)
		saveAskingId(ledger.askingId)
		saveLastAskedId(ledger.lastAskedId)
		saveNextIntention(ledger.nextIntention)
	}
	const midBreak = doing(
		inFirstBreak,
		(l) => typeNextIntention(l, 'write docs'),
		(l) => pressFinished(l, false),
	)

	it('keeps the card and the next intention through a reload', () => {
		save(midBreak.ledger)
		expect(loadLedger(midBreak.now + MIN)).toEqual(midBreak.ledger)
	})

	const inSecondWork = play(midBreak, [5, rollover])

	it('reopens the same pomo when a jump goes back past a reload in work', () => {
		save(inSecondWork.ledger)
		const now = inSecondWork.now + 0.2 * MIN
		const reloaded = afterJoin(
			loadLedger(now),
			{ clock: inSecondWork.clock, changedAt: inSecondWork.now },
			{ now, id: 'unused' },
		)
		const inBreak = play({ ...inSecondWork, ledger: reloaded, now }, [0.2, jump(-1)])
		expect(inBreak.ledger.askingId).toBe(firstPomo.id)
		const { ledger } = play(inBreak, [0, jump(-5)])
		expect(ledger.pomos.map((p) => p.id)).toEqual([firstPomo.id])
		expect(ledger.pomos[0].end).toBeNull()
	})

	it('forgets the last pomo asked about for a front page line and for a new day', () => {
		save(inSecondWork.ledger)
		expect(loadLedger(inSecondWork.now).lastAskedId).toBe(firstPomo.id)
		expect(loadLedger(inSecondWork.now, 'call Em').lastAskedId).toBeNull()
		expect(loadLedger(T + 24 * 60 * MIN).lastAskedId).toBeNull()
	})

	it('drops a taken-back answer from what is saved', () => {
		save(pressFinished(midBreak.ledger, false))
		expect(readPomos()).toEqual([firstPomo])
		expect(stored.get('pomoduo:pomos')).not.toContain('finished')
	})

	it('lets a line typed on the front page win over the card and the next intention', () => {
		save(midBreak.ledger)
		const visit = loadLedger(midBreak.now + MIN, 'call Em')
		expect(visit).toMatchObject({
			intention: 'call Em',
			askingId: null,
			nextIntention: '',
		})
		const { ledger } = play({ ...morning, ledger: visit, now: midBreak.now }, [1, start])
		expect(openPomo(ledger.pomos)?.intention).toBe('call Em')
	})

	it('follows the joining rules when the front page line was left blank', () => {
		save(midBreak.ledger)
		const visit = loadLedger(midBreak.now + MIN, '')
		expect(visit).toEqual(midBreak.ledger)
		const joined = afterJoin(
			visit,
			{ clock: freshClock(), changedAt: midBreak.now },
			{ now: midBreak.now + MIN, id: 'unused' },
		)
		expect(joined).toMatchObject({ intention: 'write docs', askingId: null })
	})

	it('starts a new work day with no intention, card or next intention', () => {
		save(midBreak.ledger)
		const nextMorning = loadLedger(T + 24 * 60 * MIN)
		expect(nextMorning).toEqual({
			pomos: midBreak.ledger.pomos,
			day: workDayOf(new Date(T + 24 * 60 * MIN)),
			intention: '',
			askingId: null,
			lastAskedId: null,
			nextIntention: '',
			askDay: false,
		})
	})
})
