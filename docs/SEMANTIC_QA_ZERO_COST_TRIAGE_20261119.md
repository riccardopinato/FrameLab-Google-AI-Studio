# FrameLab: Zero-cost semantic triage — 19 November 2026

- Scope: `editorial/catalog/package.json` at `main@f022e1cca01849ff44356c96d4c32f694d65df64`, **38 published records**, 1 unpublished excluded.
- `30` published records × 6 locale variants = **180 targeted review/HOLD candidates**; 8 other records × 6 = 48 comparison pairs **not cleared semantically**.
- Evidence: the localized body tells a reader to follow a *canonical procedure* while that procedure is only written in the English body. No translation can be certified based on this placeholder-like cross-reference.
- Detection: `python3 tool/semantic_qa_zero_cost_triage.py`; CI saves `build/semantic_qa/zero_cost_triage.json` as an artifact.
- All runs are **zero paid AI provider calls** and **NOT_CERTIFIED**. English originals, user data and private editorial workspace are unchanged.

## Impacted canonical records (same six locales IT/ES/FR/DE/PT/pt-BR)

1. `editorial-aperture-depth-map`
2. `editorial-backlight-metering`
3. `editorial-black-white-tones`
4. `editorial-blue-hour-balance`
5. `editorial-color-palette-limit`
6. `editorial-focal-length-distance`
7. `editorial-focus-single-point`
8. `editorial-iso-shadow-test`
9. `editorial-landscape-edge-scan`
10. `editorial-macro-plane-focus`
11. `editorial-night-highlight-check`
12. `editorial-nondestructive-edit`
13. `editorial-observation-contact-sheet`
14. `editorial-perspective-one-subject`
15. `editorial-portrait-background-check`
16. `editorial-preflight-camera-check`
17. `editorial-selection-pair-compare`
18. `editorial-shutter-motion-ladder`
19. `editorial-urban-layer-hunt`
20. `editorial-visual-story-sequence`
21. `seed-background-separation`
22. `seed-exposure-triangle-basics`
23. `seed-golden-hour-portraits`
24. `seed-histogram-check`
25. `seed-leading-lines-composition`
26. `seed-lens-cleaning-checklist`
27. `seed-low-light-stability`
28. `seed-motion-shutter-speed`
29. `seed-rule-of-thirds-practice`
30. `seed-white-balance-color`

## Treatment

- **P0**: restore the complete photography instructions in all six target variants for exposure stops, shutter speeds, ISO, lens cleaning and similar technical steps. For published changes, respect the app's versioning/editorial sign-off and gate via real catalog tests; do not conceal holds by pasting English into target fields.
- **P1**: translate the remaining procedural exercises by disjoint groups of 100 canonical IDs maximum, prioritize exact instructions; re-run report after each batch; residual holds stay per ID/locale.
- **P2**: separately review fluency, optical factual accuracy, image licensing and all 48 unflagged locale pairs; absence of this marker is not proof of semantic equivalence.

## Canonical source/provenance

[Previous FrameLab QA issue #5](https://github.com/riccardopinato/FrameLab-Google-AI-Studio/issues/5). Do not promote to Certified Golden based solely on deterministic scans.
