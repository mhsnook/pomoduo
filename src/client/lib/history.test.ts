import { describe, expect, it } from 'vitest'

import {
	answerWords,
	averageWeek,
	mondayOf,
	nearestOnTask,
	neighbourWeeks,
	weekDays,
	weeksBetween,
	weekTotals,
} from './history'
import type { OnTask, Pomo } from './ledger'

const ANSWERS: Record<string, OnTask> = { b: 'barely', m: 'mostly', f: 'fully' }

/**
 * A week written out by hand, Monday first: `25f 30` is a day of 25 minutes
 * fully on task, then 30 minutes not answered. Days left off are days off.
 */
function week(monday: string, ...days: string[]): Pomo[] {
	return days.flatMap((log, d) =>
		log
			.split(' ')
			.filter(Boolean)
			.map((code, place) => {
				const [, minutes, mark] = /^(\d+)([bmf]?)$/.exec(code)!
				const start = new Date(`${monday}T09:00:00`)
				start.setDate(start.getDate() + d)
				const day = `${start.getFullYear()}-${String(start.getMonth() + 1).padStart(2, '0')}-${String(start.getDate()).padStart(2, '0')}`
				start.setMinutes(place * 65)
				const onTask = ANSWERS[mark]
				return {
					id: `${day}/${place}`,
					day,
					start: start.toISOString(),
					end: new Date(start.getTime() + Number(minutes) * 60_000).toISOString(),
					intention: '',
					note: '',
					confirmed: onTask !== undefined,
					...(onTask && { onTask }),
				}
			}),
	)
}

/** Wednesday, in the week of Monday the 21st. */
const DAY = '2026-12-23'
const NOW = new Date(2026, 11, 23, 12).getTime()

const plain = week('2026-11-09', '25f 25m', '25f')
const alsoPlain = week('2026-11-16', '25f 25b', '25m')
const tuesdayOff = week('2026-11-23', '25m', '')
const longerSecond = week('2026-11-30', '25 30', '25f')
const longMonday = week('2026-12-07', '25f 25f 60f 60f', '25f')
const shortMonday = week('2026-12-14', '20b 10m', '25f')
const current = week('2026-12-21', '50f 50f 50f 50f 50f', '50f 50f', '50f')

describe('weeks', () => {
	it('start on Monday, across a month and a year end', () => {
		expect(mondayOf('2026-12-21')).toBe('2026-12-21')
		expect(mondayOf('2026-12-27')).toBe('2026-12-21')
		expect(mondayOf('2027-01-03')).toBe('2026-12-28')
		expect(mondayOf('2026-03-01')).toBe('2026-02-23')
	})

	it('count apart across the clocks changing and the year ending', () => {
		expect(weeksBetween('2026-03-23', '2026-03-30')).toBe(1)
		expect(weeksBetween('2026-12-14', '2027-01-04')).toBe(3)
		expect(weeksBetween('2026-12-21', '2026-12-14')).toBe(-1)
	})
})

describe('weekDays', () => {
	it('gives every day its own pomos in start order, days off included', () => {
		const pomos = week('2026-12-28', '25f 25', '', '', '', '30m')
		const days = weekDays([...pomos].reverse(), '2026-12-28')
		expect(days.map((d) => d.day)).toEqual([
			'2026-12-28',
			'2026-12-29',
			'2026-12-30',
			'2026-12-31',
			'2027-01-01',
			'2027-01-02',
			'2027-01-03',
		])
		expect(days.map((d) => d.pomos.map((p) => p.id))).toEqual([
			['2026-12-28/0', '2026-12-28/1'],
			[],
			[],
			[],
			['2027-01-01/0'],
			[],
			[],
		])
	})
})

