# field-notes-meadow-engine: Field Notes: upgrade to the latest Flutter and make the meadow smooth at every resolution without changing its look
Status: parked
Updated: 2026-12-29T05:22:38.722Z
Next ids: c7 D5 R4 S1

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

The pipeline drive holds run meadow-engine-flutter-upgrade again: the owner settled the park of D3 with D4, the spec, decisions file and record in docs/specs carry the new memory limit, and the resume event was accepted. The run lead owns the next move: it changes the numbers the locked tests of C11.1 and C30.1 assert and retries the build. Two builder attempts wrote all six parts; the builder's return says 30 of the 32 locked checks pass, and the engine holds 65.7 / 252.7 / 310.2 MB at 1080p / 4K / phone as the run measured it, not rerun by the starting session. The work is kept uncommitted in clones/lane-0 and committed in ~/.mitosis/fireplace/meadow-engine-flutter-upgrade/kept/flutter-upgrade-attempt.bundle; branch mitosis/flutter-upgrade is back at the lock commit 8d4f29c8. No review ran and no pull request is open. A background pipeline drive wait in the starting session watches the run.

## Next step

When the starting session's pipeline drive wait returns: on exit 0 tell the owner its next sentence and any pull request links and park this thread; on exit 1 run pipeline drive start and the wait once more.

Needs: D4.

## Decisions in force

- D1 hand-off: build the meadow engine and Flutter upgrade spec with the pipeline drive: Hand the whole spec to the pipeline drive as one run with slug meadow-engine-flutter-upgrade and run home ~/.mitosis/fireplace/meadow-engine-flutter-upgrade; the drive builds, reviews and opens the pull requests, and only the owner merges.
- D2 lead: build fail: retry: The owner recorded the hand-off decision D1 in the field-notes logbook thread, and pipeline check-run on run.zsh now exits 0, so the build can start.
- D3 lead: build fail: park: The build cannot pass: decision 5's binding image memory limit (checks C11.1 and C30.1) cannot be met without the lower-resolution meadow that I4 and decision 4 rule out. Measured on the Lane's work, the engine holds 65.7 MB at 1920x1080 (limit 37.5), 252.7 MB at 3840x2160 (140.5) and 310.2 MB on the 1080x2400 phone (156.5). The flower atlas, the same one today's meadow holds (16.0/55.7/67.3 MB), plus the mountain colour image, the two mountain mask packs, the fog and the ground (21.0/84.0/103.7 MB) already take 99%, 99% and 109% of those limits, before about 120 further images for water, falls, grass, trees, stars, clouds and sprites. Two Lane attempts failed here, at 74 and then 65.7 MB at 1080p. The look-wins fallback covers only the fill limit, and the run may not loosen an approved limit. The owner chooses one: give memory the same fallback as fill (the part opens as a draft pull request with these numbers); set the memory limits from these measurements; accept lower-resolution images on some screens; or approve baking only the part of the world a window shows (by arithmetic the phone shows about a fifth of the world's width, a desktop about four fifths, so this alone does not reach the desktop limits). The work is kept: the Lane's clone holds it uncommitted, and /Users/satanshumishra/.mitosis/fireplace/meadow-engine-flutter-upgrade/kept/flutter-upgrade-attempt.bundle holds it committed with the previous lead's day-detail tooltip test fix and Windows plugin registrant order. The MSP branch is back at the lock commit 8d4f29c8, because commits no Lane landed made mitosis's relock refuse the earlier park. A rebuild also needs test/features/day_detail/day_detail_header_test.dart in a Step's write-set. After amending the spec, decisions and record, resume the drive at build.
- D4 owner: image memory limit is today's memory, not half: The memory limit of spec decision 5 and check 5.11 is now no more than today's meadow: 75 MB at 1920x1080, 129 MB at 2560x1440, 281 MB at 3840x2160 and 313 MB on the 1080x2400 phone. The spec, decisions file and record in docs/specs are amended to it; the locked tests of C11.1 and C30.1 keep their names and assert 75000000, 129000000, 281000000, 313000000 bytes (C30.1: 75000000). The fill limit and its look-wins fallback are unchanged.

## Open risks

- R2 The phone holds 310.2 MB against the new limit of 313 MB, a margin of 1%, and the hand-drawn build's figure at 4K and on the phone is not asserted by any check (C30.1 asserts 1080p only). Bears on c2.
- R3 The run's plan is fixed, so no Step's files hold test/features/day_detail/day_detail_header_test.dart, which the material_ui move breaks; the run lead must repair it on the branch, as the kept bundle does. Bears on c1.

## Settled, do not reopen

## Where the details live

- Spec files: docs/specs/meadow-engine-flutter-upgrade.md, .decisions.md, .record.json and .items.json in this repository
- Run home: ~/.mitosis/fireplace/meadow-engine-flutter-upgrade
- Interview history: the thread of the same slug in the logbook of /Users/satanshumishra/Documents/DevLabs/pipeline, where the session that ran the interview was started, holds the interview's state, risks R1 to R3 and where the investigation and prototype files are
