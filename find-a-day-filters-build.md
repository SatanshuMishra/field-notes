# find-a-day-filters-build: Build the approved filter-first Find a day
Status: parked
Updated: 2026-12-18T08:46:31.283Z
Next ids: c1 D6 R3 S2

## Goal

Ship the owner-approved filter-first Find a day (canvas 81d697cc, page "Find a day: filters first (1.16)") on macOS, Windows and Android through the full lane, with the search page painting no background of its own.

## Done when

## Where things stand

PR #434 (all six Steps) is merged into feat/find-a-day-filters-first and its re-review passed. The drive is restarted in integrate for its second lighthouse lab run (round feature 2), after the lead made the suite write a JUnit report, reviewed green. The owner asked to finish the work and tag and release 1.16.0.

## Next step

The drive entered awaiting-feature-merge; the drive watches the pull requests' CI and asks the owner to merge once every check passed; it resumes on pipeline drive event --name feature-merged.

## Decisions in force

- D1 hand-off: build the find-a-day-filters-first spec unattended through the full lane: Hand the spec to the drive now: pipeline setup with facts.json, close the do-not-flag entry, then drive start and one background wait.
- D2 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D4 lead: integrate unproven: review: The suite now writes a JUnit report, so lighthouse can class the four golden failures that also fail on core as already there; the profile's inline converter is new code for review.
- D5 lead: integrate fail: retry: An interrupted lighthouse launch left run-2 non-empty; moved it aside in the run home so integrate can launch into an empty run-2.

## Open risks

- R2 Four golden tests fail on core and FEATURE in lighthouse's suite run though CI goldens passed on #434; they are unnamed so far, and the FEATURE pull request carries the lead's lighthouse profile change for the JUnit report.


## Settled, do not reopen

- S1 The drive's release step leaves the release alone here: tags (v1.15.0) are ahead of pubspec's 1.0.0, so it bumps nothing and pushes no tag, as all six archived runs recorded.

## Where the details live

- Canvas: https://claude.ai/artifact/H2ux1XEuhAL8Xjd77Utwyn (slug 81d697cc-3566-4d72-a02e-c1dab66b445d), approved version 1797499328-7980
- Prototype generator: scratchpad canvas116/find_gen2.py (scratch)
- 1.16.0 release notes draft: scratchpad release-1-16-0/section.md (scratch), the CHANGELOG.md section to open as the changelog pull request
