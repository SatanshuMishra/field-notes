# glass-blur-last: Blur last in the frosted glass filter so each panel blurs only its own patch
Status: parked
Updated: 2026-12-13T06:20:34.165Z
Next ids: c4 D5 R1 S1

## Goal

Swap glassBackdropFilterAt (lib/design/glass/glass_surface.dart) to compose the blur outer and the saturation matrix inner, so Impeller blurs each glass panel's own patch instead of the whole window, cutting GPU time on every glass screen without a visible change, and ship it through the standard lane as a pull request the owner merges.

## Done when

- [x] c1 glassBackdropFilterAt composes the blur outer and the saturation inner, and the existing composition test pins that order evidence: PR #416 swaps glassBackdropFilterAt to compose(outer: blur, inner: saturation matrix); glass_surface_test's _expectedBackdrop expects the new order and the acceptance tests pass
- [x] c2 An Impeller pixel test shows no pixel outside the glass changes and glass interiors stay within a small bound of the previous order over meadow colours evidence: test/impeller/glass_blur_last_test.dart passes under flutter test --enable-impeller on the PR branch (run 2026-12-12 on a scratch worktree); it fails at 30/255 with a quarter-strength blur and at 18/255 with no saturation; the six regenerated meadow goldens change only in the bottom glass band, worst 1 to 6 of 255
- [x] c3 A pull request is open for the owner to merge evidence: PR #416 is open on mitosis/glass-blur-last, not a draft

## Where things stand

Not started.

## Next step

The owner merges FEATURE PR #417 (feat/glass-blur-last into main); then resume_thread glass-blur-last, sync, and run pipeline drive event --repo /Users/satanshumishra/Documents/DevLabs/fireplace --slug glass-blur-last --name feature-merged for clean-up.

## Decisions in force

- D1 hand-off: build blur-last glass through the standard lane: Build it through the standard lane now from main, as the owner asked; the run opens its own pull requests for the owner to merge.
- D2 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D3 lead: review hang: retry: the lead reason stays in the run home for a review-loop failure
- D4 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure

## Open risks

## Settled, do not reopen

## Where the details live

- Bench evidence: /private/tmp/claude-501/s/982830675798/scratchpad/fnbench/results (android/order-a, android/look-days-a, main/glass-a)
- Bench branch: bench/glass in /private/tmp/claude-501/s/982830675798/scratchpad/fnbench/wt-live (local only, never pushed)
