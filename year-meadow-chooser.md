# year-meadow-chooser: Build the approved year's-meadow mock-ups (v2-v7), the Update pop-up and Reset application
Status: active
Updated: 2026-12-10T00:11:14.161Z
Next ids: c1 D1 R1 S1

## Goal

Ship the owner-approved designs on canvas 5eac230d-f854-4d52-8c40-78a09325db45 as production code. That covers choosing next year's meadow (onboarding pick, the December 2027 button as the taped label, the January dot, replay, full screen and saving a picture, the bloom-on-a-hill Meadow icon), the icon-only phone tab bar, the picking hint, and the no-bar onboarding forward control with swipe kept. It also covers the responsive and accessible Update pop-up, and the Data page with toasts, Free up space and Reset application.

## Done when

## Where things stand

Interphase running unattended (feature pathway, full lane, no interview by the owner's "Work autonomously"). Record holds 16 seams, criteria 5.1-5.26 (5.15 and 5.22 unproven, VM lab only) and 13 Steps in four MSPs: meadow-year, icon-circles, update-popup, data-reset. Surface probes pass. Spec draft at docs/specs/year-meadow-chooser.md. Lock feasibility still fails on existing tests that touch changed files; a run of the existing suite against the prototype with the approved flags is deciding which tests each Step must update.

## Next step

Finish the existing-test classification from the prototype suite run (scratchpad year/spec/proto_suite.json, flags-off baseline for its failures), write Step test files and the unaffected list, rerun lock_feasibility and check_record --complete, render, review, then pipeline stage 2.

## Decisions in force

## Open risks

## Settled, do not reopen

## Where the details live

- Canvas: https://claude.ai/artifact/Ch428p3kEMpCzLooC4g6Ng (pages 0-6 v7, v6 pages kept)
- Prototype worktree: /Users/satanshumishra/.mitosis/fireplace/year-meadow-renders (uncommitted, YearProbe flags)
- Render harness: test/zz_probe/render_app_screens_test.dart in that worktree; scratch tools /private/tmp/claude-501/s/833439560856/scratchpad/year/tools
- Interphase package: docs/specs/year-meadow-chooser.{md,record.json,decisions.md,mock/} in the owner's checkout; record builders build_record.py and build_steps.py in scratchpad year/spec
- Prototype worktree's year_probe.dart and sweep_probe.dart hold the approved flags for the suite run; originals saved as scratchpad year/spec/*.orig.dart and must be restored after
