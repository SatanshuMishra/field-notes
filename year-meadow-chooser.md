# year-meadow-chooser: Build the approved year's-meadow mock-ups (v2-v7), the Update pop-up and Reset application
Status: parked
Updated: 2026-12-10T15:07:53.873Z
Next ids: c1 D12 R1 S2

## Goal

Ship the owner-approved designs on canvas 5eac230d-f854-4d52-8c40-78a09325db45 as production code. That covers choosing next year's meadow (onboarding pick, the December 2027 button as the taped label, the January dot, replay, full screen and saving a picture, the bloom-on-a-hill Meadow icon), the icon-only phone tab bar, the picking hint, and the no-bar onboarding forward control with swipe kept. It also covers the responsive and accessible Update pop-up, and the Data page with toasts, Free up space and Reset application.

## Done when

## Where things stand

The spec has 27 criteria (5.15 and 5.22 unproven, VM lab only) and 13 Steps in three MSPs: icon-circles as the base, with meadow-year and settings-update stacked on it. The build is committed on all three MSPs of feat/year-meadow-chooser. The drive is in awaiting-merge with three stacked pull requests: #406 icon-circles (draft) into feat/year-meadow-chooser, then #407 meadow-year and #408 settings-update (draft), both onto mitosis/icon-circles. Both drafts are drafts because review ended blocked on a file-ownership crossing: #406 writes test/features/settings/settings_hover_cursor_test.dart, which settings-update owns, and #408 writes lib/design/interaction/pressable.dart, which icon-circles owns. Windows CI fails on all three because the runner has no unzip for flutter-action's setup after a Flutter cache miss, which is a runner problem rather than the code. The installed pipeline 0.29.1 carries the same lead fix as main (SatanshuMishra/pipeline#95, merged), so a plugin update keeps it. The knowledge graph is stale (built at 91dcff4a, refresh stalled), so the planner lacks coupling for files added since.

## Next step

The drive entered awaiting-merge: pull requests are ready to merge: Runner fault, not a code defect: the windows job fails in the Flutter setup step (subosito/flutter-action setup.sh line 54: 'unzip: command not found', exit 127) before any project code runs, and the same failure hits sibling branches mitosis/icon-circles and mitosis/settings-update in the same minute; the only remedy is in the CI workflow or runner image, which this step may not change.; it resumes on pipeline drive event --name merged.

## Decisions in force

- D1 hand-off: build the year-meadow-chooser spec through the drive unattended: Hand the handed-off spec to the pipeline drive now, unattended
- D10 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D11 lead: validate lead: validate: the lead reason stays in the run home for a review-loop failure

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
