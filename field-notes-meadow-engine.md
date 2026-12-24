# field-notes-meadow-engine: Field Notes: upgrade to the latest Flutter and make the meadow smooth at every resolution without changing its look
Status: active
Updated: 2026-12-24T23:05:43.272Z
Next ids: c7 D3 R1 S1

## Goal

In /Users/satanshumishra/Documents/DevLabs/fireplace (Field Notes), move the app and its CI from Flutter 3.47.5 to the latest stable Flutter, and make the meadow animation run smoothly and cheaply on 1080p, 2K and 4K displays and on phones, rebuilding its rendering engine if needed, while its style, vibrance and atmosphere stay as they are. With the rebuild, add a seasonal element that shows all four seasons without flowers dying, with replay options to pick a season or move through them, and bring the rest of the meadow's art into line with the newer flower style; the owner approves a visual prototype of both first.

## Done when

- [ ] c1 c1 Field Notes builds, tests and releases on the latest stable Flutter, with every CI pin moved off 3.47.5
- [ ] c2 c2 The meadow holds its frame budget on 1080p, 2K and 4K desktop displays and on phones, shown by a benchmark that was run
- [ ] c3 c3 Apart from the changes D1 allows, the meadow's look is unchanged, shown by a comparison of before and after renders that was run
- [ ] c4 c4 The run's pull requests are open and ready for the owner to merge
- [ ] c5 The owner approved a visual prototype of the four seasons and of the style sync with the newer flowers
- [ ] c6 c6 The meadow shows all four seasons and its replay lets a person pick a season or move through them, as the approved prototype draws it

## Where things stand

Not started.

## Next step

The drive entered build and runs it next.

## Decisions in force

- D1 hand-off: build the meadow engine and Flutter upgrade spec with the pipeline drive: Hand the whole spec to the pipeline drive as one run with slug meadow-engine-flutter-upgrade and run home ~/.mitosis/fireplace/meadow-engine-flutter-upgrade; the drive builds, reviews and opens the pull requests, and only the owner merges.
- D2 lead: build fail: retry: The owner recorded the hand-off decision D1 in the field-notes logbook thread, and pipeline check-run on run.zsh now exits 0, so the build can start.

## Open risks

## Settled, do not reopen

## Where the details live

- Spec files: docs/specs/meadow-engine-flutter-upgrade.md, .decisions.md, .record.json and .items.json in this repository
- Run home: ~/.mitosis/fireplace/meadow-engine-flutter-upgrade
- Interview history: the thread of the same slug in the logbook of /Users/satanshumishra/Documents/DevLabs/pipeline, where the session that ran the interview was started, holds the interview's state, risks R1 to R3 and where the investigation and prototype files are
