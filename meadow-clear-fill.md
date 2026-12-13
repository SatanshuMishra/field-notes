# meadow-clear-fill: Stop the meadow painting fully transparent pixels in the vignette and water-mark layer
Status: active
Updated: 2026-12-13T23:32:08.654Z
Next ids: c3 D3 R1 S1

## Goal

Cut the meadow's GPU fill without changing a single pixel: draw the vignette only in the bands outside its clear ellipse, and bound the water-mark layer to the marks while keeping its top-left corner. Bench on the Note10+ year screen measured about 0.9 ms less GPU per frame (56 to 60 fps) with bit-identical screenshots.

## Done when

- [ ] c1 The vignette and water-mark trims ship on main through a ready pull request
- [ ] c2 An Impeller pixel test proves both trims bit-identical to the previous drawing at phone and desktop sizes and several times of day

## Where things stand

Not started.

## Next step

The drive entered validate and runs it next.

## Decisions in force

- D1 hand-off: build the vignette gap and water-mark layer bounds through the standard lane: Build the vignette gap and the water-mark layer bounds as one pull request through the standard lane, driven unattended from the handed-off brief.
- D2 lead: build fail: review: Vignette trim cannot be byte-identical on host Impeller (dither in its clear centre), so the spec withdraws it; the water-mark bounds now keep the water's bottom to match the painted layer; reviewers judge commit acf42165.

## Open risks

## Settled, do not reopen

## Where the details live

- Bench prototype: /private/tmp/claude-501/s/982830675798/scratchpad/fnbench/wt-idle, local branch bench/meadow-idle, commit 28ab579f
- Star trim dropped 2026-12-13: UI frame time rose from about 4.2 to 4.8 ms for 0.3-0.5 ms GPU saved
