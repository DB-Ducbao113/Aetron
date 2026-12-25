# Native step callback queue checks

These deterministic tests compile the actual Android step handler and iOS step plugin against small test stubs. They exercise callbacks queued before cancellation, callbacks produced after replacement, current delivery, direct sink replacement, and iOS errors and payload fields. The stubs model scheduling; they are not Android or iOS SDKs and do not replace mobile builds or device tests.

On macOS, supply a **new**, task-owned output directory whose parent already exists. The runner puts its temporary files, module cache, libraries and executables there; it does not install tools or write build outputs into the checkout.

```sh
bash scripts/native_sensor_tests/run.sh --output /path/to/task-qa/native-queue-run \
  --kotlinc /path/to/kotlinc --java /path/to/jdk/bin/java --swiftc /path/to/swiftc
```

The tool flags may be omitted when `kotlinc`, `java` and `swiftc` are on PATH, or specified through `KOTLINC`, `JAVA` and `SWIFTC`. Use a real JDK Java executable so Kotlin can find its JDK. Missing tools, a non-macOS host, or an existing output path cause an explicit nonzero exit; no partial run is reported as a pass.
