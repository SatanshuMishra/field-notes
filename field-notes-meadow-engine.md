# field-notes-meadow-engine: Field Notes: upgrade to the latest Flutter and make the meadow smooth at every resolution without changing its look
Status: parked
Updated: 2026-12-30T04:38:19.797Z
Next ids: c7 D14 R4 S2

## Goal

In /Users/satanshumishra/Documents/DevLabs/fireplace (Field Notes), move the app and its CI from Flutter 3.47.5 to the latest stable Flutter, and make the meadow animation run smoothly and cheaply on 1080p, 2K and 4K displays and on phones, rebuilding its rendering engine if needed, while its style, vibrance and atmosphere stay as they are. With the rebuild, add a seasonal element that shows all four seasons without flowers dying, with replay options to pick a season or move through them, and bring the rest of the meadow's art into line with the newer flower style; the owner approves a visual prototype of both first.

## Done when

- [ ] c1 c1 Field Notes builds, tests and releases on the latest stable Flutter, with every CI pin moved off 3.47.5
- [ ] c2 c2 The meadow holds its frame budget on 1080p, 2K and 4K desktop displays and on phones, shown by a benchmark that was run
- [ ] c3 c3 Apart from the changes D1 allows, the meadow's look is unchanged, shown by a comparison of before and after renders that was run
- [ ] c4 c4 The run's pull requests are open and ready for the owner to merge
- [x] c5 The owner approved a visual prototype of the four seasons and of the style sync with the newer flowers evidence: the owner's message of 2026-12-24: "Approve both prototype boards and every recommended round 1 answer", with the rule that season changes are gradual
- [ ] c6 c6 The meadow shows all four seasons and its replay lets a person pick a season or move through them, as the approved prototype draws it

## Where things stand

The pipeline drive holds run meadow-engine-flutter-upgrade again: the owner settled the park of D3 with D4, the spec, decisions file and record in docs/specs carry the new memory limit, and the resume event was accepted. The run lead owns the next move: it changes the numbers the locked tests of C11.1 and C30.1 assert and retries the build. Two builder attempts wrote all six parts; the builder's return says 30 of the 32 locked checks pass, and the engine holds 65.7 / 252.7 / 310.2 MB at 1080p / 4K / phone as the run measured it, not rerun by the starting session. The work is kept uncommitted in clones/lane-0 and committed in ~/.mitosis/fireplace/meadow-engine-flutter-upgrade/kept/flutter-upgrade-attempt.bundle; branch mitosis/flutter-upgrade is back at the lock commit 8d4f29c8. No review ran and no pull request is open. A background pipeline drive wait in the starting session watches the run.

## Next step

The drive parked at lead for the owner: Validate cannot run because of a bug in the pipeline drive 0.35.0, not in the run. Two unjudged round-1 outside-run resolutions under the FEATURE unit, left by the 2026-12-24 logbook hand-off park, make judged_again (drive_steps.py:4234) switch the run to FEATURE scope before the parts have merged. Every state then looks only at the integration worktree, which does not exist yet, so validate's git rev-parse fails. A validate route, a validate retry and a review route all hit the same saved scope, and the lead may not change the drive's code or forge validator verdicts. The owner fixes judged_again so it switches to FEATURE scope only after the parts merge (or judges pre-build FEATURE proofs without the integration worktree), resets the run's drive state to MSP scope with no FEATURE phase, and resumes the drive at validate. The validator then judges flutter-upgrade's C1@6 on-main proof at efd3d34a.; it resumes on pipeline drive event --name resume.

## Decisions in force

- D1 hand-off: build the meadow engine and Flutter upgrade spec with the pipeline drive: Hand the whole spec to the pipeline drive as one run with slug meadow-engine-flutter-upgrade and run home ~/.mitosis/fireplace/meadow-engine-flutter-upgrade; the drive builds, reviews and opens the pull requests, and only the owner merges.
- D2 lead: build fail: retry: The owner recorded the hand-off decision D1 in the field-notes logbook thread, and pipeline check-run on run.zsh now exits 0, so the build can start.
- D4 owner: image memory limit is today's memory, not half: The memory limit of spec decision 5 and check 5.11 is now no more than today's meadow: 75 MB at 1920x1080, 129 MB at 2560x1440, 281 MB at 3840x2160 and 313 MB on the 1080x2400 phone. The spec, decisions file and record in docs/specs are amended to it; the locked tests of C11.1 and C30.1 keep their names and assert 75000000, 129000000, 281000000, 313000000 bytes (C30.1: 75000000). The fill limit and its look-wins fallback are unchanged.
- D5 lead: build fail: retry: The owner raised the memory limit to today's figures, and the restored build fits it and passes all 32 checks. A resumed mitosis recuts the failed Lane from the MSP branch head, so the rebuild starts from this finished work. This run's worker rules now name the amended limits, so the retry note's 37.5 MB cannot undo them.
- D6 lead: build fail: retry: mitosis 0.30.0, installed after the build, refused to resume the 0.28.0 run. The run's state now answers to the 0.30.0 plan, which differs only in the Worker reply sentence, so the build resumes from the finished work at 960bb0b1 with the lock kept.
- D7 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D8 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D9 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D10 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D11 lead: validate lead: review: the lead reason stays in the run home for a review-loop failure
- D12 lead: validate lead: validate: the lead reason stays in the run home for a review-loop failure
- D13 lead: validate fail: park: the lead reason stays in the run home for a review-loop failure

## Open risks

- R2 The phone holds 310.2 MB against the new limit of 313 MB, a margin of 1%, and the hand-drawn build's figure at 4K and on the phone is not asserted by any check (C30.1 asserts 1080p only). Bears on c2.
- R3 The run's plan is fixed, so no Step's files hold test/features/day_detail/day_detail_header_test.dart, which the material_ui move breaks; the run lead must repair it on the branch, as the kept bundle does. Bears on c1.

## Settled, do not reopen

- S1 Half of today's image memory is out of reach without lower-resolution images: the flower atlas today's meadow already holds (16.0 / 55.7 / 67.3 MB at 1080p / 4K / phone) plus the mountain, fog and ground images (21.0 / 84.0 / 103.7 MB) fill 99% to 109% of half before water, trees, grass, stars and clouds. Two builder attempts reached 74 and then 65.7 MB at 1080p. Baking only the visible part of the world would help the phone most and still miss half on desktops.

## Where the details live

- Spec files: docs/specs/meadow-engine-flutter-upgrade.md, .decisions.md, .record.json and .items.json in this repository
- Run home: ~/.mitosis/fireplace/meadow-engine-flutter-upgrade
- Interview history: the thread of the same slug in the logbook of /Users/satanshumishra/Documents/DevLabs/pipeline, where the session that ran the interview was started, holds the interview's state, risks R1 to R3 and where the investigation and prototype files are
