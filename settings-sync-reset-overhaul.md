# settings-sync-reset-overhaul: Settings, reset, sync set-up, recording limit and Windows ARM build
Status: parked
Updated: 2026-12-22T07:52:53.845Z
Next ids: c9 D6 R9 S1

## Goal

Fix the owner's six reported areas: the broken Sync & storage icon; Reset application (confirmation, return to onboarding, clear wording, second confirmation for deleting from the server); Start syncing inputs and the 8-word order; the 30-minute recording limit with auto-pause on silence; the look of every Settings modal and the Voice page; and a dedicated Windows ARM64 build.

## Done when

- [x] c1 The Sync & storage icon draws correctly on the Android settings page and everywhere else it appears evidence: seen in the lab on Android, Windows and macOS on 2026-12-22
- [x] c2 Reset application asks for confirmation every time and lands on the first onboarding page after one confirmation on Android, Windows and macOS evidence: lab runs on all three on 2026-12-22, with an undeletable file on Windows and macOS
- [x] c3 Deleting from everywhere needs a second, separate confirmation evidence: lab run on Windows against a lab relay, account shown as erased
- [x] c4 The server address starts with https:// and the invite code formats itself when typed or pasted evidence: typed on Windows and Android, pasted on Windows, both codes accepted by a lab relay
- [x] c5 The 8 pairing words read in the same column order on both devices evidence: both pages seen on Windows, the entry page on Android
- [ ] c6 Voice and video recordings have no 30-minute limit and auto-pause after repeated silence warnings
- [ ] c7 Every Settings modal, the Start syncing page and the Voice page match the app's look on phone and desktop
- [ ] c8 A release ships a native Windows ARM64 build that installs and runs

## Where things stand

The drive holds the run on branch feat/settings-sync-reset-overhaul, where both part pull requests, 437 and 438, are merged and tested together before it opens the FEATURE pull request. Nothing is in main. The owner has the lab results, is asked not to merge the FEATURE pull request before its ARM build is tested, and chose to have the silent-server wait and the cut-off word box fixed before that merge: both fixes are on the FEATURE branch, proven by tests but not yet seen in the running app, and the drive is testing and reviewing that branch. Unchecked in the lab: recording and silence pausing (no working microphone) and the sync pages on macOS. CI's pull request APK is the Play version without sync; build with `flutter build apk --release -P fieldNotesSelfUpdate=true` to test sync pages on Android. Letters on the Data page look garbled on the macOS lab machine in 1.16.0 as well as the new build, so this change did not cause it; the owner is asked to look on a real Mac.

## Next step

The drive entered draft-pr and the run has ended: draft FEATURE pull request; defects remain: msp reset round 4 blocked: U1: the suite fails on python default with tests that do not fail on the base: test/accessibility/settings_sweep_test.dart: every settings state loads and matches its baseline matches the android-dark baseline; test/accessibility/settings_sweep_test.dart: every settings state loads and matches its baseline matches the android-light baseline; test/accessibility/settings_sweep_test.dart: every settings state loads and matches its baseline matches the macos-dark baseline; test/accessibility/settings_sw. After the owner merges it, pipeline drive event --name feature-merged runs clean-up.

## Decisions in force

- D1 hand-off: build the approved plan as five pull requests through the pipeline: Build the whole plan as one run with five pull requests; the Settings look goes last because it changes the same files as reset and sync set-up.
- D2 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D3 lead: validate lead: validate: the lead reason stays in the run home for a review-loop failure
- D4 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D5 lead: integrate unproven: validate: Both unproven paths come from the lighthouse profile marking Voice recorder unavailable because no lab guest has a microphone, which is outside the run. The voice tests pass on the FEATURE branch and nothing was changed.

## Open risks

- R3 The sync server refuses files over 2 GB (about 70 minutes of video) and the owner put server changes out of scope, so longer videos stay on the recording device and the app says so. Bears on c6.

- R1 Which file Windows refused to delete on the owner's own PC is unknown; the lab test held a journal photo, and the new reset no longer depends on any file being deletable. Bears on c2.
- R2 The ARM64 installer of pull request 438 installs and runs natively in the lab (every app file ARM64), but that build has the old reset code; the first ARM build with all changes comes from the FEATURE pull request's CI and is untested. Bears on c8.
- R4 mitosis built reset, sync set-up, recording and the Settings look as one branch, `mitosis/reset`, so the owner gets two part pull requests instead of the five approved, and those four areas can only merge together. Bears on c7.

## Settled, do not reopen

## Where the details live

- https://claude.ai/artifact/GDPquFvHeYKyrLpcvReoRe: mock-ups of the reset, sync set-up, Settings and recorder screens
- `docs/specs/settings-sync-reset-overhaul.decisions.md`: the owner's settled answers
- `docs/specs/settings-sync-reset-overhaul.record.json`: seams, criteria and Steps
- `docs/specs/settings-sync-reset-overhaul.md`: the spec
- `~/.mitosis/fireplace/prototypes/settings-sync-reset-overhaul`: the approved mock-ups and the test that proved the reset causes, for the builders
- `~/.mitosis/fireplace/settings-sync-reset-overhaul/`: the run home, with the charter and the pull request facts
