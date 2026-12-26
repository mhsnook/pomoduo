import {
	ChartColumn,
	FastForward,
	Link as LinkIcon,
	Minus,
	Pause,
	Play,
	Plus,
	Rewind,
	RotateCcw,
	Settings as SettingsIcon,
	SkipForward,
} from 'lucide-react'
import { useEffect, useEffectEvent, useRef, useState, useSyncExternalStore } from 'react'
import { flushSync } from 'react-dom'

import {
	isFresh,
	type MemberCommand,
	musicPlays,
	otherPhase,
	type Phase,
	PHASES,
	placeIn,
} from '../shared/clock'
import type { ClockRow } from '../shared/schema'
import { Clock, HeaderClock } from './components/Clock'
import { History } from './components/History'
import { Ledger } from './components/Ledger'
import { PhaseGround } from './components/PhaseGround'
import { PhaseVideo } from './components/PhaseVideo'
import { EditPomoDialog } from './components/PomoDialogs'
import { ReviewCard } from './components/ReviewCard'
import { SideColumn } from './components/SideColumn'
import {
	clampMinutes,
	HeaderButton,
	IntentionInput,
	Modal,
	SettingInput,
	Toggle,
	TransportButton,
} from './components/ui'
import { shownDialog } from './lib/dialogs'
import { cn } from './lib/format'
import { useInView } from './lib/in-view'
import {
	afterClockChange,
	afterJoin,
	askedPomo,
	dayLabel,
	loadLedger,
	openPomo,
	type Pomo,
	pomoNumberOf,
	pressFinished,
	pressOnTask,
	saveAskingId,
	saveDay,
	saveEdit,
	saveIntention,
	saveLastAskedId,
	saveNextIntention,
	savePomos,
	switchDay,
	typeIntention,
	typeNextIntention,
	workDayOf,
} from './lib/ledger'
import { type PlayerReport, reactionTo, type Told } from './lib/player'
import { placeToTrack } from './lib/playlist'
import { loadSettings, type Settings, saveSettings } from './lib/settings'
import { sounds } from './lib/sounds'
import type { YTPlayer } from './lib/youtube'
import { useCall } from './session/call'
import { SessionConnection, type SessionEvent } from './session/connection'

/** One press of the jump controls moves the clock and the video this far. */
const JUMP_MS = 60_000
/** One press of the longer and shorter controls changes the phase by this much. */
const STRETCH_MS = 60_000
/** Long enough for a player told to play to have reached playing or buffering. */
const PLAYBACK_CHECK_MS = 1_500
/** How long the intention waits for typing to stop before the session hears it. */
const MEMBER_UPDATE_MS = 400

const MINUTES_LABEL: Record<Phase, string> = {
	work: 'Work minutes',
	break: 'Break minutes',
}

const weekday = (day: string) => dayLabel(day).split(',')[0]

/** Whether sound is on its way out of this player, rather than waiting on a click. */
function playbackUnderway(player: YTPlayer) {
	const YT = window.YT
	if (!YT) return false
	try {
		const state = player.getPlayerState()
		return state === YT.PlayerState.PLAYING || state === YT.PlayerState.BUFFERING
	} catch {
		return true
	}
}

/** The byline under the clock: who made the last change. */
function describe(change: Pick<ClockRow, 'actor' | 'command' | 'deltaMs'>) {
	const seconds = Math.abs(change.deltaMs) / 1000
	const minutes = Math.round(Math.abs(change.deltaMs) / 60_000)
	switch (change.command) {
		case 'start':
			return `${change.actor} started the clock`
		case 'pause':
			return `${change.actor} paused`
		case 'nudge':
			return `${change.actor} jumped ${change.deltaMs < 0 ? 'back' : 'forward'} ${seconds >= 60 ? `${minutes}m` : `${seconds}s`}`
		case 'stretch':
			return `${change.actor} made this ${minutes}m ${change.deltaMs < 0 ? 'shorter' : 'longer'}`
		case 'skip':
			return `${change.actor} skipped ahead`
		case 'reset':
			return `${change.actor} started this one over`
		case 'durations':
			return `${change.actor} changed the lengths`
		case 'end':
			return 'Everyone left, so the session ended'
		default:
			return ''
	}
}

