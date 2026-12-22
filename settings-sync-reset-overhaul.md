# settings-sync-reset-overhaul: Settings, reset, sync set-up, recording limit and Windows ARM build
Status: parked
Updated: 2026-12-22T05:43:47.460Z
Next ids: c9 D4 R8 S1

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

The owner approved the read-back. The drive holds the run on branch feat/settings-sync-reset-overhaul. All 22 Steps are built and both acceptance gates passed; the run waits for the owner to merge pull request 437 (`mitosis/reset`, a draft because of R7) and 438 (`mitosis/windows-arm`) into it; every CI check passed on both and they merge together without a conflict. Nothing is in main. Proven by tests in a throwaway worktree: reset skips onboarding because the reminder code writes `notification_permission_asked` back before the opening gate looks, so the gate treats the device as already set up; and a media file that cannot be deleted stops the reset after the entries are gone, which never reaches onboarding (matches Windows, not yet confirmed there).

## Next step

Once the owner says pull requests 437 and 438 are merged into feat/settings-sync-reset-overhaul: resume this thread, fetch, send `pipeline drive event --repo <root> --slug settings-sync-reset-overhaul --name merged`, start one background `pipeline drive wait`, and run the lab tests of R1, R2, R5 and R6 before the owner merges the final pull request.

Needs: R1, R2, R5, R6, R7.

## Decisions in force

- D1 hand-off: build the approved plan as five pull requests through the pipeline: Build the whole plan as one run with five pull requests; the Settings look goes last because it changes the same files as reset and sync set-up.
- D2 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D3 lead: validate lead: validate: the lead reason stays in the run home for a review-loop failure

## Open risks

- R3 The sync server refuses files over 2 GB (about 70 minutes of video) and the owner put server changes out of scope, so longer videos stay on the recording device and the app says so. Bears on c6.

- R1 Which file Windows refuses to delete during a reset is unconfirmed; test it in the lab with a build from this run. Bears on c2.
- R2 CI compiles the app and its installer as ARM64 Windows; installing and running it on an ARM machine is untested. Bears on c8.
- R4 mitosis built reset, sync set-up, recording and the Settings look as one branch, `mitosis/reset`, so the owner gets two part pull requests instead of the five approved, and those four areas can only merge together. Bears on c7.
- R5 The lab test with a recreated locked file, first on Windows ARM, then Android and macOS, is not part of the drive and still has to be run on a build of this branch. Bears on c2.
- R6 The reset waits for the server to drop the device with no 10-second limit, only the 30-second limit of each request, so a server that does not answer can hold the welcome pages back about 30 seconds; time it in the lab. Bears on c2.
- R7 10 accessibility sweep tests fail on `mitosis/reset` only because mitosis restored their baseline files (commit 3f15da2d); with the files of a44b96fd put back all 294 tests of the three suites pass. Put them back on the FEATURE branch after the parts merge, before main. Bears on c7.

## Settled, do not reopen

## Where the details live

- https://claude.ai/artifact/GDPquFvHeYKyrLpcvReoRe: mock-ups of the reset, sync set-up, Settings and recorder screens
- `docs/specs/settings-sync-reset-overhaul.decisions.md`: the owner's settled answers
- `docs/specs/settings-sync-reset-overhaul.record.json`: seams, criteria and Steps
- `docs/specs/settings-sync-reset-overhaul.md`: the spec
- `~/.mitosis/fireplace/prototypes/settings-sync-reset-overhaul`: the approved mock-ups and the test that proved the reset causes, for the builders
- `~/.mitosis/fireplace/settings-sync-reset-overhaul/`: the run home, with the charter and the pull request facts
