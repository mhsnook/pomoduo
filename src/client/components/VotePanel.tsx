import type { Clock } from '../../shared/clock'
import { BREAK_KINDS, type BreakKind, defaultKind } from '../../shared/vote'
import { cn } from '../lib/format'
import { picks, type Standing, standingReason } from '../lib/vote-wording'
import { SideHeading } from './ui'

const KIND_NAME: Record<BreakKind, string> = { dance: 'Dance', yap: 'Yap' }

/**
 * The break vote: pick the kind of break this pomo ends in, and see how it
 * stands. Not picking is not a vote; a room that picks nothing gets a yap. A
 * pick stands until its member changes it. Alone there is nothing to vote
 * about, so there is no panel.
 */
export function VotePanel({
	clock,
	here,
	vote,
	mine,
	onVote,
}: {
	clock: Clock
	/** How many members are here, which is who the vote counts. */
	here: number
	vote: Standing
	mine: BreakKind | null
	onVote: (kind: BreakKind | null) => void
}) {
	if (here < 2) return null
	const { cast, leader } = vote
	const { bank } = clock.tally

	return (
		<section data-testid="vote" className="flex flex-col gap-2.5 max-lg:order-4">
			<div className="flex items-baseline justify-between gap-2 max-lg:items-center">
				<SideHeading>Vote for the next break</SideHeading>
				<button
					type="button"
					data-testid="vote-rules"
					aria-label="How the vote works"
					popoverTarget="vote-rules-text"
					style={{ anchorName: '--vote-rules' }}
					className="text-side-muted grid cursor-pointer place-items-center max-lg:-my-2 max-lg:size-11"
				>
					<span className="border-side-outline grid size-4 place-items-center rounded-full border text-[10px] max-lg:size-6 max-lg:text-sm">
						?
					</span>
				</button>
				<div
					id="vote-rules-text"
					popover="auto"
					style={{ positionAnchor: '--vote-rules' }}
					className="dropdown dropdown-end bg-side-pop border-side-edge text-side-text mt-2 w-64 rounded-lg border p-3 text-xs shadow-lg"
				>
					{/* the layout sits inside: a display class on the popover itself would keep it open */}
					<div className="flex flex-col gap-2">
						<p>
							Saying nothing is not a vote. With nobody picking and nothing kept, it is a{' '}
							{defaultKind(here)} break.
						</p>
						<p>Your pick stays until you change it. Press it again to take it back.</p>
						<p>
							A side that loses keeps its votes, and they count again next time, so
							everyone gets their way eventually.
						</p>
					</div>
				</div>
			</div>
			<div className="flex gap-2">
				{BREAK_KINDS.map((kind) => {
					const yours = mine === kind
					return (
						<button
							key={kind}
							type="button"
							data-testid={`vote-${kind}`}
							aria-pressed={yours}
							onClick={() => onVote(yours ? null : kind)}
							className={cn(
								'flex flex-1 flex-col items-center gap-0.5 rounded-[9px] border pt-[11px] pb-[9px]',
								yours
									? 'border-side-link bg-side-row-on'
									: 'border-side-outline bg-side-row',
							)}
						>
							<span className="text-side-strong text-[15px] font-medium">
								{KIND_NAME[kind]}
							</span>
							<span
								className={cn(
									'text-xs tabular-nums',
									yours ? 'text-side-link' : 'text-side-muted',
								)}
							>
								{yours ? `${cast[kind]} · yours` : picks(cast[kind])}
								{bank[kind] > 0 && ` + ${bank[kind]} kept`}
							</span>
						</button>
					)
				})}
			</div>
			<div
				data-testid="vote-standing"
				aria-live="polite"
				className="text-side-muted flex flex-col gap-1 text-[13px]"
			>
				<div className="flex flex-wrap items-baseline justify-between gap-x-2.5 text-[15px]">
					<p className="text-side-text">
						Next break:{' '}
						<strong className="text-side-link font-semibold">{KIND_NAME[leader]}</strong>
					</p>
					<p>{mine ? `Your vote: ${KIND_NAME[mine]}` : 'You haven’t voted'}</p>
				</div>
				<p className="text-pretty">{standingReason(vote, clock.tally)}</p>
			</div>
		</section>
	)
}
