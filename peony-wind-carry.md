# peony-wind-carry: Opening animation: the wind carries the peony away
Status: parked
Updated: 2026-12-04T20:48:18.284Z
Next ids: c6 D2 R2 S1

## Goal

Replace the opening animation's wind with the approved mock: three gusts that never stop, the first wrapping the bloom while it turns and sheds, the next two taking the rest of the bloom and the leaves, every piece riding a wind line off the screen while the rooted stem springs back. The pen drawing, washes and wind start stay as built in 1.10.0.

## Done when

- [x] c1 The gusts run into, over and past the flower and off the screen; none ends beside it evidence: acceptance C7.1 and C7.2 pass in merged pull request 396 at seven covers, and the judged wind and away frames match the mock
- [x] c2 The first gust loops round the bloom, passing behind the stem on its lower half, while the bloom turns clockwise and sheds three petal groups into it evidence: acceptance C8.1 (loop, behind part), C2.1 (clockwise turn) and C4.1 (sheds into the loop) pass in merged pull request 396, and the judged wrap frames match the mock
- [x] c3 The next two gusts take the remaining petals, the core and both leaves, and every piece rides a wind line off the screen; a line's tail never passes a piece riding it evidence: acceptance C9.1 (15 pieces ride off the screen) and C9.2 (tail stays 40 units behind) pass in merged pull request 396
- [x] c4 The stem stays rooted, bends with the gusts and springs back after the last piece leaves, as in 1.10.0 evidence: acceptance C3.1 (rooted bend, hold and spring-back) passes in merged pull request 396
- [x] c5 Today is ready at about 2.8 s on the phone; tap to skip, reduce motion, light and dark behave as in 1.10.0 evidence: acceptance C5.1 (Today ready between 2.75 and 2.81 s) and C6.1 (reduce motion) pass in merged pull request 396; opening_cover_test's tap and key skip within 0.25 s and reduce-motion crossfade tests pass in the integrated suite of pull request 397 (7769 pass, the 5 failures being unrelated goldens); the judged light and dark frames match the mock

## Where things stand

The wind carry is on main through https://github.com/SatanshuMishra/field-notes/pull/397, and the run is cleaned up and ended in ready-pr. Its unmet check U1 was five golden tests (sticker buttons, note float, meadow pages) failing on this Mac by edge-smoothing drift that main shares. The pull request carries two assumptions: the C7.1 end check is width + 100 x scale, and the 1.10.0 flight motion moved into opening_wind.dart.

## Next step

The work is done and the thread can close; a device look at the motion, skip and the landscape exit in the VM lab is an optional follow-up.

## Decisions in force

- D1 hand-off: build the wind carry as one unattended drive under slug peony-wind-carry: Hand the package to pipeline setup with ~/.mitosis/fireplace/peony-wind-carry/facts.json and start the drive; it runs unattended to the pull request, and only the owner merges.

## Open risks

- R1 Accepted by the owner, who merged without a device test: tap-to-skip, the motion itself and the faster landscape exit have not been seen on a device, and the goldens jobs had not run at merge. Bears on c5.

## Settled, do not reopen

## Where the details live

- Mock: https://claude.ai/artifact/BHvSEPRjaQAUwWZ5qijtA9 (mix: wind Wraps round the bloom, carries off The flower, piece by piece)
- Mock local copy: /private/tmp/claude-501/s/197328547674/scratchpad/wind-carry/index.html
- Code: lib/features/opening/opening_plan.dart, opening_painter.dart, opening_art.dart
- Spec package: docs/specs/peony-wind-carry.md, .decisions.md, .record.json, .items.json, and .mock/ (prototype.html, frames.html with the exit pace, and the sixteen reference frames)
- Run facts: ~/.mitosis/fireplace/peony-wind-carry/facts.json
