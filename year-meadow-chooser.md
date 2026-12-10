# year-meadow-chooser: Build the approved year's-meadow mock-ups (v2-v7), the Update pop-up and Reset application
Status: parked
Updated: 2026-12-10T23:57:34.192Z
Next ids: c1 D16 R1 S2

## Goal

Ship the owner-approved designs on canvas 5eac230d-f854-4d52-8c40-78a09325db45 as production code. That covers choosing next year's meadow (onboarding pick, the December 2027 button as the taped label, the January dot, replay, full screen and saving a picture, the bloom-on-a-hill Meadow icon), the icon-only phone tab bar, the picking hint, and the no-bar onboarding forward control with swipe kept. It also covers the responsive and accessible Update pop-up, and the Data page with toasts, Free up space and Reset application.

## Done when

## Where things stand

The spec has 27 criteria (5.15 and 5.22 unproven, VM lab only) and 13 Steps in three MSPs: icon-circles as the base, with meadow-year and settings-update stacked on it. The build is committed on all three MSPs of feat/year-meadow-chooser. The three MSP pull requests (#406-#408) are merged into feat/year-meadow-chooser, and the FEATURE pull request #410 (feat/year-meadow-chooser into main) is open and ready after review, two lighthouse runs and the run lead's fixes; the drive rests in awaiting-feature-merge. The run lead changed the spec to ask for the arrow cursor on the Mac (Flutter has no Mac progress cursor), and the garbled Data page text the first lighthouse run saw did not reproduce on a fresh lab Mac. Main's Windows release job installs unzip before the Flutter setup (#409), so the FEATURE pull request's Windows check runs with it. The knowledge graph is stale (built at 91dcff4a, refresh stalled), so the planner lacks coupling for files added since.

## Next step

The owner merges FEATURE pull request #410 (SatanshuMishra/field-notes, feat/year-meadow-chooser into main); then Sync, resume_thread, and run pipeline drive event --name feature-merged for clean-up.

## Decisions in force

- D1 hand-off: build the year-meadow-chooser spec through the drive unattended: Hand the handed-off spec to the pipeline drive now, unattended
- D12 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D13 lead: validate feature-lead: validate: the lead reason stays in the run home for a review-loop failure
- D14 lead: validate feature-lead: review: the lead reason stays in the run home for a review-loop failure
- D15 lead: validate feature-lead: validate: the lead reason stays in the run home for a review-loop failure

## Open risks

## Settled, do not reopen

- S1 Accessibility baseline files under test/accessibility/baselines stay out of every Step's write-set, because mitosis treats them as referee files and refuses the plan (its ADR 0006); they are refreshed on the FEATURE branch outside the build.

## Where the details live

- Canvas: https://claude.ai/artifact/Ch428p3kEMpCzLooC4g6Ng (pages 0-6 v7, v6 pages kept)
- Prototype worktree: /Users/satanshumishra/.mitosis/fireplace/year-meadow-renders (uncommitted, YearProbe flags)
- Render harness: test/zz_probe/render_app_screens_test.dart in that worktree; scratch tools /private/tmp/claude-501/s/833439560856/scratchpad/year/tools
- Interphase package: docs/specs/year-meadow-chooser.{md,record.json,decisions.md,mock/} in the owner's checkout; record builders build_record.py and build_steps.py in scratchpad year/spec
- Prototype suite results: scratchpad year/spec/proto_suite.json and proto_fails.txt; test ownership and unaffected reasons: classify.py there
- Glossary terms (Land, Land pick, Fallback land, Candidate land, Next-year button, Picking hint, Replay, Forward circle, Waiting line, Free up space, Reset application) in GLOSSARY.md; ADR docs/adr/0014-keep-each-year-s-land-pick-as-its-own-synced-journal-setting.md
- Run facts: ~/.mitosis/fireplace/year-meadow-chooser/facts.json