describe('neighbourWeeks', () => {
	const pomos = [...plain, ...longerSecond]

	it('turns to weeks with a pomo and to this one, passing over the empty ones', () => {
		expect(neighbourWeeks(pomos, '2026-12-21', DAY)).toEqual({
			older: '2026-11-30',
			newer: null,
		})
		expect(neighbourWeeks(pomos, '2026-11-30', DAY)).toEqual({
			older: '2026-11-09',
			newer: '2026-12-21',
		})
		expect(neighbourWeeks(pomos, '2026-11-09', DAY).older).toBeNull()
	})
	it('reaches a pomo filed under a day still to come', () => {
		const ahead = week('2027-02-01', '25f')
		expect(neighbourWeeks(ahead, '2026-12-21', DAY).newer).toBe('2027-02-01')
	})
	it('has nowhere to go with no pomos', () => {
		expect(neighbourWeeks([], '2026-12-21', DAY)).toEqual({ older: null, newer: null })
	})
})

describe('weekTotals', () => {
	it('counts answers only where they were given', () => {
		const pomos = week('2026-12-14', '25f 25m 25', '30f')
		pomos[0].finished = true
		pomos[1].finished = false
		expect(weekTotals(weekDays(pomos, '2026-12-14'), NOW)).toEqual({
			pomos: 4,
			minutes: 105,
			finishAnswers: 2,
			finished: 1,
			onTaskAnswers: 3,
			fullyOnTask: 2,
		})
	})
	it('reads no answer into a confirmed pomo filed before there were any', () => {
		const old = week('2026-12-14', '25 25').map((p) => ({ ...p, confirmed: true }))
		expect(weekTotals(weekDays(old, '2026-12-14'), NOW)).toMatchObject({
			pomos: 2,
			finishAnswers: 0,
			finished: 0,
			onTaskAnswers: 0,
			fullyOnTask: 0,
		})
	})
	it('counts a running pomo up to now', () => {
		const [pomo] = week('2026-12-21', '25')
		const running = {
			...pomo,
			end: null,
			workedMs: 5 * 60_000,
			runningSince: NOW - 7 * 60_000,
		}
		expect(weekTotals(weekDays([running], '2026-12-21'), NOW).minutes).toBe(12)
	})
})

