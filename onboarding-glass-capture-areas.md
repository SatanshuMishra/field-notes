# onboarding-glass-capture-areas: Onboarding glass reads snapped shared capture areas instead of the whole screen
Status: active
Updated: 2026-12-12T04:06:29.275Z
Next ids: c5 D4 R3 S1

## Goal

Make every onboarding glass panel blur only a grid-snapped strip around its cluster instead of copying the whole screen, so the onboarding meadow renders faster on every device with no visible change, proven by a pixel test and by stress tests on the Note10+, the owner's Mac and the owner's Windows PC.

## Done when

- [x] c1 Onboarding glass clusters on every layout sit in shared capture areas snapped to a 32 device-pixel grid evidence: PR #415 wraps the top chrome, phone bottom bar, year controls and meadow picking controls in GlassSamplingRegion snapped to 32 device px; on device 3 regions draw on the Note10+ bottom-bar layout and 2 on the Mac and Windows sidebar layout
- [x] c2 An Impeller pixel test shows glass with and without capture areas differs only inside the glass, by a bounded amount evidence: test/impeller/glass_sampling_region_test.dart in PR #415 passes under flutter test --enable-impeller on a clean export of 28281f0f, 3 of 3, including the shipped-region case outside the panels unchanged and within 6/255 inside
- [ ] c3 Stress tests on the Note10+, Mac and Windows PC report frame rate with and without capture areas
- [x] c4 A pull request is open for the owner to merge evidence: PR #415 https://github.com/SatanshuMishra/field-notes/pull/415 is open into feat/onboarding-glass-capture-areas, CI android, macos and windows green

## Where things stand

The drive rests in awaiting-merge on MSP PR #415. Stress results so far, regions on vs off: Note10+ still 41 to 55 fps, replay 30 to 36.4, rapid 31.2 to 36.6, raster p50 down about 6 ms, no throttling; frozen-noon screenshots differ in 11,642 px all inside the glass, max 5/255, none outside. Mac default window holds 120 fps both ways but raster p50 rises 0.8 to 1.6 ms; Mac full screen still 116 to 120 fps, raster p50 down 1.1 to 1.8 ms. Windows default window shows no difference at about 58 fps; its still screen draws no frames in either arm. On Windows the bench renders with Impeller OpenGL ES on the RTX 5070 Ti. Maximized on the secondary 4K monitor it runs at 48 to 52 fps in both arms with about 850 MB; maximized on the primary monitor it runs at about 5 fps in both arms, holds 5 to 7 GB of graphics memory, and crashed twice, both times in the first rapid-replay run after regions were switched on, with a framebuffer creation failure; regions-off rapid runs there have not crashed in 6. Separate soak tests from fresh launches, 8 rapid replays with regions off and then 8 with regions on, are running. The bench app is uninstalled from the Note10+.

## Next step

When the soak tests end, read fnbench/results/r415-win-soak-off.log and r415-win-soak-on.log; if only the regions-on soak crashes, recommend turning regions off on Windows in #415, otherwise record the crash as pre-existing; then stop the Windows bench with finish.ps1, close the ssh forward on port 47301, tick c3, report, and park the thread for the owner to merge #415.

## Decisions in force

- D1 hand-off: build the snapped glass sampling regions through the pipeline: Hand the spec to the pipeline drive now; the stress tests on the Note10+, the Mac and the Windows PC run on the built branch before the owner merges.
- D2 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure

## Open risks

- R2 Onboarding maximized on the owner's primary Windows monitor runs at about 5 fps with 5 to 7 GB of graphics memory in both arms and crashed once (Impeller GLES could not create a framebuffer); the secondary 4K monitor at the same size is fine; cause unverified, possibly cross-adapter presentation. Bears on c3.

## Settled, do not reopen

## Where the details live

- Bench copy and kit: /private/tmp/claude-501/s/982830675798/scratchpad/fnbench (src, kit, results)
- Research and phone evidence: memory file meadow-recolour-root-cause.md
