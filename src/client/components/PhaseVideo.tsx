/** One phase's playlist and its YouTube player, lifted from pomodance. */
import { Play, X } from 'lucide-react'
import { useEffect, useLayoutEffect, useRef, useState } from 'react'

import type { Phase } from '../../shared/clock'
import { cn } from '../lib/format'
import { parseVideoId, trackAt, trackPos } from '../lib/settings'
import { fetchVideoTitle, loadYouTubeApi, type YTPlayer } from '../lib/youtube'

const PLAYLIST_HEADING: Record<Phase, string> = {
	work: 'Work playlist',
	break: 'Dance playlist',
}

function useVideoTitles(ids: string[]) {
	const [titles, setTitles] = useState<Record<string, string>>({})
	const key = ids.join(',')

	useEffect(() => {
		let cancelled = false
		for (const id of key ? key.split(',') : []) {
			void fetchVideoTitle(id).then((title) => {
				if (title && !cancelled) setTitles((t) => (t[id] ? t : { ...t, [id]: title }))
			})
		}
		return () => {
			cancelled = true
		}
	}, [key])

	return (id: string) => titles[id] ?? id
}

export function PhaseVideo({
	phase,
	large,
	playing,
	videos,
	index,
	startSeconds,
	loadKey,
	onPlaylistChange,
	onSelectTrack,
	onReady,
	onState,
}: {
	phase: Phase
	/** Takes most of the row, for the phase whose music plays. */
	large: boolean
	playing: boolean
	videos: string[]
	index: number
	startSeconds: number
	/** Changes whenever the track must load again, even at the same index. */
	loadKey: number
	onPlaylistChange: (videos: string[]) => void
	onSelectTrack: (index: number) => void
	onReady: (p: YTPlayer | null) => void
	onState: (state: number) => void
}) {
	const [draft, setDraft] = useState('')
	const [invalid, setInvalid] = useState(false)
	const titleOf = useVideoTitles(videos)

	const pos = trackPos(videos.length, index)
	const videoId = trackAt(videos, index)

	const add = () => {
		const id = parseVideoId(draft)
		if (!id) return setInvalid(true)
		setInvalid(false)
		setDraft('')
		onPlaylistChange([...videos, id])
	}

	const remove = (i: number) => onPlaylistChange(videos.filter((_, n) => n !== i))

	return (
		<div
			data-testid={`${phase}-video`}
			className={cn(
				'pomo-video flex min-w-0 flex-col gap-2 md:min-w-56 md:basis-0',
				large ? 'md:grow-2' : 'md:grow',
			)}
		>
			{/* YouTube's terms: at least 200 by 200 px, with nothing drawn over it */}
			<div className="aspect-video min-h-50 w-full overflow-hidden rounded-[14px] bg-black/40">
				{videoId ? (
					<VideoFrame
						videoId={videoId}
						trackKey={`${loadKey}:${index}:${videoId}`}
						startSeconds={startSeconds}
						autoplay={playing}
						onReady={onReady}
						onState={onState}
					/>
				) : (
					<p className="text-side-text p-4 text-sm">
						No videos yet. Paste a YouTube link to give this half of the timer a
						soundtrack.
					</p>
				)}
			</div>

			<details data-testid={`${phase}-playlist`} className="group text-sm">
				<summary
					id={`${phase}-playlist-toggle`}
					data-testid={`${phase}-playlist-toggle`}
					className="flex cursor-pointer list-none flex-wrap items-baseline justify-between gap-x-3 px-0.5 max-lg:min-h-11 max-lg:content-center"
				>
					<span className="text-side-muted min-w-44 flex-1 truncate">
						{PLAYLIST_HEADING[phase]}
						{videoId && ` · ${pos + 1} of ${videos.length} · ${titleOf(videoId)}`}
					</span>
					<span className="text-side-link font-medium">
						<span className="group-open:hidden">Change the music</span>
						<span className="hidden group-open:inline">Done</span>
					</span>
				</summary>
				<div className="bg-side-pop mt-2 flex flex-col gap-2 rounded-[14px] p-3">
					<ol className="flex flex-col">
						{videos.map((id, i) => (
							<li
								key={`${id}-${i}`}
								className={cn(
									'flex items-center rounded-[7px]',
									i === pos && 'bg-side-link/25',
								)}
							>
								<button
									type="button"
									id={`${phase}-playlist-play-${i}`}
									data-testid={`${phase}-playlist-play-${i}`}
									aria-label={`Play this one next: ${titleOf(id)}`}
									aria-current={i === pos}
									onClick={() => onSelectTrack(i)}
									className="flex min-h-[35px] min-w-0 cursor-pointer max-lg:min-h-11 flex-1 items-center gap-2 px-2 text-left"
								>
									<Play
										className={cn(
											'size-3 shrink-0 fill-current',
											i !== pos && 'opacity-35',
										)}
									/>
									<span className="truncate">{titleOf(id)}</span>
								</button>
								<button
									type="button"
									id={`${phase}-playlist-remove-${i}`}
									data-testid={`${phase}-playlist-remove-${i}`}
									aria-label={`Remove: ${titleOf(id)}`}
									onClick={() => remove(i)}
									className="text-side-muted hover:text-side-strong grid size-[35px] shrink-0 cursor-pointer place-items-center max-lg:size-11"
								>
									<X className="size-4" />
								</button>
							</li>
						))}
					</ol>
					<form
						className="flex gap-2"
						onSubmit={(e) => {
							e.preventDefault()
							add()
						}}
					>
						<input
							id={`${phase}-playlist-input`}
							data-testid={`${phase}-playlist-input`}
							aria-label={`Add a YouTube link to the ${PLAYLIST_HEADING[phase].toLowerCase()}`}
							value={draft}
							placeholder="Paste a YouTube link"
							onChange={(e) => {
								setDraft(e.target.value)
								setInvalid(false)
							}}
							className="border-side-outline placeholder:text-side-muted min-h-[38px] min-w-0 flex-1 rounded-[7px] border px-2.5 max-lg:min-h-11 max-lg:text-base"
						/>
						<button
							type="submit"
							id={`${phase}-playlist-add`}
							data-testid={`${phase}-playlist-add`}
							className="border-side-outline cursor-pointer rounded-[7px] border px-3 font-medium max-lg:min-w-11"
						>
							Add
						</button>
					</form>
					{invalid && (
						<p role="alert" className="text-xs">
							That doesn’t look like a YouTube link.
						</p>
					)}
					<p className="text-side-muted text-xs">
						Each switch picks up where this playlist left off, then rolls on to the next
						track.
					</p>
				</div>
			</details>
		</div>
	)
}

