# FrameLab — third Semantic QA pilot (P1)

**Shared engine:** App-Factory-Core 1.0.1 @ \`827a271dcbd8f1608afabb60ca07184b20926991\`.
**Scope:** the bundled public editorial catalog \`editorial/catalog/package.json\`, NOT the photography user library, personal photos, profile, notes, raw PDFs/OCR or private source workspace.

## Canonical coverage

Initial FrameLab main @ \`1ff96408d54153dc6504312650112e47ced19354\` includes **39 content items**: **38 published** and **1 needsReview** (excluded). Its seven variants are \`en\` canonical plus \`it\`, \`es\`, \`fr\`, \`de\`, \`pt\` and **\`pt-BR\`**: 38 × 6 = **228 independent comparisons**. Count is a verified snapshot, never a fixed assumed future total.

The normalized input compares the published **title / summary / body** by stable ID and target locale; preserves public source references, technical category and version context; excludes search terms whose meanings may legitimately differ. An untranslated/obsolete locale or invalid publication rights fail closed. Officially translated UI and image assets are **outside** this narrow text QA.

## Why it is a meaningful third consumer

Photography requires precise technical fidelity: aperture f-numbers, exposure stops, ISO, shutter speed, focusing and depth of field, light direction, composition and camera-setting sequences. A fluent generic exercise may still be inaccurate if it drops a specific original instruction. **Example for review:** \`seed-exposure-triangle-basics\` English explicitly instructs increasing aperture by one stop while doubling shutter speed; a localized exercise does not retain that same technical sequence. This is a *candidate semantic discrepancy*, not a verified model verdict or independent photography assessment.

Unlike the IT-first culinary and EN-first historical/catalog adapters, FrameLab tests educational technical-language parity in **six target variants**, including regional Portuguese without collapsing \`pt-BR\` into \`pt\`.

## Privacy, costs and provenance

- Normal PR/push runs **offline** using a source SHA-pinned, reusable Python engine; no runtime Flutter dependencies, no model packages, no cloud calls, no editing content automatically.
- An external semantic review is possible only via deliberate manual workflow dispatch, model selection, \`SEMANTIC_QA_OPENAI_API_KEY\` secret, PUBLIC_EDITORIAL gate and independent second-pass. It is NOT enabled or billable by default.
- Normalized reports carry exact source ID/locale, version-sensitive fingerprint cache and \`NOT_CERTIFIED\`. Original copyrighted publications or raw OCR and private content never enter the semantic provider.
- Source verification, rights, technical optical facts, real-device tests and publication approvals remain independent gates.

## Acceptance

The PR must pass adapter unit tests, original catalog normalization, complete comparison enumeration and evidence artifact upload. Green offline QA demonstrates integration and selected structural checks; it does **not** certify translation meaning. The third consumer strengthens reuse evidence, but a new **Certified Golden** still requires actual semantic evidence and explicit Factory registry promotion under the normal gates.
