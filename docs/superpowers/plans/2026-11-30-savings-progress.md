# SDD ledger — plan: docs/superpowers/plans/2026-11-30-savings.md
Spec: docs/superpowers/specs/2026-11-30-savings-design.md (approved by owner 2026-11-30)
Branch: claude/affectionate-gauss-ssrwjs (start 0.7.0 + Plan fix 601d8b8)

## Pre-flight scan
| Pair / task | Produces vs consumes | Finding |
|---|---|---|
| T1→T2 | savingsBalances (log only) → replaced by book.balances | consistent; T2 must keep T1 tests green |
| T1→T3 | addSavings/takeSavings/saveSplit/deleteSavingsMove/savingsParts | consistent |
| T2→T3 | SavingsBook.history (MoveItem/LeftoverItem), balances | consistent |
| T2→T4 | leftoverCard, chooseLeftover, ExtraIn, MonthPlan.carried* | consistent; card strings T4 "4 days to go" matches T2 daysToGo=4 on Oct 27 |
| T3→T4 | PixelIcons.savings, SavingsScreen | consistent |
| T1 self | entry-form clock test sits in savings_store_test (widget test) | fine |
| T2 self | test "monthData(Oct).goalProgress is unaffected" is loose | Ruling: implementer asserts Oct goal saved == Oct net (60000-? per data) — cheap if wrong |
| T3 self | ok | — |
| T4 self | after-phase below-zero confirm added | ok |
| T5 self | screenshot command "check file" | ok |
BASE T1: 960abff; implementer T1 agent a9caee1bfc75cd296 (sonnet)

## Handoff (session ran out of time)
- Task 1 was in progress when the session hit its limit. Commit "WIP Task 1" holds the builder's unfinished work (tests may not pass yet).
- To resume in a new session: check out this branch, read the plan and this file, run `flutter test test/savings_store_test.dart`, finish Task 1 against .superpowers brief (regenerate with the task-brief script), then continue with Tasks 2-5 using subagent-driven development.
- Squash or keep the WIP commit; review Task 1 as the range 960abff..HEAD.
- Builder's last note: two existing tests assert the DB version number (test/plan_parts_test.dart, test/plan_store_test.dart were touched); check they expect 5.

## Resumed in session_01YJwrmfrgR9MEagHkDQ8qY5 (inline executor, superpowers:executing-plans)
Ruling: execute inline in this session rather than subagent-driven — the owner did not ask for subagents and the handoff note's preference is advisory — cost if wrong: no per-task reviewer; one final review still runs.
Ruling: commit trailers use this session's Claude-Session URL, not the plan's older one — the trailer identifies the session that wrote the commit — cost if wrong: cosmetic.
Task 1: review of WIP 960abff..ad613c7: code matches the brief (tables, clock, add/take/split/delete, setDecimals, v4→v5, entry-form clock); only finding was an unused import in test/savings_store_test.dart (fixed). Kept the WIP commit (already pushed) rather than squashing.
Task 1: complete (commits 960abff..3224534, tests: flutter test → 00:53 +150: All tests passed!)
Task 2: Ruling: canChange(M) also requires M's last-7-days window to have opened (not only today < M+1 day 8) — the spec only offers the choice on the card, and a choice for a future month would otherwise be accepted — cost if wrong: a test or caller locking early gets ArgumentError.
Task 2: Ruling: MonthPlan.goalProgress uses income rows only as its base and leftToSave − carriedIn as saved — mirrors the spec's goal rule for Home so Plan and Home agree — cost if wrong: Plan goal line differs from the plan's literal leftToSave.
Task 2: Ruling: MoveItem.signedAmount is 0 for a move between parts (the total doesn't change); LeftoverItem is dated the 1st of the next month — cost if wrong: history sign display only.
Task 2: Ruling: hasSavings = history not empty (moves or a settled saved leftover), not only "any move" — a saved leftover is savings — cost if wrong: Home shows the tree instead of "Set starting amount" after a first saved leftover, which is the intent.
Task 2: Ruling: store tests use AppStore directly with a mutable clock (like savings_store_test) instead of openApp widget tests — same behaviour, no widget needed — cost if wrong: none.
Task 2: Ruling (pre-flight row T2 self): "Oct goal unaffected" asserts monthData(Oct).goalProgress.saved == 40000 (Oct net) and reached for a 30000 goal.
Task 2: complete (commits 3224534..91a0ca9, tests: flutter test → 00:49 +172: All tests passed!)
Task 3: Ruling: saveSplit accepts a negative amount for an existing part only when it equals the part's current balance (no-op); in the split dialog an existing part left empty keeps a below-zero balance, and "0" empties it — otherwise a late-edit negative part could never be renamed — cost if wrong: one extra store branch (tested: "split keeps a part that is below zero as it is").
Task 3: Ruling: added test "deleting warns when a part goes below zero" (spec's delete confirm) and part picker is a Keycap Wrap (like the entry form categories) rather than ChoiceSegments — names can be long — cost if wrong: look only.
Task 3: Ruling: Home Savings section title shows the total only once there are savings; Take out picks the part holding the most by default — cost if wrong: defaults only.
Task 3: complete (commits 91a0ca9..66b7cf6, tests: flutter test → 00:48 +181: All tests passed!)
Task 4: Ruling: card wording beyond the spec's quoted strings — save button is "Put into savings" (spec) not the plan's "Save"; locked save reads "Putting about {amount} into {part|savings}"; after phase without a choice reads "{Month}: {amount} left" + "Choose by 7 {Mon}, or it's discarded."; locked after-phase discard reads "{Month}: {amount} discarded" — cost if wrong: copy only.
Task 4: Ruling: with no savings parts, "Put into savings" saves to not split yet without a picker dialog — nothing to pick — cost if wrong: one fewer tap.
Task 4: Ruling: the below-zero confirm for a settled save also fires when switching it to a different part (the old part loses the leftover) — cost if wrong: an extra confirm.
Task 4: Ruling: "no card" widget tests pass before implementation by nature (negative assertions); the 9 positive tests were watched failing.
Task 4: complete (commits 66b7cf6..dfc7591, tests: flutter test → 00:56 +192: All tests passed!)
Task 5: Ruling: screenshots fix the clock to 27 Oct 2026 so the leftover card shows; added home-savings, savings and home-card-locked shots; checked dark/light home, savings, plan, entries and locked card by eye. SPEC.md is a future-version spec, so 0.8.0 behaviour is added as "As built (0.8.0)" notes in the Home/Savings rows, §7.3, §7.6, D6 and D7 rather than rewriting the planned design — cost if wrong: docs only.
Task 5: complete (commits f0ad32d..e392f11, tests: flutter test → 00:56 +192: All tests passed!)
Final review: self-review (no subagent dispatched: this session's operator rules say not to spawn agents unless the owner asks) over 601d8b8..e392f11, against code-reviewer.md and the plan's Review Focus 1-5 (each has a passing test). No Critical or Important findings.
Final: minor (deferred): after tapping Change on the leftover card there is no "keep it" button; the owner re-taps a choice to close it.
Final: minor (deferred): the split dialog's amount fields show real digits while amounts are hidden (same as the existing amount dialog).
Final: minor (deferred): the card's "n days to go" only refreshes when the app returns to the foreground or data changes (existing refreshMonth pattern).
Final: minor (deferred): _DisposeWith is duplicated in amount_editor.dart and savings.dart.
