/**
 * Which of the session page's dialogs shows. Each dialog belongs to the state
 * that wants it: the review and the day question to the ledger, the switch to
 * the players, the name to the roster, and settings and editing to a click.
 * Only one shows at a time. The others keep wanting it and show once it closes.
 */

export type Dialog = 'settings' | 'edit' | 'switch' | 'review' | 'day' | 'name'

/**
 * First wins. Settings and editing come first because someone opened them on
 * purpose, and a review arriving mid-edit should wait rather than take over.
 * The switch comes next because it answers a click on a video just now.
 */
export const DIALOG_ORDER: Dialog[] = [
	'settings',
	'edit',
	'switch',
	'review',
	'day',
	'name',
]

export const shownDialog = (wanted: Record<Dialog, boolean>): Dialog | null =>
	DIALOG_ORDER.find((dialog) => wanted[dialog]) ?? null
