import { Pencil } from 'lucide-react'
import { useRef, useState } from 'react'
import { flushSync } from 'react-dom'

import { cn } from '../lib/format'
import { answerWords } from '../lib/history'
import type { OnTask, Pomo } from '../lib/ledger'
import { FINISHED_CHOICES, ON_TASK_CHOICES } from './PomoDialogs'

const ON_TASK_COLOUR: Record<OnTask, string> = {
	barely: 'bg-barely',
	mostly: 'bg-mostly',
	fully: 'bg-fully',
}

/** One of the card's questions. Its buttons are toggles, and save on the press. */
function Question<Answer extends string | boolean>({
	label,
	choices,
	chosen,
	colourOf,
	folded,
	onPress,
}: {
	label: string
	choices: [label: string, answer: Answer][]
	chosen: Answer | undefined
	colourOf: (answer: Answer) => string
	/** Out of sight on a small screen, where the card asks one thing at a time. */
	folded: boolean
	onPress: (answer: Answer) => void
}) {
	return (
		<div
			role="group"
			aria-label={label}
			className={cn('flex flex-1 basis-64 flex-col gap-1.5', folded && 'max-sm:hidden')}
		>
			<span className="text-side-muted text-sm">{label}</span>
			<div className="flex gap-1.5">
				{choices.map(([choiceLabel, answer]) => {
					const pressed = answer === chosen
					return (
						<button
							key={choiceLabel}
							type="button"
							aria-pressed={pressed}
							onClick={() => onPress(answer)}
							className={cn(
								'min-h-11 flex-1 cursor-pointer rounded-[9px] border px-1.5 text-[15px] font-medium',
								pressed
									? `border-side-strong text-black ${colourOf(answer)}`
									: 'border-side-outline',
							)}
						>
							{choiceLabel}
						</button>
					)
				})}
			</div>
		</div>
	)
}

/**
 * "How'd it go?": asks about the pomo that just ended, for the whole break. On a
 * small screen it asks one thing at a time, and what is answered folds into a line.
 * Ignoring it is fine. See docs/state-machines.md, "The card and the next
 * intention".
 */
export function ReviewCard({
	pomo,
	nextIntention,
	onFinished,
	onOnTask,
	onNextIntention,
	onOpenNote,
}: {
	pomo: Pomo
	nextIntention: string
	onFinished: (finished: boolean) => void
	onOnTask: (onTask: OnTask) => void
	onNextIntention: (nextIntention: string) => void
	onOpenNote: () => void
}) {
	const [redoing, setRedoing] = useState(false)
	const answers = answerWords(pomo)
	const finishAnswered = pomo.finished !== undefined
	const onTaskAnswered = pomo.onTask !== undefined

	const answersLine = useRef<HTMLButtonElement>(null)
	/** Saves an answer. When that folds the pressed button away, the focus goes to the line. */
	const answer = (save: () => void) => {
		flushSync(save)
		if (document.activeElement?.checkVisibility() === false)
			answersLine.current?.focus({ preventScroll: true })
	}

	return (
		<section
			data-testid="review-card"
			aria-labelledby="review-heading"
			className="border-side-edge bg-side-row flex w-full max-w-[660px] flex-col gap-3 rounded-[13px] border px-[18px] pt-3.5 pb-4"
		>
			<div className="flex flex-wrap items-baseline gap-x-3.5 gap-y-1">
				<h2
					id="review-heading"
					className="text-[22px] leading-tight font-bold tracking-tight max-sm:flex-1"
				>
					How’d it go?
				</h2>
				<p
					data-testid="review-task"
					className={cn(
						'text-side-text min-w-0 flex-1 basis-48 text-[15px] wrap-anywhere max-sm:order-last max-sm:basis-full',
						answers.length > 0 && !redoing && 'max-sm:hidden',
					)}
				>
					{pomo.intention || <i>no task was set</i>}
				</p>
				<button
					type="button"
					data-testid="review-note"
					onClick={onOpenNote}
					className="text-side-link -mx-2 -my-2.5 min-h-11 shrink-0 cursor-pointer px-2 text-[15px] font-medium hover:underline"
				>
					{pomo.note.trim() ? 'Edit the note' : 'Add a note'}
				</button>
			</div>
			{answers.length > 0 && (
				<button
					ref={answersLine}
					type="button"
					data-testid="review-redo"
					aria-expanded={redoing}
					onClick={() => setRedoing(!redoing)}
					className="text-side-link flex min-h-11 cursor-pointer items-center gap-2 text-left text-[15px] font-medium sm:hidden"
				>
					<span className="sr-only">Change your answers: </span>
					{answers.join(' · ')}
					<Pencil aria-hidden className="size-4 shrink-0" />
				</button>
			)}
			<div
				className={cn(
					'flex flex-wrap gap-x-5 gap-y-2.5',
					finishAnswered && onTaskAnswered && !redoing && 'max-sm:hidden',
				)}
			>
				<Question
					label="Did you finish?"
					choices={FINISHED_CHOICES}
					chosen={pomo.finished}
					colourOf={() => 'bg-[var(--pomo-accent)]'}
					folded={finishAnswered && !redoing}
					onPress={(finished) => answer(() => onFinished(finished))}
				/>
				<Question
					label="Stayed on task?"
					choices={ON_TASK_CHOICES}
					chosen={pomo.onTask}
					colourOf={(onTask) => ON_TASK_COLOUR[onTask]}
					folded={(onTaskAnswered || !finishAnswered) && !redoing}
					onPress={(onTask) => answer(() => onOnTask(onTask))}
				/>
			</div>
			<label
				className={cn(
					'flex items-center gap-3',
					!(finishAnswered && onTaskAnswered) && !redoing && 'max-sm:hidden',
				)}
			>
				<span className="text-side-muted shrink-0 text-[15px]">Next up</span>
				<input
					id="next-intention-input"
					data-testid="next-intention-input"
					type="text"
					autoComplete="off"
					value={nextIntention}
					placeholder="a new task, or keep going"
					onChange={(e) => onNextIntention(e.target.value)}
					className="border-side-outline bg-side-row-on placeholder:text-side-muted max-sm:px-2.5 max-sm:placeholder:text-[15px] min-h-[46px] min-w-0 flex-1 rounded-[9px] border px-3.5 text-lg font-medium"
				/>
			</label>
		</section>
	)
}
