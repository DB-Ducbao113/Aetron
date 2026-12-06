# QA-011 — independent duplicate delete confirmation verification

Baseline: `97291f76bb435e41f328327fc17c6d2315a611cf`. Independent worktree, no interaction with the active QA simulators or backend. The existing private capture `FIN-QA011-IOS-double-delete-black-screen` motivated inspection. The screenshot/accessibility record is not sufficient to prove the cause of the reported black screen. A deterministic test independently reproduces two deletion calls from two queued confirmation callbacks.

## Correction

- Consume a confirmation/cancellation once before dismissing the dialog; ignore stale callbacks from a noncurrent route.
- Permit only one delete flow per Details screen until its asynchronous mutation completes.
- Do not pop an unrelated route after a late completion.
- Preserve ordinary cancel, success and retry after errors. No repository deletion semantics, tracking algorithms or measurement parameters changed.

## Verification

- RED: duplicate queued confirmation, expected one deletion, observed two.
- Initial green: Details + post-record Details, 17 PASS.
- Expanded first run: 33 PASS, 1 FAIL in retry test; the isolated fake auto-disposed because its History root did not observe the provider. The fixture was corrected to model the actual retained History listener.
- Expanded final: 34 PASS; four new scenarios cover duplicate callbacks/reopen during mutation, cancel/stale callback, late completion after navigation, and failed deletion with retry.
- Standard Flutter (`--exclude-tags external-data`): 1161 PASS, 6 SKIP, 0 FAIL.
- Final analyzer: zero issues.
- Native rebuilt-artifact retest: NOT_TESTED. QA-011 is source-fixed/host-verified only, not a closed native defect.

Private evidence logs are retained on the host. Raw logs may contain private test metadata and are not published. Hashes:

| Log | SHA-256 |
|---|---|
| red | 47d41262405bf6a68418a1f6d5b32502ad414d60360ab613b63cba9b5740ca46 |
| initial green | 1565d8c1df5d2fad3efeee37f92abd4c92e016e862cdeac15744f10beec1452f |
| expanded initial (retry harness failed) | cbfcd9aa6e3f25d57d39f386bb6013cf1ddb730de4a4a23dd58ba0f0d9cafbb0 |
| expanded final | 770ec6200cb632be6baa7230132676523b8fdff2efeb404e1b505cea0289ca95 |
| standard Flutter | 74b296570643d057835374fe38e977295b2b1270535d141d11d132171438480a |
| final analyzer | e0d73d6e0eb3b431b4c7236a50fc80da568cd1cfb4d53fa7fd25db44e0428d3c |

## Resumption boundary

The official QA ledger at baseline remains 202/277 executed (198 PASS, 4 FAIL, 2 BLOCKED, 73 NOT_TESTED; one separate NOT_SUPPORTED). Additional uncurated native evidence exists in the resumed QA evidence directory. Both installed QA builds were independently read as 6120609; saved/reopened time fields 09 and 30 were observed in existing iOS and Android capture trees, but no new ledger passes are asserted here. Integrate and validate that evidence against the original runner/build identities before regenerating the counts.

The relocated QA worktree and its uncurated captures were not modified. After fetching the new checkpoint, reconcile it with any local continuation work, build a fresh native artifact, retest QA-011 on both platforms using disposable workouts, and finish the applicable manual cases. QA-001 remains OPEN: neither actual native shaking resistance nor genuine gait retention has been measured. Native Pedometer remains selected; no motion threshold or algorithm change has been introduced. Physical evaluation remains NOT_TESTED and pre-field release NOT READY. No production action.