function VideoFrame({
	videoId,
	trackKey,
	startSeconds,
	autoplay,
	onReady,
	onState,
}: {
	videoId: string
	trackKey: string
	startSeconds: number
	autoplay: boolean
	onReady: (p: YTPlayer | null) => void
	onState: (state: number) => void
}) {
	const mount = useRef<HTMLDivElement>(null)
	const [player, setPlayer] = useState<YTPlayer | null>(null)
	const loaded = useRef<string | null>(null)

	const latest = useRef({ videoId, trackKey, startSeconds, autoplay, onReady, onState })
	useLayoutEffect(() => {
		latest.current = { videoId, trackKey, startSeconds, autoplay, onReady, onState }
	})

	// One player per phase for the life of the page; tracks are swapped into it
	// below, because tearing the iframe down between songs loses the API handle.
	useEffect(() => {
		if (!mount.current) return
		const { videoId: id, startSeconds: at, trackKey: key } = latest.current
		let created: YTPlayer | null = null
		let cancelled = false
		const host = document.createElement('div')
		mount.current.replaceChildren(host)
		loaded.current = key
		void loadYouTubeApi().then((YT) => {
			if (cancelled) return
			created = new YT.Player(host, {
				videoId: id,
				playerVars: { rel: 0, playsinline: 1, start: Math.floor(at) },
				events: {
					onReady: () => {
						setPlayer(created)
						latest.current.onReady(created)
					},
					onStateChange: (e) => latest.current.onState(e.data),
				},
			})
		})
		return () => {
			cancelled = true
			loaded.current = null
			setPlayer(null)
			latest.current.onReady(null)
			created?.destroy()
		}
	}, [])

	useEffect(() => {
		if (!player || loaded.current === trackKey) return
		loaded.current = trackKey
		const { videoId: id, startSeconds: at, autoplay: play } = latest.current
		if (!id) return
		const request = { videoId: id, startSeconds: Math.floor(at) }
		if (play) player.loadVideoById(request)
		else player.cueVideoById(request)
	}, [trackKey, player])

	return <div ref={mount} className="h-full w-full [&>iframe]:h-full [&>iframe]:w-full" />
}
