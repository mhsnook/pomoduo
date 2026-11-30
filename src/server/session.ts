import { definePartyCollection, isPartyDbRequest, PartyDbServer } from 'party-db/server'
import type { Connection, ConnectionContext } from 'partyserver'
import type { ZodType } from 'zod'

import {
	CLOCK_ROW_ID,
	clockRowSchema,
	commandRequestSchema,
	type CommandResponse,
	MEMBER_COOKIE,
	type Member,
	memberSchema,
	memberUpdateSchema,
	trackSchema,
	voiceSchema,
	voteSchema,
} from '../shared/schema'
import {
	handle,
	type Outcome,
	type SessionEventServer,
	type SessionStateServer,
} from '../shared/session'
import { FIRST_KIND, freshTally } from '../shared/vote'

type SocketState = { memberId: string | null }

/** Storage key: when the last device left, while nobody has come back. */
const EMPTY_SINCE = 'emptySince'

/** Parses a member row out of SQLite, where booleans are integers and the mic is JSON. */
const parseMember = (raw: Record<string, unknown>): Member =>
	memberSchema.parse({
		...raw,
		here: Boolean(raw.here),
		onCall: Boolean(raw.onCall),
		listening: Boolean(raw.listening),
		muted: Boolean(raw.muted),
		mic: raw.mic ? JSON.parse(String(raw.mic)) : null,
	})

const memberIdOf = (request: Request) => {
	const cookie = request.headers.get('cookie') ?? ''
	const match = new RegExp(`(?:^|;\\s*)${MEMBER_COOKIE}=([\\w-]{1,64})`).exec(cookie)
	return match?.[1] ?? null
}

/**
 * One session: the shared clock, its members, and the video lengths its
 * members have learned.
 *
 * Members read all three through party-db, and change them only through this
 * room's own endpoints, never party-db's write path:
 *
 * - `POST .../command` changes the clock. The room applies commands in arrival
 *   order and commits the resulting row, which party-db fans out to everyone.
 * - `POST .../member` sets a member's name and intention.
 * - `POST .../vote` sets a member's pick for the break vote.
 * - `POST .../voice` sets a member's place on the call and where their mic is.
 * - `POST .../track` records a video's length, the first time anyone learns it.
 * - `GET .../time` answers with server time, for a device's first sync.
 *
 * What a request, a socket or the alarm does to the rows is decided in
 * `src/shared/session.ts`. The room reads its rows, hands them over with what
 * happened, and stores what comes back.
 */
export class Session extends PartyDbServer<Env> {
	collections = [
		definePartyCollection({ name: 'clock', key: 'id', schema: clockRowSchema }),
		definePartyCollection({ name: 'members', key: 'id', schema: memberSchema }),
		definePartyCollection({ name: 'tracks', key: 'id', schema: trackSchema }),
	]

	/** Every change runs one at a time, so each reads what the last one wrote. */
	private queue: Promise<unknown> = Promise.resolve()

	async onStart() {
		const sql = this.ctx.storage.sql
		sql.exec(`CREATE TABLE IF NOT EXISTS clock (
			id TEXT PRIMARY KEY,
			phase TEXT NOT NULL,
			endsAt REAL,
			remainingMs REAL NOT NULL,
			durations TEXT NOT NULL,
			playlist TEXT NOT NULL,
			revision INTEGER NOT NULL,
			actor TEXT NOT NULL,
			stampedAt REAL NOT NULL,
			command TEXT NOT NULL,
			deltaMs REAL NOT NULL,
			commandId TEXT
		)`)
		sql.exec(`CREATE TABLE IF NOT EXISTS members (
			id TEXT PRIMARY KEY,
			name TEXT NOT NULL,
			intention TEXT NOT NULL,
			here INTEGER NOT NULL,
			seenAt REAL NOT NULL
		)`)
		sql.exec(`CREATE TABLE IF NOT EXISTS tracks (
			id TEXT PRIMARY KEY,
			durationMs REAL NOT NULL
		)`)
		// columns added after the tables first shipped
		this.addColumns('clock', {
			breakKind: `TEXT NOT NULL DEFAULT '${FIRST_KIND}'`,
			tally: `TEXT NOT NULL DEFAULT '${JSON.stringify(freshTally())}'`,
			callOpen: 'INTEGER NOT NULL DEFAULT 1',
		})
		this.addColumns('members', {
			vote: 'TEXT',
			onCall: 'INTEGER NOT NULL DEFAULT 0',
			listening: 'INTEGER NOT NULL DEFAULT 0',
			muted: 'INTEGER NOT NULL DEFAULT 0',
			mic: 'TEXT',
		})
		return super.onStart()
	}

	private addColumns(table: string, columns: Record<string, string>) {
		const sql = this.ctx.storage.sql
		const have = new Set(
			sql
				.exec(`PRAGMA table_info(${table})`)
				.toArray()
				.map((c) => c.name),
		)
		for (const [column, definition] of Object.entries(columns))
			if (!have.has(column))
				sql.exec(`ALTER TABLE ${table} ADD COLUMN ${column} ${definition}`)
	}

