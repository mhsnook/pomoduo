import { describe, expect, it } from 'vitest'

import { type Dialog, DIALOG_ORDER, shownDialog } from './dialogs'

const none: Record<Dialog, boolean> = {
	settings: false,
	edit: false,
	switch: false,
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
		expect(shown).toEqual(['settings', 'edit', 'switch', 'day', 'name'])
	})

	it('keeps the day question waiting while someone is in settings', () => {
		expect(shownDialog({ ...none, settings: true, day: true })).toBe('settings')
		expect(shownDialog({ ...none, day: true })).toBe('day')
	})
})
