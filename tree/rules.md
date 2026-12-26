# Rules of a session

What a session does on its own, once people are in it. Written in terms of
concepts, never the current word for them: see the word pairs at the end.

## The clock

One shared clock per session. It has a phase (work or break), and either an
end time (running) or a remaining time (stopped), exactly as pomodance models
its timer. It also holds each playlist's place. The commands (start, pause, nudge, scrub, skip) are shared; each
member's device follows them on its own, and every member's clock finishes at
the same moment.

### Commands are relative or fresh

Every clock command is one of two kinds:

- **Relative**: jump ±1 minute, pause, resume. It acts on wherever the clock is.
- **Fresh**: skip to the next phase, or a forward jump that would run past
  the end of this one. It starts the next phase from the top.

A jump back past the start of a phase carries into the previous phase, and
that phase comes back as it was: its playlist, and for a yap break, the call.
This is intended.

The goal is that every member's timer finishes a phase at the same moment,
because that is when the call opens or closes. Videos may drift a little
between members, and that is fine.

### Keeping clocks in step

The presser's device applies a command the moment it is pressed. The command
then goes to the session's Durable Object, which applies it when it arrives,
stamps it with server time and the member who sent it, and sends the result
to everyone. The DO also flips the phase itself when the end time passes,
chaining the next end time from the exact old end.

Only the timer settles. When the DO's answer comes back, the presser's timer
takes the DO's end time. For a jump inside the phase that changes nothing,
because such a jump moves the end time by the same amount whenever it is
applied. For a pause, resume, or fresh command it moves the timer by about
the one-way network delay. While
more of the presser's commands are still on the way, the timer keeps showing
the presser's own prediction, and it settles once when the last is answered.
Everyone else's timer reads the DO's end time as soon as the command reaches
them, so a skip that arrives 300 ms late starts the break at 24.7 seconds
instead of 25.

If someone else's command lands between your press and its answer, your
timer shows their change without yours for a moment, then both. This only
happens when two people press within one round trip of each other.

A device never reads its own wall clock for the session. It counts with its
steady timer (`performance.now()` in a browser), which does not jump when the
device corrects its wall clock, and keeps an offset to server time:

- Joining measures the offset from one round trip.
- Every message from the DO carries server time. A reply to something the
  device sent is a fresh round trip. Any other message can only show that the
  device has fallen behind, because the DO stamped it before it arrived.
- The offset moves only when it is more than 100 ms off. That should be rare:
  a tab that was suspended, or a network path slower one way than the other.
- There is no ping. The session's own messages are enough.

Each device also flips its own phase when its own timer reaches zero, without
waiting for the DO. Because both chain from the same end time, they land on
the same next phase.

### Playlists keep their place

Each playlist carries on from where it stopped, across pomos, as in
pomodance. The clock holds each playlist's place: for the current phase,
where it stood when the phase began; for the other phase, where it stopped.
A device's video belongs at the current playlist's place plus the time into
the phase. A skip, or a forward jump past the end, leaves this playlist at
the place it reached and starts the next one at its place. A jump back past
the start carries into the previous phase and rewinds that playlist with the
clock, as pomodance's scrub does.

### A video moves once per command

Each device applies each command to its own video exactly once: the presser
at the press, everyone else when the command reaches them. A jump moves the
video by the jump. Pause and resume stop and start it. A command or rollover
that changes the phase starts the new phase's playlist at its shared place,
at the point the clock has reached. Joining starts the video where the clock
is.

A click on the video is a command too. Pausing or playing the current
phase's video pauses or starts the clock for everyone, as in pomodance.
Playing the other phase's video asks to switch to that phase. A player's own
state changes count as clicks only when they go against what the page last
told that player, so the page's own play and pause never loop back into
commands.

Nothing corrects a video afterwards. A video that started late, fell behind
while buffering, or paused a few hundred milliseconds before the clock did
stays where it is. It lines up again when the next phase starts. Calls
already carry a few hundred milliseconds of delay, so tighter sync would not
be heard, and a video that jumps twice for one press is worse than one that
is a little off.

