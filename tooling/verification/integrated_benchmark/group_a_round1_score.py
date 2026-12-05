"""Matched Group A before/after metrics; unavailable rows never count as success."""
import argparse
from collections import Counter, defaultdict
from hashlib import sha256
import json
import math
from pathlib import Path
from statistics import mean, median

from global_score import offer


BASELINE = '02d353c983696beb4e8750a4ba61508e99232b4a'


def read(root, expected_pin):
    with (root / 'post-results.jsonl').open() as stream:
        rows = [json.loads(line) for line in stream]
    result = {row['id']: row for row in rows}
    if len(rows) != len(result): raise ValueError('Duplicate result ID')
    receipt = json.loads((root / 'post-receipt.json').read_text())
    manifest=json.loads((root/'input_manifest.json').read_text())
    for file,key in [('sensor-input.jsonl','input_sha256'),('reference.json','reference_sha256')]:
        if sha256((root/file).read_bytes()).hexdigest()!=manifest[key]:
            raise ValueError('Input/reference manifest mismatch: '+file)
    if receipt['runtime_sha']!=expected_pin or receipt['input_sha256']!=manifest['input_sha256']:
        raise ValueError('Runtime/input differs from declared experiment')
    if set(result)!=set(manifest['ids']):raise ValueError('Manifest membership mismatch')
    if any(r['client']['storage']!='isar_readback' or not r['worker']['equal_at_mm'] for r in rows):
        raise ValueError('Missing Isar readback or worker agreement')
    if sha256((root / 'post-results.jsonl').read_bytes()).hexdigest() != receipt['host_result_sha256']:
        raise ValueError('Result differs from actual execution receipt')
    return result


def available(row):
    return row['client']['coverage']['metric_availability']['distance'] in ('available', 'partial_estimate')


def distance_stats(ids, rows, refs):
    signed = [rows[key]['client']['distance_m'] - refs[key]['distance_m']
              for key in ids if refs[key].get('distance_m') is not None]
    apes = [100 * abs(rows[key]['client']['distance_m'] - refs[key]['distance_m']) / refs[key]['distance_m']
            for key in ids if refs[key].get('distance_m', 0) > 0]
    if not signed: return None
    mape = mean(apes) if apes else None
    return {'n': len(signed), 'n_nonzero_ref': len(apes), 'mae_m': mean(map(abs, signed)),
            'rmse_m': math.sqrt(mean(x*x for x in signed)), 'signed_bias_m': mean(signed),
            'mape_pct': mape, 'median_ape_pct': median(apes) if apes else None,
            'rating': 'N/A' if mape is None else 'Good' if mape < 5 else 'Moderate' if mape <= 10 else 'Poor'}


def position_stats(ids, rows, refs, other=None):
    values=[]; offered=0
    for key in ids:
        ref=refs[key]; errors=offer(rows[key], ref.get('rtk',{}), {})['position']
        offered+=len(ref.get('rtk',{}))
        if other is not None:
            common=offer(other[key], ref.get('rtk',{}), {})['position']
            errors={t:e for t,e in errors.items() if t in common}
        values.extend(errors.values())
    if not values: return {'n':0,'offered':offered}
    metres=sorted(math.sqrt(v) for v in values)
    return {'n':len(values),'offered':offered,'rmse_m':math.sqrt(mean(values)),
            'mae_m':mean(metres),'p95_m':metres[math.ceil(.95*len(metres))-1],'max_m':metres[-1]}


def diagnostic(ids, rows):
    reasons=Counter(); processed=Counter(); total=Counter(); latency=[]; false_m=[]
    for key in ids:
        row=rows[key]
        decisions=[x for x in row.get('group_a_ledger',[]) if x['event']=='decision']
        edges=[x for x in row.get('group_a_ledger',[]) if x['event']=='edge']
        reasons.update(x['reason'] for x in decisions)
        processed.update(flag for x in decisions for flag in (x.get('processed_flags') or []))
        total['raw_isar_fixes']+=row['client']['gps_raw_count']
        total['decision_fixes']+=len(decisions)
        total['admitted_route_fixes']+=sum(x['type']!='skip' for x in decisions)
        total['legacy_nonblackout_gap']+=sum(x['legacy_reason']=='staleSignalGap' and x['gap_s']==0 for x in decisions)
        total['zero_freeze_edges']+=sum(x['zero_freeze'] for x in edges)
        total['native_stationary_edges']+=sum(x['native_stationary'] for x in edges)
        total['route_break_edges']+=sum(x['break'] for x in edges)
        total['step_recovery_edges']+=sum(x['step_recovery'] for x in edges)
        total['uncredited_positive_candidate_edges']+=sum(x['candidate_m']>0 and x['credited_m']==0 for x in edges)
        if row.get('offered_events',0)>0: latency.append(row['host_record_save_us']/row['offered_events'])
    total['route_fix_retention']=total['admitted_route_fixes']/total['raw_isar_fixes'] if total['raw_isar_fixes'] else None
    return {'counts':dict(total),'final_decision_reasons':dict(reasons),'streaming_flags':dict(processed),
            'host_record_save_us_per_offered_event_median':median(latency) if latency else None,
            'latency_scope':'Host full Record/Isar/save wall time including instrumentation/I/O, not isolated algorithm or physical-phone latency'}


