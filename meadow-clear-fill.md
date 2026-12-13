# meadow-clear-fill: Stop the meadow painting fully transparent pixels in the vignette and water-mark layer
Status: parked
Updated: 2026-12-13T23:36:13.792Z
Next ids: c3 D4 R1 S1

## Goal

Cut the meadow's GPU fill without changing a single pixel: draw the vignette only in the bands outside its clear ellipse, and bound the water-mark layer to the marks while keeping its top-left corner. Bench on the Note10+ year screen measured about 0.9 ms less GPU per frame (56 to 60 fps) with bit-identical screenshots.

## Done when

- [ ] c1 The vignette and water-mark trims ship on main through a ready pull request
- [ ] c2 An Impeller pixel test proves both trims bit-identical to the previous drawing at phone and desktop sizes and several times of day

## Where things stand

Not started.

## Next step

Owner decides whether the vignette trim may drop the dither speckle (up to 2/255 on about a third of the clear centre's pixels in host Impeller, confirmed by a probe in the bench worktree). If yes, start a fresh run with both trims and a criterion allowing only that speckle; if no, start a fresh run from the amended record with water-mark-bounds alone. Either way stop the parked run with pipeline drive stop first.

Needs: D1.

## Decisions in force

- D1 hand-off: build the vignette gap and water-mark layer bounds through the standard lane: Build the vignette gap and the water-mark layer bounds as one pull request through the standard lane, driven unattended from the handed-off brief.
- D2 lead: build fail: review: Vignette trim cannot be byte-identical on host Impeller (dither in its clear centre), so the spec withdraws it; the water-mark bounds now keep the water's bottom to match the painted layer; reviewers judge commit acf42165.
- D3 lead: build fail: park: The run's frozen plan still holds Step vignette-gap, which the 2026-12-13 amendment withdrew: host Impeller's gradient dither makes the vignette's transparent centre change bytes, so no trim keeps I4. The drive restores the original items.json before every build and refuses a new plan id, and mitosis cannot drop a Step from a planned run. Lane 0 therefore fails on every build, the MSP stays blocked, and every route ends back at build. The water-mark work is committed on mitosis/meadow-clear-fill (99903ef1, acf42165). To continue, start a fresh run from the amended spec record, which plans only water-mark-bounds, and rewrite the run's pull request subject and why lines, which still describe the vignette.

## Open risks

## Settled, do not reopen

## Where the details live

- Bench prototype: /private/tmp/claude-501/s/982830675798/scratchpad/fnbench/wt-idle, local branch bench/meadow-idle, commit 28ab579f
- Star trim dropped 2026-12-13: UI frame time rose from about 4.2 to 4.8 ms for 0.3-0.5 ms GPU saved
