import { type Pomo, workedOf } from '../lib/ledger'

const timeFormat = new Intl.DateTimeFormat([], { hour: '2-digit', minute: '2-digit' })

export const fmtTime = (iso: string) => timeFormat.format(new Date(iso))

/** How long the clock ran for a pomo, in whole minutes. Pauses do not count. */
export const workedMinutes = (pomo: Pomo) => Math.round(workedOf(pomo) / 60_000)

/** Two work days as one range of dates, with the year unless both are in `now`'s. */
export function fmtDays(from: string, to: string, now: number) {
	const thisYear = String(new Date(now).getFullYear())
	const inThisYear = from.startsWith(thisYear) && to.startsWith(thisYear)
	return new Intl.DateTimeFormat([], {
		day: 'numeric',
		month: 'short',
		year: inThisYear ? undefined : 'numeric',
	}).formatRange(new Date(`${from}T12:00:00`), new Date(`${to}T12:00:00`))
}
