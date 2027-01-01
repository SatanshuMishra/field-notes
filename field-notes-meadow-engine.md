# field-notes-meadow-engine: Field Notes: upgrade to the latest Flutter and make the meadow smooth at every resolution without changing its look
Status: parked
Updated: 2027-01-01T08:35:27.786Z
Next ids: c7 D17 R11 S3

## Goal

In /Users/satanshumishra/Documents/DevLabs/fireplace (Field Notes), move the app and its CI from Flutter 3.47.5 to the latest stable Flutter, and make the meadow animation run smoothly and cheaply on 1080p, 2K and 4K displays and on phones, rebuilding its rendering engine if needed, while its style, vibrance and atmosphere stay as they are. With the rebuild, add a seasonal element that shows all four seasons without flowers dying, with replay options to pick a season or move through them, and bring the rest of the meadow's art into line with the newer flower style; the owner approves a visual prototype of both first.

## Done when

- [x] c1 c1 Field Notes builds, tests and releases on the latest stable Flutter, with every CI pin moved off 3.47.5 evidence: pull request 442 is merged as 37c6224b; all CI pins and pubspec.yaml say 3.50.4, the latest stable; the macOS, Windows, Windows on Arm and Android builds passed in CI on the merged commit
- [ ] c2 c2 The meadow holds its frame budget on 1080p, 2K and 4K desktop displays and on phones, shown by a benchmark that was run
- [x] c3 c3 Apart from the changes D1 allows, the meadow's look is unchanged, shown by a comparison of before and after renders that was run evidence: summer renders are equal before and after the last shader change over 4 meadows, the board and page picture tests pass, and the menu glass matches on an Android phone
- [x] c4 c4 The run's pull requests are open and ready for the owner to merge evidence: https://github.com/SatanshuMishra/field-notes/pull/442, merged by the owner
- [x] c5 The owner approved a visual prototype of the four seasons and of the style sync with the newer flowers evidence: the owner's message of 2026-12-24: "Approve both prototype boards and every recommended round 1 answer", with the rule that season changes are gradual
- [x] c6 c6 The meadow shows all four seasons and its replay lets a person pick a season or move through them, as the approved prototype draws it evidence: all four seasons, the season control and the past-year replay were seen working in Windows and Android lab machines

## Where things stand

Pull request 442 is merged and main equals the tested commit. No release holds it yet: v1.17.0 is the last tag. The Mac pauses are being studied under D16. The glass header and menu copy the scene into two new images every frame (lib/design/glass/shared_backdrop.dart), and that causes most of the meadow's extra pauses of 17 to 40 ms: 49 slow raster stages with the copies against 2 with the glass held still, over the same seven runs. The app's Dart work, the kept background and the sprites are ruled out. The longest pauses also come to a plain square without the meadow, while this Mac has almost no free memory and its fseventsd service holds 42 GB; that the shortage causes them is not proven. c2 is open for two reasons. This M4 Pro Mac holds 117 to 120 of 120 frames a second at 1280x720 and 1790x1000 points (2560x1440 and 3580x2000 pixels), but single pauses of up to 128 ms remain, over the 16.7 ms limit of check 5.15, against 141 ms on the old main. No real Windows PC has been timed, and the owner's did not answer over SSH when last tried. The Note10+ matches or beats the old main: 59.7 against 59.9 frames a second in the year replay, 53 to 56 against 48 to 50 in onboarding, and 59.8 or more in every season by day and night.

## Next step

Read the third timed round with read3.py in the session scratchpad's pauses folder (glass copied every 1, 2 or 4 frames or held still, a plain square, and an app without Flutter), then fix or report as D16 says.

## Decisions in force

- D1 hand-off: build the meadow engine and Flutter upgrade spec with the pipeline drive: Hand the whole spec to the pipeline drive as one run with slug meadow-engine-flutter-upgrade and run home ~/.mitosis/fireplace/meadow-engine-flutter-upgrade; the drive builds, reviews and opens the pull requests, and only the owner merges.
- D4 owner: image memory limit is today's memory, not half: The memory limit of spec decision 5 and check 5.11 is now no more than today's meadow: 75 MB at 1920x1080, 129 MB at 2560x1440, 281 MB at 3840x2160 and 313 MB on the 1080x2400 phone. The spec, decisions file and record in docs/specs are amended to it; the locked tests of C11.1 and C30.1 keep their names and assert 75000000, 129000000, 281000000, 313000000 bytes (C30.1: 75000000). The fill limit and its look-wins fallback are unchanged.
- D15 owner: build the remaining meadow fixes with fanout, not the pipeline drive: Fix with fanout. The drive stays stopped and is not started again unasked. The fixes land on feat/meadow-engine-flutter-upgrade, this session has them reviewed and tested in the real app, and opens one pull request to main that only the owner merges. This replaces the building, review and pull request part of D1.

- D16 owner: investigate the Mac pauses with fanout, then fix or stop: Find the cause of the single pauses with fanout. Fix it only when the cause is clear, the fix is simple and the meadow of pull request 442 keeps its look and intent. Otherwise give the owner a report and stop, and the owner chooses between a tag and release or the fix anyway.

## Open risks

- R2 The phone's images stay under the limit of 313 MB by test, but with little room: 305.7 MB at most before the next background got its own lake reflection. Any new image there needs one removed. Bears on c2.
- R10 accepted: while full screen opens, the page and full screen both hold a kept background for a moment, which can pass the image memory limit (84.3 MB against 75 MB at 1080p). The covered page lets go after 12 drawn frames. Bears on c2.

## Settled, do not reopen

- S1 Half of today's image memory is out of reach without lower-resolution images: the flower atlas today's meadow already holds (16.0 / 55.7 / 67.3 MB at 1080p / 4K / phone) plus the mountain, fog and ground images (21.0 / 84.0 / 103.7 MB) fill 99% to 109% of half before water, trees, grass, stars and clouds. Two builder attempts reached 74 and then 65.7 MB at 1080p. Baking only the visible part of the world would help the phone most and still miss half on desktops.
- S2 Text pictures under test/design/goldens are not re-recorded on this Mac: its macOS 27 draws small text differently from CI's macOS 26, so re-recording 15 of them for the Flutter upgrade failed CI, and main's versions match CI exactly.

## Where the details live

- Spec files: docs/specs/meadow-engine-flutter-upgrade.md, .decisions.md, .record.json and .items.json in this repository
- Run home: ~/.mitosis/fireplace/meadow-engine-flutter-upgrade
- Pause study: ~/.mitosis/fireplace/meadow-fixes/pause-study holds the evidence of the Mac pauses, the test runner and reader, the fanout items and the reports; ~/.mitosis/fireplace/meadow-fixes/pauses is the throwaway worktree of main whose bench logs each stage of a frame and has a plain scene without the meadow
- Speed tests: ~/.mitosis/fireplace/meadow-fixes/speed-tools holds the phone, Mac and Windows lab speed tests, their results, and a patch that adds the bench to main as it was before 442; ~/.mitosis/fireplace/meadow-fixes also holds check-metal.sh and the evidence pictures
- Interview history: the thread of the same slug in the logbook of /Users/satanshumishra/Documents/DevLabs/pipeline, where the session that ran the interview was started, holds the interview's state, risks R1 to R3 and where the investigation and prototype files are
