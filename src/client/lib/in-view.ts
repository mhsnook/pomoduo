import { type RefObject, useEffect, useState } from 'react'

/** Whether an element is on screen, give or take a sliver. A hidden one is not. */
export function useInView(ref: RefObject<HTMLElement | null>) {
	const [inView, setInView] = useState(true)
	useEffect(() => {
		if (!ref.current) return
		const observer = new IntersectionObserver(
			(entries) => setInView(entries[entries.length - 1].isIntersecting),
			{ threshold: 0.9 },
		)
		observer.observe(ref.current)
		return () => observer.disconnect()
	}, [ref])
	return inView
}
