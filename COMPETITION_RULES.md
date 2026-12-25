# Competition rules

These are the sporting rules of the fictional Victors League as the database models them. 2026 is its first season. The money rules are in the [financial model](FINANCIAL_MODEL.md).

## Format

| Stage | Clubs | Matches |
| --- | ---: | ---: |
| Group stage | 32 | 96 |
| Round of 16, two legs | 16 | 16 |
| Quarter-finals, two legs | 8 | 8 |
| Semi-finals, two legs | 4 | 4 |
| Final, one match | 2 | 1 |
| **Total** | | **125** |

## The draw

1. The 32 clubs are in four pots of eight. A club's number shows its pot and slot: `P1-03` has club ID 103.
2. Each group takes one club from each pot, which makes eight groups of four, A to H.
3. No group may hold two clubs from the same country. An install check tests this.
4. A second draw gives each club a lot from 1 to 4, unique in its group. It is stored as `season_entry.draw_order`.

The lot does two jobs. It sets the order of the group fixtures, and it is the last tie-breaker.

The draw was made once, by a script with a fixed seed, so it is the same in every installation.

## Group stage

Every club plays the other three in its group at home and away: six matches, three at home. Numbers below are lots, with the home side first.

| Matchday 1 | Matchday 2 | Matchday 3 | Matchday 4 | Matchday 5 | Matchday 6 |
| --- | --- | --- | --- | --- | --- |
| 1–2, 3–4 | 2–3, 4–1 | 1–3, 2–4 | 3–1, 4–2 | 2–1, 4–3 | 3–2, 1–4 |

A win is worth three points, a draw one and a defeat none.

### Ranking a group

Clubs are ranked by, in order:

1. points
2. goal difference
3. goals scored
4. lot, where 1 is best

Results between the tied clubs are not used. If clubs are still level after goals scored, the standings mark them with `decided_by_lot`, so the reader can see that the lot decided the order.

The top two in each group qualify for the Round of 16.

## Bracket

`1A` is the winner of group A and `2B` is the runner-up of group B. `R16-1` is the winner of slot 1 in the Round of 16.

| Round of 16 slot | Side 1 | Side 2 |
| ---: | --- | --- |
| 1 | `1A` | `2B` |
| 2 | `1C` | `2D` |
| 3 | `1E` | `2F` |
| 4 | `1G` | `2H` |
| 5 | `1B` | `2A` |
| 6 | `1D` | `2C` |
| 7 | `1F` | `2E` |
| 8 | `1H` | `2G` |

| Later round | Slot | Side 1 | Side 2 |
| --- | ---: | --- | --- |
| Quarter-final | 1 | `R16-1` | `R16-2` |
| Quarter-final | 2 | `R16-3` | `R16-4` |
| Quarter-final | 3 | `R16-5` | `R16-6` |
| Quarter-final | 4 | `R16-7` | `R16-8` |
| Semi-final | 1 | `QF-1` | `QF-2` |
| Semi-final | 2 | `QF-3` | `QF-4` |
| Final | 1 | `SF-1` | `SF-2` |

Two clubs from the same group can meet again only in the final.

The database stores both the bracket rule and the club that filled the place. An install check works the club out again from the results and fails if they differ.

## Two-leg ties

- Side 2 is at home in leg 1 and side 1 is at home in leg 2. In the Round of 16, this means group winners finish at home.
- The side with more goals over both legs goes through.
- There is no away-goals rule and no extra time.
- If the aggregate is level after leg 2, a penalty shootout follows straight away.

## The final

The final is one match at a neutral ground, the home of club 106. That club is not a finalist. One side is named first as the "home" side, but this gives it no claim to the venue or the ticket money.

If the final is level, a penalty shootout decides it. There is no extra time.

Shootout goals are stored separately. They never count towards match goals, aggregate goals, goal difference or win bonuses.

## Final classification

| Place | Classification | Clubs |
| --- | --- | ---: |
| 1 | Champion | 1 |
| 2 | Runner-up | 1 |
| 3–4 | Semi-finalist | 2 |
| 5–8 | Quarter-finalist | 4 |
| 9–16 | Round of 16 | 8 |
| 17–32 | Group stage | 16 |

Clubs in the same band finished level. Reports still need a fixed print order, so within a band they sort by group position, points, goal difference, goals scored and then club ID. That order is for display only and carries no reward.

## Calendar

All dates are in 2026. Groups A to D play on the first date of each group matchday, E to H on the second. In two-leg rounds, the first half of the slots plays on the first date.

| Round | Dates | Matches |
| --- | --- | ---: |
| Matchday 1 | 1–2 September | 16 |
| Matchday 2 | 15–16 September | 16 |
| Matchday 3 | 29–30 September | 16 |
| Matchday 4 | 13–14 October | 16 |
| Matchday 5 | 20–21 October | 16 |
| Matchday 6 | 27–28 October | 16 |
| Round of 16 | 3–4 and 10–11 November | 16 |
| Quarter-finals | 17–18 and 24–25 November | 8 |
| Semi-finals | 1–2 and 8–9 December | 4 |
| Final | 19 December | 1 |

Matches kick off at 20:00 London time.

### Fixed dates used in lessons

Lessons never use today's date. They use these dates from `vl.named_date`, so the results stay the same whenever you run them.

| Code | Date | What it shows |
| --- | --- | --- |
| `PRE_TRANSFER` | 31 August 2026 | Squads the day before the 1 September transfers |
| `OPENING_NIGHT` | 1 September 2026 | Groups A to D have played once; E to H have not |
| `AFTER_MD3` | 30 September 2026 | Halfway through the group stage |
| `GROUP_END` | 28 October 2026 | Final group tables |
| `NOV_CLOSE` | 30 November 2026 | Sponsor report date and forecast cut-off |
| `SETTLEMENT` | 28 December 2026 | Year close, cash cut-off and prize settlement |
