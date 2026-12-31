# field-notes-meadow-engine: Field Notes: upgrade to the latest Flutter and make the meadow smooth at every resolution without changing its look
Status: parked
Updated: 2026-12-31T20:09:26.548Z
Next ids: c7 D16 R10 S2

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

The owner stopped the pipeline run and chose fanout for the fixes. The fixes for R4 to R8, the past-year dock that overflowed at 320 dp as it does on main, and the bench window size are committed on the local branch feat/meadow-engine-flutter-upgrade, not pushed; origin still holds efd3d34a, and no pull request is open. An independent review of those six commits, up to 133846bc, found nothing to fix. Two later commits are not independently reviewed: 3707d341 lightens the cloud and ridge outlines to the approved Style sync board, and dd46b5c6 keeps the bench's onboarding scene on the year page, which the app had reset to its first page. The Mac app draws the whole Meadow and matches the test renderer; at 1920x1080, 2560x1440 and 3580x2000 with the uncommitted change below, it holds 116 to 120 of 120 frames a second at rest, in the replay, in the day fast-forward, in onboarding and while switching full screen, and main, benched back to back with it, holds 115 to 120, so the rebuild shows no frame-rate gain here. An uncommitted change in the feature worktree stops redrawing what has not moved: snow caps, grass, tree and plant shapes, the lake's reflection and the season patterns. At rest it takes the main thread from 57% to 12% busy at 1440p, against 8% on main, and graphics work from 3.5 to 1.6 million cycles a frame at 1080p, against 1.4 on main; near 4K it is 5.5 to 6.3 against 5.3. 144 frames drawn before and after it keep 99.9% of pixels within 2 of 255, and the image memory limits hold. The same uncommitted work removes the lines that crossed the river where its tiles meet, which main draws more faintly, held by test/impeller/meadow_river_seam_test.dart, and re-records the page and water reference pictures. The garden, design, onboarding and tooling tests pass with it. The reuse test, test/impeller/meadow_engine_reuse_test.dart, fails when the light or the reflection goes stale, and also fails at random because of R9. Both break check 5.15's limit of 16.7 ms between frames, with scattered gaps up to 168 ms on main and 57 ms on the branch, and while switching full screen 69 ms on main and 95 ms on the branch; their cause is not proven. The Windows Meadow and Android are not checked, and the season checks on an Android tablet never finished. The meadow pauses in an inactive window by design, on main too, so the bench measures onboarding only without --float.

## Next step

Read which drawing part loses the water in the run of zz_parts_probe_test.dart (scripts in /private/tmp/claude-501/s/421524948023/scratchpad/bench, scratch worktree meadow-fixes/head), fix R9, re-record the page reference pictures for the river change, then commit the uncommitted work on the local branch and have it, 3707d341 and dd46b5c6 independently reviewed; then open the Meadow in a Windows lab machine with the old build and the fixed one, check Android, run the full test suite, push and open one pull request to main.

## Decisions in force

- D1 hand-off: build the meadow engine and Flutter upgrade spec with the pipeline drive: Hand the whole spec to the pipeline drive as one run with slug meadow-engine-flutter-upgrade and run home ~/.mitosis/fireplace/meadow-engine-flutter-upgrade; the drive builds, reviews and opens the pull requests, and only the owner merges.
- D4 owner: image memory limit is today's memory, not half: The memory limit of spec decision 5 and check 5.11 is now no more than today's meadow: 75 MB at 1920x1080, 129 MB at 2560x1440, 281 MB at 3840x2160 and 313 MB on the 1080x2400 phone. The spec, decisions file and record in docs/specs are amended to it; the locked tests of C11.1 and C30.1 keep their names and assert 75000000, 129000000, 281000000, 313000000 bytes (C30.1: 75000000). The fill limit and its look-wins fallback are unchanged.
- D15 owner: build the remaining meadow fixes with fanout, not the pipeline drive: Fix with fanout. The drive stays stopped and is not started again unasked. The fixes land on feat/meadow-engine-flutter-upgrade, this session has them reviewed and tested in the real app, and opens one pull request to main that only the owner merges. This replaces the building, review and pull request part of D1.

## Open risks

- R2 The phone holds 310.2 MB against the new limit of 313 MB, a margin of 1%, and the hand-drawn build's figure at 4K and on the phone is not asserted by any check (C30.1 asserts 1080p only). Bears on c2.
- R3 The run's plan is fixed, so no Step's files hold test/features/day_detail/day_detail_header_test.dart, which the material_ui move breaks; the run lead must repair it on the branch, as the kept bundle does. Bears on c1.
- R4 On a real Mac the origin build draws no sky, mountains, ground colour or water, at about 2 frames a second, because its background shader has 67 uniforms and Metal allows 31 buffers. The local branch splits it into three shaders of at most 12 buffers, and the Meadow is drawn whole on this Mac. flutter test cannot catch this, since it uses software Vulkan; test/tooling/meadow_shader_limits_test.dart does. Closed once the branch merges. Bears on c2.
- R5 The Android release APK does not build on Java 17, because Android Gradle Plugin 9.3.1's lint calls List.removeLast; it builds on 21. The local branch moves the release workflow to 21, which only a release run proves. Bears on c1.
- R8 Opening the Meadow on Windows crashes the origin build inside d3dcompiler_47.dll, which cannot take the nested do loops impellerc makes from early returns. The local branch's shaders hold no do loop, and a prototype of them compiled in the lab; the fixed app has started on Windows but its Meadow has not been opened. Bears on c2.
- R6 On summer nights the origin build clips the firefly glows to squares. The local branch's test passes at three densities; not yet seen in the app. Bears on c3.
- R9 In about one test process in ten the second meadow opened draws no lake or river, every time it is drawn. dd46b5c6 does it too, so it predates the uncommitted change. Its water images and tile positions equal a right meadow's, and setting every shader value again does not bring the water back. Whether the real app does it is not known. Bears on c3.
- R7 On Android the origin build's time and season popovers miss the page's dimming, a median of 11 of 255 too light. The local branch's test passes at two densities; not yet seen on Android. Bears on c3.

## Settled, do not reopen

- S1 Half of today's image memory is out of reach without lower-resolution images: the flower atlas today's meadow already holds (16.0 / 55.7 / 67.3 MB at 1080p / 4K / phone) plus the mountain, fog and ground images (21.0 / 84.0 / 103.7 MB) fill 99% to 109% of half before water, trees, grass, stars and clouds. Two builder attempts reached 74 and then 65.7 MB at 1080p. Baking only the visible part of the world would help the phone most and still miss half on desktops.

## Where the details live

- Spec files: docs/specs/meadow-engine-flutter-upgrade.md, .decisions.md, .record.json and .items.json in this repository
- Run home: ~/.mitosis/fireplace/meadow-engine-flutter-upgrade
- Fanout fixes: ~/.mitosis/fireplace/meadow-fixes holds the work items, agent rules, shader prototypes, check-metal.sh, worktrees and results; its base folder is main with the bench added, for before and after figures
- Interview history: the thread of the same slug in the logbook of /Users/satanshumishra/Documents/DevLabs/pipeline, where the session that ran the interview was started, holds the interview's state, risks R1 to R3 and where the investigation and prototype files are