	async onConnect(conn: Connection, ctx: ConnectionContext) {
		const memberId = isPartyDbRequest(ctx.request) ? memberIdOf(ctx.request) : null
		conn.setState({ memberId } satisfies SocketState)
		await super.onConnect(conn, ctx)
		await this.run({ type: 'open', memberId })
	}

	async onClose(conn: Connection) {
		const { memberId } = (conn.state ?? { memberId: null }) as SocketState
		await this.run({ type: 'close', memberId }, conn.id)
	}

	async onRequest(req: Request): Promise<Response> {
		if (isPartyDbRequest(req)) {
			if (req.method === 'POST')
				return Response.json(
					{ error: 'This room only changes through its own endpoints.' },
					{ status: 403 },
				)
			return super.onRequest(req)
		}
		const action = new URL(req.url).pathname.split('/').at(-1)
		if (req.method === 'GET' && action === 'time') {
			return Response.json({ serverAt: Date.now() })
		}
		if (req.method === 'POST' && action === 'command') {
			const parsed = commandRequestSchema.safeParse(await req.json().catch(() => null))
			if (!parsed.success)
				return Response.json({ error: parsed.error.message }, { status: 400 })
			const { now, outcome } = await this.run({ type: 'command', request: parsed.data })
			return Response.json({ serverAt: now, row: outcome.row } satisfies CommandResponse)
		}
		if (req.method === 'POST' && action === 'member')
			return this.accept(req, memberUpdateSchema, (request) => ({
				type: 'member',
				request,
			}))
		if (req.method === 'POST' && action === 'vote')
			return this.accept(req, voteSchema, (request) => ({ type: 'vote', request }))
		if (req.method === 'POST' && action === 'voice')
			return this.accept(req, voiceSchema, (request) => ({ type: 'voice', request }))
		if (req.method === 'POST' && action === 'track')
			return this.accept(req, trackSchema, (request) => ({ type: 'track', request }))
		return new Response('Not found', { status: 404 })
	}

	/** Reads one write from a member, checks it, and queues it behind the others. */
	private async accept<T>(
		req: Request,
		schema: ZodType<T>,
		event: (request: T) => SessionEventServer,
	) {
		const parsed = schema.safeParse(await req.json().catch(() => null))
		if (!parsed.success)
			return Response.json({ error: parsed.error.message }, { status: 400 })
		await this.run(event(parsed.data))
		return new Response(null, { status: 204 })
	}

	async onAlarm() {
		await this.run({ type: 'alarm' })
	}

	private serially<T>(task: () => Promise<T>): Promise<T> {
		const next = this.queue.then(task, task)
		this.queue = next.catch(() => undefined)
		return next
	}

	/**
	 * Hands one event to the session's rules, in turn behind the others, and
	 * stores what they decide: the rows, when the session went empty, and the
	 * alarm.
	 */
	private run(
		event: SessionEventServer,
		closingId?: string,
	): Promise<{ now: number; outcome: Outcome }> {
		return this.serially(async () => {
			const now = Date.now()
			const state = await this.read(event, closingId)
			const outcome = handle(state, event, now)
			if (outcome.writes.length > 0) await this.commit(outcome.writes)
			if (outcome.emptySince !== state.emptySince) {
				if (outcome.emptySince === null) await this.ctx.storage.delete(EMPTY_SINCE)
				else await this.ctx.storage.put(EMPTY_SINCE, outcome.emptySince)
			}
			if (outcome.alarmAt === null) await this.ctx.storage.deleteAlarm()
			else await this.ctx.storage.setAlarm(outcome.alarmAt)
			return { now, outcome }
		})
	}

	/** What the event can depend on, leaving out a socket that is closing right now. */
	private async read(
		event: SessionEventServer,
		closingId?: string,
	): Promise<SessionStateServer> {
		const sql = this.ctx.storage.sql
		const [raw] = sql.exec('SELECT * FROM clock WHERE id = ?', CLOCK_ROW_ID).toArray()
		const clock = raw
			? clockRowSchema.parse({
					...raw,
					durations: JSON.parse(String(raw.durations)),
					playlist: JSON.parse(String(raw.playlist)),
					tally: JSON.parse(String(raw.tally)),
					callOpen: Boolean(raw.callOpen),
				})
			: null
		return {
			clock,
			members: sql.exec('SELECT * FROM members').toArray().map(parseMember),
			tracks:
				event.type === 'track'
					? sql
							.exec('SELECT * FROM tracks WHERE id = ?', event.request.id)
							.toArray()
							.map((row) => trackSchema.parse(row))
					: [],
			emptySince: (await this.ctx.storage.get<number>(EMPTY_SINCE)) ?? null,
			sockets: [...this.getConnections<SocketState>()]
				.filter((c) => c.id !== closingId)
				.map((c) => c.state?.memberId ?? null),
		}
	}
}
