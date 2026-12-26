/** The review and edit dialogs for a pomo, lifted from pomodance. */
import { useState } from 'react'

import {
	draftError,
	draftOf,
	type OnTask,
	type Pomo,
	type PomoDraft,
} from '../lib/ledger'
import { fmtTime, workedMinutes } from './time'
import { Modal, SettingInput } from './ui'

export function ReviewDialog({
	pomo,
	onDismiss,
	onNote,
	onAnswer,
}: {
	pomo: Pomo
	onDismiss: () => void
	onNote: (note: string) => void
	onAnswer: (finished: boolean) => void
}) {
	return (
		<Modal testId="review-dialog" onDismiss={onDismiss}>
			<form
				onSubmit={(e) => {
					e.preventDefault()
					onAnswer(false)
				}}
				className="flex flex-col gap-4"
			>
				<h2 className="font-display text-2xl">
					Pomo done: {workedMinutes(pomo)}m, started {fmtTime(pomo.start)}
				</h2>
				<p className="text-sm opacity-75">
					{pomo.intention
						? `Your task was “${pomo.intention}”. Did you finish?`
						: 'No task was set. Did you finish what you were doing?'}
				</p>
				<textarea
					data-testid="review-note"
					autoFocus
					value={pomo.note}
					onChange={(e) => onNote(e.target.value)}
					rows={3}
					placeholder="- a bullet or two of markdown"
					className="textarea w-full font-mono text-sm"
				/>
				<div className="modal-action">
					<button
						type="button"
						data-testid="review-done"
						className="btn btn-outline"
						onClick={() => onAnswer(true)}
					>
						Finished
					</button>
					<button type="submit" data-testid="review-keep" className="btn btn-primary">
						Still going
					</button>
				</div>
			</form>
		</Modal>
	)
}

const FINISHED_CHOICES: [label: string, answer: boolean][] = [
	['Finished', true],
	['Still going', false],
]
const ON_TASK_CHOICES: [label: string, answer: OnTask][] = [
	['Barely', 'barely'],
	['Mostly', 'mostly'],
	['Fully', 'fully'],
]

/** One of the review's questions. Not answering it is a choice too. */
function AnswerSelect<Answer>({
	testId,
	label,
	choices,
	value,
	onChange,
}: {
	testId: string
	label: string
	choices: [label: string, answer: Answer][]
	value: Answer | undefined
	onChange: (answer: Answer | undefined) => void
}) {
	return (
		<label className="font-ui flex flex-col gap-1 text-sm">
			<span className="opacity-70">{label}</span>
			<select
				id={testId}
				data-testid={testId}
				value={choices.findIndex(([, answer]) => answer === value)}
				onChange={(e) => onChange(choices[Number(e.target.value)]?.[1])}
				className="select w-full"
			>
				<option value={-1}>Not answered</option>
				{choices.map(([choiceLabel], i) => (
					<option key={choiceLabel} value={i}>
						{choiceLabel}
					</option>
				))}
			</select>
		</label>
	)
}

export function EditPomoDialog({
	pomo,
	otherInProgress,
	onSave,
	onDelete,
	onDismiss,
}: {
	pomo: Pomo
	otherInProgress: boolean
	onSave: (draft: PomoDraft) => void
	onDelete: () => void
	onDismiss: () => void
}) {
	const [draft, setDraft] = useState<PomoDraft>(() => draftOf(pomo))
	const set = (patch: Partial<PomoDraft>) => setDraft((d) => ({ ...d, ...patch }))
	const error = draftError(draft, otherInProgress)
	const inProgress = pomo.end === null

	return (
		<Modal testId="edit-dialog" onDismiss={onDismiss}>
			<h2 className="font-display text-2xl">Edit this pomo</h2>
			<div className="grid gap-3 sm:grid-cols-2">
				<SettingInput
					testId="edit-day"
					className="sm:col-span-2"
					label="Filed under"
					type="date"
					value={draft.day}
					onChange={(v) => set({ day: v })}
				/>
				<SettingInput
					testId="edit-start"
					label="Started"
					type="datetime-local"
					value={draft.start}
					onChange={(v) => set({ start: v })}
				/>
				<SettingInput
					testId="edit-end"
					label="Ended (empty = still going)"
					type="datetime-local"
					value={draft.end}
					onChange={(v) => set({ end: v })}
				/>
			</div>
			<SettingInput
				testId="edit-intention"
				label="Task"
				value={draft.intention}
				onChange={(v) => set({ intention: v })}
			/>
			<div className="grid gap-3 sm:grid-cols-2">
				<AnswerSelect
					testId="edit-finished"
					label="Did you finish?"
					choices={FINISHED_CHOICES}
					value={draft.finished}
					onChange={(finished) => set({ finished })}
				/>
				<AnswerSelect
					testId="edit-on-task"
					label="Stayed on task?"
					choices={ON_TASK_CHOICES}
					value={draft.onTask}
					onChange={(onTask) => set({ onTask })}
				/>
			</div>
			<label className="font-ui flex flex-col gap-1 text-sm">
				<span className="opacity-70">Note</span>
				<textarea
					id="edit-note"
					data-testid="edit-note"
					value={draft.note}
					onChange={(e) => set({ note: e.target.value })}
					rows={3}
					placeholder="- a bullet or two of markdown"
					className="textarea w-full font-mono text-sm"
				/>
			</label>
			{error && (
				<p data-testid="edit-error" className="text-error text-sm">
					{error}
				</p>
			)}
			<div className="modal-action justify-between">
				{inProgress ? (
					<p data-testid="edit-delete-blocked" className="max-w-2xs text-xs opacity-70">
						This one is still going. Stop the timer, then delete the finished entry.
					</p>
				) : (
					<button
						type="button"
						data-testid="edit-delete"
						id="edit-delete"
						className="btn btn-outline btn-error"
						onClick={onDelete}
					>
						Delete it
					</button>
				)}
				<div className="flex gap-2">
					<button
						type="button"
						id="edit-cancel"
						className="btn btn-ghost"
						onClick={onDismiss}
					>
						Cancel
					</button>
					<button
						type="button"
						data-testid="edit-save"
						id="edit-save"
						disabled={error !== null}
						className="btn btn-primary"
						onClick={() => onSave(draft)}
					>
						Save
					</button>
				</div>
			</div>
		</Modal>
	)
}
