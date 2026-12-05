"""Integrity regression for research receipt loading (synthetic metadata only)."""
import hashlib
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from group_a_round1_score import BASELINE, compare, read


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


if __name__=='__main__':unittest.main()
