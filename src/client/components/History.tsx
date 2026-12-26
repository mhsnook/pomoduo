/** The ledger looked back on: a week at a time, or an average of the last few. */
import { ChevronLeft, ChevronRight } from 'lucide-react'
import { type ReactNode, useEffect, useState } from 'react'

import { capitalized, cn } from '../lib/format'
import {
	type AveragePlace,
	type AverageWeek,
	answerWords,
	averageWeek,
	minutesWorked,
	mondayOf,
	nearestOnTask,
	neighbourWeeks,
	ON_TASK_WORDS,
	sundayOf,
	totalMinutes,
	type WeekDay,
	weekdayOf,
	weekDays,
	WEEKDAYS,
	weeksBetween,
	weekTotals,
} from '../lib/history'
import {
	closeAbandoned,
	formatDuration,
	type OnTask,
	type Pomo,
	resolveDay,
	workDayOf,
} from '../lib/ledger'
import { fmtDays, fmtTime } from './time'

type Mode = 'week' | 'average'

const MODES: [mode: Mode, label: string][] = [
	['week', 'Week'],
	['average', 'Average'],
]

const PLOT_PX = 212
/** The least time the plot is tall enough for, so a short day still looks short. */
const PLOT_MINUTES = 212
/** Short enough for a minute, tall enough to see and to press. */
const MIN_BLOCK_PX = 6
const REFRESH_MS = 30_000

const FILLS: Record<OnTask, string> = {
	fully: 'var(--color-fully)',
	mostly: 'var(--color-mostly)',
	barely: 'var(--color-barely)',
}

/** The colour of an average answer, between the two nearest it. No answer has none. */
function blendOf(score: number | null) {
	if (score === null) return undefined
	const [upper, lower, share] =
		score >= 2
			? [FILLS.fully, FILLS.mostly, score - 2]
			: [FILLS.mostly, FILLS.barely, score - 1]
	return `color-mix(in oklab, ${upper} ${Math.round(share * 100)}%, ${lower})`
}

const counted = (n: number, one: string) => `${n} ${one}${n === 1 ? '' : 's'}`

const ORDINAL_ENDINGS: Record<string, string> = { one: 'st', two: 'nd', few: 'rd' }
const ordinalRules = new Intl.PluralRules('en', { type: 'ordinal' })
const ordinal = (n: number) => `${n}${ORDINAL_ENDINGS[ordinalRules.select(n)] ?? 'th'}`

const relativeWeeks = new Intl.RelativeTimeFormat('en', { numeric: 'auto' })

const answersOf = (pomo: Pomo) =>
	answerWords(pomo).join(' · ') || (pomo.end ? 'Not answered' : 'In progress')

const spanOf = (pomo: Pomo) =>
	`${fmtTime(pomo.start)} – ${pomo.end ? fmtTime(pomo.end) : 'now'}`

const taskOf = (pomo: Pomo) => pomo.intention || 'No task'

export function History({
	pomos: saved,
	ledgerDay,
	joined,
	workMs,
	onEdit,
}: {
	pomos: Pomo[]
	/** The work day the ledger files under. */
	ledgerDay: string
	/** Whether the ledger has caught up with the session's clock. */
	joined: boolean
	workMs: number
	onEdit: (pomo: Pomo) => void
}) {
	// a pomo in progress keeps growing, and the day can turn, while this is open
	const [now, setNow] = useState(Date.now)
	useEffect(() => {
		const id = setInterval(() => setNow(Date.now()), REFRESH_MS)
		return () => clearInterval(id)
	}, [])

	// until the ledger catches up, a pomo that a closed tab left open would count up to now
	const pomos = joined ? saved : closeAbandoned(saved, workMs, false, now)
	// a late night past 4am is still in its own day's week
	const day = resolveDay(ledgerDay, pomos, now)
	const [mode, setMode] = useState<Mode>('week')
	const [monday, setMonday] = useState(() => mondayOf(day))
	const [weekday, setWeekday] = useState(() => weekdayOf(day))

	const modeSwitch = (
		<div
			role="group"
			aria-label="View"
			className="bg-side-pop flex gap-0.5 rounded-[11px] p-1"
		>
			{MODES.map(([name, label]) => (
				<button
					key={name}
					type="button"
					id={`history-${name}`}
					data-testid={`history-${name}`}
					aria-pressed={mode === name}
					onClick={() => setMode(name)}
					className={cn(
						'min-h-11 cursor-pointer rounded-lg px-4 text-[15px] font-medium max-sm:px-2.5',
						mode === name && 'bg-side-link/25',
					)}
				>
					{label}
				</button>
			))}
		</div>
	)

	return (
		<section
			data-testid="history"
			aria-label="History"
			className="flex w-full flex-col gap-3 max-lg:order-2"
		>
			{mode === 'week' ? (
				<WeekView
					pomos={pomos}
					monday={monday}
					weekday={weekday}
					day={day}
					now={now}
					onWeek={setMonday}
					onWeekday={setWeekday}
					onEdit={onEdit}
					modeSwitch={modeSwitch}
				/>
			) : (
				<AverageView
					average={averageWeek(pomos, day, now)}
					weekday={weekday}
					now={now}
					onWeekday={setWeekday}
					modeSwitch={modeSwitch}
				/>
			)}
		</section>
	)
}

