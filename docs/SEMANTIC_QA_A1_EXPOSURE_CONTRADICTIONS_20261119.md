# FrameLab — A1 exposure editorial consistency (19 November 2026)

## Defect
The two original **published** source lessons `editorial-exposure-lock-repeatable-comparison` and `editorial-exposure-manual-panorama-consistency` included an instruction to keep the *composition fixed*, immediately after asking the photographer to **vary five compositions** or **pan across a panorama**. The contradiction was copied into all six translations and existed before Semantic QA P1.

## Implemented correction
- 2 canonical lessons × 7 language variants (`en/it/es/fr/de/pt/pt-BR`) = **14 complete editorial bodies** replaced, with the correct subject-specific practice: keep exposure locked while changing composition; keep exposure and white balance fixed between overlapping panorama shots.
- No source images, user media, databases, rights metadata or other 36 published lessons altered.
- Editorial package version **3 → 4** and bootstrap runtime constant **3 → 4**, both modified lesson versions **1 → 2** with all seven translation `sourceVersion` aligned. Changed translation metadata is `machineReviewed`, not legacy `human`; no fabricated human sign-off.
- Added regression tests to reject the original fixed-composition contradiction in these two exercises, and to verify overlapping panorama instructions for all seven languages.

## QA limits
Central shared Semantic QA remains offline-only and `NOT_CERTIFIED`. The correction fixes two independently evidenced editorial contradictions; it does not prove every sentence of the entire 38-lesson catalog. The repair uses in-chat editorial assistance and locally executable checks; **0 paid AI API calls**. Merge only after the exact PR head passes Semantic QA and Flutter published-catalog tests, then verify post-merge CI.