/**
 * Asked for once a friend turns up, so they see a name rather than "someone".
 * The draft stays in here until Done: a name saved letter by letter would close
 * the dialog on the first one.
 */
function NameDialog({
	onSave,
	onDismiss,
}: {
	onSave: (name: string) => void
	onDismiss: () => void
}) {
	const [name, setName] = useState('')
	return (
		<Modal testId="name-dialog" onDismiss={onDismiss}>
			<h2 className="font-display text-2xl">What should your friend see you as?</h2>
			<p className="text-sm opacity-75">
				Your name shows next to the changes you make to the clock.
			</p>
			<form
				className="flex flex-col gap-4"
				onSubmit={(e) => {
					e.preventDefault()
					onSave(name)
				}}
			>
				<SettingInput
					testId="name-input"
					autoFocus
					label="Your name"
					value={name}
					onChange={(v) => setName(v.slice(0, 40))}
				/>
				<div className="modal-action">
					<button type="submit" data-testid="name-done" className="btn btn-primary">
						Done
					</button>
				</div>
			</form>
		</Modal>
	)
}

/** Opens the connection to one session, and closes it when the page leaves. */
export function SessionPage({
	sessionId,
	startWith,
}: {
	sessionId: string
	/** The intention this visit arrived with from the front page. It starts the clock. */
	startWith?: string
}) {
	const [settings, setSettings] = useState<Settings>(loadSettings)
	const [connection, setConnection] = useState<SessionConnection | null>(null)
	// the connection asks for the name each time it sends, so it always sends the latest
	const name = useRef(settings.name)
	useEffect(() => {
		name.current = settings.name
	}, [settings.name])

	useEffect(() => {
		const opened = new SessionConnection(sessionId, () => name.current)
		setConnection(opened)
		return () => opened.close()
	}, [sessionId])

	const updateSettings = (patch: Partial<Settings>) => {
		const next = { ...settings, ...patch }
		setSettings(next)
		saveSettings(next)
	}

	if (!connection) return null
	return (
		<Session
			connection={connection}
			settings={settings}
			updateSettings={updateSettings}
			startWith={startWith}
		/>
	)
}

