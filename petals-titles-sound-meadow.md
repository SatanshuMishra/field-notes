# petals-titles-sound-meadow: Crisp petals, a save-time title step, a sound decision and coherent meadow terrain
Status: active
Updated: 2026-12-04T20:16:01.478Z
Next ids: c5 D4 R3 S1

## Goal

Make the floating petals render crisp, move voice and video titles into a step at save time with a placeholder default, either ship real sound effects or remove the sound button, and make the meadow's snow and waterfall follow the mountain they sit on in every generated meadow.

## Done when

- [ ] c1 Floating petals render without visible pixelation at every display scale
- [ ] c2 Voice and video recorders no longer show a title field; saving asks for a title with the default shown as grey placeholder text, and the saved toast has no Add title action
- [ ] c3 Sound effects either play real sounds or the sound button is gone
- [ ] c4 Meadow snow and waterfall sit on and follow the mountain they belong to in every generated meadow

## Where things stand

All four diagnosed and a proposal page published for the owner's approval. Petals: Impeller 4-sample edges plus per-frame redraw of sub-pixel veins; fix is a cached 4x-density picture per petal shape. Titles: concept B (recording becomes a tilted card you name), suggested title is the reflection question else day and time of day. Sound: assets/sounds files are 0.1 s of silence; recommend keeping with CC0 pencil and chime. Meadow: JS prototype of ridge-reading snow, saddle fingers, ledges, gully fans and a sourced waterfall, on its own random stream. No code changed.

## Next step

Wait for the owner's choices from the proposal page, then run the full-lane pipeline (interphase spec from the approved choices, one MSP per fix); prototype sources are in the session scratchpad proposal folder and must be copied into the run before the scratchpad is cleared.

## Decisions in force

- D1 Petals: cached supersampled pictures: Owner approved the cached-picture fix as recommended; it ships together with the other three fixes.
- D2 Sound: keep it, with real CC0 recordings: Keep sound. Mood planting uses Pencil circle on paper (SholeColtis, Freesound 683423) boosted to be audible only if the boost keeps its quality, otherwise writing-short-3 (newagesoup, Freesound 335510) as is. Chime on saving a voice or video log: Glockenspiel note. Page turn: Quiet page turn. Ships together with the other fixes.
- D3 Meadow: structure-reading rules approved, refinements in round two: Round one's structure-reading rules stand. Round two refines them: one climate (temperature, moisture) per meadow, snow depth from height with rock spurs and gully tongues, no hanging fringe, one continuous waterfall fed by a widening stream, and four compositions for balance. Round two awaits approval; ships together with the other fixes.

## Open risks

- R1 Owner's display density is unknown; if the pixelation was seen on a Retina screen or on Windows (Skia), the cached-picture fix may not be the whole cause. Bears on c1.
- R2 Freesound downloads need the owner's sign-in; sound files cannot land until the owner downloads them or approves each download. Bears on c3.

## Settled, do not reopen

## Where the details live

- Proposal page: claude-artifacts slug 8dcaa84f-8c87-450a-b1ee-c028f5796ab9 (choices, mock-ups, meadow before/after, petal renders).
- Scratchpad proposal folder of this session: meadow.js prototype, seeds/ exported meadow geometry, petal render strips; petal/ holds the Impeller probe tests.
