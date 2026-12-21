# settings-sync-reset-overhaul: Settings, reset, sync set-up, recording limit and Windows ARM build
Status: active
Updated: 2026-12-21T21:35:39.657Z
Next ids: c9 D1 R1 S1

## Goal

Fix the owner's six reported areas: the broken Sync & storage icon; Reset application (confirmation, return to onboarding, clear wording, second confirmation for deleting from the server); Start syncing inputs and the 8-word order; the 30-minute recording limit with auto-pause on silence; the look of every Settings modal and the Voice page; and a dedicated Windows ARM64 build.

## Done when

- [ ] c1 The Sync & storage icon draws correctly on the Android settings page and everywhere else it appears
- [ ] c2 Reset application asks for confirmation every time and lands on the first onboarding page after one confirmation on Android, Windows and macOS
- [ ] c3 Deleting from everywhere needs a second, separate confirmation
- [ ] c4 The server address starts with https:// and the invite code formats itself when typed or pasted
- [ ] c5 The 8 pairing words read in the same column order on both devices
- [ ] c6 Voice and video recordings have no 30-minute limit and auto-pause after repeated silence warnings
- [ ] c7 Every Settings modal, the Start syncing page and the Voice page match the app's look on phone and desktop
- [ ] c8 A release ships a native Windows ARM64 build that installs and runs

## Where things stand

Not started.

## Next step

Prove the reset cause with a failing test, then invoke interphase in the full lane with the owner's request ending "Interview me first." and hold the one interview round.

## Decisions in force

## Open risks

## Settled, do not reopen

## Where the details live
