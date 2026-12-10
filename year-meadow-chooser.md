# year-meadow-chooser: Build the approved year's-meadow mock-ups (v2-v7), the Update pop-up and Reset application
Status: active
Updated: 2026-12-10T00:51:02.376Z
Next ids: c1 D2 R1 S1

## Goal

Ship the owner-approved designs on canvas 5eac230d-f854-4d52-8c40-78a09325db45 as production code. That covers choosing next year's meadow (onboarding pick, the December 2027 button as the taped label, the January dot, replay, full screen and saving a picture, the bloom-on-a-hill Meadow icon), the icon-only phone tab bar, the picking hint, and the no-bar onboarding forward control with swipe kept. It also covers the responsive and accessible Update pop-up, and the Data page with toasts, Free up space and Reset application.

## Done when

## Where things stand

Interphase running unattended (feature pathway, full lane, no interview by the owner's "Work autonomously"). Record holds 16 seams, criteria 5.1-5.26 (5.15 and 5.22 unproven, VM lab only) and 13 Steps in four MSPs: meadow-year, icon-circles, update-popup, data-reset. Surface probes pass. Spec draft at docs/specs/year-meadow-chooser.md. Record passes check_record --complete, surface probes and lock feasibility; spec and items render and pass their checks; the one spec review is running. MSPs are now icon-circles (base), meadow-year and settings-update stacked on it. Existing tests each Step updates came from running the suite against the prototype with the approved flags (74 files fail there; the note and sticker goldens fail on main too, an environment difference).

## Next step

Fix the issues the spec reviewer reports (once), rerender and rerun check_spec and check_items, then Phase 10: glossary terms, ADR for per-year land in synced journal settings, guard verify --unattended, delete the guard, status handed-off; then pipeline stage 2.

## Decisions in force

- D1 hand-off: build the year-meadow-chooser spec through the drive unattended: Hand the handed-off spec to the pipeline drive now, unattended

## Open risks

## Settled, do not reopen

## Where the details live

- Canvas: https://claude.ai/artifact/Ch428p3kEMpCzLooC4g6Ng (pages 0-6 v7, v6 pages kept)
- Prototype worktree: /Users/satanshumishra/.mitosis/fireplace/year-meadow-renders (uncommitted, YearProbe flags)
- Render harness: test/zz_probe/render_app_screens_test.dart in that worktree; scratch tools /private/tmp/claude-501/s/833439560856/scratchpad/year/tools
- Interphase package: docs/specs/year-meadow-chooser.{md,record.json,decisions.md,mock/} in the owner's checkout; record builders build_record.py and build_steps.py in scratchpad year/spec
- Prototype suite results: scratchpad year/spec/proto_suite.json and proto_fails.txt; test ownership and unaffected reasons: classify.py there
- Glossary terms (Land, Land pick, Fallback land, Candidate land, Next-year button, Picking hint, Replay, Forward circle, Waiting line, Free up space, Reset application) in GLOSSARY.md; ADR docs/adr/0014-keep-each-year-s-land-pick-as-its-own-synced-journal-setting.md
- Run facts: ~/.mitosis/fireplace/year-meadow-chooser/facts.json
