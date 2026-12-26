/**
 * The ledger: a person's own pomos, filed under work days. Lifted from
 * pomodance. It stays on this device.
 */
import { type Clock, type Command, isFresh } from '../../shared/clock'
import { read, write } from './storage'

export type OnTask = 'barely' | 'mostly' | 'fully'

export type Pomo = {
	id: string
	/** work-day key (yyyy-mm-dd) the pomo is filed under; days roll over at 4am */
	day: string
	start: string
	end: string | null
	intention: string
	note: string
	/** Whether either question below is answered. Older pomos can say so with neither. */
	confirmed: boolean
	/** Whether the person finished what they meant to do. Missing is not answered. */
	finished?: boolean
	/** How well they stayed on task. Missing is not answered. */
	onTask?: OnTask
	/**
	 * How long the work clock ran for this pomo, not counting pauses. Missing on
	 * pomos filed before it was kept, and on pomos whose times were edited by
	 * hand: those count from start to end.
	 */
	workedMs?: number
	/** Wall time the clock last started running for this pomo, while it runs. */
	runningSince?: number | null
}

/**
 * The clock started running for this pomo. One whose times were edited by hand
 * has counted from its start so far, and keeps that time.
 */
export const resumeWork = (pomo: Pomo, now: number): Pomo =>
	pomo.runningSince ? pomo : { ...pomo, workedMs: workedOf(pomo, now), runningSince: now }

/** The clock stopped: bank the time it ran, or the time since a hand-edited start. */
export const pauseWork = (pomo: Pomo, now: number): Pomo =>
	pomo.runningSince || pomo.workedMs === undefined
		? { ...pomo, workedMs: workedOf(pomo, now), runningSince: null }
		: pomo

/** How long the clock ran for this pomo, up to `now` if it still runs. */
export function workedOf(pomo: Pomo, now = Date.now()) {
	if (pomo.workedMs === undefined)
		return (pomo.end ? Date.parse(pomo.end) : now) - Date.parse(pomo.start)
	return pomo.workedMs + (pomo.runningSince ? Math.max(0, now - pomo.runningSince) : 0)
}

const POMOS_KEY = 'pomos'
const INTENTION_KEY = 'intention'
const DAY_KEY = 'day'
const ASKING_ID_KEY = 'askingId'
const LAST_ASKED_ID_KEY = 'lastAskedId'
const NEXT_INTENTION_KEY = 'nextIntention'

/** Pomos shorter than this are discarded rather than filed. */
export const MIN_POMO_MS = 60_000
const DAY_ROLLOVER_HOURS = 4
/** Past this gap since the last pomo, a new day starts without asking. */
const LATE_NIGHT_GAP_MS = 3 * 3_600_000

export const readPomos = () => read<Pomo[]>(POMOS_KEY, [])
export const savePomos = (pomos: Pomo[]) => write(POMOS_KEY, pomos)

/**
 * Ends anything a closed tab left open, at the earlier of now or its full
 * length. The pomo the session's clock is still counting down is left alone:
 * `keepLastOpen` says the work phase survived the reload.
 */
export function closeAbandoned(
	pomos: Pomo[],
	workMs: number,
	keepLastOpen: boolean,
	now: number,
): Pomo[] {
	const open = pomos.filter((p) => p.end === null)
	const carried = keepLastOpen ? open.at(-1) : undefined
	return pomos.map((p) => {
		if (p.end !== null || p === carried) return p
		const end = Math.min(now, Date.parse(p.start) + workMs)
		return { ...pauseWork(p, end), end: new Date(end).toISOString() }
	})
}

/** The fields of a pomo as its edit form holds them. Its times are plain input strings. */
export type PomoDraft = {
	day: string
	start: string
	end: string
	intention: string
	note: string
	finished: boolean | undefined
	onTask: OnTask | undefined
}

