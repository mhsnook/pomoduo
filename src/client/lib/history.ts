/**
 * The ledger as the History views read it: one week, or an average of several.
 * Weeks run Monday to Sunday, in work days, and are named by their Monday.
 */
import { capitalized } from './format'
import { byStart, type OnTask, type Pomo, workedOf } from './ledger'

/** The most weeks the average looks at, and the fewest it leaves one out of. */
const AVERAGED_WEEKS = 6
const LEAVE_OUT_FROM = 4

const DAY_MS = 24 * 3_600_000
/** Monday to Friday, the days the average's summary speaks for. */
const WORKING_DAYS = 5

export const WEEKDAYS = [
	'Monday',
	'Tuesday',
	'Wednesday',
	'Thursday',
	'Friday',
	'Saturday',
	'Sunday',
]

// Day keys carry no timezone, so stepping them in UTC never meets a clock change.
const utcOf = (day: string) => Date.parse(`${day}T00:00:00Z`)
const addDays = (day: string, days: number) =>
	new Date(utcOf(day) + days * DAY_MS).toISOString().slice(0, 10)

/** Where a day falls in its week, Monday first, from 0. */
export const weekdayOf = (day: string) => (new Date(utcOf(day)).getUTCDay() + 6) % 7

export const mondayOf = (day: string) => addDays(day, -weekdayOf(day))

export const sundayOf = (monday: string) => addDays(monday, 6)

/** How many weeks `to` comes after `from`. Both are Mondays. */
export const weeksBetween = (from: string, to: string) =>
	Math.round((utcOf(to) - utcOf(from)) / (7 * DAY_MS))

export const minutesWorked = (pomo: Pomo, now: number) =>
	Math.max(0, Math.round(workedOf(pomo, now) / 60_000))

export const totalMinutes = (pomos: Pomo[], now: number) =>
	pomos.reduce((total, p) => total + minutesWorked(p, now), 0)

export type WeekDay = { day: string; pomos: Pomo[] }

/** A week's seven days, each with its pomos in the order they started. */
export const weekDays = (pomos: Pomo[], monday: string): WeekDay[] =>
	WEEKDAYS.map((_, i) => {
		const day = addDays(monday, i)
		return { day, pomos: pomos.filter((p) => p.day === day).sort(byStart) }
	})

/** Every week that holds a pomo, oldest first. */
const weeksWithPomos = (pomos: Pomo[]) =>
	[...new Set(pomos.map((p) => mondayOf(p.day)))].sort()

/**
 * The weeks either side of `monday` worth turning to: those with a pomo, and
 * the week of `day`, the one being worked on. Null when there is none that way.
 */
export function neighbourWeeks(pomos: Pomo[], monday: string, day: string) {
	const weeks = [...new Set([...weeksWithPomos(pomos), mondayOf(day)])].sort()
	return {
		older: weeks.findLast((week) => week < monday) ?? null,
		newer: weeks.find((week) => week > monday) ?? null,
	}
}

/** What a week came to. The answers are counted apart from the pomos without them. */
export function weekTotals(week: WeekDay[], now: number) {
	const pomos = week.flatMap((d) => d.pomos)
	return {
		pomos: pomos.length,
		minutes: totalMinutes(pomos, now),
		finishAnswers: pomos.filter((p) => p.finished !== undefined).length,
		finished: pomos.filter((p) => p.finished).length,
		onTaskAnswers: pomos.filter((p) => p.onTask).length,
		fullyOnTask: pomos.filter((p) => p.onTask === 'fully').length,
	}
}

/** How the screen says each answer. */
export const ON_TASK_WORDS: Record<OnTask, string> = {
	barely: 'barely on task',
	mostly: 'mostly on task',
	fully: 'fully on task',
}

/** The answers a pomo was given, in words. An unanswered question has none. */
export function answerWords({ finished, onTask }: Pomo) {
	const words: string[] = []
	if (finished !== undefined) words.push(finished ? 'Finished' : 'Still going')
	if (onTask) words.push(capitalized(ON_TASK_WORDS[onTask]))
	return words
}

const ON_TASK_SCORE: Record<OnTask, number> = { barely: 1, mostly: 2, fully: 3 }

/** An average answer as the nearest answer a person can give. */
export const nearestOnTask = (score: number): OnTask =>
	score >= 2.6 ? 'fully' : score >= 1.6 ? 'mostly' : 'barely'

