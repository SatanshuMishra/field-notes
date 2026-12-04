# petals-titles-sound-meadow: Crisp petals, a save-time title step, a sound decision and coherent meadow terrain
Status: active
Updated: 2026-12-04T21:48:30.501Z
Next ids: c5 D10 R3 S5

## Goal

Make the floating petals render crisp, move voice and video titles into a step at save time with a placeholder default, either ship real sound effects or remove the sound button, and make the meadow's snow and waterfall follow the mountain they sit on in every generated meadow.

## Done when

- [ ] c1 Floating petals render without visible pixelation at every display scale
- [ ] c2 Voice and video recorders no longer show a title field; saving asks for a title with the default shown as grey placeholder text, and the saved toast has no Add title action
- [ ] c3 Sound effects either play real sounds or the sound button is gone
- [ ] c4 Meadow snow and waterfall sit on and follow the mountain they belong to in every generated meadow

## Where things stand

The owner said to work autonomously, so interphase runs unattended (intent inferred, gaps filled as assumptions). The spec petals-naming-sound-meadow is handed off: 15 criteria, 44 named tests, 6 Steps in four MSPs (petals, naming, sound, meadow); the recordings criterion is unproven until the owner downloads them. The spec reviewer's seven findings were fixed once each (video shutter in the kept-as Step, comets kept mounted through saving, microphone closed and wake hold released at Keep, ground skirt kept from before the new pass, fall motion added to meadow_motion.dart reusing its helpers with the existing mist drift kept, weekday from calendar_month's weekdayNames, recordings preparation owned by this session's hand-over with the measured -1 dBFS and 9 dB rule). No app code changed yet. pipeline setup is running in the background and is held up by a graphify rebuild whose one worker spins with no output; the refresh hook's 30-minute stall watchdog ends it, after which setup records a stale-graph problem and continues. The run's subject is "add crisp petals, naming on keep, sounds and new meadows" (the longer one exceeded the 72-character title limit).

## Next step

When the background pipeline setup exits, fix any problem it names and rerun it, then run pipeline drive supervisor, pipeline drive start for slug petals-naming-sound-meadow, and pipeline drive wait in the background.

Needs: D9, R2.

## Decisions in force

- D1 Petals: cached supersampled pictures: Owner approved the cached-picture fix as recommended; it ships together with the other three fixes.
- D2 Sound: keep it, with real CC0 recordings: Keep sound. Mood planting uses Pencil circle on paper (SholeColtis, Freesound 683423) boosted to be audible only if the boost keeps its quality, otherwise writing-short-3 (newagesoup, Freesound 335510) as is. Chime on saving a voice or video log: Glockenspiel note. Page turn: Quiet page turn. Ships together with the other fixes.
- D6 Waterfall: approved as shown in the final mock-up: Approved as shown. Each fall is fed by a snow tongue or spring through a widening stream, curves over the lip, drops through a wet-rock cleft in the forest to the lake surface, and keeps the app's streak flow (5/9 dash at 28 px per 1.1 s, 3/13 at 32 px per 0.91 s), foam pool and 18-second drifting mist, adding 8 rising droplets, 3 puffs and 2 rings per fall. Wet meadows (moisture above 0.55) get a second fall at 0.62 volume where another gully reaches the lake at least 130 px away. Fall randomness uses its own seeded generators.
- D7 Naming: concept D with weekday and part of day as the suggested name: Concept D, Kept as: Keep saves at once, the status line becomes Kept as over a hand-inked rule, the grey default is weekday and part of day, typing replaces it, Save stands where Keep was, Esc or back keeps the grey name, and the saved toast has no Add a title action.
- D8 Existing meadows: rebalance every meadow once: Every meadow is regenerated with the new generator; the far range, forest, lake, sky and flowers stay as they are, and the same seed always gives the same meadow.
- D9 hand-off: build the petals-naming-sound-meadow spec through the pipeline drive: Hand the spec to pipeline setup and the drive: 6 Steps in four MSPs (petals, naming, sound, meadow), 15 criteria with 44 named tests, criterion 5.10 (the recordings) unproven until the owner downloads them; the drive carries the run to pull requests and never merges.

## Open risks

- R1 Owner's display density is unknown; if the pixelation was seen on a Retina screen or on Windows (Skia), the cached-picture fix may not be the whole cause. Bears on c1.
- R2 Freesound downloads need the owner's sign-in; sound files cannot land until the owner downloads them or approves each download. Bears on c3.

## Settled, do not reopen

- S1 Round one's naming concepts A, B and C are rejected: A and C were bland; B's stock props (instant photo, tape label, tilted keepsake) and the app offering a name as its own made it feel generated.
- S2 A rounded name field with a send button reads as a chat box.
- S3 Two-step waterfalls read as a sword guard at meadow scale with a ledge, a splash or a foam pool between steps; falls are one drop.
- S4 A fall that ends in the forest above the lake, or is drawn still, reads as the waterfall removed; every fall reaches the lake surface with its flow, foam and mist.

## Where the details live

- Spec files: docs/specs/petals-naming-sound-meadow.md, .decisions.md, .record.json, .items.json, and .mock/ (approved page, meadow generator sources, reference-value scripts).
- Run facts: ~/.mitosis/fireplace/petals-naming-sound-meadow/facts.json.
- Proposal page: claude-artifacts slug 8dcaa84f-8c87-450a-b1ee-c028f5796ab9 (final mock-up: animated meadow and waterfall comparisons, naming D mock-ups, remaining choices).
- Session scratchpad: proposal2/ holds the published page, meadow.js (final generator), meadow-r1.js (round one) and seeds/ (exported meadow geometry); mtest/ holds the generator sources head.js, before.js, body.js and the fall.html close-up harness; petal/ holds the Impeller probe tests and render strips.
