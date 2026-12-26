/// The break vote and its bank: `src/shared/vote.ts`.
///
/// Votes arrive as counts, because the rules only ever count them.
module vote {
  type Kind = Dance | Yap
  type Pick = NoPick | PickDance | PickYap

  /// How many members are here, and how many of them picked each kind.
  type Votes = { here: int, dance: int, yap: int }

  type LastLoser = NobodyLost | DanceLost | YapLost
  type Tally = { dance: int, yap: int, lastLoser: LastLoser }

  pure val freshTally: Tally = { dance: 0, yap: 0, lastLoser: NobodyLost }

  /// The kind that wins, bank included.
  pure def winner(votes: Votes, tally: Tally): Kind = {
    pure val dance = votes.dance + tally.dance
    pure val yap = votes.yap + tally.yap
    if (votes.here < 2) Dance
    else if (dance > yap) Dance
    else if (yap > dance) Yap
    else if (dance == 0) Yap
    else if (tally.lastLoser == YapLost) Yap
    else Dance
  }

  /// The vote at the end of work. A room of one holds none, so its bank stays.
  pure def decide(votes: Votes, tally: Tally): { kind: Kind, tally: Tally } = {
    pure val kind = winner(votes, tally)
    if (votes.here < 2) { kind: kind, tally: tally }
    else if (kind == Dance)
      { kind: kind, tally: { dance: 0, yap: tally.yap + votes.yap, lastLoser: YapLost } }
    else
      { kind: kind, tally: { dance: tally.dance + votes.dance, yap: 0, lastLoser: DanceLost } }
  }
}
