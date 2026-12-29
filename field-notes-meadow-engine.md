# field-notes-meadow-engine: Field Notes: upgrade to the latest Flutter and make the meadow smooth at every resolution without changing its look
Status: parked
Updated: 2026-12-29T05:22:20.198Z
Next ids: c7 D5 R2 S1

## Goal

In /Users/satanshumishra/Documents/DevLabs/fireplace (Field Notes), move the app and its CI from Flutter 3.47.5 to the latest stable Flutter, and make the meadow animation run smoothly and cheaply on 1080p, 2K and 4K displays and on phones, rebuilding its rendering engine if needed, while its style, vibrance and atmosphere stay as they are. With the rebuild, add a seasonal element that shows all four seasons without flowers dying, with replay options to pick a season or move through them, and bring the rest of the meadow's art into line with the newer flower style; the owner approves a visual prototype of both first.

## Done when

- [ ] c1 c1 Field Notes builds, tests and releases on the latest stable Flutter, with every CI pin moved off 3.47.5
- [ ] c2 c2 The meadow holds its frame budget on 1080p, 2K and 4K desktop displays and on phones, shown by a benchmark that was run
- [ ] c3 c3 Apart from the changes D1 allows, the meadow's look is unchanged, shown by a comparison of before and after renders that was run
- [ ] c4 c4 The run's pull requests are open and ready for the owner to merge
- [x] c5 The owner approved a visual prototype of the four seasons and of the style sync with the newer flowers evidence: the owner's message of 2026-12-24: "Approve both prototype boards and every recommended round 1 answer", with the rule that season changes are gradual
- [ ] c6 c6 The meadow shows all four seasons and its replay lets a person pick a season or move through them, as the approved prototype draws it

## Where things stand

Run meadow-engine-flutter-upgrade is parked at its lead for the owner since 2026-12-25T03:48:56Z (decision D3). Two builder attempts wrote all six parts; the builder's return says 30 of the 32 locked checks pass and the two image memory checks (C11.1, C30.1) fail at 65.7 MB against 37.5 MB at 1920x1080. Before the rebuild the meadow held 75 / 281 / 313 MB at 1080p / 4K / phone; the new engine holds 65.7 / 252.7 / 310.2 MB as the run measured it, not rerun by the starting session. The work is kept uncommitted in clones/lane-0 and committed in ~/.mitosis/fireplace/meadow-engine-flutter-upgrade/kept/flutter-upgrade-attempt.bundle; branch mitosis/flutter-upgrade is back at the lock commit 8d4f29c8. No review ran and no pull request is open. The starting session's wait returned and no drive process holds the run.

## Next step

The owner chooses how the image memory limit of spec decision 5 is settled: (1) set the limits from the measurements (no more than today's 75 / 281 / 313 MB), (2) keep half as the target and let the part open as a draft pull request with the numbers, (3) accept lower-resolution images on some screens, or (4) bake only the part of the world a window shows. Then the starting session amends spec decision 5, checks 5.11 and 5.30, the decisions file and the record, adds test/features/day_detail/day_detail_header_test.dart to a Step's write-set, and sends pipeline drive event --repo /Users/satanshumishra/Documents/DevLabs/fireplace --slug meadow-engine-flutter-upgrade --name resume.

Needs: D3.

## Decisions in force

- D1 hand-off: build the meadow engine and Flutter upgrade spec with the pipeline drive: Hand the whole spec to the pipeline drive as one run with slug meadow-engine-flutter-upgrade and run home ~/.mitosis/fireplace/meadow-engine-flutter-upgrade; the drive builds, reviews and opens the pull requests, and only the owner merges.
- D2 lead: build fail: retry: The owner recorded the hand-off decision D1 in the field-notes logbook thread, and pipeline check-run on run.zsh now exits 0, so the build can start.
- D3 lead: build fail: park: The build cannot pass: decision 5's binding image memory limit (checks C11.1 and C30.1) cannot be met without the lower-resolution meadow that I4 and decision 4 rule out. Measured on the Lane's work, the engine holds 65.7 MB at 1920x1080 (limit 37.5), 252.7 MB at 3840x2160 (140.5) and 310.2 MB on the 1080x2400 phone (156.5). The flower atlas, the same one today's meadow holds (16.0/55.7/67.3 MB), plus the mountain colour image, the two mountain mask packs, the fog and the ground (21.0/84.0/103.7 MB) already take 99%, 99% and 109% of those limits, before about 120 further images for water, falls, grass, trees, stars, clouds and sprites. Two Lane attempts failed here, at 74 and then 65.7 MB at 1080p. The look-wins fallback covers only the fill limit, and the run may not loosen an approved limit. The owner chooses one: give memory the same fallback as fill (the part opens as a draft pull request with these numbers); set the memory limits from these measurements; accept lower-resolution images on some screens; or approve baking only the part of the world a window shows (by arithmetic the phone shows about a fifth of the world's width, a desktop about four fifths, so this alone does not reach the desktop limits). The work is kept: the Lane's clone holds it uncommitted, and /Users/satanshumishra/.mitosis/fireplace/meadow-engine-flutter-upgrade/kept/flutter-upgrade-attempt.bundle holds it committed with the previous lead's day-detail tooltip test fix and Windows plugin registrant order. The MSP branch is back at the lock commit 8d4f29c8, because commits no Lane landed made mitosis's relock refuse the earlier park. A rebuild also needs test/features/day_detail/day_detail_header_test.dart in a Step's write-set. After amending the spec, decisions and record, resume the drive at build.
- D4 owner: image memory limit is today's memory, not half: The memory limit of spec decision 5 and check 5.11 is now no more than today's meadow: 75 MB at 1920x1080, 129 MB at 2560x1440, 281 MB at 3840x2160 and 313 MB on the 1080x2400 phone. The spec, decisions file and record in docs/specs are amended to it; the locked tests of C11.1 and C30.1 keep their names and assert 75000000, 129000000, 281000000, 313000000 bytes (C30.1: 75000000). The fill limit and its look-wins fallback are unchanged.

## Open risks


## Settled, do not reopen

## Where the details live

- Spec files: docs/specs/meadow-engine-flutter-upgrade.md, .decisions.md, .record.json and .items.json in this repository
- Run home: ~/.mitosis/fireplace/meadow-engine-flutter-upgrade
- Interview history: the thread of the same slug in the logbook of /Users/satanshumishra/Documents/DevLabs/pipeline, where the session that ran the interview was started, holds the interview's state, risks R1 to R3 and where the investigation and prototype files are
