import { type Ref, useEffect, useState } from 'react'

import type { Clock as ClockState } from '../../shared/clock'
import { cn, formatClock } from '../lib/format'
import { secondsOf } from '../lib/server-time'

/** The whole seconds left on the clock, by server time, ticking while it runs. */
export function useClockSeconds(clock: ClockState, serverNow: () => number) {
	const [seconds, setSeconds] = useState(() => secondsOf(clock, serverNow()))

	useEffect(() => {
		const tick = () => setSeconds(secondsOf(clock, serverNow()))
		tick()
		if (clock.endsAt === null) return
		const id = setInterval(tick, 250)
		return () => clearInterval(id)
	}, [clock, serverNow])

	return seconds
}

const iconOf = ({ phase, breakKind }: ClockState) => {
	if (phase === 'work') return '🍅'
	return breakKind === 'yap' ? '💬' : '💃'
}

/** The time left in the header, for when the big countdown is out of view on a small screen. */
export function HeaderClock({
	clock,
	serverNow,
}: {
	clock: ClockState
	serverNow: () => number
}) {
	return (
		<span
			data-testid="header-clock"
			role="timer"
			className="text-[22px] font-bold tabular-nums max-sm:text-xl lg:hidden"
		>
			{iconOf(clock)} {formatClock(useClockSeconds(clock, serverNow))}
		</span>
	)
}

/** The big countdown, lifted from pomodance. It reads server time, never the wall clock. */
export function Clock({
	ref,
	clock,
	serverNow,
}: {
	ref?: Ref<HTMLDivElement>
	clock: ClockState
	serverNow: () => number
}) {
	const text = formatClock(useClockSeconds(clock, serverNow))
	const icon = iconOf(clock)
	useEffect(() => {
		document.title = `${text} ${icon} pomoduo`
	}, [text, icon])

	return (
		<div
			ref={ref}
			data-testid="clock"
			role="timer"
			className={cn(
				'pomo-clock leading-none font-medium tabular-nums',
				text.length > '99:59'.length && 'is-long',
			)}
		>
			{text}
		</div>
	)
}
