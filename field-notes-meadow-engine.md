# field-notes-meadow-engine: Field Notes: upgrade to the latest Flutter and make the meadow smooth at every resolution without changing its look
Status: parked
Updated: 2027-01-01T07:11:26.089Z
Next ids: c7 D16 R11 S3

## Goal

In /Users/satanshumishra/Documents/DevLabs/fireplace (Field Notes), move the app and its CI from Flutter 3.47.5 to the latest stable Flutter, and make the meadow animation run smoothly and cheaply on 1080p, 2K and 4K displays and on phones, rebuilding its rendering engine if needed, while its style, vibrance and atmosphere stay as they are. With the rebuild, add a seasonal element that shows all four seasons without flowers dying, with replay options to pick a season or move through them, and bring the rest of the meadow's art into line with the newer flower style; the owner approves a visual prototype of both first.

## Done when

- [ ] c1 c1 Field Notes builds, tests and releases on the latest stable Flutter, with every CI pin moved off 3.47.5
- [ ] c2 c2 The meadow holds its frame budget on 1080p, 2K and 4K desktop displays and on phones, shown by a benchmark that was run
- [x] c3 c3 Apart from the changes D1 allows, the meadow's look is unchanged, shown by a comparison of before and after renders that was run evidence: summer renders are equal before and after the last shader change over 4 meadows, the board and page picture tests pass, and the menu glass matches on an Android phone
- [x] c4 c4 The run's pull requests are open and ready for the owner to merge evidence: https://github.com/SatanshuMishra/field-notes/pull/442 is open, not a draft, and mergeable
- [x] c5 The owner approved a visual prototype of the four seasons and of the style sync with the newer flowers evidence: the owner's message of 2026-12-24: "Approve both prototype boards and every recommended round 1 answer", with the rule that season changes are gradual
- [x] c6 c6 The meadow shows all four seasons and its replay lets a person pick a season or move through them, as the approved prototype draws it evidence: all four seasons, the season control and the past-year replay were seen working in Windows and Android lab machines

## Where things stand

Pull request 442 to main is open from feat/meadow-engine-flutter-upgrade at 5af52287, assigned to the owner, with Auto-fix on, every CI check passing and no conflict with main; only the owner merges it. The full suite passes on this Mac except the four text pictures S2 explains. On the Note10+ it matches or beats main: 59.7 against 59.9 frames a second in the year replay, 53 to 56 against 48 to 50 in onboarding, and 59.8 or more in every season by day and night. This M4 Pro Mac holds 117 to 120 of 120 with about 30% less graphics work at rest than main, but single pauses of up to 128 ms remain, over the 16.7 ms limit of check 5.15. No Windows PC has been timed; the Windows lab machine draws day, night, winter and summer without errors.

## Next step

Wait for the owner to merge pull request 442; then tick c1, remove the worktrees under ~/.mitosis/fireplace/meadow-fixes and the fanout/ branches, and prepare release notes only if the owner wants a release.

## Decisions in force

- D1 hand-off: build the meadow engine and Flutter upgrade spec with the pipeline drive: Hand the whole spec to the pipeline drive as one run with slug meadow-engine-flutter-upgrade and run home ~/.mitosis/fireplace/meadow-engine-flutter-upgrade; the drive builds, reviews and opens the pull requests, and only the owner merges.
- D4 owner: image memory limit is today's memory, not half: The memory limit of spec decision 5 and check 5.11 is now no more than today's meadow: 75 MB at 1920x1080, 129 MB at 2560x1440, 281 MB at 3840x2160 and 313 MB on the 1080x2400 phone. The spec, decisions file and record in docs/specs are amended to it; the locked tests of C11.1 and C30.1 keep their names and assert 75000000, 129000000, 281000000, 313000000 bytes (C30.1: 75000000). The fill limit and its look-wins fallback are unchanged.
- D15 owner: build the remaining meadow fixes with fanout, not the pipeline drive: Fix with fanout. The drive stays stopped and is not started again unasked. The fixes land on feat/meadow-engine-flutter-upgrade, this session has them reviewed and tested in the real app, and opens one pull request to main that only the owner merges. This replaces the building, review and pull request part of D1.

## Open risks

- R2 The phone's images stay under the limit of 313 MB by test, but with little room: 305.7 MB at most before the next background got its own lake reflection. Any new image there needs one removed. Bears on c2.
- R10 accepted: while full screen opens, the page and full screen both hold a kept background for a moment, which can pass the image memory limit (84.3 MB against 75 MB at 1080p). The covered page lets go after 12 drawn frames. Bears on c2.
- R4 On a real Mac the origin build draws no sky, mountains, ground colour or water, at about 2 frames a second, because its background shader has 67 uniforms and Metal allows 31 buffers. The local branch splits it into three shaders of at most 12 buffers, and the Meadow is drawn whole on this Mac. flutter test cannot catch this, since it uses software Vulkan; test/tooling/meadow_shader_limits_test.dart does. Closed once the branch merges. Bears on c2.
- R8 Opening the Meadow on Windows crashes the origin build inside d3dcompiler_47.dll, which cannot take the nested do loops impellerc makes from early returns. The local branch opens it and draws every season in a Windows lab machine. Closed once the branch merges. Bears on c2.
- R6 On summer nights the origin build clips the firefly glows to squares. The local branch draws them round in tests at three densities, in the Windows app and on the Android phone. Closed once the branch merges. Bears on c3.
- R9 In about one test process in ten the second meadow opened drew no lake or river. 089a9cd0 fixes it by setting every shader value, 40 of 40 processes right. Closed once the branch merges. Bears on c3.
- R7 On Android the origin build's time and season popovers miss the page's dimming, a median of 11 of 255 too light. The local branch's glass matches on the Android phone, a median of 0. Closed once the branch merges. Bears on c3.

## Settled, do not reopen

- S1 Half of today's image memory is out of reach without lower-resolution images: the flower atlas today's meadow already holds (16.0 / 55.7 / 67.3 MB at 1080p / 4K / phone) plus the mountain, fog and ground images (21.0 / 84.0 / 103.7 MB) fill 99% to 109% of half before water, trees, grass, stars and clouds. Two builder attempts reached 74 and then 65.7 MB at 1080p. Baking only the visible part of the world would help the phone most and still miss half on desktops.
- S2 Text pictures under test/design/goldens are not re-recorded on this Mac: its macOS 27 draws small text differently from CI's macOS 26, so re-recording 15 of them for the Flutter upgrade failed CI, and main's versions match CI exactly.

## Where the details live

- Spec files: docs/specs/meadow-engine-flutter-upgrade.md, .decisions.md, .record.json and .items.json in this repository
- Run home: ~/.mitosis/fireplace/meadow-engine-flutter-upgrade
- Fanout fixes: ~/.mitosis/fireplace/meadow-fixes holds the work items, agent rules, shader prototypes, check-metal.sh, worktrees and results; its base folder is main with the bench added, for before and after figures, and phone-new and phone-main hold the phone speed test, lib/phone_bench.dart, under their own app ids
- Interview history: the thread of the same slug in the logbook of /Users/satanshumishra/Documents/DevLabs/pipeline, where the session that ran the interview was started, holds the interview's state, risks R1 to R3 and where the investigation and prototype files are