function WeekView({
	pomos,
	monday,
	weekday,
	day,
	now,
	onWeek,
	onWeekday,
	onEdit,
	modeSwitch,
}: {
	pomos: Pomo[]
	monday: string
	weekday: number
	/** The work day being worked on. */
	day: string
	now: number
	onWeek: (monday: string) => void
	onWeekday: (weekday: number) => void
	onEdit: (pomo: Pomo) => void
	modeSwitch: ReactNode
}) {
	const today = workDayOf(new Date(now))
	const week = weekDays(pomos, monday)
	const { older, newer } = neighbourWeeks(pomos, monday, day)
	const shown = week[weekday]
	const edit = (d: number, pomo: Pomo) => {
		onWeekday(d)
		onEdit(pomo)
	}

	return (
		<>
			<ViewHeading
				title={capitalized(
					relativeWeeks.format(weeksBetween(mondayOf(day), monday), 'week'),
				)}
				summary={summaryOf(week, now)}
			>
				<WeekButton
					testId="history-older"
					label="Earlier week"
					to={older}
					onWeek={onWeek}
				>
					<ChevronLeft className="size-5" />
				</WeekButton>
				<span
					data-testid="history-dates"
					className="min-w-[118px] flex-1 text-center text-[15px] whitespace-nowrap tabular-nums max-sm:min-w-0 max-sm:text-sm max-sm:text-balance max-sm:whitespace-normal"
				>
					{fmtDays(monday, sundayOf(monday), now)}
				</span>
				<WeekButton testId="history-newer" label="Later week" to={newer} onWeek={onWeek}>
					<ChevronRight className="size-5" />
				</WeekButton>
				{modeSwitch}
			</ViewHeading>

			<DayChart
				weekday={weekday}
				onWeekday={onWeekday}
				columns={week.map(({ day: filedDay, pomos: filed }, d) => ({
					name:
						filedDay === today
							? 'Today'
							: `${WEEKDAYS[d].slice(0, 3)} ${Number(filedDay.slice(8))}`,
					time: filed.length ? formatDuration(totalMinutes(filed, now)) : '',
					blocks: filed.map((pomo) => ({
						id: pomo.id,
						minutes: minutesWorked(pomo, now),
						fill: pomo.onTask && FILLS[pomo.onTask],
						label: `Edit the pomo: ${taskOf(pomo)}, ${spanOf(pomo)}, ${answersOf(pomo)}`,
						onPress: () => edit(d, pomo),
					})),
				}))}
			/>

			<DayList
				title={`${shown.day === today ? 'Today' : WEEKDAYS[weekday]}${shown.pomos.length ? '' : ': no pomos'}`}
			>
				{shown.pomos.map((pomo) => (
					<li key={pomo.id} className="border-side-rule border-b">
						<button
							type="button"
							id={`history-edit-${pomo.id}`}
							data-testid="history-pomo"
							onClick={() => onEdit(pomo)}
							className="hover:bg-side-row flex min-h-11 w-full cursor-pointer flex-wrap items-center gap-x-3.5 px-2 py-1 text-left"
						>
							<span className="sr-only">Edit the pomo: </span>
							<Swatch fill={pomo.onTask && FILLS[pomo.onTask]} />
							<span
								className={cn(
									'min-w-32 flex-1 truncate',
									!pomo.intention && 'text-side-muted italic',
								)}
							>
								{taskOf(pomo)}
							</span>
							<span className="text-side-text text-[15px] tabular-nums">
								{spanOf(pomo)} · {formatDuration(minutesWorked(pomo, now))}
							</span>
							<span className="text-side-text text-[15px] sm:min-w-52 sm:text-right">
								{answersOf(pomo)}
							</span>
						</button>
					</li>
				))}
			</DayList>
		</>
	)
}