### Who controls the clock

Any member can start, pause, nudge, scrub, or skip. Every change is broadcast
with who did it, so a nudge reads as "Em pushed the clock forward a minute".
There is no host. Pomoduo is peers.

### Losing the connection

A device that loses its connection to the session turns off the controls
that need it: the clock's, the vote, and the call. Everything that belongs
to the device alone keeps working: its ledger, its settings, and its
playlists.

The video keeps playing where it was, and the person can pause it. That
pause stays on their device and is not a command. A press that was on its
way when the connection went may never be answered, and the device does not
wait for it.

When the connection comes back, the device takes the room's clock as if it
were joining, and puts both playlists where that clock says. A video the
person paused while offline does not start again by itself: the page asks
whether to play it.

A device has a say over what it does, which is whether it plays sound and
whether its mic is on. What plays, and when, is the room's, and a device
coming back takes what the room has.

## Break types

Every break is one of two kinds:

- **dance**: the break playlist plays. This is the pomodance break.
- **yap**: no music, and every member's mic comes back on.

Dance is the default. Each pomo, each member holds the default or picks the
other one. When the pomo ends, the vote picks the kind, and the break runs
that way. You can always mute yourself in a yap break; nobody is obliged to
yap. Until voice exists, a yap break is a break with no music.

### The break vote and its bank

Em replaced the decay-factor weights with a bank on 2026-09-15. It needs
almost no weighting and still hears everyone, eventually. It does not have to
be the fairest vote possible. Silence counted as a dance vote until later that
day. Counting it as a vote at all was the mistake: a member who said nothing
cancelled out a member who had picked. A vote is a vote now, and silence is
silence. What leans yap in company is the room nobody voted in at all: two
people who say nothing about the break are there for each other, and a person
alone has nobody to talk to. Picks cleared every pomo until 2026-09-24, when
they were made to stand: a duo that yaps every break should not have to say so
every pomo. That is also why a room of one holds no vote — a pick left over
from company would otherwise leave someone alone on a call with nobody, with no
panel to take it back.

- Each member who is here may cast one vote. Saying nothing is not a vote: it
  neither helps a kind nor stands in another member's way, and it banks
  nothing.
- A room where nobody voted, and where neither kind has a bank, gets a yap.
  Two people who say nothing about the break are there for each other.
- Each kind has a bank. A kind's total is its votes plus its bank. The higher
  total wins. On a tie, the kind that lost last time wins, and dance wins the
  very first tie.
- The winner spends its bank: it goes back to 0. The loser banks the votes it
  just cast, so a side that keeps losing keeps adding to its bank.
- A pick stands. It carries from one pomo to the next until the member changes
  it or takes it back, because what you wanted last break is the best guess at
  what you want this one.
- A room of one holds no vote: its break is a dance whatever its member picked
  in company, the banks keep, and the pick waits for company to count again.
  Nobody sees the vote while they are alone.
- The vote is taken when work ends by running out, by a skip, or by a jump
  past the end. A jump back into the last break returns to it without a vote.
- The banks reset when a session ends.
- Everyone can see each kind's votes and bank, and which kind would win now.

What that does, with the same picks every pomo:

| Room                 | Result                                    |
| -------------------- | ----------------------------------------- |
| Unanimous            | Always the same kind                      |
| Nobody votes         | Yap every time                            |
| Anybody, alone       | Dance every time, and no vote is shown    |
| One votes, one quiet | The kind that was voted for, every time   |
| Two people, one each | Dance, yap, dance, yap                    |
| Three people, 2-1    | The one gets their way every other break  |
| Five people, 4-1     | The one gets their way every fourth break |

## Chat

A session has a text chat. Chat is live whenever the phase is break, of either
kind, and whenever the call is open. During work with the call closed, a
message you send is held: the sender sees it as held, and it delivers the
moment the phase turns to break or the call opens, however that happened. A
held message can be edited or withdrawn until it delivers. Voice is the
override for anything urgent, so chat has none.

## Voice

