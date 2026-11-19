# FrameLab — repair of 30 procedural lessons across six translations
Date: 2026-11-19

## Source and scope
The canonical public English editorial is unchanged. The published bundle `editorial/catalog/package.json` has `packageVersion: 3` (from 2), and each of the 30 altered canonical IDs advances from content `version: 2` to `version: 3`. All seven locale `sourceVersion` values for each altered item now match version 3.

## Implemented in source
- **30 published technical photography exercises × 6 locales** IT, ES, FR, DE, PT, PT-BR = **180 complete localized body replacements**; titles and summaries are preserved.
- Unlike the previous generic text instructing the reader to "follow the canonical procedure", every new body describes the substantive action and checks in the authoritative English text. Distinct European/Brazilian Portuguese text is retained.
- Specific procedures include exposure stop compensation, 1/1000–1/15 s shutter sequence, two-second timer, camera/lens cleaning safeguards, plane of focus, optical perspective, histogram clipping, ISO and diffraction, composition, contact sheets and non-destructive editing.
- Modified translations carry method `machineReviewed` and new `reviewedAt` metadata: **this does not claim a human/professional sign-off**.
- The remaining 8 already-specific published records and 1 `needsReview` record were not rewritten. The latter remains unpublished.
- No user profiles, notes, images, private OCR/PDF or application database are modified.

## Evidence and residual limits
Comparison of the former catalog vs the proposed catalog confirms 30 changed IDs, 180 changed target-language bodies, zero surviving canonical-procedure placeholder phrases, coherent 7-locale source versions, and unchanged 39-record inventory. Technical numeric witnesses (ISO; 1/1000, 1/250, 1/60, 1/15 seconds) were preserved in all six translations where used.

The zero-cost triage report should drop **UNRESOLVED_CANONICAL_PROCEDURE_REFERENCE from 180 to 0** after CI. This verifies the specific identified defect class, **not full independent semantic validation of every term or factual accuracy**. The shared Semantic QA remains `OFFLINE_REVIEW_REQUIRED` and `NOT_CERTIFIED` across the 228 comparisons. No paid AI provider has been invoked.

## Release gate
Keep the original Source-of-Truth editorial versioning, run Flutter catalog validator and all app tests on the PR commit, inspect the triage report and only merge after CI and review-thread gates. The fix is editorial, not a new Golden certification.