describe('averageWeek', () => {
	it('needs a complete week', () => {
		expect(averageWeek([], DAY, NOW)).toBeNull()
		expect(averageWeek(current, DAY, NOW)).toBeNull()
	})

	it('does not count a week as complete while its Sunday is still being worked', () => {
		const pomos = week('2026-12-14', '25f', '', '', '', '', '', '25f')
		expect(averageWeek(pomos, '2026-12-20', NOW)).toBeNull()
		expect(averageWeek(pomos, '2026-12-21', NOW)!.averaged).toEqual(['2026-12-14'])
	})

	it('takes a single pomo ever once its week is over', () => {
		const average = averageWeek(week('2026-12-14', '', '', '25m'), DAY, NOW)!
		expect(average.averaged).toEqual(['2026-12-14'])
		expect(average.leftOut).toBeNull()
		expect(average.days[2]).toEqual({
			places: [{ weeks: 1, minutes: 25, answers: 1, onTask: 2 }],
			minutes: 25,
		})
		expect(average.days.filter((d) => d.places.length > 0)).toHaveLength(1)
		expect(average.workingDay).toEqual({ pomos: 1 / 5, minutes: 5 })
	})

	/*
	 * Minutes by place, for the six weeks in order:
	 *
	 *   Monday 1st    25  25  25  25  25  20
	 *   Monday 2nd    25  25   0  30  25  10
	 *   Monday 3rd     0   0   0   0  60   0
	 *   Monday 4th     0   0   0   0  60   0
	 *   Tuesday 1st   25  25   0  25  25  25
	 *
	 * How far each is from the mean of the other five:
	 *
	 *   Monday 1st     1   1   1   1   1   5
	 *   Monday 2nd     7   7  23  13   7  11
	 *   Monday 3rd    12  12  12  12  60  12
	 *   Monday 4th    12  12  12  12  60  12
	 *   Tuesday 1st    5   5  25   5   5   5
	 *   total         37  37  73  43 133  45
	 *
	 * The long Monday, the week of 7 December, is left out.
	 */
	const six = [
		...plain,
		...alsoPlain,
		...tuesdayOff,
		...longerSecond,
		...longMonday,
		...shortMonday,
	]

	it('averages the last six complete weeks less the most unusual, and not this one', () => {
		const average = averageWeek([...six, ...current], DAY, NOW)!
		expect(average.leftOut).toBe('2026-12-07')
		expect(average.averaged).toEqual([
			'2026-11-09',
			'2026-11-16',
			'2026-11-23',
			'2026-11-30',
			'2026-12-14',
		])
		expect(average.skippedWeeks).toBe(0)

		const [monday, tuesday, ...rest] = average.days
		// 1st: 25 25 25 25 20, answered fully, fully, mostly, not at all, barely
		// 2nd: 25 25 30 10, which is 22.5 rounded, answered mostly, barely, not at all, mostly
		expect(monday.places).toEqual([
			{ weeks: 5, minutes: 24, answers: 4, onTask: 9 / 4 },
			{ weeks: 4, minutes: 23, answers: 3, onTask: 5 / 3 },
		])
		// 24 + 23, what the two blocks add up to
		expect(monday.minutes).toBe(47)
		// 25 in four weeks, a day off in the fifth; fully, mostly, fully, fully
		expect(tuesday).toEqual({
			places: [{ weeks: 4, minutes: 25, answers: 4, onTask: 11 / 4 }],
			minutes: 25,
		})
		expect(rest.every((d) => d.places.length === 0 && d.minutes === 0)).toBe(true)
		// 13 pomos and 310 minutes over 25 working days, the day off among them
		expect(average.workingDay.pomos).toBeCloseTo(13 / 25)
		expect(average.workingDay.minutes).toBeCloseTo(310 / 25)
	})

	it('looks no further back than six complete weeks', () => {
		const seventh = week('2026-11-02', '90b 90b 90b')
		expect(averageWeek([...seventh, ...six], DAY, NOW)).toEqual(
			averageWeek(six, DAY, NOW),
		)
	})

	it('leaves none out of exactly three', () => {
		const average = averageWeek([...plain, ...alsoPlain, ...tuesdayOff], DAY, NOW)!
		expect(average.averaged).toHaveLength(3)
		expect(average.leftOut).toBeNull()
		expect(average.days[0].places.map((p) => p.weeks)).toEqual([3, 2])
	})

	/*
	 *                 minutes        from the others' mean
	 *   Monday 1st    25 25 25 25     0      0      0      0
	 *   Monday 2nd    25 25  0 30     6 2/3  6 2/3 26 2/3 13 1/3
	 *   Tuesday 1st   25 25  0 25     8 1/3  8 1/3 25      8 1/3
	 *   total                        15     15     51 2/3 21 2/3
	 */
	it('leaves one out of exactly four: here, the week with the day off', () => {
		const four = [...plain, ...alsoPlain, ...tuesdayOff, ...longerSecond]
		const average = averageWeek(four, DAY, NOW)!
		expect(average.leftOut).toBe('2026-11-23')
		expect(average.averaged).toEqual(['2026-11-09', '2026-11-16', '2026-11-30'])
		expect(average.days[1].places[0].weeks).toBe(3)
	})

	it('leaves out the newest when every week is the same', () => {
		const same = ['2026-11-23', '2026-11-30', '2026-12-07', '2026-12-14']
		const average = averageWeek(
			same.flatMap((monday) => week(monday, '25f 17m', '', '25b')),
			DAY,
			NOW,
		)!
		expect(average.leftOut).toBe('2026-12-14')
	})

	it('leaves out the newer of two weeks that are unusual to exactly the same degree', () => {
		const average = averageWeek(
			[
				...week('2026-11-23', '25 25', '25 25'),
				...week('2026-11-30', '25 32', '25 25'),
				...week('2026-12-07', '25 25', '25 32'),
				...week('2026-12-14', '25 25', '25 25'),
			],
			DAY,
			NOW,
		)!
		expect(average.leftOut).toBe('2026-12-07')
	})

	it('picks the most unusual by time alone, whatever was answered', () => {
		const unanswered = six.map((p) => ({ ...p, onTask: undefined }))
		expect(averageWeek(unanswered, DAY, NOW)!.leftOut).toBe('2026-12-07')
		const barely = plain.map((p) => ({ ...p, onTask: 'barely' as const }))
		const mixed = [...barely, ...six.slice(plain.length)]
		expect(averageWeek(mixed, DAY, NOW)!.leftOut).toBe('2026-12-07')
	})

	it('counts every pomo of a very long day, past the tenth too', () => {
		const ten = '25 25 25 25 25 25 25 25 25 25'
		const average = averageWeek(
			[
				...week('2026-11-23', ten),
				...week('2026-11-30', `${ten} 25 25 25 25`),
				...week('2026-12-07', ten),
				...week('2026-12-14', ten),
			],
			DAY,
			NOW,
		)!
		expect(average.leftOut).toBe('2026-11-30')
		const all = averageWeek(
			[...week('2026-12-07', ten), ...week('2026-12-14', `${ten} 25 25`)],
			DAY,
			NOW,
		)!
		expect(all.days[0].places).toHaveLength(12)
		// twelve places of 25, though only one week got past the tenth
		expect(all.days[0].minutes).toBe(300)
	})

	it('gives a place nobody answered no colour, even among confirmed pomos', () => {
		const old = [...plain, ...alsoPlain].map((p) => ({
			...p,
			onTask: undefined,
			confirmed: true,
		}))
		const { days } = averageWeek(old, DAY, NOW)!
		expect(days[0].places).toEqual([
			{ weeks: 2, minutes: 25, answers: 0, onTask: null },
			{ weeks: 2, minutes: 25, answers: 0, onTask: null },
		])
	})

	it('passes over weeks with no pomos and counts them', () => {
		// the weeks of 30 November and 7 December are empty
		const gapped = [...plain, ...alsoPlain, ...tuesdayOff, ...shortMonday]
		const average = averageWeek(gapped, DAY, NOW)!
		expect([...average.averaged, average.leftOut].sort()).toEqual([
			'2026-11-09',
			'2026-11-16',
			'2026-11-23',
			'2026-12-14',
		])
		expect(average.skippedWeeks).toBe(2)
	})

	it('counts the empty weeks since the last one with a pomo too', () => {
		// 23 November to 14 December: four empty weeks
		expect(averageWeek([...plain, ...alsoPlain], DAY, NOW)!.skippedWeeks).toBe(4)
	})

	it('lines weekdays up across a year end', () => {
		const inJanuary = new Date(2027, 0, 13, 12).getTime()
		const average = averageWeek(
			[
				...week('2026-12-21', '', '', '', '', '20f'),
				...week('2026-12-28', '', '', '', '', '30m'),
				...week('2027-01-04', '', '', '', '', '40b'),
			],
			'2027-01-13',
			inJanuary,
		)!
		expect(average.averaged).toEqual(['2026-12-21', '2026-12-28', '2027-01-04'])
		expect(average.days[4]).toEqual({
			places: [{ weeks: 3, minutes: 30, answers: 3, onTask: 2 }],
			minutes: 30,
		})
	})
})

describe('nearestOnTask', () => {
	it('names an average by the nearest answer', () => {
		expect([1, 1.59, 1.6, 2.59, 2.6, 3].map(nearestOnTask)).toEqual([
			'barely',
			'barely',
			'mostly',
			'mostly',
			'fully',
			'fully',
		])
	})
})

describe('answerWords', () => {
	const pomo = plain[0]

	it('says each answer given, finishing first', () => {
		expect(answerWords({ ...pomo, finished: true, onTask: 'fully' })).toEqual([
			'Finished',
			'Fully on task',
		])
		expect(answerWords({ ...pomo, finished: false, onTask: undefined })).toEqual([
			'Still going',
		])
	})

	it('says nothing for a pomo that was not answered, even one marked confirmed', () => {
		expect(
			answerWords({ ...pomo, confirmed: true, finished: undefined, onTask: undefined }),
		).toEqual([])
	})
})
