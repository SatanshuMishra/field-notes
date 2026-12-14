# meadow-clear-fill: Stop the meadow painting fully transparent pixels in the vignette and water-mark layer
Status: parked
Updated: 2026-12-14T06:41:23.623Z
Next ids: c3 D6 R1 S1

## Goal

Cut the meadow's GPU fill without changing a single pixel: draw the vignette only in the bands outside its clear ellipse, and bound the water-mark layer to the marks while keeping its top-left corner. Bench on the Note10+ year screen measured about 0.9 ms less GPU per frame (56 to 60 fps) with bit-identical screenshots.

## Done when

- [ ] c1 The vignette and water-mark trims ship on main through a ready pull request
- [ ] c2 An Impeller pixel test proves the water-mark trim bit-identical and the vignette trim bit-identical outside its gap and at most 2/255 inside it (D4), at phone and desktop sizes and several times of day

## Where things stand

Run meadow-clear-trim is in awaiting-merge: PR #419 (mitosis/meadow-clear-trim into feat/meadow-clear-trim) is open and ready; its Impeller pixel tests pass locally (7 of 7) and its macos, windows and android CI jobs were still running when parked.

## Next step

Owner merges PR #419 into feat/meadow-clear-trim; then resume this thread and send pipeline drive event --name merged for slug meadow-clear-trim.

Needs: D4.

## Decisions in force

- D4 hand-off: build both trims as run meadow-clear-trim through the standard lane: Build both trims as one pull request through the standard lane from docs/specs/meadow-clear-trim, driven unattended; the vignette's pixel test is byte-exact outside its gap and at most 2/255 inside it, and the water-mark layer trims only its right edge.
- D5 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure

## Open risks

## Settled, do not reopen

## Where the details live

- Bench prototype: /private/tmp/claude-501/s/982830675798/scratchpad/fnbench/wt-idle, local branch bench/meadow-idle, commit 28ab579f
- Star trim dropped 2026-12-13: UI frame time rose from about 4.2 to 4.8 ms for 0.3-0.5 ms GPU saved
