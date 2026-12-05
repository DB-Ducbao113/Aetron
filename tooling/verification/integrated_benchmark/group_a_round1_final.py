"""Verify one final Group A full replay, retaining targeted GNSS differences."""
import argparse
from collections import Counter, defaultdict
from hashlib import sha256
import json
from pathlib import Path

from agent_b_joint_score import arm, digest
from group_a_round1_score import available, distance_stats, position_stats, read as read_component
from group_a_round1 import DATASETS

ROOT=Path(__file__).resolve().parents[3]
BASELINE='02d353c983696beb4e8750a4ba61508e99232b4a'
B8='2073864ea409af5342ddd938c4174e17651e7180'


def verify_recovery_metadata(before, after):
    """Allow only the targeted recovery enrichment, never captured-value edits."""
    assert before['rawStepIntervals']==after['rawStepIntervals'], 'Raw step payload/order changed'
    left,right=before['rawGpsPoints'],after['rawGpsPoints']
    assert len(left)==len(right),'Raw GPS membership changed'
    changes=Counter()
    for x,y in zip(left,right):
        assert {k:v for k,v in x.items() if k!='device_source'}=={k:v for k,v in y.items() if k!='device_source'}, 'Captured sensor value/order changed'
        if x['device_source']!=y['device_source']:
            allowed={'geolocator_position_stream','geolocator_position_stream_recovery'}
            assert x['device_source'] in allowed and y['device_source'] in allowed,'Unexpected raw provenance change'
            changes[x['device_source']+' -> '+y['device_source']]+=1
    return changes


def verified_variant(component, refs, published_receipt):
    variant=read_component(component,BASELINE)
    receipt=json.loads((component/'post-receipt.json').read_text())
    assert receipt.get('application_defaults') is False and receipt.get('candidate')=='GroupA consistent live/active-segment anchor input; other defaults unchanged', 'Variant receipt role differs'
    assert receipt==published_receipt,'Variant receipt differs from published component evidence'
    expected={key:value for key,value in refs.items() if value['dataset'] in DATASETS}
    assert len(variant)==len(expected)==254 and variant.keys()==expected.keys(),'Variant roster mismatch'
    assert json.loads((component/'reference.json').read_text())==expected,'Variant reference differs'
    return variant


