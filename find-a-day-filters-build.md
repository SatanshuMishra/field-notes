# find-a-day-filters-build: Build the approved filter-first Find a day
Status: parked
Updated: 2026-12-18T09:20:32.305Z
Next ids: c1 D6 R3 S2

## Goal

Ship the owner-approved filter-first Find a day (canvas 81d697cc, page "Find a day: filters first (1.16)") on macOS, Windows and Android through the full lane, with the search page painting no background of its own.

## Done when

## Where things stand

PR #434 (all six Steps) is merged into feat/find-a-day-filters-first and its re-review passed. The run rests in awaiting-feature-merge with the FEATURE pull request #435 open, CI green and lighthouse passed on macOS, Windows and Android. The 1.16.0 changelog pull request #436 (release/1-16-0-changelog) is open beside it. The owner asked to tag and release 1.16.0.

## Next step

After the owner says #435 and #436 merged: resume this thread, sync main, run pipeline drive event --repo /Users/satanshumishra/Documents/DevLabs/fireplace --slug find-a-day-filters-first --name feature-merged and one background drive wait; tag v1.16.0 (lightweight) on #436's merge commit once it holds #435's merge, push the tag, and check release.yml publishes the GitHub release and the Play alpha draft.

Needs: R2, S1.

## Decisions in force

- D1 hand-off: build the find-a-day-filters-first spec unattended through the full lane: Hand the spec to the drive now: pipeline setup with facts.json, close the do-not-flag entry, then drive start and one background wait.
- D2 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D4 lead: integrate unproven: review: The suite now writes a JUnit report, so lighthouse can class the four golden failures that also fail on core as already there; the profile's inline converter is new code for review.
- D5 lead: integrate fail: retry: An interrupted lighthouse launch left run-2 non-empty; moved it aside in the run home so integrate can launch into an empty run-2.

## Open risks

- R2 Four golden tests (note_float_golden_test.dart and three in sticker_button_golden_test.dart) fail on main and FEATURE in lighthouse's local suite run though CI goldens pass; accepted for this release as already on main.


## Settled, do not reopen

- S1 The drive's release step leaves the release alone here: tags (v1.15.0) are ahead of pubspec's 1.0.0, so it bumps nothing and pushes no tag, as all six archived runs recorded.

## Where the details live

- Canvas: https://claude.ai/artifact/H2ux1XEuhAL8Xjd77Utwyn (slug 81d697cc-3566-4d72-a02e-c1dab66b445d), approved version 1797499328-7980
- Prototype generator: scratchpad canvas116/find_gen2.py (scratch)
- 1.16.0 changelog worktree: scratchpad release-1-16-0/wt (scratch), branch release/1-16-0-changelog
