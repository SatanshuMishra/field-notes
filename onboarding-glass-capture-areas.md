# onboarding-glass-capture-areas: Onboarding glass reads snapped shared capture areas instead of the whole screen
Status: active
Updated: 2026-12-12T03:12:05.429Z
Next ids: c5 D4 R1 S1

## Goal

Make every onboarding glass panel blur only a grid-snapped strip around its cluster instead of copying the whole screen, so the onboarding meadow renders faster on every device with no visible change, proven by a pixel test and by stress tests on the Note10+, the owner's Mac and the owner's Windows PC.

## Done when

- [ ] c1 Onboarding glass clusters on every layout sit in shared capture areas snapped to a 32 device-pixel grid
- [ ] c2 An Impeller pixel test shows glass with and without capture areas differs only inside the glass, by a bounded amount
- [ ] c3 Stress tests on the Note10+, Mac and Windows PC report frame rate with and without capture areas
- [ ] c4 A pull request is open for the owner to merge

## Where things stand

The drive rests in awaiting-merge: MSP PR #415 (mitosis/onboarding-glass at 28281f0f, into feat/onboarding-glass-capture-areas) is open after two review rounds; the run lead fixed the backdrop blending over itself, the missing half-window cap, and regions stepping aside inside offscreen ancestors. Stress tests run from a bench export of 28281f0f plus PRs #413 and #414 at fnbench/src2 with a noRegions bench flag and a regions probe; on the Note10+ all three regions draw (top chrome 3 panels, bottom bar 2, year controls 2).

## Next step

Finish the stress tests: read the Note10+ A/B run (fnbench/results/r415/android, compare with kit/compare.py), take the frozen-noon screencap pairs on the Note10+ and compare with kit/region_compare.py, run kit/ab_mac.zsh on the Mac bench app (bundle dev.satanshumishra.fieldNotesBench415, default and full windows), launch the Windows bench (C:\Users\satan\claude-remote\meadow-bench, build via win_build.ps1) and run the same A/B through an ssh forward to port 47301; then report and park the thread for the owner to merge #415.

## Decisions in force

- D1 hand-off: build the snapped glass sampling regions through the pipeline: Hand the spec to the pipeline drive now; the stress tests on the Note10+, the Mac and the Windows PC run on the built branch before the owner merges.
- D2 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure

## Open risks

## Settled, do not reopen

## Where the details live

- Bench copy and kit: /private/tmp/claude-501/s/982830675798/scratchpad/fnbench (src, kit, results)
- Research and phone evidence: memory file meadow-recolour-root-cause.md
