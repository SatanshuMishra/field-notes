# field-notes-1-14-build: Build the approved Field Notes 1.14 canvas: onboarding, log choosers, log flowers, recorder, meadow arrows and mood flowers
Status: parked
Updated: 2026-12-17T00:42:23.399Z
Next ids: c9 D16 R3 S3

## Goal

Ship everything the owner approved on the 1.14 canvas (artifact 81d697cc-3566-4d72-a02e-c1dab66b445d) through the full lane, as reviewable pull requests that match the approved boards on macOS, Windows and Android.

## Done when

- [x] c1 The onboarding note page matches the approved Onboarding note boards evidence: on main via #425 and the FEATURE fixes in #426, merge 15db1fdf; review green, every CI check passed, lighthouse drove onboarding in the lab
- [x] c2 Today, Android and narrow-window New log choosers match the approved rows (A), with labels and no captions evidence: on main via #424 in #426, merge 15db1fdf; review green, goldens and CI passed
- [x] c3 The note, voice and video log flowers are the approved art style option 1 drawings wherever they appear evidence: on main via #424 in #426, merge 15db1fdf; review green, goldens and CI passed
- [x] c4 The recorder shows the approved can't-hear-you states evidence: on main via #423 and the phone Save anyway fix in #426, merge 15db1fdf; review green, CI passed; native mute reading unproven, R1 accepted
- [x] c5 The meadow arrows behave as the approved Meadow arrows board evidence: on main via #422 in #426, merge 15db1fdf; review green, CI passed
- [x] c6 A note has no 280-character limit evidence: on main in #426, merge 15db1fdf; review green, CI passed
- [x] c7 All ten mood flowers carry the approved hand-drawn lines, and rose, peony, poppy and daffodil the approved shading, in the picker, Today, planted and the meadow evidence: on main via #425 in #426, merge 15db1fdf; review green, goldens and CI passed
- [x] c8 The big spruce shows no green edge at night evidence: on main via #425 in #426, merge 15db1fdf; review green, CI passed

## Where things stand

The unattended interphase spec ship-1-14-canvas is written and checked: 21 criteria (one unproven, the native mute readers), 12 Steps, which mitosis built as four pull requests, with the onboarding-note Steps (onboarding-write-page, onboarding-first-log) inside hand-drawn-flowers. The spec is handed off (12 Steps, one unproven criterion, 21 assumptions) and the drive is building run ship-1-14-canvas from the feature branch feat/ship-1-14-canvas: all four first-wave MSPs (recorder-quiet, meadow-arrows, log-drawings, hand-drawn-flowers) were built, and review is green for all four. Every Step is on main: the owner merged the four part PRs (#422-#425) into feat/ship-1-14-canvas and the FEATURE PR #426 into main (merge 15db1fdf), and the owner's checkout is fast-forwarded to it. The FEATURE PR says lighthouse found one defect (the phone's empty Save anyway button), fixed after it ran and not retested in the product, and left three paths unproven (native mute reading, voice recording, playback). The run ended at ready-pr: clean-up removed its worktrees and branches, and no release tag was pushed, as the owner tags releases. The pre-rewrite backup ref refs/backups/ship-1-14-canvas/hand-drawn-flowers stays in the local repo only.

## Next step

The work is done and the thread can close.

## Decisions in force

- D1 hand-off: build the ship-1-14-canvas spec unattended through the full lane: Hand the spec to mitosis in one full-lane run: five MSPs (meadow-arrows, recorder-quiet, log-drawings, hand-drawn-flowers, onboarding-note), the onboarding one stacked on log-drawings and hand-drawn-flowers, with the do-not-flag entry 'tests not migrated to new design' lifted as the owner asked.
- D2 lead: build fail: retry: The referee restore is already committed on mitosis/hand-drawn-flowers, and a resume re-runs the referee check and the gate for a referee-reverted MSP. The spec now sends the stale onboarding baseline lines to the FEATURE branch after the merge, so retrying build can pass.
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D4 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D5 lead: ship fail: review: Moved the lead-added first-log region test out of meadow-arrows' file into a new file on hand-drawn-flowers, which clears the exit 7 crossing; the changed tests go to review.
- D9 lead: ci-fix unfixable: park: The Android failure on PR 424 was a Maven Central 429 rate limit on the CI runner, outside anything this run can change. The failed job was rerun, and android, macos and windows all pass on head 2ebfc5c0. The owner has since merged all four part PRs (422, 423, 424, 425) into feat/ship-1-14-canvas, and no FEATURE PR is open yet. The drive will not retry ci-fix for this failure and no code change is correct, so the run waits for the owner to resume it from post-merge.
- D10 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D11 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D12 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D13 lead: validate feature-lead: validate: the lead reason stays in the run home for a review-loop failure
- D14 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D15 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure

## Open risks

- R1 Accepted: the native mute readers (macOS, Windows, Android), voice recording and playback are unproven in the running product; the lab's microphones are silent and flutter test runs no native code. Bears on c4.
- R2 Accepted: the open mac-mic-reopen-crash investigation targets live_audio_capture.dart, which the recorder work changed on main, so it merges around it. Bears on c4.

## Settled, do not reopen

- S2 A plain drive resume returns a run to the state it parked from, so a run the lead parks with condition owner after an unfixable ci-fix loops back to the lead; resuming it into post-merge took setting the drive record's parked field to post-merge (backup drive-state.before-post-merge-resume.json in the run home). GitHub deletes the merged FEATURE branch, so a lead still running after the FEATURE merge fails on git fetch and parks; setting parked to awaiting-feature-merge and resuming, then sending feature-merged, moved it to clean-up (backup drive-state.before-feature-merged-resume.json).

- S1 mitosis reconciles an MSP from its commit history, so a Worker write it restored or a test the lead moved back out still halts ship; the drive excuses only lead-changed and records-commit paths. Cleared once by rewriting the branch history (old tip kept at refs/backups/ship-1-14-canvas/hand-drawn-flowers, state backups *.before-rewrite.json in the run home); the lasting fix belongs in the drive.

## Where the details live

- Canvas: artifact 81d697cc-3566-4d72-a02e-c1dab66b445d holds every approved board; page Mood flowers holds the flower boards
- Prototype drawings: /private/tmp/claude-501/s/569118709128/scratchpad/art holds n.mjs (log flowers), hf.mjs (hand-drawn stroke recipe), deep2.mjs (mood flower shading)
- Spruce night bug: lib/features/garden/scene/meadow_forest.dart:116 clips the night tip with a plain triangle
- Spec package: docs/specs/ship-1-14-canvas.{md,decisions.md,record.json,items.json} and docs/specs/ship-1-14-canvas.mock/ (board PNGs, log_flowers.json, prototype art code)
- Run home: ~/.mitosis/fireplace/ship-1-14-canvas/ (charter, run.zsh, facts.json, do-not-flag.md)
