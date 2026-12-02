# Provisional thesis citation and compilation report

**2026-12-01 · Draft review.** The source base is d59d835977553752bd14a9755ffdaf3208fcb832 and the frozen runtime is 6579d87ca5a98b16307905926d09b44c44c75d19. The [provisional PDF](../main.pdf) contains 53 A4 pages. The existing title, author, university cover, approval and acknowledgements pages, five chapters and IEEE-style bibliography are preserved. The abstract labels the draft provisional. Formal P9 acceptance remains gated. [Supervisor §5.27](https://github.com/DB-Ducbao113/Aetron/blob/d59d835977553752bd14a9755ffdaf3208fcb832/docs/research/RESEARCH_EXECUTION_STATUS.md#527-scientific-supervisor-verdict--p8-autonomous-readiness-accepted-physical-execution-deferred-2026-12-01)

## Citation verification

The bibliography has 103 unique entries. All 63 keys used in the six TeX inputs resolved to bibliography items. Static validation checked 56 unique LaTeX labels, 14 distinct cross-reference targets and 229 local or pinned evidence locators, including Git blob existence and the bounds of explicit line locators. The draft retains unused reviewed entries for future revision. Source metadata, technical claims, and application behavior have separate verification scopes. Paywalled or incompletely available source details retain their access limits. [Primary-source audit](../../research/SCIENTIFIC_CITATION_VERIFICATION_REPORT.md) · [Claim-to-source verification](claim-to-source.md) · [Chapter 3 implementation locators](architecture-trace.md) · [Chapter 4 evidence locators](evaluation-trace.md) · [Equation verification](mathematical-verification.md)

| Citation check | Evidence |
|---|---|
| Core Location horizontal accuracy | Added the undated Apple symbol and Discussion as the source for metre-valued uncertainty radius and negative-invalid semantics. The source specifies no fixed coverage probability. [Apple documentation](https://developer.apple.com/documentation/corelocation/cllocation/horizontalaccuracy.md) |
| Energy units | Added the Compendium companion entry with the Work Unit Conversions heading. It supplies the conventional 1 kcal/kg/h and oxygen conversion. The article and applicable code tables have separate roles. The PubMed author list confirms Cai, Zhenghui. [Official units](https://pacompendium.com/unite-conversions/) · [Article record](https://pubmed.ncbi.nlm.nih.gov/38242596/) |
| ADVIO | Corrected publication pagination to 425–440 and DOI 10.1007/978-3-030-01249-6_26. The version-3 archive remains a separate citation. The publisher record supplies the abstract and bibliographic identity. [Publisher](https://link.springer.com/chapter/10.1007/978-3-030-01249-6_26) · [Versioned archive](https://doi.org/10.5281/zenodo.1476931) |
| CIOD and HAR-PMD | Cite the method/article and dataset deposit separately. The HAR-PMD v2 archive lists Anonymous. The journal article credits Woo and colleagues. The release year and role of each key remain distinct. [CIOD archive](https://doi.org/10.17863/CAM.82668) · [HAR-PMD v2](https://doi.org/10.5281/zenodo.7939223) · [Journal article](https://doi.org/10.1038/s41597-025-06527-y) |
| TU Wien reference sets | DataCite confirms the two 2026 deposits and distinct titles and creators. The legacy Cycling key stays stable. The WP-04/WP-05 evidence fixes the actual subsets and reference windows. [Walking metadata](https://api.datacite.org/dois/10.48436/y6gxm-6mg51) · [Cycling metadata](https://api.datacite.org/dois/10.48436/0g1we-dm372) |
| Commercial examples and codec | Updated the Strava support link and restricted its use to published estimates. Google Fit provides developer functionality context. The official Polyline example uses five decimal places and Aetron chooses precision six for its eligible local cache. The key retains the established spelling and reports the documentation revision. [Strava](https://support.strava.com/en-us/articles/15402159-how-does-strava-calculate-calories) · [Google Fit](https://developers.google.com/fit) · [Polyline specification](https://developers.google.com/maps/documentation/utilities/polylinealgorithm) |
| Reproduction and restricted sources | Rehman is cited for method lineage. Its conflicting internal Table 2 RMSE values are excluded. The accepted Piché equation and original simulation locations are distinct from reproducing the paper's reported outcomes. Primary-method and metadata-only sources are identified in the linked traces. [Rehman publisher record](https://doi.org/10.1134/S2075108720020054) · [Piché](https://doi.org/10.1002/acs.2571) · [Source access audit](../../research/SCIENTIFIC_CITATION_VERIFICATION_REPORT.md) |

## Verification of retained numerical evidence

The review checked ten named input SHA-256 hashes in the accepted hypothesis machine receipt. Independent arithmetic over the retained result rows matched the H1 shared-epoch position RMSE and route-equal distance MAE for three primary cohorts and phase-only sensitivity at relative tolerance 1e−12. For H2 it reproduced 82.8084% and 93.7438% STOP F1 and 1.0535 and 1.0269 false onsets per elapsed hour from the retained counts. The matched ULISS window calculation reproduced velocity hold, inherited heading and gyro position RMSE of 6.0197715, 4.8893478 and 4.1833947 m and matched gap-distance MAE of 2.6107883, 2.8769064 and 2.8769062 m. The offered position supports are 280, 270 and 270 of 280. This is verification of published rows and equations. The chapter and source matrix retain missing support, adverse results and the original gate boundaries. [Accepted arithmetic and hashes](https://github.com/DB-Ducbao113/Aetron/blob/5cfbbacbc699a59643e5cb94f261e9e337f2b613/docs/research/p7_independent_hypothesis_arithmetic_20261201.json)

## Local build and PDF inspection

Compiled on macOS arm64 using Tectonic 0.17.0 with cached XeTeX resources, LaTeX2e 2021-11-15 patch 1, BibTeX 0.99d and IEEEtran.bst 1.14. The existing Overleaf instructions select XeLaTeX. The build used no Overleaf execution. Both clean local output directories produced the same SHA-256 with the fixed source date. The result is a local reproducibility receipt for this toolchain.

~~~sh
cd docs/thesis_overleaf
mkdir -p /tmp/aetron-thesis-compile
SOURCE_DATE_EPOCH=1796140925 tectonic -C -Z deterministic-mode -k --keep-logs \
  --outdir /tmp/aetron-thesis-compile main.tex
shasum -a 256 /tmp/aetron-thesis-compile/main.pdf
~~~

- **Output:** 380,369 bytes and SHA-256 **4d95ce3e0bc512aabda8be1cd35ac5adc3b8244813c673553d2fe8c80305f456**.
- **Final build:** exit 0 on both runs. No undefined citations, undefined references, missing glyphs, or overfull/underfull boxes in the final logs.
- **Navigation and layout:** verified front-matter and chapter bookmark destinations, all-page text bounds, and rendered cover, abstract, equations, architecture and H1 figures, representative result tables, conclusion and bibliography. The inherited committee signature slots remain open for university sign-off.
- **Physical placeholders:** PDF page 45 renders all fourteen scenario IDs and all fourteen NOT TESTED cells in protocol order. The iPhone, installed artifact, actual sensor observations, field metrics and authorized device/cloud custody remain pending. [Field-dependent sections](claim-to-source.md#field-dependent-draft-sections)
