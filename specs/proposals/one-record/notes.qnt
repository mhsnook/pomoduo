/// What a person wrote, on their device, by work number. Only their own typing
/// and presses change it. And the ledger, which is read from the room's rows and
/// these, and kept nowhere.
///
/// A line is a number, new each time, and 0 is an empty line. The note and
/// "Stayed on task?" are left out: they would be two more fields that nothing but
/// the person writes.
module notes {
  import clock.* from "../../clock"
  import record.* from "./record"

  type Finished = NotAnswered | SaidFinished | SaidStillGoing
  type Note = { line: int, finished: Finished }
  type Notes = int -> Note

  pure val UNTYPED = -1
  pure val blank: Note = { line: UNTYPED, finished: NotAnswered }

  pure def noteOn(notes: Notes, work: int): Note =
    if (notes.keys().contains(work)) notes.get(work) else blank

  /// The intention box in work n, and "Next up" in the break before it, are the
  /// same line.
  pure def typed(notes: Notes, work: int, line: int): Notes =
    notes.put(work, { ...noteOn(notes, work), line: line })

  /// The intention for a work phase: the last line typed for it or for one before.
  pure def lineFor(notes: Notes, work: int): int = {
    pure val upTo = notes.keys().filter(n => n <= work and notes.get(n).line != UNTYPED)
    upTo.filter(n => upTo.forall(m => m <= n)).fold(0, (_, last) => notes.get(last).line)
  }

  /// "Did you finish?" Pressing the answer it has takes it back. On the card,
  /// "Finished" also empties the next line if none was typed, and "Still going"
  /// puts that back.
  pure def answered(notes: Notes, work: int, answer: Finished, onCard: bool): Notes = {
    pure val note = noteOn(notes, work)
    pure val given = if (note.finished == answer) NotAnswered else answer
    pure val now = notes.put(work, { ...note, finished: given })
    pure val nextUp = noteOn(notes, work + 1).line
    if (onCard and given == SaidFinished and nextUp == UNTYPED) typed(now, work + 1, 0)
    else if (onCard and given == SaidStillGoing and nextUp == 0) typed(now, work + 1, UNTYPED)
    else now
  }

  // The ledger

  type Pomo = { minutes: int, open: bool, line: int, finished: Finished }

  pure def isOpen(rows: Rows, work: int): bool =
    rows.clock.phase == Work and rows.work == work

  /// From when the person was first here for it. With no word of them from the
  /// room, an answer says that they were, for all of it.
  pure def minutesOf(rows: Rows, id: str, work: int): int = {
    pure val row = rows.works.get(work)
    row.ran - (if (row.since.keys().contains(id)) row.since.get(id) else 0)
  }

  /// A work phase is a pomo of theirs if they were here for it and it is open or
  /// ran a minute from then, or if they answered it.
  pure def ledgerOf(rows: Rows, notes: Notes, id: str): int -> Pomo =
    rows.works.keys().filter(n => or {
      noteOn(notes, n).finished != NotAnswered,
      rows.works.get(n).since.keys().contains(id)
        and (isOpen(rows, n) or minutesOf(rows, id, n) >= MIN_POMO),
    }).mapBy(n => {
      minutes: minutesOf(rows, id, n), open: isOpen(rows, n),
      line: lineFor(notes, n), finished: noteOn(notes, n).finished,
    })

  /// The card is up in the break after a pomo, and asks about that one.
  pure def cardOn(rows: Rows, notes: Notes, id: str): bool =
    rows.clock.phase == Break and ledgerOf(rows, notes, id).keys().contains(rows.work)
}
