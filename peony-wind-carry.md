# peony-wind-carry: Opening animation: the wind carries the peony away
Status: active
Updated: 2026-12-04T19:43:02.256Z
Next ids: c6 D2 R1 S1

## Goal

Replace the opening animation's wind with the approved mock: three gusts that never stop, the first wrapping the bloom while it turns and sheds, the next two taking the rest of the bloom and the leaves, every piece riding a wind line off the screen while the rooted stem springs back. The pen drawing, washes and wind start stay as built in 1.10.0.

## Done when

- [ ] c1 The gusts run into, over and past the flower and off the screen; none ends beside it
- [ ] c2 The first gust loops round the bloom, passing behind the stem on its lower half, while the bloom turns clockwise and sheds three petal groups into it
- [ ] c3 The next two gusts take the remaining petals, the core and both leaves, and every piece rides a wind line off the screen; a line's tail never passes a piece riding it
- [ ] c4 The stem stays rooted, bends with the gusts and springs back after the last piece leaves, as in 1.10.0
- [ ] c5 Today is ready at about 2.8 s on the phone; tap to skip, reduce motion, light and dark behave as in 1.10.0

## Where things stand

The interphase package is handed off: every check passes and the review's four issues are fixed, including an exit pace that speeds a gust and its riders past 120 units into the exit on wide and landscape covers so every piece leaves before the opening ends. The glossary's Opening entry and new Gust entry are written, and the run's facts file is ready.

## Next step

Run pipeline setup for slug peony-wind-carry with ~/.mitosis/fireplace/peony-wind-carry/facts.json, then pipeline drive supervisor, pipeline drive start and the background wait.

Needs: D1.

## Decisions in force

- D1 hand-off: build the wind carry as one unattended drive under slug peony-wind-carry: Hand the package to pipeline setup with ~/.mitosis/fireplace/peony-wind-carry/facts.json and start the drive; it runs unattended to the pull request, and only the owner merges.

## Open risks

## Settled, do not reopen

## Where the details live

- Mock: https://claude.ai/artifact/BHvSEPRjaQAUwWZ5qijtA9 (mix: wind Wraps round the bloom, carries off The flower, piece by piece)
- Mock local copy: /private/tmp/claude-501/s/197328547674/scratchpad/wind-carry/index.html
- Code: lib/features/opening/opening_plan.dart, opening_painter.dart, opening_art.dart
- Spec package: docs/specs/peony-wind-carry.md, .decisions.md, .record.json, .items.json, and .mock/ (prototype.html, frames.html with the exit pace, and the sixteen reference frames)
- Run facts: ~/.mitosis/fireplace/peony-wind-carry/facts.json