A session has one call, and the call is open or closed. Whether the call is
open is separate from each member's mute: a member can mute themselves at any
time, and mute says nothing about the call. It works like a phone call: you
can pick it up and you can hang up, and picking it back up is allowed.

When the call opens:

- A session starts with the call open. An invite rings a friend into it.
- A yap break opens the call. Every present member is on it with their mic
  live, unless they mute or hang up.
- A knock opens the call mid-work for the members who accepted.

Three things decide whether a member's mic is live, and none of them moves the
others. The browser has given the page the mic, or it has not. The member is
muted, or they are not. The call is open, or it is closed.

The first of those has to start with a click, because no browser hands a page
the mic without one; after that the browser remembers, and a break's call opens
every mic it has already allowed. The call a session starts with waits for a
click too: it is an invitation rather than a call anyone is on, so nobody's mic
goes live while they are working.

A member's mute is theirs. It carries from one call to the next, and opening or
closing a call never moves it. Hanging up is the exception that belongs to one
call: it takes you off that one, and the next one starts without it.

When the call closes:

- Starting work closes the call for everyone.
- A dance break leaves the call closed. The music is the point. A member can
  knock during a dance break the same as during work.
- A call opened by a knock stays open until everyone on it hangs up or the
  work phase ends.

The end of a break is a moment. The clock counts "3, 2, 1", beeps, the call
cuts, and the work playlist starts. The end of work is the mirror: the clock
beeps, the break kind is announced, held chat delivers, and for a yap break
the call opens.

### Opening voice mid-work: the knock

To talk something through mid-work, you knock. Your friend sees a quiet
indicator and no sound. They accept, and both mics open; or they ignore it,
and nothing happens. Unmuting alone is not enough to be heard during work.
An unanswered knock has no timeout rule yet; if one is needed later it folds
into held chat.

## The review

When work ends, a card asks "How'd it go?" where the intention box sat. It
replaces the review dialog. It asks three things: did you finish, did you stay
on task (barely, mostly, fully), and what is next.

- The card stays open for the whole break, beside the call or the dance
  floor, and never blocks the page. Ignoring it is an answer: the pomo files
  as not answered and can be answered later from the ledger.
- An answer saves on the press. There is no submit, and a press can be
  changed for as long as the card or the ledger shows it.
- A pomo counts as reviewed once either question is answered.
- "Still going" carries the intention into the next pomo. "Finished" clears
  it, unless a different one is already typed.
- The next intention is drafted on the device during the break and becomes
  the member's intention when work starts, not before. Until then friends
  keep seeing the intention of the pomo that just ended.
- A jump back into work after answering reopens that same pomo and clears its
  answers. It never starts a second one.
- A pomo under a minute is dropped, and no card shows for it.
- The note stays, reachable from the card.

Both answers are the member's own. They live in the ledger and never reach
the session room. See
[What you see of your friend](user-stories.md#what-you-see-of-your-friend).

### Promises

Plain sentences that must hold however the review, the ledger views and the
layout are built.

1. A friend sees your intention and nothing else about your pomo: never an
   answer, a note, or a next intention you have not started work on.
2. The card never stands between a member and the clock, the call or the
   vote.
3. Every pomo that ran a minute or more is in the ledger exactly once. Going
   back into work reopens it, and never makes a second.
4. Nothing is lost by ignoring the card. Any answer can be given or changed
   later from the ledger.
5. A pomo filed before the answers existed reads as not answered. No view
   guesses an answer or colours a pomo as if it had one.
6. The ledger views and the card work with no connection, because everything
   they read is on the device.
7. An average says how many weeks are in it and which week it left out.
8. Nothing a person needs is only in a hover.
9. The video is never covered and never smaller than 200 by 200 px.
10. Solo keeps working: every one of these holds in a room of one.

## Word pairs

The concepts above have current words, and the words are skinnable:

| Concept                      | Default word |
| ---------------------------- | ------------ |
| The work phase               | work         |
| The break kind with mics on  | yap          |
| The break kind with music on | dance        |

Swapping a pair is an easter egg, not a setting page. Not yet specified: see
the readme.
