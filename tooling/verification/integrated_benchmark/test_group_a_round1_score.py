"""Integrity regression for research receipt loading (synthetic metadata only)."""
import hashlib
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from group_a_round1_score import BASELINE, compare, read
from group_a_round1_final import verify_recovery_metadata, verified_variant


class ReceiptIntegrityTest(unittest.TestCase):
    def setUp(self):
        self.temp=TemporaryDirectory();self.addCleanup(self.temp.cleanup);self.root=Path(self.temp.name)
        contents={'sensor-input.jsonl':'{"id":"synthetic"}\n','reference.json':'{"synthetic":{}}',
                  'post-results.jsonl':json.dumps({'id':'synthetic','client':{'storage':'isar_readback'},'worker':{'equal_at_mm':True}})+'\n'}
        for name,text in contents.items():(self.root/name).write_text(text)
        manifest={'ids':['synthetic'],'input_sha256':self.hash('sensor-input.jsonl'),'reference_sha256':self.hash('reference.json')}
        (self.root/'input_manifest.json').write_text(json.dumps(manifest))
        self.receipt={'runtime_sha':'test-pin','input_sha256':manifest['input_sha256'],'host_result_sha256':self.hash('post-results.jsonl')}
        self.save_receipt()

    def hash(self,name):return hashlib.sha256((self.root/name).read_bytes()).hexdigest()
    def save_receipt(self):(self.root/'post-receipt.json').write_text(json.dumps(self.receipt))

    def test_valid_metadata(self):self.assertEqual(list(read(self.root,'test-pin')),['synthetic'])
    def test_wrong_pin_fails(self):
        with self.assertRaises(ValueError):read(self.root,'another-pin')
    def test_reference_mutation_fails(self):
        (self.root/'reference.json').write_text('{"synthetic":{"changed":true}}')
        with self.assertRaises(ValueError):read(self.root,'test-pin')
    def test_result_mutation_fails(self):
        (self.root/'post-results.jsonl').write_text('{"id":"synthetic","forged":true}\n')
        with self.assertRaises((ValueError,KeyError)):read(self.root,'test-pin')
    def test_missing_worker_agreement_fails_even_with_new_digest(self):
        row={'id':'synthetic','client':{'storage':'isar_readback'},'worker':{'equal_at_mm':False}}
        (self.root/'post-results.jsonl').write_text(json.dumps(row)+'\n');self.receipt['host_result_sha256']=self.hash('post-results.jsonl');self.save_receipt()
        with self.assertRaises(ValueError):read(self.root,'test-pin')

    def test_control_cannot_masquerade_as_injected_candidate(self):
        self.receipt.update(runtime_sha=BASELINE,application_defaults=True)
        self.save_receipt()
        with self.assertRaisesRegex(ValueError,'Candidate receipt role/source'):
            compare(self.root,self.root)

    def test_reference_change_rejected_even_when_each_manifest_is_self_consistent(self):
        import shutil
        other=self.root/'other';other.mkdir()
        for file in self.root.iterdir():
            if file.is_file():shutil.copyfile(file,other/file.name)
        self.receipt.update(runtime_sha=BASELINE,application_defaults=True);self.save_receipt()
        (other/'post-receipt.json').write_text(json.dumps(self.receipt))
        (other/'reference.json').write_text('{"synthetic":{"changed":true}}')
        manifest=json.loads((other/'input_manifest.json').read_text())
        manifest['reference_sha256']=hashlib.sha256((other/'reference.json').read_bytes()).hexdigest()
        (other/'input_manifest.json').write_text(json.dumps(manifest))
        with self.assertRaisesRegex(ValueError,'References differ'):
            compare(self.root,other)


class RecoveryEnrichmentIntegrityTest(unittest.TestCase):
    def setUp(self):
        from copy import deepcopy
        self.before={'rawGpsPoints':[{'timestamp':'synthetic','latitude':0,'longitude':0,'accuracy':4,'device_source':'geolocator_position_stream'}],
                     'rawStepIntervals':[{'steps_count':2}]}
        self.after=deepcopy(self.before)
        self.after['rawGpsPoints'][0]['device_source']='geolocator_position_stream_recovery'
    def test_known_recovery_transition_passes(self):
        self.assertEqual(sum(verify_recovery_metadata(self.before,self.after).values()),1)
    def test_captured_value_change_fails(self):
        self.after['rawGpsPoints'][0]['accuracy']=5
        with self.assertRaisesRegex(AssertionError,'Captured sensor'):verify_recovery_metadata(self.before,self.after)
    def test_future_capture_provenance_cannot_be_relabeled(self):
        self.after['rawGpsPoints'][0]['device_source']='geolocator_position_stream_future_at_receipt'
        with self.assertRaisesRegex(AssertionError,'Unexpected raw provenance'):verify_recovery_metadata(self.before,self.after)
    def test_raw_row_loss_fails(self):
        self.after['rawGpsPoints']=[]
        with self.assertRaisesRegex(AssertionError,'membership'):verify_recovery_metadata(self.before,self.after)
    def test_raw_step_change_fails(self):
        self.after['rawStepIntervals'][0]['steps_count']=3
        with self.assertRaisesRegex(AssertionError,'Raw step'):verify_recovery_metadata(self.before,self.after)


class VariantMembershipIntegrityTest(unittest.TestCase):
    def setUp(self):
        self.temp=TemporaryDirectory();self.addCleanup(self.temp.cleanup);self.root=Path(self.temp.name)
        self.refs={f'synthetic-{i}':{'dataset':'TuWienWalk'} for i in range(254)}
        (self.root/'reference.json').write_text(json.dumps(self.refs))
        (self.root/'sensor-input.jsonl').write_text('synthetic fixed input')
        self.rows=[{'id':key,'client':{'storage':'isar_readback'},'worker':{'equal_at_mm':True}} for key in self.refs]
        self.manifest={'ids':list(self.refs),'input_sha256':self.digest('sensor-input.jsonl'),'reference_sha256':self.digest('reference.json')}
        self.receipt={'runtime_sha':BASELINE,'application_defaults':False,
                      'candidate':'GroupA consistent live/active-segment anchor input; other defaults unchanged',
                      'input_sha256':self.manifest['input_sha256']}
        self.save()
    def digest(self,name):return hashlib.sha256((self.root/name).read_bytes()).hexdigest()
    def save(self):
        (self.root/'post-results.jsonl').write_text(''.join(json.dumps(row)+'\n' for row in self.rows))
        self.receipt['host_result_sha256']=self.digest('post-results.jsonl')
        (self.root/'post-receipt.json').write_text(json.dumps(self.receipt))
        (self.root/'input_manifest.json').write_text(json.dumps(self.manifest))
    def test_exact_variant_metadata_passes(self):
        self.assertEqual(len(verified_variant(self.root,self.refs,self.receipt)),254)
    def test_empty_self_consistent_variant_cannot_pass(self):
        self.rows=[];self.manifest['ids']=[];self.save()
        with self.assertRaisesRegex(AssertionError,'roster'):verified_variant(self.root,self.refs,self.receipt)
    def test_duplicate_variant_rows_cannot_overwrite(self):
        self.rows.append(self.rows[0]);self.save()
        with self.assertRaisesRegex(ValueError,'Duplicate'):verified_variant(self.root,self.refs,self.receipt)
    def test_plain_control_receipt_cannot_be_candidate(self):
        self.receipt['application_defaults']=True;self.save()
        with self.assertRaisesRegex(AssertionError,'role'):verified_variant(self.root,self.refs,self.receipt)


if __name__=='__main__':unittest.main()