function Session({
	connection,
	settings,
	updateSettings,
	startWith,
}: {
	connection: SessionConnection
	settings: Settings
	updateSettings: (patch: Partial<Settings>) => void
	startWith?: string
}) {
	const { status, clock, lastChange, members } = useSyncExternalStore(
		connection.subscribe,
		connection.getState,
	)
	const { phase } = clock
	const running = clock.endsAt !== null
	const isBreak = phase === 'break'
	const isYap = isBreak && clock.breakKind === 'yap'
	const music = musicPlays(clock)
	const idle = isFresh(clock)

	const call = useCall({
		clock,
		members,
		you: connection.memberId,
		serverNow: connection.serverNow,
		onVoice: connection.voice,
	})

	const [ledger, setLedger] = useState(() => loadLedger(Date.now(), startWith))
	const { pomos, day, intention, askingId, lastAskedId, nextIntention, askDay } = ledger
	const current = openPomo(pomos)
	const asked = askedPomo(ledger)

	// the session hears this member's name and intention once typing stops
	useEffect(() => {
		if (status !== 'live') return
		const id = setTimeout(
			() => connection.updateMember({ name: settings.name, intention }),
			MEMBER_UPDATE_MS,
		)
		return () => clearTimeout(id)
	}, [connection, status, settings.name, intention])

	const [editing, setEditing] = useState<Pomo | null>(null)
	const [showSettings, setShowSettings] = useState(false)
	const [historyOpen, setHistoryOpen] = useState(false)
	const showHistory = historyOpen && settings.showLedger
	const [nameAsked, setNameAsked] = useState(false)
	const [copied, setCopied] = useState(false)

	// A name is for your friend to read, so we ask for one once a friend is here
	// and not before. Settings holds the same field, so a name cleared in there
	// does not count as needing one.
	const askName =
		!settings.name &&
		!nameAsked &&
		members.some((m) => m.here && m.id !== connection.memberId)

	const [tracks, setTracks] = useState<
		Record<Phase, { index: number; startMs: number; loadKey: number }>
	>({
		work: { index: 0, startMs: 0, loadKey: 0 },
		break: { index: 0, startMs: 0, loadKey: 0 },
	})
	const players = useRef<Record<Phase, YTPlayer | null>>({ work: null, break: null })
	/** What the page last asked of each player, and when. */
	const told = useRef<Record<Phase, Told>>({
		work: null,
		break: null,
	})
	/** Whether each player has ever actually played: only one that has may stop the clock. */
	const played = useRef<Record<Phase, boolean>>({ work: false, break: false })
	const [confirmSwitch, setConfirmSwitch] = useState<Phase | null>(null)
	const dialog = shownDialog({
		settings: showSettings,
		edit: editing !== null,
		switch: confirmSwitch !== null,
		day: askDay,
		name: askName,
	})
	const clockRef = useRef<HTMLDivElement>(null)
	const clockInView = useInView(clockRef)
	const columnRef = useRef<HTMLDivElement>(null)
	// on a small screen the column scrolls, not the page, so the scroll keys need it focused
	useEffect(() => columnRef.current?.focus({ preventScroll: true }), [])
	const [playersReady, setPlayersReady] = useState(0)
	const [musicBlocked, setMusicBlocked] = useState(false)

	// the tab icon follows the phase
	useEffect(() => {
		const link = document.querySelector<HTMLLinkElement>('link[rel="icon"]')
		if (link) link.href = isBreak ? '/icon-break.png' : '/icon-work.png'
	}, [isBreak])

	useEffect(() => savePomos(pomos), [pomos])
	useEffect(() => saveDay(day), [day])
	useEffect(() => saveIntention(intention), [intention])
	useEffect(() => saveAskingId(askingId), [askingId])
	useEffect(() => saveLastAskedId(lastAskedId), [lastAskedId])
	useEffect(() => saveNextIntention(nextIntention), [nextIntention])

	// Arriving from the front page starts the pomo, once the ledger has caught up
	// with the session's clock.
	const [ledgerReady, setLedgerReady] = useState(false)
	const toStart = useRef(startWith !== undefined)
	useEffect(() => {
		if (!ledgerReady || !toStart.current) return
		toStart.current = false
		if (connection.getState().clock.endsAt === null) connection.press({ type: 'start' })
	}, [ledgerReady, connection])

	const focusIntention = () => {
		flushSync(() => setHistoryOpen(false))
		document.getElementById('intention-input')?.focus()
	}

	// The ledger and the video react to the clock, whoever moved it.
	const onChange = useEffectEvent((change: Extract<SessionEvent, { type: 'change' }>) => {
		const { before, after, command } = change
		if (after.phase !== before.phase) {
			// a switch asked for in the phase that just ended has nothing left to switch
			setConfirmSwitch(null)
			sounds.ring()
		} else if (command.type === 'start') sounds.beep()
		else sounds.click()
		const at = { now: Date.now(), id: crypto.randomUUID() }
		const jumpedBack = command.type === 'nudge' && command.deltaMs < 0
		const typingNext = document.activeElement?.id === 'next-intention-input'
		if (after.phase !== 'work' || jumpedBack || !typingNext) {
			setLedger((l) => afterClockChange(l, change, at))
			return
		}
		// Work starts mid-typing: the intention box takes over, with the space after
		// the last word still there. It has to be on the page before it can be focused.
		flushSync(() =>
			setLedger((l) => {
				const next = afterClockChange(l, change, at)
				return l.nextIntention.trim() ? typeIntention(next, l.nextIntention) : next
			}),
		)
		focusIntention()
	})

	/** Play or pause a player, remembering that the page asked for it. */
	const tell = (p: Phase, want: 'play' | 'pause') => {
		const player = players.current[p]
		if (!player) return
		told.current[p] = { want, at: Date.now() }
		try {
			if (want === 'play') player.playVideo()
			else player.pauseVideo()
		} catch {
			/* player went away */
		}
	}

	/** Seek a player. seekTo starts a cued player, so a stopped one is told to stop again. */
	const seek = (p: Phase, seconds: number, playing: boolean) => {
		const player = players.current[p]
		if (!player) return
		try {
			player.seekTo(Math.max(0, seconds), true)
		} catch {
			/* player went away mid-seek */
		}
		if (!playing) tell(p, 'pause')
	}

	/** Put a phase's playlist at a place, in ms from its start. */
	const cue = (p: Phase, placeMs: number, playing: boolean) => {
		const spot = placeToTrack(settings.videos[p], connection.lengthOf, placeMs)
		if (!spot) return
		if (players.current[p] && spot.index === tracks[p].index) {
			seek(p, spot.offsetMs / 1000, playing)
		} else {
			setTracks((t) => ({
				...t,
				[p]: { index: spot.index, startMs: spot.offsetMs, loadKey: t[p].loadKey + 1 },
			}))
		}
	}

	/** Each command reaches the video once. Nothing else moves it. */
	const onVideo = useEffectEvent(
		(effect: Extract<SessionEvent, { type: 'video' }>['effect']) => {
			const p = connection.getState().clock.phase
			if (effect.cueAt !== undefined) cue(p, effect.cueAt, effect.playing)
			const player = players.current[p]
			if (effect.moveBy !== undefined && player) {
				try {
					seek(p, player.getCurrentTime() + effect.moveBy / 1000, effect.playing)
				} catch {
					/* player went away mid-seek */
				}
			}
		},
	)

	/**
	 * Joining, once: the ledger catches up with the shared clock, and both
	 * playlists go where it says. The room's changes only start arriving after it.
	 */
	const onJoin = useEffectEvent(
		({ clock: joinedAt, now }: Extract<SessionEvent, { type: 'join' }>) => {
			const at = { now: Date.now(), id: crypto.randomUUID() }
			const changedAt = connection.getState().lastChange?.stampedAt ?? at.now
			setLedger((l) => afterJoin(l, { clock: joinedAt, changedAt }, at))
			setLedgerReady(true)
			const other = otherPhase(joinedAt.phase)
			cue(joinedAt.phase, placeIn(joinedAt, now), joinedAt.endsAt !== null)
			cue(other, Math.max(0, joinedAt.playlist[other]), false)
		},
	)

	useEffect(
		() =>
			connection.onEvent((event) => {
				if (event.type === 'change') onChange(event)
				else if (event.type === 'video') onVideo(event.effect)
				else onJoin(event)
			}),
		[connection],
	)

	// the players follow the clock; only the current phase's player plays
	useEffect(() => {
		let check: ReturnType<typeof setTimeout> | undefined
		for (const p of PHASES) {
			const player = players.current[p]
			if (!player) continue
			if (p === phase && music) {
				tell(p, 'play')
				// a page that has not been clicked yet is not allowed to start audio,
				// and the refusal is silent: ask the player afterwards whether it took
				check = setTimeout(
					() => setMusicBlocked(!playbackUnderway(player)),
					PLAYBACK_CHECK_MS,
				)
			} else {
				tell(p, 'pause')
			}
		}
		return () => clearTimeout(check)
	}, [phase, music, playersReady])

	// the click that dismisses the notice is a user gesture wherever it lands
	const showMusicBlocked = musicBlocked && music
	useEffect(() => {
		if (!showMusicBlocked) return
		const retry = () => tell(phase, 'play')
		window.addEventListener('pointerdown', retry)
		window.addEventListener('keydown', retry)
		return () => {
			window.removeEventListener('pointerdown', retry)
			window.removeEventListener('keydown', retry)
		}
	}, [showMusicBlocked, phase])

	const press = (command: MemberCommand) => connection.press(command)

	const setTrack = (p: Phase, index: number) =>
		setTracks((t) => ({ ...t, [p]: { index, startMs: 0, loadKey: t[p].loadKey + 1 } }))

	const onPlayerState = useEffectEvent((p: Phase, state: number) => {
		const YT = window.YT!
		const player = players.current[p]
		if (!player) return
		if (state === YT.PlayerState.PLAYING || state === YT.PlayerState.CUED) {
			const videoId = settings.videos[p][tracks[p].index % settings.videos[p].length]
			if (videoId) connection.learnLength(videoId, player.getDuration() * 1000)
		}
		if (state === YT.PlayerState.PLAYING) {
			played.current[p] = true
			if (p === phase) setMusicBlocked(false)
		}
		const report: PlayerReport =
			state === YT.PlayerState.PLAYING
				? 'playing'
				: state === YT.PlayerState.PAUSED
					? 'paused'
					: state === YT.PlayerState.ENDED
						? 'ended'
						: 'other'
		const reaction = reactionTo(
			report,
			{ current: p === phase, told: told.current[p], hasPlayed: played.current[p] },
			running,
			Date.now(),
		)
		if (reaction?.type === 'next-track')
			setTrack(p, (tracks[p].index + 1) % settings.videos[p].length)
		else if (reaction?.type === 'command') press({ type: reaction.command })
		else if (reaction?.type === 'switch-phase') {
			tell(p, 'pause')
			if (reaction.ask) setConfirmSwitch(p)
			else press({ type: 'skip' })
		}
	})

	const registerPlayer = (p: Phase, player: YTPlayer | null) => {
		players.current[p] = player
		setPlayersReady((n) => n + 1)
	}

	const toggleHistory = () => {
		setHistoryOpen(!historyOpen)
		// the header can be pressed from anywhere down the one-column page
		columnRef.current?.scrollTo({ top: 0 })
	}

	const updateIntention = (value: string) => setLedger((l) => typeIntention(l, value))
	const closeDayQuestion = () => setLedger((l) => ({ ...l, askDay: false }))

	const copyInvite = async () => {
		await navigator.clipboard.writeText(location.href)
		setCopied(true)
		setTimeout(() => setCopied(false), 2000)
	}

	const today = workDayOf(new Date())
	const company = members.filter((m) => m.here).length > 1
	// on a small screen the players wait below the people, unless it is a dance
	const playersOrder =
		isYap || (!isBreak && company) ? 'max-lg:order-9' : 'max-lg:order-7'
	// enter puts you back to work, but will not start a break you stopped on purpose
	const enterStarts = !running && (idle || phase === 'work')

	return (
		<div
			data-testid="session-page"
			data-theme="emju-dark"
			className={cn(
				'pomo flex min-h-screen flex-col max-lg:h-dvh max-lg:min-h-0',
				isBreak && 'is-break',
				isYap && 'is-yap',
				isBreak && !isYap && 'is-dance',
				settings.lessMotion && 'is-calm',
			)}
		>
			<PhaseGround
				ground={isBreak ? clock.breakKind : 'work'}
				clockRef={clockRef}
				lessMotion={settings.lessMotion}
			/>
			{/* Below lg this is one column under a header that stays put. The main column
			    and the side column become one list, each part placed by its own order. */}
			<div className="flex min-h-0 flex-1 flex-col lg:grid lg:grid-cols-[1fr_20rem] lg:grid-rows-[auto_1fr_auto] lg:gap-x-6 lg:gap-y-5 lg:p-6">
				<header className="mx-auto flex w-full max-w-4xl min-w-0 flex-wrap items-center justify-between gap-2.5 max-lg:px-4 max-lg:py-3">
					<h1
						className={cn(
							'text-[22px] font-bold tracking-tight max-sm:text-xl',
							!clockInView && 'max-lg:sr-only',
						)}
					>
						🍅 pomoduo
					</h1>
					{!clockInView && (
						<HeaderClock
							clock={clock}
							serverNow={connection.serverNow}
							isBreak={isBreak}
						/>
					)}
					<div className="flex flex-wrap gap-2.5 max-sm:gap-1.5">
						{settings.showLedger && (
							<HeaderButton testId="history-button" onClick={toggleHistory}>
								<ChartColumn className="size-4 max-sm:hidden" />
								{showHistory ? (
									<>
										<span className="max-sm:hidden">Back to the clock</span>
										<span className="sm:hidden">Clock</span>
									</>
								) : (
									'History'
								)}
							</HeaderButton>
						)}
						<HeaderButton testId="invite-button" onClick={copyInvite}>
							<LinkIcon className="size-4 max-sm:hidden" />
							{copied ? (
								<>
									<span className="max-sm:hidden">Link copied</span>
									<span className="sm:hidden">Copied</span>
								</>
							) : (
								'Invite'
							)}
						</HeaderButton>
						<HeaderButton testId="settings-button" onClick={() => setShowSettings(true)}>
							<SettingsIcon className="size-4" />
							<span className="max-sm:sr-only">Settings</span>
						</HeaderButton>
					</div>
				</header>

				<div
					ref={columnRef}
					tabIndex={-1}
					className="relative flex min-h-0 flex-1 flex-col gap-5 px-4 outline-none pt-1 pb-4 max-lg:overflow-y-auto lg:contents"
				>
					<div className="contents lg:mx-auto lg:col-start-1 lg:row-start-2 lg:flex lg:w-full lg:max-w-4xl lg:min-w-0 lg:flex-col lg:items-center lg:gap-5">
						{showHistory && (
							<History
								pomos={pomos}
								ledgerDay={day}
								joined={ledgerReady}
								workMs={clock.durations.work}
								onEdit={setEditing}
							/>
						)}

						{!isBreak && (
							<div
								hidden={showHistory}
								className="mx-auto w-full max-w-[640px] max-lg:order-2"
							>
								<IntentionInput
									testId="intention-input"
									label="What are you working on?"
									value={intention}
									onChange={updateIntention}
									onEnter={enterStarts ? () => press({ type: 'start' }) : undefined}
									placeholder="one line about what you’ll do"
								/>
							</div>
						)}
						{isBreak && asked && (
							<div
								hidden={showHistory}
								className="mx-auto w-full max-w-[660px] max-lg:order-5"
							>
								<ReviewCard
									key={asked.id}
									pomo={asked}
									nextIntention={nextIntention}
									onFinished={(finished) => setLedger((l) => pressFinished(l, finished))}
									onOnTask={(onTask) => setLedger((l) => pressOnTask(l, onTask))}
									onNextIntention={(next) => setLedger((l) => typeNextIntention(l, next))}
									onOpenNote={() => setEditing(asked)}
								/>
							</div>
						)}

						<div
							data-testid="timer-controls"
							hidden={showHistory}
							className="flex w-full flex-col items-center gap-2 max-lg:order-3 max-sm:flex-row max-sm:items-start max-sm:flex-wrap max-sm:justify-between max-sm:gap-x-0"
						>
							<Clock
								ref={clockRef}
								clock={clock}
								serverNow={connection.serverNow}
								isBreak={isBreak}
							/>
							<div className="flex flex-wrap items-start justify-center gap-1 max-sm:contents">
								<TransportButton
									id="pomo-reset"
									testId="reset-button"
									label="Start over"
									look="quiet"
									onClick={() => press({ type: 'reset' })}
								>
									<RotateCcw className="size-5" />
								</TransportButton>
								<TransportButton
									id="pomo-back"
									testId="back-button"
									label="Back a minute"
									look="quiet"
									onClick={() => press({ type: 'nudge', deltaMs: -JUMP_MS })}
								>
									<Rewind className="size-5" />
								</TransportButton>
								<div className="flex justify-center gap-1">
									<TransportButton
										id="pomo-shorter"
										testId="shorter-button"
										label="Shorter"
										look="round"
										onClick={() => press({ type: 'stretch', deltaMs: -STRETCH_MS })}
									>
										<Minus className="size-5" />
									</TransportButton>
									<TransportButton
										id="pomo-start"
										testId="start-button"
										label={running ? 'Pause' : idle ? 'Start' : 'Resume'}
										look="play"
										onClick={() => press({ type: running ? 'pause' : 'start' })}
									>
										{running ? (
											<Pause className="size-7 fill-current" />
										) : (
											<Play className="size-7 fill-current" />
										)}
									</TransportButton>
									<TransportButton
										id="pomo-longer"
										testId="longer-button"
										label="Longer"
										look="round"
										onClick={() => press({ type: 'stretch', deltaMs: STRETCH_MS })}
									>
										<Plus className="size-5" />
									</TransportButton>
								</div>
								<TransportButton
									id="pomo-forward"
									testId="forward-button"
									label="Forward a minute"
									look="quiet"
									onClick={() => press({ type: 'nudge', deltaMs: JUMP_MS })}
								>
									<FastForward className="size-5" />
								</TransportButton>
								<TransportButton
									id="pomo-switch"
									testId="switch-button"
									label={isBreak ? 'Back to work' : 'Skip to break'}
									look="quiet"
									onClick={() => press({ type: 'skip' })}
								>
									<SkipForward className="size-5" />
								</TransportButton>
							</div>
							<p
								data-testid="last-change"
								className="text-side-muted min-h-[22px] text-sm max-sm:order-2 max-sm:w-full max-sm:text-center"
							>
								{status === 'connecting'
									? 'Joining the session…'
									: lastChange && describe(lastChange)}
							</p>
						</div>

						{isYap && (
							<p
								data-testid="yap-note"
								className={cn('text-side-text text-center', playersOrder)}
							>
								No music this break. Talk it through.
							</p>
						)}

						{showMusicBlocked && (
							<div
								data-testid="music-blocked"
								className="flex flex-col items-center gap-1 text-center max-lg:order-3"
							>
								<button
									type="button"
									data-testid="resume-music"
									onClick={() => tell(phase, 'play')}
									className="btn btn-outline rounded-full"
								>
									▶ Play the music
								</button>
								<p className="font-ui text-side-text text-xs">
									Browsers don’t let a page start audio on its own, so the soundtrack
									needs one click to begin.
								</p>
							</div>
						)}

						<section
							className={cn(
								'mx-auto flex w-full max-w-[760px] flex-col gap-4 md:flex-row md:items-start',
								playersOrder,
							)}
						>
							{PHASES.map((p) => (
								<PhaseVideo
									key={p}
									phase={p}
									large={phase === p && !isYap}
									playing={phase === p && running}
									videos={settings.videos[p]}
									index={tracks[p].index}
									startSeconds={tracks[p].startMs / 1000}
									loadKey={tracks[p].loadKey}
									onPlaylistChange={(videos) =>
										updateSettings({ videos: { ...settings.videos, [p]: videos } })
									}
									onSelectTrack={(i) => setTrack(p, i)}
									onReady={(player) => registerPlayer(p, player)}
									onState={(s) => onPlayerState(p, s)}
								/>
							))}
						</section>
					</div>

					<aside className="contents lg:sticky lg:top-6 lg:col-start-2 lg:row-span-2 lg:row-start-1 lg:flex lg:h-[calc(100dvh-3rem)] lg:min-w-0 lg:flex-col lg:gap-[26px] lg:self-start lg:overflow-y-auto lg:border-l lg:border-current/20 lg:pl-6">
						{status === 'live' && (
							<SideColumn
								clock={clock}
								members={members}
								you={connection.memberId}
								serverNow={connection.serverNow}
								call={call}
								onVote={(kind) => connection.vote(kind)}
								onLonger={() => press({ type: 'stretch', deltaMs: STRETCH_MS })}
								onSetIntention={focusIntention}
								pomoNumber={pomoNumberOf(pomos, day)}
							/>
						)}
						{settings.showLedger && (
							<Ledger pomos={pomos} day={day} today={today} onEdit={setEditing} />
						)}
					</aside>
					<footer className="font-ui text-side-muted text-center text-xs max-lg:order-last lg:col-span-2 lg:row-start-3 lg:pt-1">
						pomoduo, grown from{' '}
						<a
							href="https://emju.in/pomodance"
							className="underline underline-offset-2 max-lg:inline-block max-lg:py-3.5"
						>
							pomodance
						</a>
					</footer>
				</div>
			</div>

			{call.audio}

			{dialog === 'name' && (
				<NameDialog
					onSave={(name) => {
						updateSettings({ name })
						setNameAsked(true)
					}}
					onDismiss={() => setNameAsked(true)}
				/>
			)}

			{dialog === 'settings' && (
				<Modal testId="settings-dialog" onDismiss={() => setShowSettings(false)}>
					<h2 className="font-display text-2xl">Settings</h2>
					<SettingInput
						testId="settings-name-input"
						label="Your name"
						value={settings.name}
						onChange={(v) => updateSettings({ name: v.slice(0, 40) })}
					/>
					<div className="grid gap-3 sm:grid-cols-2">
						{PHASES.map((p) => (
							<SettingInput
								key={p}
								testId={`${p}-minutes-input`}
								label={`${MINUTES_LABEL[p]} (for everyone here)`}
								type="number"
								value={String(Math.round(clock.durations[p] / 60_000))}
								onChange={(v) =>
									press({
										type: 'durations',
										durations: {
											...clock.durations,
											[p]:
												clampMinutes(v, Math.round(clock.durations[p] / 60_000)) * 60_000,
										},
									})
								}
							/>
						))}
					</div>
					<Toggle
						testId="ledger-toggle"
						label="Show your history"
						checked={settings.showLedger}
						onChange={(v) => updateSettings({ showLedger: v })}
					/>
					<Toggle
						testId="less-motion-toggle"
						label="Less motion"
						hint="Calmer colours, and no swaying or spreading."
						checked={settings.lessMotion}
						onChange={(v) => updateSettings({ lessMotion: v })}
					/>
					<div className="modal-action">
						<button
							type="button"
							data-testid="settings-done"
							className="btn btn-primary"
							onClick={() => setShowSettings(false)}
						>
							Done
						</button>
					</div>
				</Modal>
			)}

			{dialog === 'edit' && editing && (
				<EditPomoDialog
					pomo={editing}
					otherInProgress={current !== null && current.id !== editing.id}
					focusNote={!showHistory && editing.id === askingId}
					onDismiss={() => setEditing(null)}
					onSave={(draft) => {
						setLedger((l) => saveEdit(l, editing, draft))
						setEditing(null)
					}}
					onDelete={() => {
						setLedger((l) => ({
							...l,
							pomos: l.pomos.filter((p) => p.id !== editing.id),
						}))
						setEditing(null)
					}}
				/>
			)}

			{dialog === 'switch' && confirmSwitch && (
				<Modal testId="confirm-switch-dialog" onDismiss={() => setConfirmSwitch(null)}>
					<h2 className="font-display text-2xl">
						{confirmSwitch === 'break'
							? 'End the pomo and start the break?'
							: 'End the break and get back to work?'}
					</h2>
					<p className="text-sm opacity-75">This switches the clock for everyone here.</p>
					<div className="modal-action">
						<button
							type="button"
							className="btn btn-outline"
							onClick={() => setConfirmSwitch(null)}
						>
							No, stay
						</button>
						<button
							type="button"
							data-testid="confirm-switch-yes"
							className="btn btn-primary"
							onClick={() => {
								if (phase !== confirmSwitch) press({ type: 'skip' })
								setConfirmSwitch(null)
							}}
						>
							Yes, switch
						</button>
					</div>
				</Modal>
			)}

			{dialog === 'day' && (
				<Modal testId="rollover-dialog" onDismiss={closeDayQuestion}>
					<h2 className="font-display text-2xl">It’s past 4am</h2>
					<p>
						Still working late on {dayLabel(day)}, or is this {dayLabel(today)} now?
					</p>
					<div className="modal-action">
						<button type="button" className="btn btn-outline" onClick={closeDayQuestion}>
							Still {weekday(day)}
						</button>
						<button
							type="button"
							className="btn btn-primary"
							onClick={() => setLedger((l) => switchDay(l, today))}
						>
							Switch to {weekday(today)}
						</button>
					</div>
				</Modal>
			)}
		</div>
	)
}
