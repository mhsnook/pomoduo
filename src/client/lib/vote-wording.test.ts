import { describe, expect, it } from 'vitest'

import { decide, freshTally, standing, type Tally, type Vote } from '../../shared/vote'
import { standingReason } from './vote-wording'

function read(votes: Vote[], tally: Tally = freshTally()) {
	const vote = standing(votes, tally)
	return [vote.leader, standingReason(vote, tally)]
}

/** The tally a room has after one vote. */
const after = (votes: Vote[]) => decide(votes, freshTally()).tally

describe('the reason under the vote', () => {
	it('says a quiet room defaults to yap', () => {
		expect(read([null, null])).toEqual([
			'yap',
			'Nobody has picked, so it defaults to yap.',
		])
	})

	it('gives the score when one side is outvoted', () => {
		expect(read(['yap', 'yap', 'dance'])).toEqual(['yap', '2 picks to 1.'])
		expect(read(['dance', null])).toEqual(['dance', '1 pick to 0.'])
	})

	it('gives the very first tie to dance', () => {
		expect(read(['dance', 'yap'])).toEqual(['dance', 'It’s a tie, so dance goes first.'])
	})

	it('gives a later tie to the kind that lost last', () => {
		expect(read(['dance', 'dance', 'yap'], after(['dance', 'dance', 'yap']))).toEqual([
			'yap',
			'It’s a tie, and yap lost last time.',
		])
	})

	it('says when banked votes are in the score, whichever side they are on', () => {
		const yapBanked = after(['dance', 'yap'])
		expect(read(['dance', 'yap'], yapBanked)).toEqual([
			'yap',
			'2 picks to 1, counting the bank.',
		])
		expect(read(['dance', 'dance'], yapBanked)).toEqual([
			'dance',
			'2 picks to 1, counting the bank.',
		])
	})

	it('lets the bank speak for a room where nobody has picked', () => {
		expect(read([null, null], after(['dance', 'yap']))).toEqual([
			'yap',
			'1 pick to 0, counting the bank.',
		])
	})
})
