# Sealed System Benchmark evidence

These archives contain derived metrics, coverage, charts and original checksum receipts. They contain no raw sensor recordings or GPS coordinate streams. They retain EXPOSED_DEVELOPMENT status and do not establish independent whole-application validation.

| Run | Engine source | Scope | Archive SHA-256 |
|---|---|---|---|
| `run-20261205T170834Z-2e356730a37e` | Corrected unified runtime `9c7800d2e77475b801787752f089a97a8a2af6f7` | v1.2.0;914 source units,6398 module attempts;1328 EVALUATED,5070 NOT_SUPPORTED;0 unavailable/failures. Checkpoint74 paired rerun pending at this checkpoint | `850cb7593497f4a7f60bd602a6ce8f6f99c6275737369712bc5fb11e13d5531c` |
| `run-20261205T153214Z-3383588aa9f1` | Full Thesis `4e83c0b389540a6c6670e4fa66797d068cb5caeb` | Earlier frozen source, before native-count calibration correction; retained at its original identity | See its original checked-in artifact and run seals |
| `run-20261205T154046Z-03be635da834` | PRE proxy `52b774a877fb0898836e82a51ec6a774a5af9246` | Complete matched baseline: 914 source units, 6,398 module attempts; 1,145 EVALUATED, 5,070 NOT_SUPPORTED, 183 UNAVAILABLE; zero engine failures | `ce2746d01afe5f6a8c52b564f795d80df6265725155ad1b4006d05a3000472db` |
| `run-20261205T155230Z-87a5ad35a4c6` | Final Full Thesis `f89db54fa75b651a094cb88951e5a23ed83c3d37` | Complete final execution: 914 source units, 6,398 attempts; 1,328 EVALUATED, 5,070 NOT_SUPPORTED; zero unavailable/engine failures | `928e3a1c3e57d1e110138f730f346b99eeae0f84f0a34f76a904907607f48977` |
| `compare-20261205T155442Z-9bb214123a54` | Matched sealed PRE/final Full runs | 6,398 matching keys; 231 numeric common-support pairs; corrected presentation with unchanged scores | `d40a22bf5673b48ce5ca678939b13c755671c34eb98f8ba32ecc5feec0a08b9b` |

The PRE source is a recoverable historical proxy, not an authenticated original thesis submission. Its 183 unavailable module outputs are environment endpoints whose legacy classifier is not exercised by this host harness. Missing references remain NOT_SUPPORTED. The PRE run uses the same version 1.1.0 scorer and dataset manifests as the final engine; earlier benchmark versions must not be substituted.

The earlier native-count correction retains its [historical runtime freeze](../FINAL_ENGINE_FREEZE_74b190e.json). Its1.1.0 replay and PRE comparison stay archived at their actual identities. The [current corrected freeze](../FINAL_ENGINE_FREEZE.json) identifies9c7800d2, shared rules/arbiter/ledger and scorer1.2.0. The completed corrected candidate has a separate [receipt](../adaptive_corrected_candidate_receipt_20261206.json); its same-scorer checkpoint74 comparison remains pending. No old archive is relabeled or directly compared across scorer versions, and no method or parameter is selected using frozen results.

To inspect an archive, extract it into an empty private directory, then use `python3 aetron-benchmark report --run /absolute/path/to/extracted/run-directory`. The reader checks every original file digest. Archive round-trip verification also checked every PRE digest before publication.
