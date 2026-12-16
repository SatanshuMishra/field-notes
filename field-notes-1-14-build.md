# field-notes-1-14-build: Build the approved Field Notes 1.14 canvas: onboarding, log choosers, log flowers, recorder, meadow arrows and mood flowers
Status: parked
Updated: 2026-12-16T18:03:36.097Z
Next ids: c9 D10 R3 S2

## Goal

Ship everything the owner approved on the 1.14 canvas (artifact 81d697cc-3566-4d72-a02e-c1dab66b445d) through the full lane, as reviewable pull requests that match the approved boards on macOS, Windows and Android.

## Done when

- [ ] c1 The onboarding note page matches the approved Onboarding note boards
- [ ] c2 Today, Android and narrow-window New log choosers match the approved rows (A), with labels and no captions
- [ ] c3 The note, voice and video log flowers are the approved art style option 1 drawings wherever they appear
- [ ] c4 The recorder shows the approved can't-hear-you states
- [ ] c5 The meadow arrows behave as the approved Meadow arrows board
- [ ] c6 A note has no 280-character limit
- [ ] c7 All ten mood flowers carry the approved hand-drawn lines, and rose, peony, poppy and daffodil the approved shading, in the picker, Today, planted and the meadow
- [ ] c8 The big spruce shows no green edge at night

## Where things stand

The unattended interphase spec ship-1-14-canvas is written and checked: 21 criteria (one unproven, the native mute readers), 12 Steps in five pull requests (meadow-arrows, recorder-quiet, log-drawings, hand-drawn-flowers, onboarding-note, the last stacked on log-drawings and hand-drawn-flowers). The spec is handed off (12 Steps, one unproven criterion, 21 assumptions) and the drive is building run ship-1-14-canvas from the feature branch feat/ship-1-14-canvas: all four first-wave MSPs (recorder-quiet, meadow-arrows, log-drawings, hand-drawn-flowers) were built, and review is green for all four. Pull requests are open with every check passing: meadow-arrows #422, recorder-quiet #423, log-drawings #424 (into feat/ship-1-14-canvas) and hand-drawn-flowers #425 (stacked on log-drawings). The drive parked for the owner after a Maven Central 429 failed one android run on #424, a runner fault that passed on rerun. onboarding-note is not built.

## Next step

The drive parked at lead for the owner: The Android failure on PR 424 was a Maven Central 429 rate limit on the CI runner, outside anything this run can change. The failed job was rerun, and android, macos and windows all pass on head 2ebfc5c0. The owner has since merged all four part PRs (422, 423, 424, 425) into feat/ship-1-14-canvas, and no FEATURE PR is open yet. The drive will not retry ci-fix for this failure and no code change is correct, so the run waits for the owner to resume it from post-merge.; it resumes on pipeline drive event --name resume.

## Decisions in force

- D1 hand-off: build the ship-1-14-canvas spec unattended through the full lane: Hand the spec to mitosis in one full-lane run: five MSPs (meadow-arrows, recorder-quiet, log-drawings, hand-drawn-flowers, onboarding-note), the onboarding one stacked on log-drawings and hand-drawn-flowers, with the do-not-flag entry 'tests not migrated to new design' lifted as the owner asked.
- D2 lead: build fail: retry: The referee restore is already committed on mitosis/hand-drawn-flowers, and a resume re-runs the referee check and the gate for a referee-reverted MSP. The spec now sends the stale onboarding baseline lines to the FEATURE branch after the merge, so retrying build can pass.
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D4 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D5 lead: ship fail: review: Moved the lead-added first-log region test out of meadow-arrows' file into a new file on hand-drawn-flowers, which clears the exit 7 crossing; the changed tests go to review.
- D7 lead: ship fail: retry: The owner rewrote mitosis/hand-drawn-flowers with identical content and reset its ship record. Its history no longer touches the baselines or the meadow-arrows test, and every remaining undeclared path is excused, so ship can succeed.
- D8 lead: ci-fix unfixable: park: The android check on PR 424 failed on a Maven Central 429 before compiling, which is a runner network fault. The failed job was rerun, and on the same head 2ebfc5c0 android, macos and windows now all pass. The drive will not retry ci-fix for this failure, and no code change is correct, so the run waits for the owner to resume it from ci-fix (or awaiting-merge) now that the checks are green.
- D9 lead: ci-fix unfixable: park: The Android failure on PR 424 was a Maven Central 429 rate limit on the CI runner, outside anything this run can change. The failed job was rerun, and android, macos and windows all pass on head 2ebfc5c0. The owner has since merged all four part PRs (422, 423, 424, 425) into feat/ship-1-14-canvas, and no FEATURE PR is open yet. The drive will not retry ci-fix for this failure and no code change is correct, so the run waits for the owner to resume it from post-merge.

## Open risks

- R1 The native mute readers (macOS, Windows, Android) are proven only on real hardware; the lab's microphones are silent and flutter test runs no native code. Bears on c4.
- R2 The open mac-mic-reopen-crash investigation targets the same live_audio_capture.dart; whichever lands second merges around the other. Bears on c4.

## Settled, do not reopen

- S1 mitosis reconciles an MSP from its commit history, so a Worker write it restored or a test the lead moved back out still halts ship; the drive excuses only lead-changed and records-commit paths. Cleared once by rewriting the branch history (old tip kept at refs/backups/ship-1-14-canvas/hand-drawn-flowers, state backups *.before-rewrite.json in the run home); the lasting fix belongs in the drive.

## Where the details live

- Canvas: artifact 81d697cc-3566-4d72-a02e-c1dab66b445d holds every approved board; page Mood flowers holds the flower boards
- Prototype drawings: /private/tmp/claude-501/s/569118709128/scratchpad/art holds n.mjs (log flowers), hf.mjs (hand-drawn stroke recipe), deep2.mjs (mood flower shading)
- Spruce night bug: lib/features/garden/scene/meadow_forest.dart:116 clips the night tip with a plain triangle
- Spec package: docs/specs/ship-1-14-canvas.{md,decisions.md,record.json,items.json} and docs/specs/ship-1-14-canvas.mock/ (board PNGs, log_flowers.json, prototype art code)
- Run home: ~/.mitosis/fireplace/ship-1-14-canvas/ (charter, run.zsh, facts.json, do-not-flag.md)
