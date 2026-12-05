# petals-titles-sound-meadow: Crisp petals, a save-time title step, a sound decision and coherent meadow terrain
Status: parked
Updated: 2026-12-05T06:16:49.360Z
Next ids: c5 D12 R3 S5

## Goal

Make the floating petals render crisp, move voice and video titles into a step at save time with a placeholder default, either ship real sound effects or remove the sound button, and make the meadow's snow and waterfall follow the mountain they sit on in every generated meadow.

## Done when

- [~] c1 Floating petals render without visible pixelation at every display scale struck: the cached-sprite fix is on main via SatanshuMishra/field-notes#400 and #404 with its tests passing, but no one has looked at it on a screen because the owner merged without the VM lab product test, and R1 (display density) stays unconfirmed
- [x] c2 Voice and video recorders no longer show a title field; saving asks for a title with the default shown as grey placeholder text, and the saved toast has no Add title action evidence: On main via SatanshuMishra/field-notes#401 and #404: kept_as_flow_test, kept_grey_name_on_leave_test and kept_stage_test pass in the integrated suite (7845 pass); no title field while recording, Kept as with the weekday and part-of-day grey name, and no Add a title toast action.
- [x] c3 Sound effects either play real sounds or the sound button is gone evidence: Real CC0 recordings on main via SatanshuMishra/field-notes#399; the chime and page-turn triggers landed via #401 and #402 (kept_as_flow_test chime checks and page_turn_cue_test pass).
- [x] c4 Meadow snow and waterfall sit on and follow the mountain they belong to in every generated meadow evidence: On main via SatanshuMishra/field-notes#403 and #404: meadow_climate, meadow_snow, meadow_falls, meadow_fall_cleft, meadow_fall_lake and meadow_rebalance tests pass, and the meadow goldens were re-recorded and pass in CI.

## Where things stand

