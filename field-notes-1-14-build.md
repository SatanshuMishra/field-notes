# field-notes-1-14-build: Build the approved Field Notes 1.14 canvas: onboarding, log choosers, log flowers, recorder, meadow arrows and mood flowers
Status: active
Updated: 2026-12-16T01:24:00.024Z
Next ids: c9 D1 R1 S1

## Goal

Ship everything the owner approved on the 1.14 canvas (artifact 81d697cc-3566-4d72-a02e-c1dab66b445d) through the full lane, as reviewable pull requests that match the approved boards on macOS, Windows and Android.

## Done when

- [ ] c1 The onboarding note page matches the approved Onboarding note boards
- [ ] c2 Today, Android and narrow-window New log choosers match the approved rows (A), with labels and no captions
- [ ] c3 The note, voice and video log flowers are the approved art style option 1 drawings wherever they appear
- [ ] c4 The recorder shows the approved can't-hear-you states
- [ ] c5 The meadow arrows behave as the approved Meadow arrows board
- [ ] c6 A note has no 280-character limit
- [ ] c7 All ten mood flowers carry the approved hand-drawn lines, and rose, peony, poppy and daffodil the approved shading, in the picker, Today, planted and the meadow
- [ ] c8 The big spruce shows no green edge at night

## Where things stand

Not started.

## Next step

Invoke interphase:prototype with the request and Interview me first; once the run home exists, write its do-not-flag.md closing the kind 'tests not migrated to new design'.

## Decisions in force

## Open risks

## Settled, do not reopen

## Where the details live

- Canvas: artifact 81d697cc-3566-4d72-a02e-c1dab66b445d holds every approved board; page Mood flowers holds the flower boards
- Prototype drawings: /private/tmp/claude-501/s/569118709128/scratchpad/art holds n.mjs (log flowers), hf.mjs (hand-drawn stroke recipe), deep2.mjs (mood flower shading)
- Spruce night bug: lib/features/garden/scene/meadow_forest.dart:116 clips the night tip with a plain triangle
