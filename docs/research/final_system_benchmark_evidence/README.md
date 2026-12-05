# Sealed System Benchmark evidence

These archives contain derived metrics, coverage, charts and original checksum receipts. They contain no raw sensor recordings or GPS coordinate streams. They retain EXPOSED_DEVELOPMENT status and do not establish independent whole-application validation.

| Run | Engine source | Scope | Archive SHA-256 |
|---|---|---|---|
| `run-20261205T153214Z-3383588aa9f1` | Full Thesis `4e83c0b389540a6c6670e4fa66797d068cb5caeb` | Earlier frozen source, before native-count calibration correction; retained at its original identity | See its original checked-in artifact and run seals |
| `run-20261205T154046Z-03be635da834` | PRE proxy `52b774a877fb0898836e82a51ec6a774a5af9246` | Complete matched baseline: 914 source units, 6,398 module attempts; 1,145 EVALUATED, 5,070 NOT_SUPPORTED, 183 UNAVAILABLE; zero engine failures | `ce2746d01afe5f6a8c52b564f795d80df6265725155ad1b4006d05a3000472db` |

The PRE source is a recoverable historical proxy, not an authenticated original thesis submission. Its 183 unavailable module outputs are environment endpoints whose legacy classifier is not exercised by this host harness. Missing references remain NOT_SUPPORTED. The PRE run uses the same version 1.1.0 scorer and dataset manifests as the final engine; earlier benchmark versions must not be substituted.

The native-count correction has its own [runtime freeze](../FINAL_ENGINE_FREEZE.json). Its final Full Thesis replay is executing and will be archived with its actual source identity. The earlier Full Thesis archive is not relabeled. No method or parameter is selected using these results.

To inspect an archive, extract it into an empty private directory, then use `python3 aetron-benchmark report --run /absolute/path/to/extracted/run-directory`. The reader checks every original file digest. Archive round-trip verification also checked every PRE digest before publication.