def verify(candidate, invariant_control, component, output, pin):
    post,post_raw,post_summary=arm(candidate,pin)
    old,old_raw,old_summary=arm(invariant_control,B8)
    published=json.loads((ROOT/'docs/research/benchmark_1a_coordinated_final_20261205.json').read_text())
    b8=json.loads((ROOT/'docs/research/agent_b_b8_joint_verification_20261205.json').read_text())
    assert published['candidate_pin']==BASELINE
    assert old_summary['receipt']==b8['candidate']['receipt'], 'Archived control not bound to publishedB8'
    # Independently executed controls have distinct host timing/output hashes.
    # Their pinned configuration and corpus/probe contracts must still agree.
    assert {k:v for k,v in published['control_receipt'].items() if k!='host_result_sha256'}=={k:v for k,v in b8['control']['receipt'].items() if k!='host_result_sha256'}, 'Historical control configurations differ'
    assert published['manifest']['input_sha256']==post_summary['receipt']['input_sha256']==old_summary['receipt']['input_sha256']
    assert published['control_pin']==b8['control']['receipt']['runtime_sha']
    assert published['guards']['G-a_steps']['mismatches']==b8['guards']['G-a_steps']['mismatches']==[]
    assert published['guards']['G-c_boundary_and_custody']['raw_custody_diffs']==b8['guards']['G-c_boundary_and_custody']['raw_custody_diffs']==[]
    assert published['guards']['G-c_boundary_and_custody']['canonical_client_or_worker_distance_changes_from_wp02_or_a3_or_sc_a4']==0
    assert post.keys()==old.keys()
    refs=json.loads((candidate/'reference.json').read_text())
    assert json.loads((candidate/'input_manifest.json').read_text())==published['manifest']
    invariants={name:[] for name in ['steps','duration_s','gps_raw_count','step_raw_count','step_sources','calories_kcal','xu_observations','cadence_epochs','step_distance_m','gps_algorithm','raw_custody','classifier_observations']}
    target_diffs=Counter();ownership=[];worker=[]
    for key,row in post.items():
        before=old[key]
        for name in ['steps','duration_s','gps_raw_count','step_raw_count','step_sources','calories_kcal','xu_observations']:
            if row['client'][name]!=before['client'][name]:invariants[name].append(key)
        for name in ['cadence_epochs','step_distance_m','gps_algorithm']:
            if row.get(name)!=before.get(name):invariants[name].append(key)
        if post_raw[key]['raw_sha256']!=old_raw[key]['raw_sha256']:invariants['raw_custody'].append(key)
        def classes(value):return [(epoch[0],epoch[5:]) for epoch in value.get('states',[])]
        if classes(row)!=classes(before):invariants['classifier_observations'].append(key)
        if row['client']['distance_m']>0 and abs(row['client']['distance_m']-post_raw[key]['gps_live_m']-row['step_distance_m'])>.001:
            ownership.append(key)
        if key.startswith('cycling/') and (row['client']['steps']!=0 or row['step_distance_m']!=0):ownership.append(key)
        if not row['worker']['equal_at_mm']:worker.append(key)
        for field in ['distance_m','moving_s','mode','avg_speed_kmh','coverage']:
            if row['client'].get(field)!=before['client'].get(field):target_diffs[field]+=1
    # Fresh02d254 terminal records, and the exact validated candidate variant,
    # are the endpoint comparator. FullB8 supplies scoped invariants and explicitly labeled proxy descriptive counts.
    component_publication=json.loads((ROOT/'docs/research/group_a_r1_component_comparison_20261205.json').read_text())
    variant=verified_variant(component,refs,component_publication['candidate_receipt'])
    mismatch=[]
    for key,row in variant.items():
        left={k:v for k,v in row.items() if k not in {'host_record_save_us','group_a_ledger'}}
        right={k:v for k,v in post[key].items() if k not in {'host_record_save_us','group_a_ledger'}}
        if left!=right:mismatch.append({'id':key,'fields':[k for k in left.keys()|right.keys() if left.get(k)!=right.get(k)]})
    groups=defaultdict(list)
    for key,ref in refs.items():
        cohort=ref['dataset']+(':'+ref['tier'] if ref.get('tier') else '')
        mode=key.split('/')[0];groups[mode+'/'+cohort].append(key)
        if ref['dataset']=='TuWienBike':groups[mode+'/TuWienBike:all_28'].append(key)
        if ref['dataset']=='Caramaschi':groups[mode+'/Caramaschi:all_203'].append(key)
    endpoints={}
    for cohort,ids in groups.items():
        supported=[key for key in ids if available(post[key])]
        endpoints[cohort]={'n_total':len(ids),'availability':dict(Counter(post[k]['client']['coverage']['metric_availability']['distance'] for k in ids)),
                          'eligible_distance':distance_stats(supported,post,refs),'stored_all_distance_diagnostic':distance_stats(ids,post,refs),
                          'position':position_stats(ids,post,refs)}
    strict_raw_hash_differences=list(invariants['raw_custody'])
    recovery_metadata=[]
    def selected_raw(path, keys):
        found={}
        with path.open() as stream:
            for line in stream:
                row=json.loads(line)
                if row['id'] in keys:found[row['id']]=row['worker_input']
        return found
    if strict_raw_hash_differences:
        a=selected_raw(invariant_control/'post-client.jsonl',set(strict_raw_hash_differences))
        b=selected_raw(candidate/'post-client.jsonl',set(strict_raw_hash_differences))
        for key in strict_raw_hash_differences:
            changes=verify_recovery_metadata(a[key],b[key])
            recovery_metadata.append({'id':key,'transitions':dict(changes),'rows':sum(changes.values())})
        invariants['raw_custody']=[]
    errors={name:values for name,values in invariants.items() if values}
    guards={'non_target_invariants':{'status':'PASS' if not errors else 'FAIL','sessions':len(post),'mismatches':errors,'raw_scope':'Exact captured fields, membership/order and raw step payloads preserved; only explicitly reported state-derived GPS recovery tags may differ'},
            'canonical_ownership':{'status':'PASS' if not ownership else 'FAIL','mismatches':ownership},
            'client_worker_1mm':{'status':'PASS' if not worker else 'FAIL','sessions':len(post),'mismatches':worker},
            'affected_variant_vs_integrated_defaults':{'status':'PASS' if not mismatch else 'FAIL','sessions':len(variant),'mismatches':mismatch}}
    result={'task':'GA-R1-4','candidate_pin':pin,'initial_selection_baseline_pin':BASELINE,
            'full_engine_replay_attempts':1,'full_engine_replay_completions':1,'candidate':post_summary,
            'full_invariant_control':{'runtime_sha':B8,'host_result_sha256':old_summary['receipt']['host_result_sha256'],
               'scope':'Archived207 full output for scoped non-target invariants and separately labeled proxy descriptive counts; B8/SC-A3 share pinned9f configuration on separately hashed executions. Not a fresh02d1752 rerun; fresh02d254 supplies target endpoint baseline.',
               'equivalence_receipts':['agent_b_b8_joint_verification_20261205.json','benchmark_1a_coordinated_final_20261205.json'],
               'control_execution_note':'Same pinned9f control configuration and frozen data; separately executed controls have different host-result hashes/timings. Not a shared execution or shared terminal digest.'},
            'guards':guards,'archived_207_descriptive_target_change_counts':dict(target_diffs),
            'strict_raw_archive_hash_differences':strict_raw_hash_differences,
            'targeted_recovery_metadata_changes':recovery_metadata,
            'raw_recovery_scope':'Recovery tags are consumed by worker audit, so this is not byte-identical raw payload or cosmetic metadata. Worker source/schema unchanged; all canonical results validated. Segment-audit output is not fully exported.',
            'corrected_failed_guard':'Initial strict raw-hash comparison flagged5 sessions; localized22 state-derived recovery-label changes. Final guard admits only ordinary/recovery tag transitions and requires every actual captured field/order/step interval unchanged.','endpoints':endpoints,
            'g08_verdict':'FAIL retained','running_distance_ground_truth':'UNAVAILABLE',
            'protected_payloads_opened':0,'benchmark_1b':'SEALED','benchmark_2':'NOT TESTED','candidate_status':'DEVELOPMENT CANDIDATE — NOT FROZEN'}
    output.write_text(json.dumps(result,indent=2,allow_nan=False)+'\n')
    print(json.dumps(guards,indent=2))
    if any(g['status']!='PASS' for g in guards.values()):raise SystemExit('Final GroupA guard failure; inspect actual receipt')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ['candidate','invariant_control','component','output']:parser.add_argument(name,type=Path)
    parser.add_argument('pin');args=parser.parse_args()
    verify(args.candidate,args.invariant_control,args.component,args.output,args.pin)
