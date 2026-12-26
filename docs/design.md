# Design

What pomoduo is meant to do, where that is settled, and the promises every
build is held to. [`state-machines.md`](state-machines.md) and
[`architecture.md`](architecture.md) say how the code does it today.

## Promises

Plain sentences that must hold however the app is built.

1. A friend sees your intention and nothing else about your pomo: never an
   answer, a note, or a next intention you have not started work on.
2. The "How'd it go?" card never stands between a member and the clock, the
   call or the vote.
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

## The December 2026 demo

A click-through of the whole app: one line and start, the playlists, the
invite, the vote, a yap break with the call, the "How'd it go?" card, a dance
break, the week view and the average view, at desktop and phone width. It is
the reference for look, wording and flow. The demo itself is kept outside this
repository.

The app follows the demo in these:

- The card in the main column, open for the whole break, answers saved on the
  press.
- The week view: a column per day, Monday to Sunday, a block per pomo, height
  for time worked, colour for how on task, outlines for not answered.
- The average view: recent complete weeks minus the most unusual one, lined up
  by weekday and place in the day, paler where fewer weeks got that far.
- The vote heading "Vote for the next break", with the standing, your own
  pick, one reason, and kept votes on the button.
- The clock shrinking in a break, and each phase's colour spreading out from
  it.
- Two playlists, work and dance, each with a paste box.
- A single column on a phone.

The app departs from the demo in these:

- The playlists sit beside or below the player, and the video stays on a
  phone. YouTube's terms forbid covering the player and need 200 by 200 px.
- Notes stay, reachable from the card. The demo has no note field.
- Start over, back a minute, forward a minute and skip all stay, set quieter
  than play.
- The font stays Atkinson Hyperlegible.
- A new person starts with an empty week.

Decided alongside it:

- The layout holds on a phone, down to 360 px wide. The call and background
  sound on iOS stay unsupported.
- The ledger stays on one device, so a phone and a laptop show different
  weeks.
- The screen says "History" and "task". The code and these docs say ledger
  and intention.
- A pomo that was not answered counts towards how often that pomo happened in
  the average, and not towards its colour.
