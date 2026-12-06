# Independent Android QA011 / QA010 native verification

Observed Debug1.0.1(6120610), source56656bb2. Installed APK SHA25661c72da91969d99485a39ada4c1d22d43dbe9dd7e5ea1312f486aeccc8127458 exactly matches preserved artifact. No tracked code or ledger modified.

## Native QA011 result: scoped PASS

- Rapid native Cancel→staleConfirm→Cancel retained Details, zero UUID changes.
- Three repeated confirmation taps removed only4b3c6798-2f29-4b16-b449-12670d348158 from local and remote, returned History.
- With8s real gateway delay, confirmation then Back→Profile retained Profile after completion; only4893b0d9-5389-4d6a-ac2a-52518a50cb33 removed.
- HTTP503 deletion ofc1e40ebf-48ab-4e9f-9cc2-72b79d999676 queued one durable SQLite tombstone, recorded PostgrestException/attempt1 and30s due time, hid local UUID, retained exact remote UUID. Process restart preserved tombstone and hid deleted workout.
- After faults removed, native History pull-to-refresh after recorded due time removed exact remote UUID, tombstones0.
- All11 surviving local fullrecords and all10 surviving Android-owner remote fullrows equal baseline. Existing unfinished checkpoint35a6be21-e64f-4634-80db-ad604b02cc19 preserved byte-equivalent. Originaluser1 twelve fullrows unchanged, SHA256a251f74668a1965d54e00ceea1a7f0b598281d3ec0aaeebdb452116bd41c292e.
- Five explicitly synthetic deletion-only fixtures were created through owner-authenticated PostgREST201. Two controls52a5e941-dcb9-4918-b13b-59df3ff626ef andbebc7aed-b74a-4f9a-a20d-80ef17ca89dc remain to demonstrate unrelated-record preservation. They are not sensor recordings, canonical benchmark or physical evidence.

Actual remote failures are queued by repository design; they do not throw a Details error. The true local-store-failure error/retry branch remains independently host-tested only: no safe native local corruption was introduced. This limitation is explicit, not represented as executed native coverage.

## QA010 and quiet-hours

Actual onscreen AOSP numeric-key taps changed08:45 then09:30. Live first minute digit3 has displayed keyboard and non-deactivated Flutter InputConnectionAdaptor; second digit0 intentionally auto-unfocuses after2digits. Confirm, leave, reopen retain09:30. Emulator show_ime_with_hard_keyboard was temporarily1 to exercise real insets, then restored0. Earlier hardware-key text entry also worked but was not substituted for this onscreen proof.

Quiet-hours start changed18:00→20:00; leaving and reopening retained20:00–08:00. Earlier retained6120609 capture establishes end07:00→08:00 change. Notification delivery remains unmeasured.

## Evidence and limits

Use captures/IV-AND-QA011-*-receipt.json, IV-AND-QA010-soft-input-receipt.json, IV-AND-SET07-persistence-receipt.json and matching PNG/fullXML. PrivateDBcopies/authsessions/logcat remain backend-private/iv-qa011. Current process logcat0fatal/unhandledlines. Existing Android OS navigation overlap remains visible on this artifact; QA012 needs6120611 retest.

Harness failures retained: one relative snapshot output-path error; two rejected invalid scientific fixture requests (no rows created); one incorrect post-2digit IME-stays-open expectation. Corrected checks passed without weakening application behavior.

No research requirement, physical accuracy, QA001 resolution or release acceptance is inferred. Shared gateway fault files were removed after retry; controls handed to iOS reviewer. Root must publish verified evidence checkpoint; reviewer made no commit/push.