The spec petals-naming-sound-meadow is handed off: 15 criteria, 44 named tests, 6 Steps in four MSPs (petals, naming, sound, meadow), written unattended with intent inferred and gaps filled as assumptions. The three real recordings and their NOTICE entry are on main (SatanshuMishra/field-notes#399, merged); planting a mood plays the new pencil sound, and the chime and page turn play once the run's naming and sound pull requests add their triggers. The pipeline drive built and reviewed the four MSPs on FEATURE branch feat/petals-naming-sound-meadow (run home ~/.mitosis/fireplace/petals-naming-sound-meadow) and rests in awaiting-merge with four pull requests open against it: petals SatanshuMishra/field-notes#400, naming SatanshuMishra/field-notes#401 (draft), sound SatanshuMishra/field-notes#402 and meadow SatanshuMishra/field-notes#403; review rounds were petals 1, sound 1, naming 2 and meadow 3. Naming opened as a draft because blocker U1 (four tests that fail only on its branch) was classed blocked: one stale accessibility baseline line ('Add a title' text contrast for i12-voice-input-panel in test/accessibility/baselines/immersive/android-dark.txt) is the owner's to remove, since no Step or fix may write baselines; the other three are stale test expectations the fix round skipped with it: states_library_test lacks the new c22-voice-kept and c23-video-kept ids, and recorder_header_layout_test still pins the reflection question at 152 and 168 px, which moved up 44 px to 108 and 124 when the title row was removed. With the owner's go-ahead all four were fixed on mitosis/naming in 8f36df11 (baseline line removed, two state ids added, question pinned at 108 and 124 px with the tests renamed to the close row); the three test files and the capture sweep pass locally (467 tests). Sound's first Android CI job failed on a Gradle plugin download error, not its code, and was re-run. The owner merged all four MSP pull requests; the drive integrated them and ended in draft-pr with FEATURE pull request SatanshuMishra/field-notes#404 (draft) into main. Its unmet checks are naming round-2 U1 (fixed since in 8f36df11) and feature round-1 U1: four golden tests (sticker_button primary, secondary and danger, note_float right 1x) fail on this Mac with identical pixel counts on main, the same platform text-rendering limit seen in recorder-player-polish and the peony runs, while CI's macos-latest goldens job is the authority. The integrated suite passed 7845 tests; the VM lab product test was not run. The version was left at 1.0.0, as releases are cut by tag. The owner merged #404 into main at 1577462b without the VM lab product test; the drive's clean-up removed the run's branches and worktrees and the run ended in ready-pr.

## Next step

None for this thread: the work is on main. If the petals still look pixelated on the owner's screen, open a new thread from R1 with the screen's density and engine.

Needs: R1.

## Decisions in force

- D1 Petals: cached supersampled pictures: Owner approved the cached-picture fix as recommended; it ships together with the other three fixes.
- D6 Waterfall: approved as shown in the final mock-up: Approved as shown. Each fall is fed by a snow tongue or spring through a widening stream, curves over the lip, drops through a wet-rock cleft in the forest to the lake surface, and keeps the app's streak flow (5/9 dash at 28 px per 1.1 s, 3/13 at 32 px per 0.91 s), foam pool and 18-second drifting mist, adding 8 rising droplets, 3 puffs and 2 rings per fall. Wet meadows (moisture above 0.55) get a second fall at 0.62 volume where another gully reaches the lake at least 130 px away. Fall randomness uses its own seeded generators.
- D7 Naming: concept D with weekday and part of day as the suggested name: Concept D, Kept as: Keep saves at once, the status line becomes Kept as over a hand-inked rule, the grey default is weekday and part of day, typing replaces it, Save stands where Keep was, Esc or back keeps the grey name, and the saved toast has no Add a title action.
- D8 Existing meadows: rebalance every meadow once: Every meadow is regenerated with the new generator; the far range, forest, lake, sky and flowers stay as they are, and the same seed always gives the same meadow.
- D9 hand-off: build the petals-naming-sound-meadow spec through the pipeline drive: Hand the spec to pipeline setup and the drive: 6 Steps in four MSPs (petals, naming, sound, meadow), 15 criteria with 44 named tests, criterion 5.10 (the recordings) unproven until the owner downloads them; the drive carries the run to pull requests and never merges.
- D10 repair: plan fail: amend-spec: Plan refused to start because the spec's kept-as Step lists six files under test/accessibility/baselines/ (capture android-light, macos-dark, macos-light, windows-dark, windows-light and immersive android-dark) in its write set, these match the referee marker *baseline*, and no Step may write the referee; only a spec amendment can change a Step's files (no build has started yet), so a rerun or a run-home correction would hit the same validation.
- D11 Sound: writing-short-3 for planting a mood: The owner chose writing-short-3. The shipped sounds are writing-short-3 for planting a mood (pencil.wav), Glockenspiel note for keeping a voice or video log (chime.wav), and Quiet page turn for moving to another day (page_turn.wav), each 44.1 kHz mono 16-bit under the existing asset names.

## Open risks

- R1 Owner's display density is unknown; if the pixelation was seen on a Retina screen or on Windows (Skia), the cached-picture fix may not be the whole cause. Bears on c1.

## Settled, do not reopen

- S1 Round one's naming concepts A, B and C are rejected: A and C were bland; B's stock props (instant photo, tape label, tilted keepsake) and the app offering a name as its own made it feel generated.
- S2 A rounded name field with a send button reads as a chat box.
- S3 Two-step waterfalls read as a sword guard at meadow scale with a ledge, a splash or a foam pool between steps; falls are one drop.
- S4 A fall that ends in the forest above the lake, or is drawn still, reads as the waterfall removed; every fall reaches the lake surface with its flow, foam and mist.

## Where the details live

- Spec files: docs/specs/petals-naming-sound-meadow.md, .decisions.md, .record.json, .items.json, and .mock/ (approved page, meadow generator sources, reference-value scripts).
- Run facts: ~/.mitosis/fireplace/petals-naming-sound-meadow/facts.json.
- Proposal page: claude-artifacts slug 8dcaa84f-8c87-450a-b1ee-c028f5796ab9 (final mock-up: animated meadow and waterfall comparisons, naming D mock-ups, remaining choices).
- Sounds: /private/tmp/claude-501/s/833439560856/scratchpad/sounds/ holds the four Freesound originals (dl-<id>/) and the measure and process scripts (scripts/); a reboot can clear it.
- Session scratchpad: proposal2/ holds the published page, meadow.js (final generator), meadow-r1.js (round one) and seeds/ (exported meadow geometry); mtest/ holds the generator sources head.js, before.js, body.js and the fall.html close-up harness; petal/ holds the Impeller probe tests and render strips.
