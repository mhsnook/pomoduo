import { type RefObject, useEffectEvent, useLayoutEffect, useRef, useState } from 'react'

import type { BreakKind } from '../../shared/vote'

type Ground = 'work' | BreakKind

const SPREAD = { duration: 1250, easing: 'cubic-bezier(0.45, 0.05, 0.2, 1)' }

const within = (place: number, size: number) => Math.min(Math.max(place, 0), size)

/** The colour behind the page. A new phase's colour spreads out from the clock over the last one's. */
export function PhaseGround({
	ground,
	clockRef,
	lessMotion,
}: {
	ground: Ground
	clockRef: RefObject<HTMLElement | null>
	lessMotion: boolean
}) {
	const [shown, setShown] = useState({ under: null as Ground | null, over: ground })
	if (shown.over !== ground) setShown({ under: shown.over, over: ground })

	const over = useRef<HTMLDivElement>(null)
	const spread = useEffectEvent(() => {
		const still = lessMotion || matchMedia('(prefers-reduced-motion: reduce)').matches
		const clock = clockRef.current?.getBoundingClientRect()
		if (!shown.under || still || !clock) return
		// a clock scrolled out of view spreads from the edge it left by, and one
		// hidden behind History has no place, so the middle stands in for it
		const hidden = clock.width === 0
		const x = hidden ? innerWidth / 2 : within(clock.left + clock.width / 2, innerWidth)
		const y = hidden ? innerHeight / 2 : within(clock.top + clock.height / 2, innerHeight)
		over.current?.animate(
			{ clipPath: [`circle(0% at ${x}px ${y}px)`, `circle(150% at ${x}px ${y}px)`] },
			SPREAD,
		)
	})
	useLayoutEffect(() => spread(), [ground])

	return (
		<div data-testid="phase-ground" aria-hidden className="pomo-ground">
			{shown.under && <div key={shown.under} className={`is-${shown.under}`} />}
			<div key={shown.over} ref={over} className={`is-${shown.over}`} />
		</div>
	)
}
