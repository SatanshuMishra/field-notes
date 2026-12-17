# find-a-day-filters-build: Build the approved filter-first Find a day
Status: active
Updated: 2026-12-17T09:56:40.447Z
Next ids: c1 D2 R2 S1

## Goal

Ship the owner-approved filter-first Find a day (canvas 81d697cc, page "Find a day: filters first (1.16)") on macOS, Windows and Android through the full lane, with the search page painting no background of its own.

## Done when

## Where things stand

The spec docs/specs/find-a-day-filters-first.md is handed off (6 Steps in MSPs find-engine, find-phone, find-desktop; reviewer findings applied); the build is being set up.

## Next step

Run pipeline setup --repo /Users/satanshumishra/Documents/DevLabs/fireplace --slug find-a-day-filters-first --facts ~/.mitosis/fireplace/find-a-day-filters-first/facts.json, close the do-not-flag entry, then pipeline drive start and one background drive wait.

Needs: D1, R1.

## Decisions in force

- D1 hand-off: build the find-a-day-filters-first spec unattended through the full lane: Hand the spec to the drive now: pipeline setup with facts.json, close the do-not-flag entry, then drive start and one background wait.

## Open risks

- R1 pipeline versioning reads pubspec 1.0.0 while releases are tagged v1.15.0, so the drive's bump commit and clean-up tag would land in the wrong series; the owner's flow is a changelog PR then a manual tag.

## Settled, do not reopen

## Where the details live

- Canvas: https://claude.ai/artifact/H2ux1XEuhAL8Xjd77Utwyn (slug 81d697cc-3566-4d72-a02e-c1dab66b445d), approved version 1797499328-7980
- Prototype generator: scratchpad canvas116/find_gen2.py (scratch)