/** One place in a weekday: every first pomo of a Monday, say, taken together. */
export type AveragePlace = {
	/** How many of the averaged weeks got this far. */
	weeks: number
	/** The mean length, over the weeks that got this far. */
	minutes: number
	/** How many of those pomos say how on task they were. */
	answers: number
	/** The mean of those answers, from 1 (barely) to 3 (fully). Null with none. */
	onTask: number | null
}

export type AverageDay = {
	places: AveragePlace[]
	/** The mean time worked on this weekday, days off counted as none. */
	minutes: number
}

export type AverageWeek = {
	days: AverageDay[]
	/** The weeks averaged, oldest first. */
	averaged: string[]
	/** The most unusual week, or null when there are too few to leave one out. */
	leftOut: string | null
	/** Weeks passed over, from the oldest one looked at to this one, for having no pomos. */
	skippedWeeks: number
	/** The mean Monday to Friday, days off counted as none. */
	workingDay: { pomos: number; minutes: number }
}

const mean = (numbers: number[]) => numbers.reduce((a, b) => a + b, 0) / numbers.length

/** Which weeks the average looks at: the last six before the week of `day` that hold a pomo. Oldest first. */
const weeksToAverage = (pomos: Pomo[], day: string) =>
	weeksWithPomos(pomos)
		.filter((week) => week < mondayOf(day))
		.slice(-AVERAGED_WEEKS)

/** What a pomo weighs when weeks are compared: time only, so no answer is ever guessed. */
const weightOf = (pomo: Pomo | undefined, now: number) =>
	pomo ? minutesWorked(pomo, now) : 0

/**
 * Which week is most unlike the others, weighed pomo by pomo against the mean
 * of the others' at the same weekday and place. A tie goes to the newest.
 */
function mostUnusual(weeks: WeekDay[][], now: number): number {
	const others = weeks.length - 1
	const oddness = weeks.map(() => 0)
	for (const d of WEEKDAYS.keys()) {
		const places = Math.max(...weeks.map((week) => week[d].pomos.length))
		for (let place = 0; place < places; place++) {
			const weights = weeks.map((week) => weightOf(week[d].pomos[place], now))
			const total = weights.reduce((a, b) => a + b, 0)
			// `others` times the distance from the others' mean, which keeps ties exact
			for (const [w, weight] of weights.entries())
				oddness[w] += Math.abs(others * weight - (total - weight))
		}
	}
	return oddness.lastIndexOf(Math.max(...oddness))
}

/**
 * The last six complete weeks that hold a pomo, less the most unusual, lined up
 * by weekday and by place in the day. The week of `day`, the one being worked
 * on, is not complete. Null without a complete week.
 */
export function averageWeek(pomos: Pomo[], day: string, now: number): AverageWeek | null {
	const lookedAt = weeksToAverage(pomos, day)
	if (lookedAt.length === 0) return null
	const weeks = lookedAt.map((monday) => weekDays(pomos, monday))
	const odd = lookedAt.length < LEAVE_OUT_FROM ? null : mostUnusual(weeks, now)
	const kept = weeks.filter((_, w) => w !== odd)

	const days = WEEKDAYS.map((_, d) => {
		const logs = kept.map((week) => week[d].pomos)
		const longest = Math.max(...logs.map((log) => log.length))
		const places = Array.from({ length: longest }, (_, place): AveragePlace => {
			const reached = logs.flatMap((log) => log[place] ?? [])
			const scores = reached.flatMap((p) => (p.onTask ? ON_TASK_SCORE[p.onTask] : []))
			return {
				weeks: reached.length,
				minutes: mean(reached.map((p) => minutesWorked(p, now))),
				answers: scores.length,
				onTask: scores.length ? mean(scores) : null,
			}
		})
		const minutes = places.reduce((sum, p) => sum + p.minutes * p.weeks, 0) / kept.length
		return { places, minutes }
	})

	const workingDays = days.slice(0, WORKING_DAYS)
	const pomosFiled = workingDays
		.flatMap((day) => day.places)
		.reduce((sum, place) => sum + place.weeks, 0)
	return {
		days,
		averaged: lookedAt.filter((_, w) => w !== odd),
		leftOut: odd === null ? null : lookedAt[odd],
		skippedWeeks: weeksBetween(lookedAt[0], mondayOf(day)) - lookedAt.length,
		workingDay: {
			pomos: pomosFiled / kept.length / WORKING_DAYS,
			minutes: mean(workingDays.map((day) => day.minutes)),
		},
	}
}
