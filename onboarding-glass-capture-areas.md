# onboarding-glass-capture-areas: Onboarding glass reads snapped shared capture areas instead of the whole screen
Status: active
Updated: 2026-12-12T03:20:51.085Z
Next ids: c5 D4 R1 S1

## Goal

Make every onboarding glass panel blur only a grid-snapped strip around its cluster instead of copying the whole screen, so the onboarding meadow renders faster on every device with no visible change, proven by a pixel test and by stress tests on the Note10+, the owner's Mac and the owner's Windows PC.

## Done when

- [x] c1 Onboarding glass clusters on every layout sit in shared capture areas snapped to a 32 device-pixel grid evidence: PR #415 wraps the top chrome, phone bottom bar, year controls and meadow picking controls in GlassSamplingRegion snapped to 32 device px; on device 3 regions draw on the Note10+ bottom-bar layout and 2 on the Mac and Windows sidebar layout
- [ ] c2 An Impeller pixel test shows glass with and without capture areas differs only inside the glass, by a bounded amount
- [ ] c3 Stress tests on the Note10+, Mac and Windows PC report frame rate with and without capture areas
- [x] c4 A pull request is open for the owner to merge evidence: PR #415 https://github.com/SatanshuMishra/field-notes/pull/415 is open into feat/onboarding-glass-capture-areas, CI android, macos and windows green

## Where things stand

The drive rests in awaiting-merge on MSP PR #415. Note10+ stress test done: regions on vs off still 41 to 55 fps, replay 30 to 36.4, rapid 31.2 to 36.6, raster p50 down about 6 ms, no throttling; frozen-noon screenshots differ in 11,642 px all inside the glass, max 5/255, none outside. Mac default-window and Windows default-window on/off runs are in progress; a maximized 4K Windows pass and a full-screen Mac pass follow.

## Next step

Read the Mac (fnbench/results/r415/mac/float) and Windows (fnbench/results/r415/win/default) on/off runs with kit/compare.py, run the maximized Windows pass (maximize_task.ps1 -Show 3, then kit/ab_win.zsh) and the full-screen Mac pass (BENCH_WINDOW=full kit/mac_launch.zsh, then kit/ab_mac.zsh), run flutter test --enable-impeller on the PR's test/impeller/glass_sampling_region_test.dart to tick c2, then report and park the thread for the owner to merge #415.

## Decisions in force

- D1 hand-off: build the snapped glass sampling regions through the pipeline: Hand the spec to the pipeline drive now; the stress tests on the Note10+, the Mac and the Windows PC run on the built branch before the owner merges.
- D2 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure

## Open risks

## Settled, do not reopen

## Where the details live

- Bench copy and kit: /private/tmp/claude-501/s/982830675798/scratchpad/fnbench (src, kit, results)
- Research and phone evidence: memory file meadow-recolour-root-cause.md
