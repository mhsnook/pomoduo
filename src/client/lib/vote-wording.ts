import { otherKind, type standing, type Tally } from '../../shared/vote'

export type Standing = ReturnType<typeof standing>

export const picks = (n: number) => `${n} ${n === 1 ? 'pick' : 'picks'}`

/** Why the leading kind would win if the vote were taken now. */
export function standingReason({ total, leader }: Standing, { bank, lastLoser }: Tally) {
	if (total.dance === 0 && total.yap === 0)
		return `Nobody has picked, so it defaults to ${leader}.`
	if (total.dance === total.yap)
		return lastLoser
			? `It’s a tie, and ${leader} lost last time.`
			: `It’s a tie, so ${leader} goes first.`
	const score = `${picks(total[leader])} to ${total[otherKind(leader)]}`
	return bank[leader] > 0
		? `${score}, with ${bank[leader]} kept from last time.`
		: `${score}.`
}
