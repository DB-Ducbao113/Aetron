# Design and scientific verification

The review applies to the standalone hub and new scientific evaluation deck, derived from frozen Aetron runtime **6579d87ca5a98b16307905926d09b44c44c75d19** and accepted governance **ca18f524b72b4911fe390758a5cc2c425835e168**. The old research presentation uses a Madrid Beamer 16:9 layout, 10 pt text, optional Noto Sans and the university logo. It has inline sources and chapter-specific references. The new deck keeps the 16:9 ratio and institutional title block, and uses numbered citations tied to the provisional thesis bibliography keys. [Historical presentation](https://github.com/DB-Ducbao113/Aetron/blob/ca18f524b72b4911fe390758a5cc2c425835e168/docs/thesis_overleaf/slides_literature_review.tex) · [Supervisor scope](https://github.com/DB-Ducbao113/Aetron/blob/ca18f524b72b4911fe390758a5cc2c425835e168/docs/research/RESEARCH_EXECUTION_STATUS.md#528-scientific-supervisor-verdict--provisional-thesis-accepted-physical-p8-pending-2026-12-01)

## Design checks

| Surface | Verified |
|---|---|
| Hub, local file | Chromium 145 via Playwright 1.58.2. No runtime HTTP requests or page exceptions. All sixteen WP sections, 29 comparison figures and the 20-column matrix are pre-rendered. Test coverage includes deep links, accent-insensitive search, status filter and reset, copy/selection fallback, keyboard skip link, persistent theme, native disclosure and reduced motion. |
| Hub, responsive | 390, 768, 1024 and 1440 px. At each width the viewport stays within its horizontal bounds, the full matrix scrolls in its own region and deep-linked WP content opens. The mobile table of contents collapses, and the figure values and captions stay selectable. |
| Hub, accessibility and print | Zero axe WCAG 2/2.1 A/AA findings on tested initial light/dark states. Offline no-JavaScript view retains the algorithm briefs, tables, native disclosures and source links. A4 output was generated and checked for page size, empty pages and off-page text. The detailed horizontal matrix stays in the interactive view. |
| Deck, HTML and PDF | English 18-slide defense sequence plus 12 appendix slides. Chromium checked all 120 slide/viewport pairs, keyboard controls, notes dialog, document deep links and absence of viewport overflow, including appendix tables. All 30 PDF pages render at 960 × 540 pt. Review contact sheets were generated from every page at the 16:9 aspect ratio. |
| Deck, PowerPoint | Editable OOXML with 30 slides and one Vietnamese notes part per slide. The charts use editable shapes and value labels populated from the same registry. All 30 layouts were rendered through macOS Quick Look at 1280 × 720 for native-file inspection. Microsoft PowerPoint desktop playback itself was outside this QA. [PowerPoint](../slides/Aetron_Scientific_Research_Evaluation_EN.pptx) |

Hub captures [390 px](screenshots/report-390.png), [768 px](screenshots/report-768.png), [1024 px](screenshots/report-1024.png), [1440 px](screenshots/report-1440.png), [dark theme](screenshots/report-dark.png), and [benchmark deep link](screenshots/benchmark-deep-link.png). Deck contact sheets [01–10](screenshots/slide-review-1.png), [11–20](screenshots/slide-review-2.png), and [21–30](screenshots/slide-review-3.png).

## Scientific checks

- Verified 257 unique numerical/status entries, 29 chart definitions, 37 citation records, 25 verbatim code slices and 19 reproduction records. All 100 distinct pinned Git object links resolve at their declared commits. The numerical audit rehashed the ten inputs named in the accepted H1–H4 arithmetic receipt and recomputed 130 entry values. The audited evidence establishes retained-output integrity and scope. [Scientific verification](../evidence/verification-report.md) · [Independent cross-check](independent-review.md)
- Equal endpoint identities do not imply equal support. Source and candidate arms keep their declared protocol roles. Position RMSE and route-total MAE use separate charts and estimands. Spang offline and fixed STAGA are separate. PDR matched error uses 270 common epochs and 27 matched gaps, while all-offered position support uses 280. Full-input ADVIO is shown separately from the masked comparison.
- TH-DRAFT-01 wording is corrected here. Noise contrast passed the preregistered guards and remains deferred because nuisance detections persist. Fixed cap failed genuine-motion retention. Stock Xu failed the stationary control. The previous thesis and evidence are preserved at their exact pins.
- The WP-01 recipe explicitly overlays both hashed fixtures from 0157115 onto historical runtime 9e48dbe. Tiny NIS and S2 tolerances use nonzero scientific notation. Appendix E uses Renaudin Eq. (8), **L = h(af + b) + c**, in addition to its separate spectral qualification.
- The device appendix has all 14 outcomes **NOT TESTED**. P9 and release remain gated, G08 and active transport provenance remain **FAIL**, and Z3/G06 remain **BLOCKED**. The accepted synthetic simulator and software regression are separate from any iPhone or hosted-worker observation.

The QA scripts verify artifact structure, browser behavior and retained benchmark arithmetic. Scientific harness commands were inspected for their source pins and prerequisites. New empirical or candidate runs were outside this publication.

## Artifact fingerprints

| Artifact | SHA-256 |
|---|---|
| Offline report | 65378189b976ab0e26b11f360c754e3165aec0cd1596ff4af0834a14dc556d35 |
| Interactive slides | eaa5884efa865e6eebfc4ecd48b8d9b833abd6e4882d784e99b8a15feef46382 |
| Printable slides | 8b1ec61011cb1d575c8088fcbe38b08acc213458a04816584358fd5c575cb044 |
| Editable slides | 7f3b925efe0b5d3fffce2323032b9a0167b2e09915c873568a79d27bb0070f36 |
| Shared benchmark registry | 3601eec51121fb38233857814b9ed5ac7808a353d647182d5ece71f04b9687d9 |