/** `datetime-local` has no timezone, so both directions go through the local clock. */
export function toLocalInput(iso: string) {
	const d = new Date(iso)
	const pad = (n: number) => String(n).padStart(2, '0')
	return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`
}

export const draftOf = (pomo: Pomo): PomoDraft => ({
	day: pomo.day,
	start: toLocalInput(pomo.start),
	end: pomo.end ? toLocalInput(pomo.end) : '',
	intention: pomo.intention,
	note: pomo.note,
	finished: pomo.finished,
	onTask: pomo.onTask,
})

/**
 * What is wrong with the draft, or null when it can be filed. An empty end
 * reopens the pomo, which only one of them may be at a time: `otherOpen` is
 * whether a different pomo is already in progress.
 */
export function draftError(draft: PomoDraft, otherOpen = false): string | null {
	if (!/^\d{4}-\d{2}-\d{2}$/.test(draft.day)) return 'The work day needs to be a date.'
	const start = Date.parse(draft.start)
	if (Number.isNaN(start)) return 'That start time is not a time.'
	if (!draft.end)
		return otherOpen ? 'Another pomo is already in progress. Stop that one first.' : null
	const end = Date.parse(draft.end)
	if (Number.isNaN(end)) return 'That end time is not a time.'
	return end < start ? 'That pomo would end before it started.' : null
}

/**
 * The pomo with what the form changed. `opened` is the pomo as it was when the
 * form opened: the clock can close or reopen the pomo while the form is up, so
 * only the fields the person changed are taken from it. Times left alone keep
 * their seconds and the worked time. Times that changed are what the ledger
 * counts from then on. An empty end puts the pomo back in progress, which is
 * how two get merged by hand.
 */
export function pomoFromDraft(pomo: Pomo, draft: PomoDraft, opened = pomo): Pomo {
	const original = draftOf(opened)
	const changed = (field: keyof PomoDraft) => draft[field] !== original[field]
	const edited = {
		...pomo,
		day: changed('day') ? draft.day : pomo.day,
		intention: changed('intention') ? draft.intention : pomo.intention,
		note: changed('note') ? draft.note : pomo.note,
	}
	const answered =
		changed('finished') || changed('onTask')
			? withAnswers(edited, {
					finished: changed('finished') ? draft.finished : pomo.finished,
					onTask: changed('onTask') ? draft.onTask : pomo.onTask,
				})
			: edited
	if (!changed('start') && !changed('end')) return answered
	const { workedMs: _worked, runningSince: _since, ...byHand } = answered
	const editedEnd = draft.end ? new Date(draft.end).toISOString() : null
	return {
		...byHand,
		start: changed('start') ? new Date(draft.start).toISOString() : pomo.start,
		end: changed('end') ? editedEnd : pomo.end,
	}
}

/** Edited times can land anywhere, and the ledger reads the list in order. */
export const byStart = (a: Pomo, b: Pomo) => Date.parse(a.start) - Date.parse(b.start)

/**
 * Whether a pomo is dropped rather than filed when it ends. Too short to be
 * worth a ledger entry — unless it has an answer or a note, which is someone
 * saying this one counts however long it ran.
 */
export const isThrowaway = (pomo: Pomo, now: number) =>
	!pomo.confirmed && !pomo.note.trim() && workedOf(pomo, now) < MIN_POMO_MS

export const saveIntention = (intention: string) => write(INTENTION_KEY, intention)
export const saveDay = (day: string) => write(DAY_KEY, day)
export const saveAskingId = (id: string | null) => write(ASKING_ID_KEY, id)
export const saveLastAskedId = (id: string | null) => write(LAST_ASKED_ID_KEY, id)
export const saveNextIntention = (intention: string) =>
	write(NEXT_INTENTION_KEY, intention)

export function workDayOf(date: Date): string {
	const shifted = new Date(date.getTime() - DAY_ROLLOVER_HOURS * 3_600_000)
	const y = shifted.getFullYear()
	const m = String(shifted.getMonth() + 1).padStart(2, '0')
	const d = String(shifted.getDate()).padStart(2, '0')
	return `${y}-${m}-${d}`
}

export function dayLabel(day: string) {
	return new Date(`${day}T12:00:00`).toLocaleDateString([], {
		weekday: 'long',
		month: 'short',
		day: 'numeric',
	})
}

/**
 * Whether starting a pomo now sits on the far side of 4am from the day the
 * user was working on, close enough to the last pomo that it's plausibly the
 * same late-night session and worth asking about.
 */
export function straddlesRollover(currentDay: string | null, pomos: Pomo[], now: number) {
	if (!currentDay || currentDay === workDayOf(new Date(now))) return false
	const last = pomos.filter((p) => p.day === currentDay).at(-1)
	return !!last && now - Date.parse(last.end ?? last.start) < LATE_NIGHT_GAP_MS
}

/**
 * The day to file under, worked out when a visit starts and whenever a pomo
 * opens. A day that is no longer today's only survives while the late-night
 * session that made it is still going.
 */
export function resolveDay(stored: string | null, pomos: Pomo[], now: number): string {
	return stored && straddlesRollover(stored, pomos, now)
		? stored
		: workDayOf(new Date(now))
}

/** The days behind the one being worked on, newest first, for the history. */
export function pastDays(pomos: Pomo[], day: string): { day: string; pomos: Pomo[] }[] {
	const days = new Map<string, Pomo[]>()
	for (const pomo of pomos) {
		if (pomo.day === day) continue
		days.set(pomo.day, [...(days.get(pomo.day) ?? []), pomo])
	}
	return [...days.entries()]
		.sort(([a], [b]) => b.localeCompare(a))
		.map(([key, filed]) => ({ day: key, pomos: [...filed].sort(byStart) }))
}

/**
 * Which of its day's pomos the open one is, or the number the next one will
 * take. The open pomo can be filed under another day than the ledger's.
 */
export function pomoNumberOf(pomos: Pomo[], day: string) {
	const open = openPomo(pomos)
	if (open) return pomos.filter((p) => p.day === open.day).indexOf(open) + 1
	return pomos.filter((p) => p.day === day).length + 1
}

/** What a day came to: how many pomos, and how long the finished ones ran. */
export function dayTotals(pomos: Pomo[]) {
	const ms = pomos.reduce((total, p) => total + (p.end ? workedOf(p) : 0), 0)
	return { count: pomos.length, minutes: Math.round(ms / 60_000) }
}

/** Minutes as a spoken duration: `45m`, `1h`, `2h 05m`. */
export function formatDuration(minutes: number) {
	const hours = Math.floor(minutes / 60)
	const rest = minutes % 60
	if (!hours) return `${rest}m`
	return rest ? `${hours}h ${String(rest).padStart(2, '0')}m` : `${hours}h`
}

/** A pomo opening now, under `day`, with the intention as it stands. */
export const newPomo = ({
	id,
	day,
	intention,
	now,
	running,
}: {
	id: string
	day: string
	intention: string
	now: number
	running: boolean
}): Pomo => ({
	id,
	day,
	start: new Date(now).toISOString(),
	end: null,
	intention,
	note: '',
	confirmed: false,
	workedMs: 0,
	runningSince: running ? now : null,
})

/** The ledger as the session page holds it. The rules are in docs/state-machines.md, "A pomo". */
export type LedgerState = {
	pomos: Pomo[]
	/** The work day the ledger files under. */
	day: string
	/** This member's intention, the one thing here the room hears. */
	intention: string
	/** The pomo being asked about. */
	askingId: string | null
	/** The last pomo a break asked about, for a jump back out of the work after it. */
	lastAskedId: string | null
	/** The line drafted under "Next up". It stays on the device until work starts. */
	nextIntention: string
	/** Whether to ask if a pomo that opened past 4am belongs to the new day. */
	askDay: boolean
}

/**
 * The ledger as this device saved it. The intention, the pomos asked about and
 * the next intention belong to the saved day, so a new day starts without them.
 * A line typed on the front page is a fresh start too, and wins over them all.
 */
export function loadLedger(now: number, frontPageLine = ''): LedgerState {
	const pomos = readPomos()
	const savedDay = read<string | null>(DAY_KEY, null)
	const day = resolveDay(savedDay, pomos, now)
	const carriesOn = day === savedDay && !frontPageLine
	return {
		pomos,
		day,
		intention: carriesOn ? read(INTENTION_KEY, '') : frontPageLine,
		askingId: carriesOn ? read<string | null>(ASKING_ID_KEY, null) : null,
		lastAskedId: carriesOn ? read<string | null>(LAST_ASKED_ID_KEY, null) : null,
		nextIntention: carriesOn ? read(NEXT_INTENTION_KEY, '') : '',
		askDay: false,
	}
}

export const openPomo = (pomos: Pomo[]) => pomos.find((p) => p.end === null) ?? null

/** The pomo the card asks about, or null when it has none to show. */
export function askedPomo({
	pomos,
	askingId,
}: Pick<LedgerState, 'pomos' | 'askingId'>): Pomo | null {
	const asked = pomos.find((p) => p.id === askingId)
	return asked?.end ? asked : null
}

const replacePomo = (pomos: Pomo[], pomo: Pomo) =>
	pomos.map((p) => (p.id === pomo.id ? pomo : p))

type Answers = Pick<Pomo, 'finished' | 'onTask'>

const withAnswers = (pomo: Pomo, { finished, onTask }: Answers): Pomo => ({
	...pomo,
	finished,
	onTask,
	confirmed: finished !== undefined || onTask !== undefined,
})

/** What an answer to "Did you finish?" does to the line under "Next up". */
function nextIntentionAfter({ finished, intention }: Pomo, nextIntention: string) {
	if (finished === false && !nextIntention.trim()) return intention
	if (finished === true && nextIntention === intention) return ''
	return nextIntention
}

/** "Finished" or "Still going" is pressed on the card. Pressing the chosen one takes it back. */
export function pressFinished(ledger: LedgerState, pressed: boolean): LedgerState {
	const asked = askedPomo(ledger)
	if (!asked) return ledger
	const finished = asked.finished === pressed ? undefined : pressed
	const answered = withAnswers(asked, { ...asked, finished })
	return {
		...ledger,
		pomos: replacePomo(ledger.pomos, answered),
		nextIntention: nextIntentionAfter(answered, ledger.nextIntention),
	}
}

/** "Barely", "Mostly" or "Fully" is pressed on the card. Pressing the chosen one takes it back. */
export function pressOnTask(ledger: LedgerState, pressed: OnTask): LedgerState {
	const asked = askedPomo(ledger)
	if (!asked) return ledger
	const onTask = asked.onTask === pressed ? undefined : pressed
	const answered = withAnswers(asked, { ...asked, onTask })
	return { ...ledger, pomos: replacePomo(ledger.pomos, answered) }
}

/** The edit form is saved. See `pomoFromDraft` for `opened`. */
export function saveEdit(
	ledger: LedgerState,
	opened: Pomo,
	draft: PomoDraft,
): LedgerState {
	const latest = ledger.pomos.find((p) => p.id === opened.id)
	if (!latest) return ledger
	const edited = pomoFromDraft(latest, draft, opened)
	const cardAnswered =
		edited.id === ledger.askingId && edited.finished !== latest.finished
	return {
		...ledger,
		pomos: replacePomo(ledger.pomos, edited).sort(byStart),
		intention: edited.end === null ? edited.intention : ledger.intention,
		nextIntention: cardAnswered
			? nextIntentionAfter(edited, ledger.nextIntention)
			: ledger.nextIntention,
	}
}

/** The intention box is typed in: the open pomo's intention follows it. */
export function typeIntention(ledger: LedgerState, intention: string): LedgerState {
	const pomos = ledger.pomos.map((p) => (p.end === null ? { ...p, intention } : p))
	return { ...ledger, intention, pomos }
}

export const typeNextIntention = (
	ledger: LedgerState,
	nextIntention: string,
): LedgerState => ({ ...ledger, nextIntention })

/** Opens a pomo with the clock running, asking about its work day when 4am has just passed. */
function startPomo(
	ledger: LedgerState,
	{ now, id }: { now: number; id: string },
): LedgerState {
	const { pomos, intention } = ledger
	const day = resolveDay(ledger.day, pomos, now)
	return {
		...ledger,
		day,
		pomos: [...pomos, newPomo({ id, day, intention, now, running: true })],
		askDay: straddlesRollover(ledger.day, pomos, now),
	}
}

export type ClockChange = { before: Clock; after: Clock; command: Command }

/** Work ended: the open pomo closes and is asked about, or is dropped if it barely ran. */
function leaveWork(ledger: LedgerState, jumpedBack: boolean, now: number): LedgerState {
	const open = openPomo(ledger.pomos)
	if (open && !isThrowaway(open, now)) {
		const closed = { ...pauseWork(open, now), end: new Date(now).toISOString() }
		return {
			...ledger,
			pomos: replacePomo(ledger.pomos, closed),
			askingId: closed.id,
		}
	}
	const pomos = open ? ledger.pomos.filter((p) => p !== open) : ledger.pomos
	if (!jumpedBack) return { ...ledger, pomos, askingId: null }
	const asked = askedPomo({ pomos, askingId: ledger.lastAskedId })
	return {
		...ledger,
		pomos,
		askingId: asked?.day === ledger.day ? asked.id : null,
		nextIntention: ledger.intention,
	}
}

/**
 * Work starts after a break: the next intention becomes the intention. A pomo
 * reopened by hand in the break carries on instead, and the line waits for the
 * break after it.
 */
function startNextWork(ledger: LedgerState): LedgerState {
	const { askingId, nextIntention } = ledger
	const lastAskedId = askingId ?? ledger.lastAskedId
	const open = openPomo(ledger.pomos)
	if (open) {
		const waiting = nextIntention === open.intention ? '' : nextIntention
		return { ...ledger, askingId: null, lastAskedId, nextIntention: waiting }
	}
	const next = { ...ledger, askingId: null, lastAskedId, nextIntention: '' }
	if (askingId === null) return next
	const finished = ledger.pomos.find((p) => p.id === askingId)?.finished
	const intention = nextIntention.trim() || (finished ? '' : ledger.intention)
	return { ...next, intention }
}

/** A jump back out of a break: the pomo that break was asking about carries on. */
function returnToWork(ledger: LedgerState): LedgerState {
	const asked = askedPomo(ledger)
	if (!asked || openPomo(ledger.pomos)) return { ...ledger, askingId: null }
	const reopened = {
		...withAnswers(asked, {}),
		end: null,
		workedMs: workedOf(asked),
		runningSince: null,
	}
	return {
		...ledger,
		pomos: replacePomo(ledger.pomos, reopened),
		askingId: null,
		intention: asked.intention,
		nextIntention: ledger.nextIntention === asked.intention ? '' : ledger.nextIntention,
	}
}

/**
 * What one change of the session's clock does to the ledger, whoever made it.
 * `id` is the id a pomo takes, if one opens.
 */
export function afterClockChange(
	ledger: LedgerState,
	{ before, after, command }: ClockChange,
	{ now, id }: { now: number; id: string },
): LedgerState {
	const wasRunning = before.endsAt !== null
	const running = after.endsAt !== null
	const jumpedBack = command.type === 'nudge' && command.deltaMs < 0
	let next = ledger

	if (before.phase === 'work' && after.phase === 'break')
		next = leaveWork(next, jumpedBack, now)
	if (before.phase === 'break' && after.phase === 'work')
		next = jumpedBack ? returnToWork(next) : startNextWork(next)

	if (after.phase !== 'work') return next
	const open = openPomo(next.pomos)
	if (open && running && !(before.phase === 'work' && wasRunning))
		return { ...next, pomos: replacePomo(next.pomos, resumeWork(open, now)) }
	if (open && !running && wasRunning)
		return { ...next, pomos: replacePomo(next.pomos, pauseWork(open, now)) }
	if (open || !running) return next
	return startPomo(next, { now, id })
}

/**
 * Catches the ledger up with the clock this device just joined. `changedAt` is
 * when the clock last changed, which is when a stopped one stopped.
 */
export function afterJoin(
	ledger: LedgerState,
	{ clock, changedAt }: { clock: Clock; changedAt: number },
	{ now, id }: { now: number; id: string },
): LedgerState {
	const running = clock.endsAt !== null
	const inWork = clock.phase === 'work' && !isFresh(clock)
	const pomos = closeAbandoned(ledger.pomos, clock.durations.work, inWork, now)
	const closedOne = pomos.some((p, i) => p !== ledger.pomos[i])
	let next: LedgerState = { ...ledger, pomos }
	if (closedOne) next = { ...next, askingId: null, lastAskedId: null }

	if (clock.phase === 'work' && next.askingId !== null) next = startNextWork(next)

	const open = openPomo(next.pomos)
	if (open) {
		const caughtUp = running
			? resumeWork(open, now)
			: pauseWork(open, Math.min(now, changedAt))
		// the ledger files under the day of the pomo it carries on; the 4am
		// question moves it on from there
		return {
			...next,
			pomos: replacePomo(next.pomos, caughtUp),
			day: open.day,
			intention: open.intention,
		}
	}
	if (clock.phase !== 'work' || !running) return next
	return startPomo(next, { now, id })
}

/** The answer to the 4am question: the ledger and its open pomo move to `day`. */
export function switchDay(ledger: LedgerState, day: string): LedgerState {
	const pomos = ledger.pomos.map((p) => (p.end === null ? { ...p, day } : p))
	return { ...ledger, day, pomos, askDay: false }
}
