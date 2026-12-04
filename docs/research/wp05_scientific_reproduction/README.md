# WP-05 evidence and reproduction

[Scientific report](../WP05_SCIENTIFIC_REPRODUCTION_REPORT.md) · [Protocol and amendments](../WP05_SCIENTIFIC_REPRODUCTION_PROTOCOL.md) · [Execution log](execution.log)

## Pinned inputs and inspected sources

| Artifact | Identity and custody |
| --- | --- |
| Dryad `Data.zip` | Version 6, ID `325529`, CC0, 166,445,892 bytes, SHA-256 `6b99cfd72b4917ac38464186d6b0ce1ad11a6c9da2709602993d2f5d2bbcee63`. Publisher digest matched. Keep below a local working directory outside Git. [Dataset](https://doi.org/10.5061/dryad.n2z34tn5q) · [File manifest](https://datadryad.org/api/v2/versions/325529/files) · [Full version download](https://datadryad.org/api/v2/versions/325529/download) |
| Dryad `README.md` | 8,243 bytes, SHA-256 `57bc59f3196a897ee094fadb6f915d5013a5283a0e7d2cf3bcf35ab59a0a5c3e`. Publisher digest matched. The dataset has its own DOI and version. It differs from the article's restricted analysis inputs. [Dataset metadata](https://api.datacite.org/dois/10.5061/dryad.n2z34tn5q) |
| Salvi paper and Appendix 2 | JMIR 8(1):e13756. The paper links two code appendices. Appendix 1 is indoor and outside the GNSS benchmark. Appendix 2 SHA-256 `ad18c54f29a319afec369f029317c632421a3283880c02b7d9468f268c329d5d`. Node loads these verified bytes directly. The repository distributes the harness and independent Dart implementation. [Paper](https://mhealth.jmir.org/2020/1/e13756/) · [Appendix 2](https://www.jmir.org/api/download?alt_name=mhealth_v8i1e13756_app2.txt&filename=95e51c694b5ad045251fc36c6014e086.txt) |
| Timed Walk 0.3.2 | MIT, peeled release commit `ae0485cf0b85729f262372cb9adac70db548f35b`. The inspected outdoor module SHA-256 is `b3a87a78f2e5118c481df42c99ae2d9dbefca8e6b28909f4e622ab2d0e07bf73`. This is a later collection app artifact. The executed author comparator is the 2020 appendix. [Module](https://github.com/dariosalvi78/TimedWalkApp/blob/ae0485cf0b85729f262372cb9adac70db548f35b/src/modules/outdoorDistance.js) · [License](https://github.com/dariosalvi78/TimedWalkApp/blob/ae0485cf0b85729f262372cb9adac70db548f35b/LICENSE.md) |
| Caramaschi paper and author repositories | Sensors 24(8):2632, CC BY 4.0. Oxford PDF SHA-256 `c0506293b9b8d42123ac6e9a15c0cdcacefb9c49a1d36312f3ccc28dd3c867ff`. Tables 2 and A1 were checked in the PDF. `6mwt_quality` at `386e6c042a84458327f33e0fef8c81603e051294` contains classifiers. The Dryad companion at `e8488599efe2b28eb907943ef786ce271c05cef9` contains loaders and archived-output analysis. Neither checkout included a separate license file. No third-party repository source was copied into the benchmark. [Paper](https://doi.org/10.3390/s24082632) · [PDF](https://ora.ox.ac.uk/objects/uuid:1e8f6e4c-befa-432c-9b41-e147d9795530/files/rmp48sf02h) · [Classifiers](https://github.com/SaraCaramaschi/6mwt_quality) · [Dataset companion](https://github.com/SaraCaramaschi/walking_dataset_for_6MWT) |
| Ogris article | Current Directions in Biomedical Engineering 8(2):221–224. Publisher abstract and TU Graz CC BY 4.0 record verified. Publisher PDF/XML responses supplied no content. Original source inputs, outputs and executable method could not be obtained. [DOI](https://doi.org/10.1515/cdbme-2022-1057) · [TU Graz record](https://tugraz.elsevierpure.com/en/publications/22489a10-0cf4-4dcc-9e57-7362f83c42f7) |
| Aetron and dependencies | Runtime audit baseline `c331512`. Run at protocol commit `b0b36b7` with the listed benchmark source hashes. Two unrelated pre-existing local script edits were outside this run's imports and staging. Flutter 3.47.1 and Dart 3.13.1, Node 24.21.0, Python 3.11.17, GeographicLib 2.1 and Matplotlib 3.10.8. Locked Geolocator 13.0.4 and platform interface 4.2.8. No random inputs or feature flags. [Run summary and script hashes](summary.json) |

## Run from the Aetron checkout

```sh
flutter pub get
wp05_work="$(mktemp -d)"
curl --fail --location --retry 2 \
  'https://datadryad.org/api/v2/versions/325529/download' \
  -o "$wp05_work/dryad-v6.zip"
unzip -j "$wp05_work/dryad-v6.zip" 'Data.zip' 'README.md' -d "$wp05_work"
curl --fail --location \
  'https://www.jmir.org/api/download?alt_name=mhealth_v8i1e13756_app2.txt&filename=95e51c694b5ad045251fc36c6014e086.txt' \
  -o "$wp05_work/salvi-app2.txt"
uv run --no-project --with geographiclib==2.1 python -m tooling.benchmark.wp05.benchmark \
  "$wp05_work/Data.zip" "$wp05_work/README.md" "$wp05_work/salvi-app2.txt" "$wp05_work/evidence"
uv run --no-project --with matplotlib==3.10.8 python -m tooling.benchmark.wp05.charts \
  "$wp05_work/evidence"
```

The runner verifies all three input digests before opening data. It passes only distance-estimator inputs to Node and Dart through a temporary directory and adds wheel totals afterward. For a cached download, supply the three verified files directly. [Runner](../../../tooling/benchmark/wp05/benchmark.py) · [Author-source harness](../../../tooling/benchmark/wp05/author.mjs) · [Dart implementation and analytical cases](../../../tooling/benchmark/wp05/replay_test.dart) · [Chart generator](../../../tooling/benchmark/wp05/charts.py)

The [session CSV](sessions.csv) includes all 203 registered tracks, including the 20 other-app exclusions, and records measured and reference distances, coverage and terminal support. There are no per-fix coordinates, routes or participant attributes. The only coordinates in the [summary](summary.json) are the artificial geodesic test fixtures. The [paper comparison CSV](paper_comparisons.csv) records exact-reproduction values and differences as N/A because the original protocols could not be matched. Its later-data column supplies the six PNG/SVG pairs. The execution log records scoped test results and unavailable experiments.
