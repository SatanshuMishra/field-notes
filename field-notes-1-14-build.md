# field-notes-1-14-build: Build the approved Field Notes 1.14 canvas: onboarding, log choosers, log flowers, recorder, meadow arrows and mood flowers
Status: active
Updated: 2026-12-16T13:02:25.562Z
Next ids: c9 D7 R3 S1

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

The unattended interphase spec ship-1-14-canvas is written and checked: 21 criteria (one unproven, the native mute readers), 12 Steps in five pull requests (meadow-arrows, recorder-quiet, log-drawings, hand-drawn-flowers, onboarding-note, the last stacked on log-drawings and hand-drawn-flowers). The spec is handed off (12 Steps, one unproven criterion, 21 assumptions) and the drive is building run ship-1-14-canvas from the feature branch feat/ship-1-14-canvas: the first wave builds recorder-quiet, meadow-arrows, log-drawings and hand-drawn-flowers in six lanes, all six started and none of the four finished; onboarding-note is not in it.

## Next step

The drive parked at lead for the owner: Ship cannot succeed again under the current tools. mitosis reconciles from commit history and never force-pushes. The hand-drawn-flowers branch history holds writes to four referee baselines that a Worker made and mitosis restored, plus Lane 5's needed meadow_plants.dart write and the earlier lead's touch of a test file meadow-arrows owns. The drive excuses only paths in the lead's net diff or the records commit, so it halts on those five paths on every retry, and the crossing would also hold the MSP. The owner can resolve it in either of two ways. They can change the drive so it excuses a net-empty or already-reviewed undeclared path or crossing. Or they can rewrite and force-push mitosis/hand-drawn-flowers without those history touches, clear mitosis's pushed record, and resume ship.; it resumes on pipeline drive event --name resume.

## Decisions in force

- D1 hand-off: build the ship-1-14-canvas spec unattended through the full lane: Hand the spec to mitosis in one full-lane run: five MSPs (meadow-arrows, recorder-quiet, log-drawings, hand-drawn-flowers, onboarding-note), the onboarding one stacked on log-drawings and hand-drawn-flowers, with the do-not-flag entry 'tests not migrated to new design' lifted as the owner asked.
- D2 lead: build fail: retry: The referee restore is already committed on mitosis/hand-drawn-flowers, and a resume re-runs the referee check and the gate for a referee-reverted MSP. The spec now sends the stale onboarding baseline lines to the FEATURE branch after the merge, so retrying build can pass.
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D4 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D5 lead: ship fail: review: Moved the lead-added first-log region test out of meadow-arrows' file into a new file on hand-drawn-flowers, which clears the exit 7 crossing; the changed tests go to review.
- D6 lead: ship fail: park: Ship cannot succeed again under the current tools. mitosis reconciles from commit history and never force-pushes. The hand-drawn-flowers branch history holds writes to four referee baselines that a Worker made and mitosis restored, plus Lane 5's needed meadow_plants.dart write and the earlier lead's touch of a test file meadow-arrows owns. The drive excuses only paths in the lead's net diff or the records commit, so it halts on those five paths on every retry, and the crossing would also hold the MSP. The owner can resolve it in either of two ways. They can change the drive so it excuses a net-empty or already-reviewed undeclared path or crossing. Or they can rewrite and force-push mitosis/hand-drawn-flowers without those history touches, clear mitosis's pushed record, and resume ship.

## Open risks

- R1 The native mute readers (macOS, Windows, Android) are proven only on real hardware; the lab's microphones are silent and flutter test runs no native code. Bears on c4.
- R2 The open mac-mic-reopen-crash investigation targets the same live_audio_capture.dart; whichever lands second merges around the other. Bears on c4.

## Settled, do not reopen

## Where the details live

- Canvas: artifact 81d697cc-3566-4d72-a02e-c1dab66b445d holds every approved board; page Mood flowers holds the flower boards
- Prototype drawings: /private/tmp/claude-501/s/569118709128/scratchpad/art holds n.mjs (log flowers), hf.mjs (hand-drawn stroke recipe), deep2.mjs (mood flower shading)
- Spruce night bug: lib/features/garden/scene/meadow_forest.dart:116 clips the night tip with a plain triangle
- Spec package: docs/specs/ship-1-14-canvas.{md,decisions.md,record.json,items.json} and docs/specs/ship-1-14-canvas.mock/ (board PNGs, log_flowers.json, prototype art code)
- Run home: ~/.mitosis/fireplace/ship-1-14-canvas/ (charter, run.zsh, facts.json, do-not-flag.md)
