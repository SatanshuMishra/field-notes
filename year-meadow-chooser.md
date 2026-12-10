# year-meadow-chooser: Build the approved year's-meadow mock-ups (v2-v7), the Update pop-up and Reset application
Status: parked
Updated: 2026-12-10T10:44:35.835Z
Next ids: c1 D9 R1 S1

## Goal

Ship the owner-approved designs on canvas 5eac230d-f854-4d52-8c40-78a09325db45 as production code. That covers choosing next year's meadow (onboarding pick, the December 2027 button as the taped label, the January dot, replay, full screen and saving a picture, the bloom-on-a-hill Meadow icon), the icon-only phone tab bar, the picking hint, and the no-bar onboarding forward control with swipe kept. It also covers the responsive and accessible Update pop-up, and the Data page with toasts, Free up space and Reset application.

## Done when

## Where things stand

Interphase handed off (status handed-off): 27 criteria (5.15 and 5.22 unproven, VM lab only), 13 Steps in three MSPs, icon-circles as the base with meadow-year and settings-update stacked on it. The spec review's 8 issues are fixed. Pipeline set up on feat/year-meadow-chooser. The build is committed on all three MSPs and review found 11 findings, all outside-run, and the validator accepted every proof. The drive is parked at lead for the owner: none of the 11 can settle, because pipeline 0.29.1's resolved_finding (pipeline_tool/drive_steps.py) maps a finding name to the first MSP in lead that holds it, and the three MSPs share ids V1-V4, so icon-circles' and settings-update's findings cannot be named while meadow-year is in lead. Pipeline 0.29.1 is installed. The knowledge graph is stale (built at 91dcff4a, refresh stalled), so the planner lacks coupling for files added since.

## Next step

Owner chooses: fix resolved_finding in SatanshuMishra/pipeline so a lead resolution can name its MSP, then resume; or resume as is, which settles only meadow-year's V1-V4 and needs a resume for each further MSP

## Decisions in force

- D1 hand-off: build the year-meadow-chooser spec through the drive unattended: Hand the handed-off spec to the pipeline drive now, unattended
- D2 lead: plan fail: retry: The plan was refused because five Steps wrote accessibility baseline files that mitosis treats as referee files. The baselines are now out of every write-set and the shared rule is amended. The Steps validate, and a scratch plan-only run exits 0.
- D3 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D4 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D5 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D6 lead: validate lead: validate: the lead reason stays in the run home for a review-loop failure
- D7 lead: validate fail: retry: the lead reason stays in the run home for a review-loop failure
- D8 lead: validate lead: park: the lead reason stays in the run home for a review-loop failure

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
