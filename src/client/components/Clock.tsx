import { type Ref, useEffect, useState } from 'react'

import type { Clock as ClockState } from '../../shared/clock'
import { formatClock } from '../lib/format'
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

/** The big countdown, lifted from pomodance. It reads server time, never the wall clock. */
export function Clock({
	ref,
	clock,
	serverNow,
	isBreak,
}: {
	ref?: Ref<HTMLDivElement>
	clock: ClockState
	serverNow: () => number
	isBreak: boolean
}) {
	const text = formatClock(useClockSeconds(clock, serverNow))
	useEffect(() => {
		document.title = `${text} ${isBreak ? '💃' : '🍅'} pomoduo`
	}, [text, isBreak])

	return (
		<div
			ref={ref}
			data-testid="clock"
			role="timer"
			className="pomo-clock leading-none font-medium tabular-nums"
		>
			{text}
		</div>
	)
}
