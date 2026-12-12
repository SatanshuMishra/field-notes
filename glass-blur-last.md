# glass-blur-last: Blur last in the frosted glass filter so each panel blurs only its own patch
Status: active
Updated: 2026-12-12T21:44:59.789Z
Next ids: c4 D2 R1 S1

## Goal

Swap glassBackdropFilterAt (lib/design/glass/glass_surface.dart) to compose the blur outer and the saturation matrix inner, so Impeller blurs each glass panel's own patch instead of the whole window, cutting GPU time on every glass screen without a visible change, and ship it through the standard lane as a pull request the owner merges.

## Done when

- [ ] c1 glassBackdropFilterAt composes the blur outer and the saturation inner, and the existing composition test pins that order
- [ ] c2 An Impeller pixel test shows no pixel outside the glass changes and glass interiors stay within a small bound of the previous order over meadow colours
- [ ] c3 A pull request is open for the owner to merge

## Where things stand

Not started.

## Next step

The drive holds run glass-blur-last (home /Users/satanshumishra/.mitosis/fireplace/glass-blur-last, FEATURE branch feat/glass-blur-last); wait for pipeline drive wait to return, then relay its next sentence and park the thread for the owner's merge.

Needs: D1.

## Decisions in force

- D1 hand-off: build blur-last glass through the standard lane: Build it through the standard lane now from main, as the owner asked; the run opens its own pull requests for the owner to merge.

## Open risks

## Settled, do not reopen

## Where the details live

- Bench evidence: /private/tmp/claude-501/s/982830675798/scratchpad/fnbench/results (android/order-a, android/look-days-a, main/glass-a)
- Bench branch: bench/glass in /private/tmp/claude-501/s/982830675798/scratchpad/fnbench/wt-live (local only, never pushed)
