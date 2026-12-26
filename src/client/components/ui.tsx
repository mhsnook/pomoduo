/** Small shared controls, lifted from pomodance. */
import { type ReactNode, useEffect } from 'react'

import { cn } from '../lib/format'

const TRANSPORT = {
	play: {
		button: 'w-16 sm:w-18',
		row: 'h-16 sm:h-18',
		circle: 'size-16 bg-[var(--pomo-accent)] text-black sm:size-18',
	},
	round: {
		button: 'w-12 sm:w-18',
		row: 'h-16 sm:h-18',
		circle: 'size-12 border border-side-outline bg-side-row',
	},
	quiet: {
		button: 'w-18 max-sm:order-1 sm:w-24',
		row: 'h-11 sm:h-18',
		circle: 'size-11',
	},
}

/** One of the controls under the clock: a round button with its name beneath. */
export function TransportButton({
	id,
	testId,
	label,
	look,
	onClick,
	children,
}: {
	id: string
	testId: string
	label: string
	look: keyof typeof TRANSPORT
	onClick: () => void
	children: ReactNode
}) {
	const { button, row, circle } = TRANSPORT[look]
	return (
		<button
			type="button"
			id={id}
			data-testid={testId}
			onClick={onClick}
			className={cn(
				'group text-side-muted hover:text-side-strong flex cursor-pointer flex-col items-center gap-1 text-xs leading-tight',
				button,
			)}
		>
			<span className={cn('flex items-center', row)}>
				<span
					className={cn(
						'grid place-items-center rounded-full transition-transform group-hover:scale-105',
						circle,
					)}
				>
					{children}
				</span>
			</span>
			{label}
		</button>
	)
}

/** One of the buttons at the top of the page. */
export function HeaderButton({
	testId,
	onClick,
	children,
}: {
	testId: string
	onClick: () => void
	children: ReactNode
}) {
	return (
		<button
			type="button"
			data-testid={testId}
			onClick={onClick}
			className="border-side-outline bg-side-row flex min-h-11 min-w-11 cursor-pointer items-center justify-center gap-2 rounded-[9px] border px-4 text-[15px] whitespace-nowrap max-sm:px-2.5 font-medium"
		>
			{children}
		</button>
	)
}

/** The small capitals over each part of the side column. */
export function SideHeading({
	children,
	className = 'text-side-muted',
	testId,
}: {
	children: ReactNode
	/** The colour, and the layout of anything set beside the words. */
	className?: string
	testId?: string
}) {
	return (
		<h2
			data-testid={testId}
			className={cn('text-xs font-bold tracking-[0.14em] uppercase', className)}
		>
			{children}
		</h2>
	)
}

/** A small text button in the side column, beside a heading or on a row. */
export function SideLink({
	id,
	testId,
	label,
	title,
	onClick,
	children,
}: {
	id?: string
	testId: string
	label?: string
	title?: string
	onClick: () => void
	children: ReactNode
}) {
	return (
		<button
			type="button"
			id={id}
			data-testid={testId}
			aria-label={label}
			title={title}
			onClick={onClick}
			className="text-side-link shrink-0 text-[13px] hover:underline max-lg:-my-3 max-lg:min-h-11 max-lg:min-w-11"
		>
			{children}
		</button>
	)
}

export function clampMinutes(v: string, fallback: number) {
	const n = Number.parseInt(v, 10)
	return Number.isFinite(n) && n > 0 ? Math.min(n, 180) : fallback
}

export function SettingInput({
	testId,
	label,
	value,
	onChange,
	onEnter,
	type = 'text',
	placeholder,
	className,
	autoFocus,
}: {
	testId: string
	label: string
	value: string
	onChange: (v: string) => void
	onEnter?: () => void
	type?: 'text' | 'number' | 'date' | 'datetime-local'
	placeholder?: string
	className?: string
	autoFocus?: boolean
}) {
	return (
		<label className={cn('font-ui flex flex-col gap-1 text-sm', className)}>
			<span className="opacity-70">{label}</span>
			<input
				id={testId}
				data-testid={testId}
				type={type}
				autoFocus={autoFocus}
				min={type === 'number' ? 1 : undefined}
				value={value}
				placeholder={placeholder}
				onChange={(e) => onChange(e.target.value)}
				onKeyDown={(e) => e.key === 'Enter' && onEnter?.()}
				className="input w-full"
			/>
		</label>
	)
}

/**
 * The one line you are working on. Big, in both places it appears, so a glance
 * from across the desk is enough to remember what you sat down to do.
 */
export function IntentionInput({
	testId,
	label,
	value,
	onChange,
	onEnter,
	placeholder,
	autoFocus,
}: {
	testId: string
	label: string
	value: string
	onChange: (v: string) => void
	onEnter?: () => void
	placeholder?: string
	autoFocus?: boolean
}) {
	return (
		<label className="font-ui flex w-full flex-col items-center gap-2">
			<span className="text-side-muted text-[15px]">{label}</span>
			<input
				id={testId}
				data-testid={testId}
				type="text"
				autoFocus={autoFocus}
				value={value}
				placeholder={placeholder}
				onChange={(e) => onChange(e.target.value)}
				onKeyDown={(e) => e.key === 'Enter' && onEnter?.()}
				className="pomo-intention"
			/>
		</label>
	)
}

export function Toggle({
	testId,
	label,
	hint,
	checked,
	onChange,
}: {
	testId: string
	label: string
	hint?: string
	checked: boolean
	onChange: (v: boolean) => void
}) {
	return (
		<label className="font-ui flex cursor-pointer items-start gap-3 text-sm max-lg:py-2.5">
			<input
				id={testId}
				data-testid={testId}
				type="checkbox"
				checked={checked}
				onChange={(e) => onChange(e.target.checked)}
				className="toggle toggle-primary"
			/>
			<span className="flex flex-col">
				<span>{label}</span>
				{hint && <span className="opacity-60">{hint}</span>}
			</span>
		</label>
	)
}

export function Modal({
	testId,
	onDismiss,
	children,
}: {
	testId: string
	onDismiss: () => void
	children: ReactNode
}) {
	useEffect(() => {
		const onKey = (e: KeyboardEvent) => e.key === 'Escape' && onDismiss()
		window.addEventListener('keydown', onKey)
		return () => window.removeEventListener('keydown', onKey)
	}, [onDismiss])
	return (
		<div data-testid={testId} className="modal modal-open" role="dialog">
			<div className="modal-box flex max-h-dvh flex-col gap-4">
				<button
					type="button"
					onClick={onDismiss}
					aria-label="Dismiss"
					className="btn btn-circle btn-ghost lg:btn-sm absolute top-2 right-2"
				>
					✕
				</button>
				{children}
			</div>
			<button
				type="button"
				aria-label="Dismiss"
				className="modal-backdrop"
				onClick={onDismiss}
			/>
		</div>
	)
}
