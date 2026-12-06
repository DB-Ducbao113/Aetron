from pathlib import Path
import json,math,subprocess
label = subprocess.check_output(['docker','inspect','--format','{{index .Config.Labels "aetron.system-verification"}}','aetron-appqa-pg-20261206'], text=True).strip()
assert label == 'application-qa-20261206', 'Only the dedicated synthetic QA backend may be exported'
sql="""SELECT coalesce(json_agg(json_build_object('id',id,'activity',activity_type,'distance_km',distance_km,'steps',steps,'duration_sec',duration_sec,'moving_time_sec',moving_time_sec,'calories_kcal',calories_kcal,'processing_status',processing_status,'client',client_research_result_json)), '[]'::json) FROM public.workout_sessions WHERE client_research_result_json IS NOT NULL"""
raw=subprocess.check_output(['docker','exec','aetron-appqa-pg-20261206','psql','-XqAt','-U','postgres','-d','postgres','-c',sql]);rows=json.loads(raw)
result=[]
for w in rows:
 c=w.pop('client');checks={k:math.isclose(float(w[k]),float(c[k]),abs_tol=1e-9,rel_tol=0) for k in ('distance_km','steps','duration_sec','moving_time_sec','calories_kcal')}
 result.append({**w,'client_comparison':checks,'client_distance_km':c['distance_km'],'recovered':c.get('audit',{}).get('recording_recovered',False),'source_revision':c.get('audit',{}).get('source_revision')})
 assert all(checks.values()),w['id']
assert len({w['id'] for w in result})==len(result)
Path('canonical-ui-worker-comparison.json').write_text(json.dumps({'scope':'isolated synthetic UI saves and explicit recovery; stored client vs canonical server','rows':result,'all_scalar_comparisons_pass':True},indent=2));print({'rows':len(result),'finalized':sum(w['processing_status']=='client_finalized' for w in result),'recovered':sum(w['recovered'] for w in result),'all_pass':True})
