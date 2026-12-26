# Prototypes

The destination is the tree plus a rough prototype. These are the questions
that close by building something and reacting to it. Each names the rule it
tests, so a prototype that disagrees with the tree sends us back to the rule,
not quietly around it.

### A shared clock in two browsers

Build the smallest session: one party-db room, one clock row, start, pause,
nudge, and skip as commands stamped by the Durable Object, and two browsers
that show the same clock and seek the same work video. No voice, no chat, no
identity beyond a name typed in.

Tests: [The clock](rules.md#the-clock), [Keeping clocks in step](rules.md#keeping-clocks-in-step),
and [Realtime layer](architecture.md#realtime-layer).

Question: does the clock feel shared, and does the video stay with it when
someone nudges? What did the model in the tree get wrong?

Asset: `prototypes/shared-clock.html` on the `prototype/shared-clock` branch.
One file, double-click to open. Two simulated devices with adjustable wall
clocks, timer hiccups, and network delay, a simulated Durable Object between
them, real time, and eight guided walkthroughs. The pure module inside it,
`PomoClock`, is the part worth lifting.

Version 1 surfaced these, and each is now a rule:

- A wall clock that moved after joining left a stale offset. The laptop read
  3.5 s wrong, a pause hid it, and the next break counted down from 23.5 s.
  See [Keeping clocks in step](rules.md#keeping-clocks-in-step).
- The video followed the time into the phase, so every phase restarted the
  song. See [Playlists keep their place](rules.md#playlists-keep-their-place).
- Nobody had said who flips the phase. The DO does, and so does each device,
  from the same end time.

Version 2 surfaced these, and each is now a rule:

- The presser waited a full round trip to see their own press. Now the
  presser applies it at once. See [Keeping clocks in step](rules.md#keeping-clocks-in-step).
- Re-syncing videos on every change would make a video jump twice for one
  press. Now a video moves once per command and is never corrected. See
  [A video moves once per command](rules.md#a-video-moves-once-per-command).

Version 3, checked in headless Chrome: every device reaches zero within
0.05 s of the DO in every walkthrough, and that is the page's own tick.
Double-pressing −10s on a 1.5 s link shows at once, jumps each video once
per press, and settles by 0.00 s. A skip that reaches the phone 1.5 s late
starts its break at 18.5 s.

After version 3, Em asked that +10s with less than ten seconds left start the
next phase fresh instead of a few seconds in. It now works like a skip. See
the walkthrough "+10s near the end".

A display cap at the phase length was considered and dropped. Pomodance's
"longer" button makes a phase legitimately longer than its length.

Closed on 2026-09-14. Em accepted the brief flicker when two people's presses
cross. The real transport was out of reach for a one-file prototype, and it
is the next question: [A shared clock over the real transport](#open-a-shared-clock-over-the-real-transport).

Blocked by: nothing.

### The December 2026 demo

A click-through of the whole app in thirteen beats: one line and start, the
playlists, the invite, the vote, a yap break with the call, the "How'd it
go?" card, a dance break, the week view, and the average view, each at desktop
and phone width.

Asset: `prototypes/demo-2026-12.html`, the demo’s source, kept on main even
though `prototypes/` is otherwise ignored. It does not run
outside the design tool; read it for wording, sizes, colours and the averaging
code.

Tests: [The review](rules.md#the-review), the
[break vote](rules.md#the-break-vote-and-its-bank)'s wording, and the
[ledger](user-stories.md#ledger-in-a-duo) as something you look back on.

The demo is the reference for look, wording and flow, with these exceptions.

Deliberate, and the app follows:

- The card in the main column, open for the whole break, answers saved on the
  press.
- The week view: a column per day, Monday to Sunday, a block per pomo, height
  for time worked, colour for how on task, outlines for not answered.
- The average view: the last six complete weeks minus the most unusual one,
  lined up by weekday and place in the day, paler where fewer weeks got that
  far.
- The vote heading "Vote for the next break", with the standing, your own
  pick, one reason, and banked votes on the button.
- The clock shrinking in a break, and each phase's colour spreading out from
  it.
- Two playlists, work and dance, each with a paste box.
- A single column on a phone.

Accidents of being a demo, and the app does not follow:

- The caption bar, the Next button, the pointer and fingertip, the automatic
  scrolling, and the clock sweeping to zero.
- The sample weeks, people, tasks and track names. A new person starts with
  an empty week.
- The drawn record player and chatting tomatoes. They stand in for the video.
- "Today" always being a Friday. Days follow the ledger's 4am rollover.
- The playlists drawn over the player, and the video hidden once friends
  join. YouTube's terms forbid covering the player and need 200 by 200 px, so
  the playlists go beside or below it and the video stays on a phone.
- No note field. The app's notes stay, reachable from the card.

Decided where the demo and the tree disagreed:

- The phone layout is in scope. Calls and background sound on iPhones stay
  out. See [Browsers](architecture.md#browsers).
- The ledger stays on one device for now, so a phone and a laptop show
  different weeks until the [general room](architecture.md#the-general-room).
- The screen says "History" and "task", as the demo does. The code, the docs
  and this tree say ledger and intention.
- Start over, back a minute, forward a minute and skip all stay, set quieter
  than play. The demo drops them.
- The font stays Atkinson Hyperlegible.
- A pomo that was not answered counts towards how often that pomo happened in
  the average, and not towards its colour.

States the demo has no screen for, and what the app shows:

- A new person: an empty week, and an average that says it needs a complete
  week.
- Fewer than four complete weeks: the average leaves none out and says how
  many it has.
- No connection: the card and the ledger views work as usual. The rest
  follows [Losing the connection](rules.md#losing-the-connection).
- Pomos filed before the answers existed: outlines, the same as not answered.

### Open: A shared clock over the real transport

The first build of the real app, in this repo: one Worker, one session
Durable Object running party-db, and the prototype's clock module lifted into
`src/shared/clock.ts`. Sessions open by link, share one clock, and play the
pomodance playlists. Clock commands go to the room's own endpoint, which
applies them and commits the clock row with party-db's `commit()`. The
presser's prediction is local state, not a party-db optimistic write, because
a whole-row write would lose crossing presses.

Not in this build: voice, identity, the general room, the break vote, chat.
The ledger stays on the device as in pomodance until the general room exists.

Tests: every rule under [The clock](rules.md#the-clock), over a real socket.

Question: does the model from the prototype hold on real devices and real
networks, and what does the app's skeleton want to look like?

Built on 2026-09-14. [docs/architecture.md](../docs/architecture.md) says how
it works. Checked in local dev, with two and then three separate headless
Chrome profiles on one machine:

- Every press showed on both members with the same clock and the same byline.
- Both members flipped from work to break within 0 ms of each other, and a
  member who joined mid-break flipped back to work within 7 ms of the others.
- Each member got their own review dialog and ledger entry.

Found while building:

- Clients could write the room's tables directly through party-db, which
  would bypass `apply`. The room now refuses party-db's write path.
- Two devices learning the same video's length at once collided. Lengths now
  go through the room, one at a time.
- A device a few milliseconds behind server time showed 01:06 at the top of a
  65 second phase. The clock face now ignores the same 100 ms the offset
  correction tolerates.
- Pressing play or pause inside a YouTube video no longer drives the clock, as
  it did in pomodance. In a session it would stop everyone's clock by accident.

Em tried it with two browsers on 2026-09-14 and found:

- The jumps were 10 seconds; they are a minute, as in pomodance.
- Nowhere showed who else was in the session. Members now show with their
  name, their intention, and whether they are here, which is
  [What you see of your friend](user-stories.md#what-you-see-of-your-friend).
- A member who joined mid-work got no review when someone skipped, because
  joining never opened a pomo. It does now.
- The ledger counted a pomo from start to end, pauses and all. It now counts
  the time the clock ran.
- Pressing play or pause on the video did nothing to the clock. It drives the
  clock again, and playing the other phase's video asks to switch.
- One video was far ahead of the other on joining. Two causes, both fixed:
  a jump back into a phase that had ended early cued the video as if that
  phase had run its full length; and a device could cue its first video before
  the track lengths had arrived. A device now waits for them, and puts both
  playlists in place on joining.
- Rooms nobody was in kept rolling over forever: one test room flipped
  phases 905 times. A session now ends a full work phase plus a break after
  the last member leaves, as [Session lifecycle](user-stories.md#session-lifecycle)
  says.

Still open: real devices on real networks. That needs the Worker deployed
and a real session with a friend, which is Em's step.

Blocked by: nothing.

### Open: User-owned tables, built

Build cookbook 05 in the party-db repo: an `owner` column, authorize stamps
it on write, the DO filters snapshot and fan-out per socket. Prove it with a
pomos collection and two users in one room who each see only their own rows.

Tests: [User-owned tables in party-db](architecture.md#user-owned-tables-in-party-db).

Question: what is the smallest change to party-db that makes this true, and
what does it cost the transparent and RDBMS modes that exist today?

Built on 2026-09-15 on party-db's `user-owned-tables` branch, open as a pull
request there and not merged or published yet. A collection declares `ownerColumn`, the uid is `claims.sub` from
the existing `auth` hook, writes are stamped and checked, and the snapshot,
backlog, and fan-out carry only a socket's own rows. A room with no access
declarations behaves exactly as before. 239 unit and 57 integration tests
pass; Postgres ran untested for lack of a database.

Waiting on Em to confirm four choices the build made: the uid comes from
`claims.sub`; composed hosts need a new `broadcastTo` option; an owner delete
is routed by the stored row; the old unenforced-access warning is gone. One
gap it found: a socket keeps the uid it connected with, so logging in needs a
reconnect.

Blocked by: nothing. Lives in the party-db repo.

### Open: A yap break end to end

Two browsers in a session, the clock runs work then break, the vote picks
yap, the call opens on the Cloudflare Realtime SFU, and "3, 2, 1, beep" cuts
it. Held chat delivers when the call opens.

Tests: [Voice](rules.md#voice), [Chat](rules.md#chat),
[The break vote](rules.md#the-break-vote-and-its-decay), and
[Voice transport](architecture.md#voice-transport).

Question: does the moment at the end of a break land?

The voice half was built on 2026-09-15, up to the point where it needs a real
Cloudflare Realtime app, which is Em's to make. Chat is not built. What the
build settled:

- Whether the call is open is a column of the clock row, so it changes only
  through `apply`, like the break kind. Every rule about when the call opens
  and closes then falls out of the phase changes that already exist, on the
  room and on every device at once, and the cut lands exactly when the phase
  flips rather than a round trip later.
- "Every present member is on it with their mic live" cannot be the whole
  truth on the web, because the first mic prompt needs a click. What it means
  in practice is every member whose browser has already allowed the mic, which
  the page can ask about without prompting. See [Voice](rules.md#voice).
- The call a session starts with is an invitation, not an answered call, so it
  waits for a click even from a browser that allows the mic. Otherwise a mic
  would go live while its owner was working.
- Whether a member is muted is theirs, not the call's. A first version cleared
  it whenever the call opened, which would have quietly unmuted someone who had
  muted themselves a break earlier.
- A call that cannot reach the SFU looks exactly like one that can, because
  partytracks retries quietly and its `sessionError$` never fires. The page
  watches the peer connection instead, and says so when the mic has not got
  through.

This question used to ask a second thing: whether the SFU mute trick holds up
on a phone. partytracks keeps a muted track alive by pushing an inaudible
oscillator, which comes from an AudioContext, and iOS suspends an AudioContext
in a backgrounded tab — so a mute that outlasted the SFU's thirty second
collector was the sharp risk. [Browsers](architecture.md#browsers) put Safari
and iOS out of scope on 2026-09-15, and that half of the question went with
them.

Checked in local dev with two headless Chrome profiles: a yap break opened the
call on both, each saw the other pick up, the count ran 3, 2, 1 in step with
the clock face, and work closed the call and cleared both mics. The Realtime
app exists as of 2026-09-15, but nobody has heard audio come out of this yet.

Blocked by: nothing. What is left is two people and a yap break.