function AverageView({
	average,
	weekday,
	now,
	onWeekday,
	modeSwitch,
}: {
	average: AverageWeek | null
	weekday: number
	now: number
	onWeekday: (weekday: number) => void
	modeSwitch: ReactNode
}) {
	/** The block last pressed, which is marked in the list below. */
	const [pressed, setPressed] = useState<string | null>(null)

	if (!average)
		return (
			<>
				<ViewHeading title="Your usual week" summary="Nothing to average yet">
					{modeSwitch}
				</ViewHeading>
				<p
					data-testid="average-empty"
					className="bg-side-pop text-side-text rounded-[13px] px-5 py-10 text-center"
				>
					The average needs a complete week. It starts once a week with a pomo in it is
					over.
				</p>
			</>
		)

	const { days, averaged, workingDay } = average
	const { places } = days[weekday]
	const keyOf = (day: number, place: number) => `${day}-${place}`

	return (
		<>
			<ViewHeading title="Your usual week" summary={workingDaySummary(workingDay)}>
				{modeSwitch}
			</ViewHeading>

			<DayChart
				weekday={weekday}
				onWeekday={onWeekday}
				columns={days.map((day, d) => ({
					name: WEEKDAYS[d].slice(0, 3),
					time: day.places.length ? formatDuration(Math.round(day.minutes)) : '',
					about: day.places.length > 0,
					blocks: day.places.map((place, i) => ({
						id: keyOf(d, i),
						minutes: place.minutes,
						fill: blendOf(place.onTask),
						fade: place.weeks / averaged.length,
						label: `${ordinal(i + 1)} pomo of a ${WEEKDAYS[d]}, ${usuallyOf(place)}`,
						onPress: () => {
							onWeekday(d)
							setPressed(keyOf(d, i))
						},
					})),
				}))}
			>
				<p>Paler blocks happen in fewer weeks.</p>
				<p>
					The time under each day is what a usual one comes to, counting how often you get
					that far.
				</p>
				<p data-testid="average-weeks" className="text-side-text">
					{weeksInWords(average, now)}
				</p>
			</DayChart>

			<DayList title={`${WEEKDAYS[weekday]}${places.length ? '' : ': no pomos'}`}>
				{places.map((place, i) => (
					<li
						key={keyOf(weekday, i)}
						data-testid="average-place"
						aria-current={pressed === keyOf(weekday, i)}
						className={cn(
							'border-side-rule flex min-h-11 flex-wrap items-center gap-x-3.5 border-b px-2 py-1',
							pressed === keyOf(weekday, i) && 'bg-side-link/25',
						)}
					>
						<Swatch fill={blendOf(place.onTask)} fade={place.weeks / averaged.length} />
						<span className="min-w-32 flex-1">
							{ordinal(i + 1)}, {usuallyOf(place)}
						</span>
						<span className="text-side-text text-[15px] tabular-nums">
							{formatDuration(Math.round(place.minutes))}
						</span>
						<span className="text-side-text min-w-24 text-right text-[15px] tabular-nums">
							{place.weeks} of {counted(averaged.length, 'week')}
						</span>
					</li>
				))}
			</DayList>
		</>
	)
}

