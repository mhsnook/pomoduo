import { describe, expect, it } from 'vitest'

import { type Dialog, DIALOG_ORDER, shownDialog } from './dialogs'

const none: Record<Dialog, boolean> = {
	settings: false,
	edit: false,
	switch: false,
	review: false,
	day: false,
	name: false,
}

describe('shownDialog', () => {
	it('shows nothing when no dialog is wanted', () => {
		expect(shownDialog(none)).toBeNull()
	})

	it('shows one dialog at a time, in order', () => {
		const all = { ...none }
		for (const dialog of DIALOG_ORDER) all[dialog] = true
		const shown: Dialog[] = []
		for (let next = shownDialog(all); next; next = shownDialog(all)) {
			shown.push(next)
			all[next] = false
		}
		expect(shown).toEqual(['settings', 'edit', 'switch', 'review', 'day', 'name'])
	})

	it('keeps a review waiting while someone is in settings', () => {
		expect(shownDialog({ ...none, settings: true, review: true })).toBe('settings')
		expect(shownDialog({ ...none, review: true })).toBe('review')
	})
})
