# onboarding-glass-capture-areas: Onboarding glass reads snapped shared capture areas instead of the whole screen
Status: parked
Updated: 2026-12-13T07:16:07.161Z
Next ids: c5 D7 R3 S1

## Goal

Make every onboarding glass panel blur only a grid-snapped strip around its cluster instead of copying the whole screen, so the onboarding meadow renders faster on every device with no visible change, proven by a pixel test and by stress tests on the Note10+, the owner's Mac and the owner's Windows PC.

## Done when

- [x] c1 Onboarding glass clusters on every layout sit in shared capture areas snapped to a 32 device-pixel grid evidence: PR #415 wraps the top chrome, phone bottom bar, year controls and meadow picking controls in GlassSamplingRegion snapped to 32 device px; on device 3 regions draw on the Note10+ bottom-bar layout and 2 on the Mac and Windows sidebar layout
- [x] c2 An Impeller pixel test shows glass with and without capture areas differs only inside the glass, by a bounded amount evidence: test/impeller/glass_sampling_region_test.dart in PR #415 passes under flutter test --enable-impeller on a clean export of 28281f0f, 3 of 3, including the shipped-region case outside the panels unchanged and within 6/255 inside
- [x] c3 Stress tests on the Note10+, Mac and Windows PC report frame rate with and without capture areas evidence: regions on vs off, 4 runs per arm unless noted: Note10+ still 41 to 55 fps, replay 30 to 36.4, rapid 31.2 to 36.6, raster p50 down about 6 ms, no throttling, frozen-noon screenshots differ only inside the glass by at most 5/255; Mac default window 120 fps both ways with raster p50 up 0.8 to 1.6 ms, Mac full screen 108-116 to 111-120 fps with raster p50 down 1.1 to 1.8 ms; Windows default window about 58 fps both ways; Windows maximized on the secondary 4K display 48 to 52 fps both ways; on the primary display both arms run at 5 to 23 fps and crash, with regions off crashing first in soak tests (run 2 off, run 5 on)
- [x] c4 A pull request is open for the owner to merge evidence: PR #415 https://github.com/SatanshuMishra/field-notes/pull/415 is open into feat/onboarding-glass-capture-areas, CI android, macos and windows green

## Where things stand

The drive rests in awaiting-merge on MSP PR #415; the stress tests are done and the benches are shut down (Note10+ bench uninstalled, Windows bench stopped with its folder kept).

## Next step

The owner merges FEATURE PR #418 (feat/onboarding-glass-capture-areas into main); then resume_thread onboarding-glass-capture-areas, sync, and run pipeline drive event --repo /Users/satanshumishra/Documents/DevLabs/fireplace --slug onboarding-glass-capture-areas --name feature-merged for clean-up.

## Decisions in force

- D1 hand-off: build the snapped glass sampling regions through the pipeline: Hand the spec to the pipeline drive now; the stress tests on the Note10+, the Mac and the Windows PC run on the built branch before the owner merges.
- D2 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D4 lead: review fail: retry: the lead reason stays in the run home for a review-loop failure
- D5 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D6 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure

## Open risks


## Settled, do not reopen

## Where the details live

- Bench copy and kit: /private/tmp/claude-501/s/982830675798/scratchpad/fnbench (src, kit, results)
- Research and phone evidence: memory file meadow-recolour-root-cause.md