def compare(before, after, after_pin=BASELINE, diagnosis_only=False):
    pre=read(before, BASELINE); post=read(after, after_pin); refs=json.loads((before/'reference.json').read_text())
    if set(pre)!=set(post) or set(pre)!=set(refs): raise ValueError('Dataset membership differs')
    if (before/'sensor-input.jsonl').read_bytes() != (after/'sensor-input.jsonl').read_bytes(): raise ValueError('Inputs differ')
    if (before/'reference.json').read_bytes() != (after/'reference.json').read_bytes(): raise ValueError('References differ')
    pre_receipt=json.loads((before/'post-receipt.json').read_text())
    post_receipt=json.loads((after/'post-receipt.json').read_text())
    if pre_receipt.get('application_defaults') is not True:raise ValueError('Initial arm is not application defaults')
    if not diagnosis_only:
        if after_pin==BASELINE:
            if (post_receipt.get('application_defaults') is not False or
                post_receipt.get('candidate')!='GroupA consistent live/active-segment anchor input; other defaults unchanged' or
                post_receipt.get('group_a_trace',{}).get('record_source_sha256')==pre_receipt.get('group_a_trace',{}).get('record_source_sha256')):
                raise ValueError('Candidate receipt role/source is not the declared injected variant')
        elif post_receipt.get('application_defaults') is not True:
            raise ValueError('Integrated runtime must use actual application defaults')

    groups=defaultdict(list)
    for key,ref in refs.items():
        cohort=ref['dataset'] + (':'+ref['tier'] if ref.get('tier') else '')
        groups[(key.split('/')[0],cohort)].append(key)
        if ref['dataset']=='TuWienBike':groups[('cycling','TuWienBike:all_28')].append(key)
        if ref['dataset']=='Caramaschi':groups[('walking','Caramaschi:all_203')].append(key)
    result={}
    for (mode,cohort),ids in groups.items():
        common=[key for key in ids if available(pre[key]) and available(post[key])]
        transitions=Counter((pre[k]['client']['coverage']['metric_availability']['distance'],post[k]['client']['coverage']['metric_availability']['distance']) for k in ids)
        mode_changes=[{'id':k,'before':pre[k]['client']['mode'],'after':post[k]['client']['mode']} for k in ids if pre[k]['client']['mode']!=post[k]['client']['mode']]
        cell={'n_total':len(ids),'common_eligible_n':len(common),
              'availability_transitions':{a+'->'+b:n for (a,b),n in transitions.items()},
              'record_mode_changes':mode_changes}
        for name,rows in [('initial',pre),('candidate',post)]:
            supported=[key for key in ids if available(rows[key])]
            cell[name]={'availability':dict(Counter(rows[key]['client']['coverage']['metric_availability']['distance'] for key in ids)),
                        'eligible_distance':distance_stats(supported,rows,refs),
                        'fixed_common_eligible_distance':distance_stats(common,rows,refs),
                        'stored_all_distance_diagnostic':distance_stats(ids,rows,refs),
                        'position':position_stats(ids,rows,refs),'common_position':position_stats(ids,rows,refs,post if name=='initial' else pre),
                        'diagnostic':diagnostic(ids,rows)}
        if cohort=='Hervanta':
            for name,rows in [('initial',pre),('candidate',post)]:
                cell[name]['stationary_false_distance_m']=[rows[key]['client']['distance_m'] for key in ids]
        result[mode+'/'+cohort]=cell
    differences=[]
    for key in refs:
        a,b=pre[key],post[key]
        changes={field:[a['client'][field],b['client'][field]] for field in ['distance_m','moving_s','steps','gps_raw_count','step_raw_count'] if a['client'][field]!=b['client'][field]}
        if changes:differences.append({'id':key,'changes':changes})
    return {'baseline_pin':json.loads((before/'post-receipt.json').read_text())['runtime_sha'],
            'initial_input_sha256':sha256((before/'sensor-input.jsonl').read_bytes()).hexdigest(),
            'comparison_role':'baseline_diagnosis_only' if diagnosis_only else 'matched_candidate_comparison',
            'initial_receipt':pre_receipt,'candidate_receipt':post_receipt,
            'matched_sessions':len(refs),'groups':result,'session_changes':differences,
            'non_target_invariants':{field: all(pre[k]['client'][field]==post[k]['client'][field] for k in refs)
               for field in ['steps','gps_raw_count','step_raw_count','step_sources','calories_kcal','xu_observations']},
            'protected_payloads_opened':0,'running_distance_ground_truth':'UNAVAILABLE'}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('before',type=Path);parser.add_argument('after',type=Path);parser.add_argument('output',type=Path)
    parser.add_argument('--after-pin',default=BASELINE)
    parser.add_argument('--diagnosis-only',action='store_true')
    args=parser.parse_args();result=compare(args.before,args.after,args.after_pin,args.diagnosis_only)
    args.output.write_text(json.dumps(result,indent=2,allow_nan=False)+'\n')
    for key,cell in result['groups'].items():
        a=cell['initial']['eligible_distance'];b=cell['candidate']['eligible_distance']
        print(key, 'n=',cell['n_total'],'MAPE',a['mape_pct'] if a else None,'->',b['mape_pct'] if b else None)


if __name__=='__main__':main()
