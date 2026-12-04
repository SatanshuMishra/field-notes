# petals-titles-sound-meadow: Crisp petals, a save-time title step, a sound decision and coherent meadow terrain
Status: active
Updated: 2026-12-04T20:26:18.741Z
Next ids: c5 D5 R3 S4

## Goal

Make the floating petals render crisp, move voice and video titles into a step at save time with a placeholder default, either ship real sound effects or remove the sound button, and make the meadow's snow and waterfall follow the mountain they sit on in every generated meadow.

## Done when

- [ ] c1 Floating petals render without visible pixelation at every display scale
- [ ] c2 Voice and video recorders no longer show a title field; saving asks for a title with the default shown as grey placeholder text, and the saved toast has no Add title action
- [ ] c3 Sound effects either play real sounds or the sound button is gone
- [ ] c4 Meadow snow and waterfall sit on and follow the mountain they belong to in every generated meadow

## Where things stand

Petals (D1), sound (D2) and the meadow's structure-reading rules (D3) are approved. Round-two proposal page published on the same artifact, version 1796415351-393b: meadow v2 generator (one climate per meadow, snow depth from height with rock spurs and gully tongues, no fringe, one continuous fall fed by a widening stream, four compositions that rescale front and back range heights) and two new naming concepts, D Kept as (the status line becomes a fill-in line; recommended) and E Its own card (the real Today card rises with its name line open). Suggested name recommended as weekday and part of day, for example Friday evening. Balancing changes existing meadows' range heights once; the page offers rebalance-all (recommended) or a stored generator version. No code changed.

## Next step

Wait for the owner's round-two choices (naming concept and suggested name, meadow round two, existing meadows) and the four Freesound originals in a folder they name. Then run the pencil boost test (match the glockenspiel's loudness with peaks below -1 dBFS; fall back to writing-short-3 if hiss becomes audible or the gain exceeds 9 dB), copy the scratchpad prototypes into the run, and start the full-lane pipeline with all four fixes.

Needs: D1, D2, D3, R2.

## Decisions in force

- D1 Petals: cached supersampled pictures: Owner approved the cached-picture fix as recommended; it ships together with the other three fixes.
- D2 Sound: keep it, with real CC0 recordings: Keep sound. Mood planting uses Pencil circle on paper (SholeColtis, Freesound 683423) boosted to be audible only if the boost keeps its quality, otherwise writing-short-3 (newagesoup, Freesound 335510) as is. Chime on saving a voice or video log: Glockenspiel note. Page turn: Quiet page turn. Ships together with the other fixes.
- D3 Meadow: structure-reading rules approved, refinements in round two: Round one's structure-reading rules stand. Round two refines them: one climate (temperature, moisture) per meadow, snow depth from height with rock spurs and gully tongues, no hanging fringe, one continuous waterfall fed by a widening stream, and four compositions for balance. Round two awaits approval; ships together with the other fixes.
- D4 Naming: concept D, Kept as: Owner chose D. The suggested-name rule (weekday and part of day, for example Friday evening, recommended) still needs its own confirmation.

## Open risks

- R1 Owner's display density is unknown; if the pixelation was seen on a Retina screen or on Windows (Skia), the cached-picture fix may not be the whole cause. Bears on c1.
- R2 Freesound downloads need the owner's sign-in; sound files cannot land until the owner downloads them or approves each download. Bears on c3.

## Settled, do not reopen

- S1 Round one's naming concepts A, B and C are rejected: A and C were bland; B's stock props (instant photo, tape label, tilted keepsake) and the app offering a name as its own made it feel generated.
- S2 A rounded name field with a send button reads as a chat box.
- S3 Two-step waterfalls read as a sword guard at meadow scale with a ledge, a splash or a foam pool between steps; falls are one drop.

## Where the details live

- Proposal page: claude-artifacts slug 8dcaa84f-8c87-450a-b1ee-c028f5796ab9 (round-two choices, naming mock-ups, meadow comparison).
- Session scratchpad: proposal2/ holds the round-two page, meadow.js (v2 generator), meadow-r1.js (round one) and seeds/ (exported meadow geometry); mtest/ holds the v2 sources head.js, before.js, body.js; petal/ holds the Impeller probe tests and render strips.