/** A week in one line. It speaks of answers only where some were given. */
function summaryOf(week: WeekDay[], now: number) {
	const totals = weekTotals(week, now)
	if (totals.pomos === 0) return 'No pomos'
	return [
		counted(totals.pomos, 'pomo'),
		formatDuration(totals.minutes),
		totals.finishAnswers > 0 && `${counted(totals.finished, 'task')} finished`,
		totals.onTaskAnswers > 0 &&
			`fully on task in ${totals.fullyOnTask} of ${totals.onTaskAnswers} answered`,
	]
		.filter(Boolean)
		.join(' · ')
}

function workingDaySummary({ pomos, minutes }: AverageWeek['workingDay']) {
	if (pomos === 0) return 'No pomos on a weekday'
	const toFiveMinutes = Math.round(minutes / 5) * 5
	return `About ${pomos.toFixed(1)} pomos and ${formatDuration(toFiveMinutes)} on a weekday`
}

function usuallyOf({ onTask, answers, weeks }: AveragePlace) {
	if (onTask === null) return 'not answered'
	const usually = `usually ${ON_TASK_WORDS[nearestOnTask(onTask)]}`
	return answers < weeks ? `${usually} (${answers} of ${weeks} answered)` : usually
}

/** Which weeks are in the average, which one is not, and what was passed over. */
function weeksInWords({ averaged, leftOut, skippedWeeks }: AverageWeek, now: number) {
	const lookedAt = [...averaged, ...(leftOut ? [leftOut] : [])].sort()
	const dates = fmtDays(lookedAt[0], sundayOf(lookedAt[lookedAt.length - 1]), now)
	const inIt = leftOut
		? `${averaged.length} of your last ${lookedAt.length} complete weeks, ${dates}.`
		: `${counted(averaged.length, 'complete week')}, ${dates}.`
	const left = leftOut
		? `Left out ${fmtDays(leftOut, sundayOf(leftOut), now)}, the most unusual by time worked.`
		: 'None left out: that takes four.'
	const skipped =
		skippedWeeks > 0 && `Skipped ${counted(skippedWeeks, 'week')} with no pomos.`
	return [inIt, left, skipped].filter(Boolean).join(' ')
}

function ViewHeading({
	title,
	summary,
	children,
}: {
	title: string
	summary: string
	children: ReactNode
}) {
	return (
		<div>
			<div className="flex flex-wrap items-center justify-between gap-x-6 gap-y-2">
				<h2
					data-testid="history-title"
					className="text-[34px] leading-tight font-bold tracking-tight max-sm:text-[27px]"
				>
					{title}
				</h2>
				<div className="ml-auto flex flex-wrap items-center justify-end gap-1.5 max-sm:w-full max-sm:flex-nowrap">
					{children}
				</div>
			</div>
			<p
				data-testid="history-summary"
				className="text-side-text text-[17px] max-sm:pt-2 max-sm:text-base"
			>
				{summary}
			</p>
		</div>
	)
}

function WeekButton({
	testId,
	label,
	to,
	onWeek,
	children,
}: {
	testId: string
	label: string
	to: string | null
	onWeek: (monday: string) => void
	children: ReactNode
}) {
	return (
		<button
			type="button"
			id={testId}
			data-testid={testId}
			aria-label={label}
			disabled={to === null}
			onClick={() => to && onWeek(to)}
			className="border-side-outline bg-side-row grid size-11 shrink-0 cursor-pointer place-items-center rounded-[9px] border disabled:cursor-default disabled:opacity-35"
		>
			{children}
		</button>
	)
}

type Block = {
	id: string
	minutes: number
	/** The colour for how on task. Without one the block is an outline. */
	fill?: string
	/** How solid the block is, up to 1. */
	fade?: number
	label: string
	onPress: () => void
}

