# meadow-clear-fill: Stop the meadow painting fully transparent pixels in the vignette and water-mark layer
Status: active
Updated: 2026-12-13T23:14:16.667Z
Next ids: c3 D2 R1 S1

## Goal

Cut the meadow's GPU fill without changing a single pixel: draw the vignette only in the bands outside its clear ellipse, and bound the water-mark layer to the marks while keeping its top-left corner. Bench on the Note10+ year screen measured about 0.9 ms less GPU per frame (56 to 60 fps) with bit-identical screenshots.

## Done when

- [ ] c1 The vignette and water-mark trims ship on main through a ready pull request
- [ ] c2 An Impeller pixel test proves both trims bit-identical to the previous drawing at phone and desktop sizes and several times of day

## Where things stand

Not started.

## Next step

Write ~/.mitosis/fireplace/meadow-clear-fill/facts.json, run pipeline setup with slug meadow-clear-fill, then pipeline drive start and one background pipeline drive wait.

Needs: D1.

## Decisions in force

- D1 hand-off: build the vignette gap and water-mark layer bounds through the standard lane: Build the vignette gap and the water-mark layer bounds as one pull request through the standard lane, driven unattended from the handed-off brief.

## Open risks

## Settled, do not reopen

## Where the details live

- Bench prototype: /private/tmp/claude-501/s/982830675798/scratchpad/fnbench/wt-idle, local branch bench/meadow-idle, commit 28ab579f
- Star trim dropped 2026-12-13: UI frame time rose from about 4.2 to 4.8 ms for 0.3-0.5 ms GPU saved
