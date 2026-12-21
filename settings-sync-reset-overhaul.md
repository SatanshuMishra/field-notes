# settings-sync-reset-overhaul: Settings, reset, sync set-up, recording limit and Windows ARM build
Status: active
Updated: 2026-12-21T23:09:46.258Z
Next ids: c9 D2 R6 S1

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

The owner approved the read-back. The drive holds the build run on branch feat/settings-sync-reset-overhaul: 22 Steps, 29 criteria, 89 tests. Nothing is merged. Proven by tests in a throwaway worktree: reset skips onboarding because the reminder code writes `notification_permission_asked` back before the opening gate looks, so the gate treats the device as already set up; and a media file that cannot be deleted stops the reset after the entries are gone, which never reaches onboarding (matches Windows, not yet confirmed there). With sync off the reset never asks for typing. The sync icon arrowheads are 3 units off in `lib/design/icons/settings_icons.dart`. Start syncing paints `colors.page` instead of the app background. The Voice page reuses the recorder pop-up rows.

## Next step

When pipeline drive wait returns, tell the owner its next sentence and the open pull requests, and act on the state it names.

## Decisions in force

- D1 hand-off: build the approved plan as five pull requests through the pipeline: Build the whole plan as one run with five pull requests; the Settings look goes last because it changes the same files as reset and sync set-up.

## Open risks

- R3 The sync server refuses files over 2 GB (about 70 minutes of video) and the owner put server changes out of scope, so longer videos stay on the recording device and the app says so. Bears on c6.

- R1 Which file Windows refuses to delete during a reset is unconfirmed; test it in the lab with a build from this run. Bears on c2.
- R2 Whether the app compiles and runs as ARM64 Windows is untested; plugins compile with warnings as errors there. Bears on c8.
- R4 The Settings look now also builds on the recording pull request, because the Sync & storage page shows the count of over-long videos; the owner approved it as building on reset and sync set-up only. Bears on c7.
- R5 The lab test with a recreated locked file, first on Windows ARM, then Android and macOS, is not part of the drive and still has to be run on a build of this branch. Bears on c2.

## Settled, do not reopen

## Where the details live

- https://claude.ai/artifact/GDPquFvHeYKyrLpcvReoRe: mock-ups of the reset, sync set-up, Settings and recorder screens
- `docs/specs/settings-sync-reset-overhaul.decisions.md`: the owner's settled answers
- `docs/specs/settings-sync-reset-overhaul.record.json`: seams, criteria and Steps
- `docs/specs/settings-sync-reset-overhaul.md`: the spec
- `~/.mitosis/fireplace/prototypes/settings-sync-reset-overhaul`: the approved mock-ups and the test that proved the reset causes, for the builders
- `~/.mitosis/fireplace/settings-sync-reset-overhaul/`: the run home, with the charter and the pull request facts