/** A column per day, Monday first, a block per pomo stacked in the order they ran. */
function DayChart({
	columns,
	weekday,
	onWeekday,
	children,
}: {
	columns: { name: string; time: string; about?: boolean; blocks: Block[] }[]
	weekday: number
	onWeekday: (weekday: number) => void
	children?: ReactNode
}) {
	const tallest = Math.max(
		PLOT_MINUTES,
		...columns.map(({ blocks }) => blocks.reduce((sum, b) => sum + b.minutes, 0)),
	)
	const pxPerMinute = PLOT_PX / tallest

	return (
		<div className="bg-side-pop ring-side-edge rounded-[13px] py-3 ring-1 sm:px-[18px]">
			<div className="relative grid grid-cols-7 pl-5 sm:gap-2 sm:pl-8">
				{hourLines(tallest).map((hours) => (
					<div
						key={hours}
						aria-hidden
						className="border-side-rule text-side-muted pointer-events-none absolute inset-x-0 border-t text-[13px] leading-[18px]"
						style={{ top: PLOT_PX - hours * 60 * pxPerMinute }}
					>
						{hours}h
					</div>
				))}
				{columns.map(({ name, time, about, blocks }, d) => (
					<div
						key={WEEKDAYS[d]}
						data-testid="history-day"
						className={cn(
							'relative flex min-w-0 flex-col rounded-[10px]',
							d === weekday && 'bg-side-link/15',
						)}
					>
						<div
							className="flex flex-col-reverse items-center"
							style={{ height: PLOT_PX }}
						>
							{blocks.map((block) => (
								<button
									key={block.id}
									type="button"
									id={`history-block-${block.id}`}
									data-testid="history-block"
									aria-label={block.label}
									onClick={block.onPress}
									className="group w-full flex-none cursor-pointer px-[11%] pb-0.5 sm:w-[68%] sm:px-0"
									style={{ height: Math.max(MIN_BLOCK_PX, block.minutes * pxPerMinute) }}
								>
									<span
										className={cn(
											'outline-side-strong block h-full rounded-md group-hover:outline-2',
											!block.fill && 'border-side-muted border-[1.5px]',
										)}
										style={{ background: block.fill, opacity: block.fade }}
									/>
								</button>
							))}
						</div>
						<button
							type="button"
							id={`history-day-${d}`}
							data-testid="history-day-name"
							aria-pressed={d === weekday}
							onClick={() => onWeekday(d)}
							className="flex min-h-13 cursor-pointer flex-col items-center py-1.5 leading-5"
						>
							<span className="text-[15px] font-medium max-sm:text-xs max-sm:tracking-tight max-sm:whitespace-nowrap">
								{name}
							</span>
							<span className="text-side-text text-[13px] tabular-nums max-sm:text-[11.5px] max-sm:tracking-tight max-sm:[word-spacing:-0.15em] max-sm:whitespace-nowrap">
								{about && <span className="max-sm:hidden">about </span>}
								{time}
							</span>
						</button>
					</div>
				))}
			</div>
			<div className="text-side-muted flex flex-col gap-1 pt-2 text-sm max-sm:px-3">
				<Legend />
				{children}
			</div>
		</div>
	)
}

/** The hours to rule across the plot: a few, however tall it is. */
function hourLines(minutes: number) {
	const hours = Math.floor(minutes / 60)
	const step = Math.ceil(hours / 4)
	return Array.from({ length: Math.floor(hours / step) }, (_, i) => (i + 1) * step)
}

function Legend() {
	return (
		<ul data-testid="history-legend" className="flex flex-wrap gap-x-4 gap-y-1">
			{(['fully', 'mostly', 'barely'] as const).map((onTask) => (
				<li key={onTask} className="flex items-center gap-2">
					<Swatch fill={FILLS[onTask]} />
					{capitalized(ON_TASK_WORDS[onTask])}
				</li>
			))}
			<li className="flex items-center gap-2">
				<Swatch />
				Not answered
			</li>
		</ul>
	)
}

const Swatch = ({ fill, fade }: Pick<Block, 'fill' | 'fade'>) => (
	<span
		aria-hidden
		className={cn(
			'size-3 flex-none rounded-[3px]',
			!fill && 'border-side-muted border-[1.5px]',
		)}
		style={{ background: fill, opacity: fade }}
	/>
)

function DayList({ title, children }: { title: string; children: ReactNode }) {
	return (
		<div>
			<h3 data-testid="history-day-title" className="py-1 text-[19px] font-bold">
				{title}
			</h3>
			<ul className="flex flex-col">{children}</ul>
		</div>
	)
}
