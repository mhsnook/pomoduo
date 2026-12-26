/** The pomos of the day being worked on, lifted from pomodance. */
import { memo } from 'react'
import ReactMarkdown from 'react-markdown'
import remarkGfm from 'remark-gfm'

import { cn } from '../lib/format'
import { ON_TASK_WORDS } from '../lib/history'
import { dayLabel, dayTotals, formatDuration, type Pomo } from '../lib/ledger'
import { fmtTime, workedMinutes } from './time'
import { SideHeading } from './ui'

/** What a note keeps on one line: its emphasis, not its paragraphs, blocks or links. */
const INLINE = ['strong', 'em', 'del', 'code']
const PLUGINS = [remarkGfm]

export const Ledger = memo(function Ledger({
	pomos,
	day,
	today,
	onEdit,
}: {
	pomos: Pomo[]
	/** The work day the ledger files under, which is not always today's. */
	day: string
	today: string
	onEdit: (pomo: Pomo) => void
}) {
	const filed = pomos.filter((p) => p.day === day)

	return (
		<section
			data-testid="ledger"
			className="mt-auto flex flex-col gap-2.5 max-lg:order-10"
		>
			<SideHeading>
				{day === today ? 'Today' : dayLabel(day)} · {summarize(filed)}
			</SideHeading>
			<PomoList pomos={filed} onEdit={onEdit} />
		</section>
	)
})

const summarize = (pomos: Pomo[]) => {
	const { count, minutes } = dayTotals(pomos)
	if (count === 0) return 'no pomos yet'
	return `${count} ${count === 1 ? 'pomo' : 'pomos'} · ${formatDuration(minutes)}`
}

function status(p: Pomo) {
	if (!p.end) return { word: 'now', className: 'text-side-link' }
	if (p.finished) return { word: 'finished', className: 'text-side-done' }
	if (p.finished === false) return { word: 'still going', className: 'text-side-text' }
	if (p.onTask) return { word: ON_TASK_WORDS[p.onTask], className: 'text-side-text' }
	return { word: 'not answered', className: 'text-side-muted' }
}

/** One line per pomo. The whole line opens it for editing. */
function PomoList({ pomos, onEdit }: { pomos: Pomo[]; onEdit: (pomo: Pomo) => void }) {
	return (
		<ol className="flex flex-col">
			{pomos.map((p) => {
				const text = (p.end ? p.note || p.intention : p.intention).replace(
					/\s*\n\s*/g,
					' ',
				)
				const { word, className } = status(p)
				return (
					<li key={p.id} data-testid="ledger-entry" className="border-side-rule border-t">
						<button
							type="button"
							data-testid="ledger-edit"
							id={`ledger-edit-${p.id}`}
							title={`${fmtTime(p.start)} – ${p.end ? `${fmtTime(p.end)} · ${workedMinutes(p)}m` : 'now'}`}
							onClick={() => onEdit(p)}
							className="hover:bg-side-row flex w-full items-center gap-2.5 px-0.5 py-2 text-left max-lg:min-h-11"
						>
							<span className="sr-only">Edit the pomo: </span>
							<span
								className={cn(
									'min-w-[42px] flex-none text-[12.5px] whitespace-nowrap tabular-nums',
									p.end ? 'text-side-muted' : 'text-side-link',
								)}
							>
								{fmtTime(p.start)}
							</span>
							<span
								className={cn(
									'min-w-0 flex-1 truncate text-sm',
									text ? 'text-side-text' : 'text-side-muted italic',
								)}
							>
								{text ? (
									<ReactMarkdown
										remarkPlugins={PLUGINS}
										allowedElements={INLINE}
										unwrapDisallowed
									>
										{text}
									</ReactMarkdown>
								) : (
									'no task'
								)}
							</span>
							{p.end && (
								<span className="text-side-muted flex-none text-xs tabular-nums">
									{workedMinutes(p)}m
								</span>
							)}
							<span className={cn('flex-none text-xs', className)}>{word}</span>
						</button>
					</li>
				)
			})}
		</ol>
	)
}
