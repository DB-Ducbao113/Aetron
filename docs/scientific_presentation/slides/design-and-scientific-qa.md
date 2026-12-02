# Presentation verification

The research defense has 18 English main slides and 12 appendix slides in each format. It uses the earlier IU Beamer deck's 16:9 format, official university logo and academic identity. The original literature deck remains in place. New slide content is generated independently and uses the shared scientific-presentation registries for benchmark data, source links, bibliography and appendix commands.

| Check | Observed result |
|---|---|
| Browser rendering | Playwright Chromium checks all 30 slides at 390, 768, 1024 and 1440 pixels. Native aspect-ratio slide captures enabled inspection of all titles, tables, charts, equations and footers. The fitted canvas preserves the academic layout. The Actual size control enables panning at the native resolution on small screens. |
| Browser controls | Previous and Next buttons, slide picker, direct slide URL, keyboard Home/Right/End, Vietnamese notes dialog and Escape dismissal were exercised. The print stylesheet exposes all 30 slides. |
| Printable PDF | Chromium exported 30 exactly 16:9 pages. Text and charts are legible at native size. Page 27 contains 14 separate physical NOT TESTED cells. Links to publications, experiments and source remain available. |
| Editable PowerPoint | Open XML ZIP validates, with 30 editable slide parts and 30 Vietnamese notes parts. Tables and data charts use individually editable text and shapes. The logo is embedded imagery. Shape-based charts prioritize predictable visual rendering and preserve label, metric, scaling and data editability at the object level. Use the shared registry and regenerate when updating a scientific result. |
| PowerPoint rendering | macOS Quick Look rendered all 30 slides from temporary copies that each present the selected original slide first. Native previews were visually inspected. Earlier title wrap, cover logo overlap, omitted native chart objects and a line collision in the field table were corrected before regeneration. This validates observed Quick Look rendering; Office or Keynote application-level export was unavailable in this environment. |
| Evidence alignment | Dual H1 panels separate common-epoch position RMSE from route-total MAE. Xu distinguishes 25 exposed free-hand trials, stationary and posture-stratified nuisance controls, original labels and workbook sensitivity. H2 separates epoch F1, false STOP epochs and matched resume timing. H3/H4 separate matched errors and offered support. Advisory IOD, the unresolved active provenance guard and physical NOT TESTED remain visible. |
| Current review gates | G08 FAIL. Protected Z3/G06 BLOCKED. Physical F01–F14 NOT TESTED. P9 and release gated. Simulator observations supplement readiness only. |

Generator sequence from this directory, with Node.js, pptxgenjs and Playwright installed in an isolated npm prefix and Chromium available:

```sh
NODE_PATH=/path/to/prefix/node_modules node generate.cjs
NODE_PATH=/path/to/prefix/node_modules node render.cjs /tmp/aetron-slide-review
python3 inspect-powerpoint.py /tmp/aetron-powerpoint-review
```

The last command uses Quick Look on macOS. Generated preview copies and raw screen captures belong in local QA. The PDF is itself the complete print reference and opens offline. [Return to the deck](index.html)
