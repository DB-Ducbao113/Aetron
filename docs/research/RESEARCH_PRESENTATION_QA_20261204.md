# Aetron thesis review presentation

**4 December 2026 · Research branch `ekf`.** The methodology HTML brings the architecture, individual algorithm evidence, frozen selection, integrated benchmark, physical protocol and source limits into one offline review document. The redesign uses an editorial chapter layout, tabular numerals, visible focus and a native chapter picker on narrow screens. [Research methodology HTML](AETRON_RESEARCH_METHODOLOGY.html)

## Browser verification

| Check | Observed result in Chrome 158.0.8127.108 |
| --- | --- |
| Desktop and tablet | All seven chapters reachable with keyboard links at 1440 × 900 and 768 × 1024. |
| Phones | All seven chapters reachable through the native picker at 390 × 844 and 320 × 720. All tested widths fit the page. Wide benchmark tables scroll in their own regions. |
| Search and deep links | Direct algorithm URL expanded and focused the correct item. Search, clearing and chapter changes worked. |
| Evidence preservation | Compared rendered HTML to `e8eb18d`. All 34 original table texts were equal, with all 234 original external source link occurrences retained. The separate scientific registry passed checks for 257 entries, 29 figure definitions, 130 numeric row oracles and ten frozen input digests. |
| Field worksheet | All 18 measurement rows started empty. A temporary browser-only trial calculated a 10.00 m absolute error and downloaded CSV. Reload restored the blank entry form. |
| Print and accessibility | Offline A4 landscape export opened as a 30-page PDF. PDFKit found all seven chapters and the latest application parity note. Chrome exposed the main and navigation landmarks. No browser errors or external runtime requests were recorded. |

The generated review PDF and representative captures are available locally under `~/Documents/Aetron-P8/e8eb18d/research-presentation/`. The HTML includes the interactive worksheet and pinned sources. [Browser receipt](system_verification_evidence/research-presentation-qa-20261204.json) · [Scientific presentation and registry](../scientific_presentation/README.md)

## Thesis and defense sequence

1. State the research question and map each claim to its endpoint, measurement reference and exclusion rule. Start with the methodology chapter and move to the selected architecture. [Methodology and architecture](AETRON_RESEARCH_METHODOLOGY.html#methodology)
2. Present the evidence for each component and its independent units, masks and prior exposure. Show the registered comparisons and the selected modes before presenting live or saved app outputs. [Algorithm evidence](AETRON_RESEARCH_METHODOLOGY.html#algorithms) · [Configuration selection](AETRON_RESEARCH_METHODOLOGY.html#selection)
3. Present the exposed integrated results, including support and custody for each endpoint. Pair the frozen comparison with the latest Auto-Pause parity, and distinguish live timing telemetry from saved measurements. [Integrated benchmark](AETRON_RESEARCH_METHODOLOGY.html#benchmark) · [Latest runtime parity](INTEGRATED_BENCHMARK_PARITY_20261204.md)
4. Close with scope limits and the pending independent decision. Retain G08 FAIL and hosted verification BLOCKED. Show the owner’s wheel protocol and blank worksheet as the planned field component. [Limitations](AETRON_RESEARCH_METHODOLOGY.html#references) · [Custody readiness](INDEPENDENT_EVALUATION_REPORT.md) · [Field worksheet](AETRON_RESEARCH_METHODOLOGY.html#field)
