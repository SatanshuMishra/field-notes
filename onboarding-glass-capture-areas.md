# onboarding-glass-capture-areas: Onboarding glass reads snapped shared capture areas instead of the whole screen
Status: active
Updated: 2026-12-12T03:03:50.331Z
Next ids: c5 D4 R1 S1

## Goal

Make every onboarding glass panel blur only a grid-snapped strip around its cluster instead of copying the whole screen, so the onboarding meadow renders faster on every device with no visible change, proven by a pixel test and by stress tests on the Note10+, the owner's Mac and the owner's Windows PC.

## Done when

- [ ] c1 Onboarding glass clusters on every layout sit in shared capture areas snapped to a 32 device-pixel grid
- [ ] c2 An Impeller pixel test shows glass with and without capture areas differs only inside the glass, by a bounded amount
- [ ] c3 Stress tests on the Note10+, Mac and Windows PC report frame rate with and without capture areas
- [ ] c4 A pull request is open for the owner to merge

## Where things stand

The pipeline drive holds the run on branch feat/onboarding-glass-capture-areas (run home ~/.mitosis/fireplace/onboarding-glass-capture-areas); the spec in docs/specs/onboarding-glass-capture-areas.* is handed off.

## Next step

The drive entered awaiting-merge: pull requests are ready to merge; it resumes on pipeline drive event --name merged.

## Decisions in force

- D1 hand-off: build the snapped glass sampling regions through the pipeline: Hand the spec to the pipeline drive now; the stress tests on the Note10+, the Mac and the Windows PC run on the built branch before the owner merges.
- D2 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure

## Open risks

## Settled, do not reopen

## Where the details live

- Bench copy and kit: /private/tmp/claude-501/s/982830675798/scratchpad/fnbench (src, kit, results)
- Research and phone evidence: memory file meadow-recolour-root-cause.md
