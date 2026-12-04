# petals-titles-sound-meadow: Crisp petals, a save-time title step, a sound decision and coherent meadow terrain
Status: active
Updated: 2026-12-04T22:35:47.537Z
Next ids: c5 D12 R3 S5

## Goal

Make the floating petals render crisp, move voice and video titles into a step at save time with a placeholder default, either ship real sound effects or remove the sound button, and make the meadow's snow and waterfall follow the mountain they sit on in every generated meadow.

## Done when

- [ ] c1 Floating petals render without visible pixelation at every display scale
- [ ] c2 Voice and video recorders no longer show a title field; saving asks for a title with the default shown as grey placeholder text, and the saved toast has no Add title action
- [ ] c3 Sound effects either play real sounds or the sound button is gone
- [ ] c4 Meadow snow and waterfall sit on and follow the mountain they belong to in every generated meadow

## Where things stand

The owner said to work autonomously, so interphase runs unattended (intent inferred, gaps filled as assumptions). The spec petals-naming-sound-meadow is handed off: 15 criteria, 44 named tests, 6 Steps in four MSPs (petals, naming, sound, meadow); the recordings criterion is unproven until the owner downloads them. The spec reviewer's seven findings were fixed once each (video shutter in the kept-as Step, comets kept mounted through saving, microphone closed and wake hold released at Keep, ground skirt kept from before the new pass, fall motion added to meadow_motion.dart reusing its helpers with the existing mist drift kept, weekday from calendar_month's weekdayNames, recordings preparation owned by this session's hand-over with the measured -1 dBFS and 9 dB rule). The three sounds are prepared as 44.1 kHz mono 16-bit WAVs under the existing asset names, in the session scratchpad sounds/out folder: pencil.wav is writing-short-3 at its own level, because Pencil circle on paper needed 18 to 20 dB of gain to match the glockenspiel, over the 9 dB limit; chime.wav is the glockenspiel lowered 0.95 dB to a -1.1 dBTP peak; page_turn.wav is trimmed and faded at its own level. The three sounds and their NOTICE entry are in SatanshuMishra/field-notes#399 (feat/real-sound-recordings), open for the owner to merge; it merges in any order with the run's pull requests. The pipeline drive holds the run on FEATURE branch feat/petals-naming-sound-meadow (run home ~/.mitosis/fireplace/petals-naming-sound-meadow); the code graph is stale at 91dcff4a because its rebuild stalls, so the drive plans without fresh import coupling.

## Next step

Act on what pipeline drive wait returns; the owner merges SatanshuMishra/field-notes#399 when ready.

Needs: D9, D11.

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
- Sound branch worktree: ~/.mitosis/fireplace/real-sound-recordings holds feat/real-sound-recordings; remove it with git worktree remove once the pull request merges.
- Session scratchpad: proposal2/ holds the published page, meadow.js (final generator), meadow-r1.js (round one) and seeds/ (exported meadow geometry); mtest/ holds the generator sources head.js, before.js, body.js and the fall.html close-up harness; petal/ holds the Impeller probe tests and render strips.
