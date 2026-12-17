# find-a-day-filters-build: Build the approved filter-first Find a day
Status: parked
Updated: 2026-12-17T21:51:55.371Z
Next ids: c1 D5 R3 S2

## Goal

Ship the owner-approved filter-first Find a day (canvas 81d697cc, page "Find a day: filters first (1.16)") on macOS, Windows and Android through the full lane, with the search page painting no background of its own.

## Done when

## Where things stand

PR #434 (all six Steps) is merged into feat/find-a-day-filters-first and its re-review passed. The run is stopped by pipeline drive stop in integrate, before its second lighthouse lab run (round feature 2); the lead made the suite write a JUnit report, reviewed green. No lab instance runs and the owner's checkout is on main untouched.

## Next step

Resume this thread, then run pipeline drive start --repo /Users/satanshumishra/Documents/DevLabs/fireplace --slug find-a-day-filters-first and one background pipeline drive wait with the same arguments; when it returns, relay its next sentence and the FEATURE pull request link, naming the four failing goldens.

Needs: R2, S1.

## Decisions in force

- D1 hand-off: build the find-a-day-filters-first spec unattended through the full lane: Hand the spec to the drive now: pipeline setup with facts.json, close the do-not-flag entry, then drive start and one background wait.
- D2 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D4 lead: integrate unproven: review: The suite now writes a JUnit report, so lighthouse can class the four golden failures that also fail on core as already there; the profile's inline converter is new code for review.

## Open risks

- R2 Four golden tests fail on core and FEATURE in lighthouse's suite run though CI goldens passed on #434; they are unnamed so far, and the FEATURE pull request carries the lead's lighthouse profile change for the JUnit report.


## Settled, do not reopen

- S1 The drive's release step leaves the release alone here: tags (v1.15.0) are ahead of pubspec's 1.0.0, so it bumps nothing and pushes no tag, as all six archived runs recorded.

## Where the details live

- Canvas: https://claude.ai/artifact/H2ux1XEuhAL8Xjd77Utwyn (slug 81d697cc-3566-4d72-a02e-c1dab66b445d), approved version 1797499328-7980
- Prototype generator: scratchpad canvas116/find_gen2.py (scratch)
