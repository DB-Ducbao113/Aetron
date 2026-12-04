# Aetron scientific research presentation

**A Mobile Fitness Tracking Application for Indoor and Outdoor Activities**

Context-Aware Recursive Bayesian Estimation for Indoor and Outdoor Activity Tracking

The 4 December thesis review includes the frozen selection, integrated Auto-Pause replay and blank field worksheet. Open the research methodology HTML for the complete evidence narrative and the QA report for the defense sequence and print export. [Latest review document](../research/AETRON_RESEARCH_METHODOLOGY.html) · [Browser QA and defense sequence](../research/RESEARCH_PRESENTATION_QA_20261204.md)

Review package for the frozen implementation at [6579d87](https://github.com/DB-Ducbao113/Aetron/commit/6579d87ca5a98b16307905926d09b44c44c75d19). The presentation follows the [accepted governance](https://github.com/DB-Ducbao113/Aetron/commit/ca18f524b72b4911fe390758a5cc2c425835e168), [independent P7 verification](https://github.com/DB-Ducbao113/Aetron/blob/5cfbbacbc699a59643e5cb94f261e9e337f2b613/docs/research/P7_FINAL_INDEPENDENT_VERIFICATION_20261201.md), [accepted P8 preparation](https://github.com/DB-Ducbao113/Aetron/blob/c62fc93c7135407cc69169b752083d6f1999775b/docs/research/P8_AUTONOMOUS_READINESS_20261201.md), and [provisional thesis](https://github.com/DB-Ducbao113/Aetron/commit/ba5c516d6f05f3091a03ed970bc02872a16a0257).

| Open | Use |
|---|---|
| [Scientific reference hub and offline export](report/index.html) | Six categories, WP-01–16 briefs, searchable selection matrix, benchmark charts, exact code and copyable recipes. This HTML is a single-file export. Save the file and open it in a browser. |
| [Interactive research deck](slides/index.html) | English oral-defense sequence and reference appendix. Use arrow keys or the on-screen controls to navigate. |
| [Printable slides](slides/presentation.pdf) · [Editable PowerPoint](slides/Aetron_Scientific_Research_Evaluation_EN.pptx) | 16:9 defense and review copies. |
| [Vietnamese speaker notes](slides/speaker-notes.md) | Slide-by-slide delivery and ten defense questions with evidence and limitations. |
| [Scientific verification](evidence/verification-report.md) · [Design and scientific audit](qa/design-and-scientific-audit.md) | Method, source, numeric, browser and artifact checks. |

## Preview locally

From the repository root, open either file. No development server, external fonts or runtime fetch is required.

~~~sh
open docs/scientific_presentation/report/index.html
open docs/scientific_presentation/slides/index.html
open docs/scientific_presentation/slides/presentation.pdf
~~~

On other operating systems open the same files with a browser or PDF reader. External DOI and GitHub links require network access. Use the hub's browser Print action for A4 with the primary WP content and figures. The full 20-column matrix is designed for horizontal on-screen reading. Its compact WP index and core evidence remain available for print.

## Evidence and regeneration

- [Benchmark registry](evidence/benchmark-registry.json) holds numerical entries, support, source evidence, comparability and charts. The hub and slide generator use it as their shared numeric source.
- [Citations](evidence/citation-registry.json), [implementation](evidence/implementation-registry.json), [work packages](evidence/work-packages.json), and [reproduction recipes](evidence/reproduction-registry.json) retain the supporting identification and source limits. The recipes describe the historical harnesses. Public-data and local-artifact prerequisites apply individually.
- Rebuild the single-file hub with Python standard library only.

~~~sh
python3 -B docs/scientific_presentation/report/build_report.py
python3 -B docs/scientific_presentation/qa/check_sources.py
python3 -B docs/scientific_presentation/evidence/verify_benchmark_registry.py
~~~

The slide generators use Node and tools installed in a temporary prefix. Generation reads the registries and the existing institutional logo. Chromium produces the PDF from the HTML layout.

~~~sh
tools_dir=$(mktemp -d)
npm install --prefix "$tools_dir" pptxgenjs@4.0.1 playwright@1.58.2 @axe-core/playwright@4.14.1
"$tools_dir/node_modules/.bin/playwright" install chromium
NODE_PATH="$tools_dir/node_modules" node docs/scientific_presentation/slides/generate.cjs
NODE_PATH="$tools_dir/node_modules" node docs/scientific_presentation/slides/render.cjs
NODE_PATH="$tools_dir/node_modules" node docs/scientific_presentation/qa/check-report.cjs
~~~

## Review boundary

P0–P7 were accepted with restrictions. All fourteen physical iPhone scenarios remain **NOT TESTED**. P9 and release remain gated. G08 and active transport provenance remain **FAIL**. Shipping Xu still emits stationary false steps. Z3/G06 remains **BLOCKED**. The noise-contrast candidate passed its registered G04 guards and remains deferred due to substantial residual nuisance detections. The fixed-cap candidate failed genuine-motion retention. The historical LaTeX literature deck and reviewed thesis remain at their respective source pins.
