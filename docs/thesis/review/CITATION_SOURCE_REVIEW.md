# Source review — 2026-12-08

Scope: entire active citation-key roster and source-category separation; targeted publisher/author content checks, not a full-text audit of all 38 cited sources. Original links are embedded in the printed bibliography. Use the DOI as the canonical citation even where an accessible author-uploaded copy was read.

| Source | Verification in this pass | Scientific use / boundary |
|---|---|---|
| [Kalman 1960](https://doi.org/10.1115/1.3662552) | Publication identity | Original linear filtering; not authorship of Aetron's nonlinear adaptive rules |
| [Bar-Shalom et al. 2001](https://doi.org/10.1002/0471221279) | Publisher book and nonlinear-state-estimation chapter metadata | EKF foundations; not a validation of Aetron |
| [Piché 2016](https://doi.org/10.1002/acs.2571) | Publisher abstract / NIS purpose | Consistency statistic; project thresholds and covariance calibration distinct |
| [Ranacher et al. 2016](https://doi.org/10.1080/13658816.2015.1086924) | Publisher identity / distance-bias topic | Position-error bias, not a measured Aetron effect |
| [Caramaschi et al. 2024](https://doi.org/10.3390/s24082632) | Publisher abstract and author metadata; existing model review retained; full text retrieval inconsistent | Walking distance estimator comparison; exact historical project process noise not newly attributed to paper |
| [Biernacki 2023](https://doi.org/10.3390/s23052678) | Publisher identity / abstract | GNSS speed processing, not project coefficients |
| [Lißner and Huber 2021](https://doi.org/10.1186/s12544-020-00462-2) | Publisher article, Gaussian 15-s window description | Original bicycle processing; causal subset is an adaptation |
| [Pratama et al. 2012](https://doi.org/10.1109/ICSEngT.2012.6339316) | Author-uploaded full article, Eq. (3) and Table I (https://www.researchgate.net/publication/261381305_Smartphone-based_Pedestrian_Dead_Reckoning_as_an_Indoor_Positioning_System) | 0.415/0.413 and smaller errors for dynamic methods; original coefficient derivation unresolved |
| [Renaudin et al. 2012](https://doi.org/10.3390/s120708507) | Published article in PubMed Central / metadata | Walking model form; Aetron Running fit is not the published coefficient set |
| [Fukuchi et al. 2017](https://doi.org/10.7717/peerj.3298) | Publisher-indexed abstract, original dataset identity | Biomechanics dataset; not native-phone validation |
| [Khedr and El-Sheimy 2017](https://doi.org/10.3390/s17112573) | Publisher article identity | Multi-sensor step detection; not proof of Aetron motion gate |
| [IODetector 2012](https://doi.org/10.1145/2426656.2426668) | University repository original conference paper/abstract; distinguished from demo DOI | Multi-cue classification inspiration; Aetron threshold not asserted as universal/published |
| [SUNS 2022](https://doi.org/10.3390/rs14205263) | Publisher article and original university metadata | Indoor/outdoor awareness; project switching rules distinct |
| [Hevner et al. 2004](https://doi.org/10.2307/25148625) | Publisher and university metadata, pp. 75–105 | Design science research |
| [Peffers et al.](https://doi.org/10.2753/MIS0742-1222240302) | Publisher abstract and existing verified metadata | DSRM activities |
| [Venable et al. 2016](https://doi.org/10.1057/ejis.2014.36) | Publisher article, artificial/naturalistic dimension | FEDS evaluation framework |
| [Germini et al. 2022](https://doi.org/10.2196/30791) | Publisher identity and abstract | Wearable endpoint-specific evaluation |
| [TU Wien Walking](https://doi.org/10.48436/y6gxm-6mg51) | Original publisher dataset record, creator and RTK setup | Source data, not Aetron's selected 10 views |
| [TU Wien Cycling](https://doi.org/10.48436/0g1we-dm372) | Publisher search record and prior metadata receipt; full page retrieval failed this pass | Source identity; exact admitted subset in internal register |
| [FitRec](https://cseweb.ucsd.edu/~jmcauley/datasets/fitrec.html) | Authors' original dataset page | Raw Endomondo data; bounded prefix only |
| [Nantes](https://doi.org/10.5281/zenodo.12566912) | Original Zenodo creator list, archive and license | Selected member, not whole archive |
| [ULISS](https://doi.org/10.57745/ZCBIIB) | Publisher dataset identity; exact extracted version in internal register | Existing receiver traces, not native step data |
| [HAR-PMD](https://doi.org/10.1038/s41597-025-06527-y) | Scientific Data article and dataset link | Original source, not Aetron's normalized epoch construction |
| [SHL](https://doi.org/10.1109/ACCESS.2018.2858933) | Original article identity, author dataset site retained | Source labels and archive; exact admitted subset separate |
| [Oxford WPD](https://doi.org/10.1109/EMBC.2018.8513319) | University author repository and original paper identity, author validation archive pinned in internal evidence | Not OxWalk and not manual footfall truth |
| [Hervanta](https://doi.org/10.5281/zenodo.8340005) | Publisher record search and previous metadata; full page retrieval failed in latest open | Stationary scenario source, exact windows internal |
| [CIOD](https://doi.org/10.17863/CAM.82668) | Cambridge repository search record and prior metadata; latest full page unavailable | Original dataset; no invented physical clock |

Remaining cited sources: original Dryad/ADVIO records, official framework/API documentation and other already retained references. Structural resolution is checked; prior targeted provenance receipts remain in citation_metadata_validation.json. Do not infer full content verification from a DOI resolving. Future review should inspect individual claims and exact parameter provenance. No new measured result was introduced.
