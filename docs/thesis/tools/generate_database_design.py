#!/usr/bin/env python3
"""Generate a one-page physical ERD and complete technical dictionary from the deployed catalog.

No database writes or application access. Use --check to verify committed outputs.
"""
from pathlib import Path
import argparse, csv, io, json, re
from collections import defaultdict

R = Path(__file__).resolve().parents[1]
D = json.loads((R/'review/SUPABASE_SCHEMA_CATALOG.json').read_text())
cols = defaultdict(list)
for row in D['columns']:
    cols[row['schema_name']+'.'+row['table_name']].append(row)
for rows in cols.values():
    rows.sort(key=lambda r:r['ordinal'])
def pub(t): return 'public.'+t
def tex(s):
    return str(s).replace('_',r'\_').replace('%',r'\%').replace('&',r'\&').replace('#',r'\#').replace('$',r'\$')
def tcode(s): return r'\texttt{'+tex(s)+'}'
def disp(t): return t if t in ('auth.users','public.users') else t.split('.',1)[-1]
def fields(s): return [x.strip().strip('"') for x in s.split(',')]
pks, uniques, fks = {}, defaultdict(list), {}
for c in D['constraints']:
    t=pub(c['table_name'])
    definition=c['definition']
    if c['constraint_type'] in ('p','u'):
        key=fields(re.search(r'\(([^)]+)\)',definition)[1])
        if c['constraint_type']=='p':pks[t]=key
        else:uniques[t].append(key)
    elif c['constraint_type']=='f':
        m=re.match(r'FOREIGN KEY \(([^)]+)\) REFERENCES ([^(]+)\(([^)]+)\)(.*)',definition)
        assert m,c
        a,b,k,action=m.groups()
        assert len(fields(a))==1 and len(fields(k))==1
        b=b if '.' in b else pub(b)
        col=fields(a)[0]
        fks[t,col]=(b,fields(k)[0],action.strip())
pks['auth.users']=['id']
assert len(cols)==20 and sum(len(v) for t,v in cols.items() if t.startswith('public.'))==174
assert len(fks)==18 and len(D['relations'])==27
assert len(D['view_columns'])==88
assert set(pks)==set(cols)
def cardinality(child,col):
    nn=next(r['not_null'] for r in cols[child] if r['column_name']==col)
    return ('1' if nn else '0..1','0..1' if [col] in uniques[child] or pks[child]==[col] else '0..*')
def flags(t,col):
    return ('P' if col in pks[t] else '')+('F' if (t,col) in fks else '')+('U' if [col] in uniques[t] else '')
def dtype(s):
    return s.replace('timestamp with time zone','timestamptz').replace('timestamp without time zone','timestamp').replace('double precision','float8').replace('character varying','varchar').replace('bigint','int8').replace('integer','int4')
out={}
def save(name, body):
    out[name]=body.rstrip()+'\n'
def coord(p):return '('+','.join(f'{x:.3f}' for x in p)+')'
def line(points,style='edge'):
    return r'\draw['+style+'] '+' -- '.join(coord(p) for p in points)+';'
def label(p,text,anchor='south',style='card'):
    return r'\node['+style+',anchor='+anchor+'] at '+coord(p)+' {'+tex(text)+'};'
# Physical schema visualizer: one card per relation, one row per column.
# All connections terminate at the actual referenced and referencing column rows.
A='auth.users'; S=pub('workout_sessions'); J=pub('workout_processing_jobs'); L=pub('workout_processing_logs'); I=pub('workout_ai_insights')
U=pub('users'); W=pub('workouts')
groups=[
    [A,pub('user_profiles'),pub('user_goals'),pub('user_recovery_emails'),pub('recovery_email_verifications')],
    [S,I],
    [pub('raw_gps_points'),pub('raw_gps_future_observations'),pub('raw_step_intervals'),pub('workout_segment_audits')],
    [J,L,pub('api_rate_limits'),pub('spatial_ref_sys')],
    [U,W,pub('gps_points'),pub('gps_tracks'),pub('step_sessions')],
]
widths=[6.30,7.40,6.45,6.80,7.15]
gap=1.05
rowh=.32
head=.47
sep=.52
positions={}
x=0
for group,width in zip(groups,widths):
    y=-.48 if group[0]==J else 0
    for t in group:
        height=head+len(cols[t])*rowh
        positions[t]=(x,y,width,height)
        y-=height+sep
    x+=width+gap
assert set(positions)==set(cols)
def port(t,col,side):
    x,y,w,h=positions[t]
    i=next(i for i,r in enumerate(cols[t]) if r['column_name']==col)
    return (x+w if side=='R' else x,y-head-(i+.5)*rowh)
def lane(t,side,offset):
    x,y,w,h=positions[t]
    return x+w+offset if side=='R' else x-offset
def via(t,col,child,fk,ps,cs,x1):
    a,b=port(t,col,ps),port(child,fk,cs)
    return [a,(x1,a[1]),(x1,b[1]),b]
def clean(points):
    return [p for i,p in enumerate(points) if i==0 or p!=points[i-1]]
def assert_clear(points):
    # An orthogonal connector may touch its endpoint card, but must not
    # traverse the interior of any card.
    eps=1e-7
    for a,b in zip(points,points[1:]):
        assert a[0]==b[0] or a[1]==b[1],(a,b)
        for t,(x,y,w,h) in positions.items():
            if a[0]==b[0]:
                if x+eps<a[0]<x+w-eps:
                    assert min(max(a[1],b[1]),y)-max(min(a[1],b[1]),y-h)<eps,(t,a,b)
            else:
                if y-h+eps<a[1]<y-eps:
                    assert min(max(a[0],b[0]),x+w)-max(min(a[0],b[0]),x)<eps,(t,a,b)
s=[r'\begin{tikzpicture}[edge/.style={draw=aetronblue,line width=.60pt},card/.style={font=\fontsize{8}{9}\selectfont\sffamily,fill=white,inner sep=.8pt,text=aetronblue},every node/.style={inner sep=0pt}]']
used=set(); ends=[]; edge_records=[]
def er(child,col,points,parent_side,child_side,style='edge',show_parent=True):
    assert (child,col) not in used
    parent,pk,action=fks[child,col]
    points=clean(points)
    assert points[0]==port(parent,pk,parent_side)
    assert points[-1]==port(child,col,child_side)
    assert_clear(points)
    used.add((child,col))
    s.append(line(points,style))
    a,b=cardinality(child,col)
    # Child multiplicities printed at individual FK rows; parent
    # multiplicities printed at referenced PK port or shared trunk origin.
    for endpoint,side,txt,is_parent in [(points[0],parent_side,a,True),(points[-1],child_side,b,False)]:
        if is_parent and not show_parent: continue
        anchor='south west' if side=='R' else 'south east'
        ends.append((endpoint,txt,anchor))
    edge_records.append({'child':child,'fk':col,'parent':parent,'pk':pk,'parent_cardinality':a,'child_cardinality':b,'parent_port':points[0],'child_port':points[-1],'path':points})
# Authentication to account rows, same PK trunk.
for i,t in enumerate(groups[0][1:]):
    er(t,'user_id',via(A,'id',t,'user_id','L','L',lane(A,'L',.60)),'L','L',show_parent=i==0)
# Authentication to current sessions and insights: left-hand route on column 2.
auth_lane=lane(A,'R',.38)
er(S,'user_id',via(A,'id',S,'user_id','R','L',auth_lane),'R','L')
er(I,'user_id',via(A,'id',I,'user_id','R','L',auth_lane),'R','L',show_parent=False)
# Session to raw records, segment audits and insights: right-hand trunk.
session_lane=lane(S,'R',.40)
for i,t in enumerate(groups[2]):
    er(t,'workout_id',via(S,'id',t,'workout_id','R','L',session_lane),'R','L',show_parent=i==0)
er(I,'workout_id',via(S,'id',I,'workout_id','R','R',session_lane),'R','R',show_parent=False)
# Continue session trunk above the raw-observation column to processing records.
job_lane=lane(J,'L',.40)
for t in (J,L):
    a,b=port(S,'id','R'),port(t,'workout_id','L')
    er(t,'workout_id',[a,(session_lane,a[1]),(session_lane,.46),(job_lane,.46),(job_lane,b[1]),b],'R','L',show_parent=False)
# Logs also reference the processing job. This link is nullable.
er(L,'job_id',via(J,'id',L,'job_id','R','R',lane(J,'R',.35)),'R','R')
# Legacy owner and nullable GPS-track reference on left, required
# GPS-point/step references on the right. No inferred active-legacy link.
er(W,'user_id',via(U,'id',W,'user_id','L','L',lane(W,'L',.36)),'L','L')
er(pub('gps_tracks'),'workout_id',via(W,'id',pub('gps_tracks'),'workout_id','L','L',lane(W,'L',.36)),'L','L')
for i,t in enumerate((pub('gps_points'),pub('step_sessions'))):
    er(t,'workout_id',via(W,'id',t,'workout_id','R','R',lane(W,'R',.58)),'R','R',show_parent=i==0)
assert used==set(fks)
# Draw cards after connectors, with every source column and exact key flags.
# "?" marks nullable columns, no question mark means NOT NULL.
drawn=[]
for t,(x,y,w,h) in positions.items():
    s.append(r'\draw[draw=aetronblue,fill=white,line width=.55pt] '+coord((x,y))+' rectangle '+coord((x+w,y-h))+';')
    s.append(r'\fill[aetronblue!12] '+coord((x,y))+' rectangle '+coord((x+w,y-head))+';')
    s.append(r'\draw[draw=aetronblue,line width=.55pt] '+coord((x,y))+' rectangle '+coord((x+w,y-h))+';')
    s.append(label((x+.11,y-head/2),disp(t)+(' (id only)' if t==A else ''),'west',r'font=\fontsize{10}{11}\selectfont\sffamily\bfseries'))
    for i,r in enumerate(cols[t]):
        col=r['column_name']; yy=y-head-(i+.5)*rowh
        if i%2==0:
            s.append(r'\fill[black!4] '+coord((x+.015,yy+rowh/2))+' rectangle '+coord((x+w-.015,yy-rowh/2))+';')
        k=flags(t,col)
        mark=k+('?' if not r['not_null'] else '')
        if mark:
            s.append(label((x+.11,yy),mark,'west',r'font=\fontsize{7.8}{8.5}\selectfont\sffamily\bfseries,text=aetronblue'))
        s.append(label((x+.84,yy),col,'west',r'font=\fontsize{9}{9.8}\selectfont\sffamily'))
        s.append(label((x+w-.12,yy),dtype(r['data_type']),'east',r'font=\fontsize{8.0}{9}\selectfont\sffamily,text=black!74'))
        drawn.append((t,col,r['data_type'],r['not_null'],k))
assert len(drawn)==175
assert set(drawn)=={(t,r['column_name'],r['data_type'],r['not_null'],flags(t,r['column_name'])) for t,rs in cols.items() for r in rs}
for pt,txt,anchor in ends:
    s.append(label(pt,txt,anchor))
save('figures/tikz/fig04_workout_erd.tex','\n'.join(s+[r'\end{tikzpicture}']))
save('review/SUPABASE_ERD_EDGE_PORTS.json',json.dumps(edge_records,indent=2))

# CSV: precise names and unabridged type strings, including view columns as a separate relation kind.
f=io.StringIO(newline='')
w=csv.writer(f,lineterminator='\n')
w.writerow(['schema','relation','kind','ordinal','column','data_type','nullable','key_flags','references','unique_index_note'])
for t,rs in sorted(cols.items()):
    for r in rs:
        c=r['column_name'];ref=fks.get((t,c))
        # Individual uniqueness derives only from single-column constraints. Composite/expression/partial indexes
        # are documented in the catalog and constraint register, not mislabelled per column.
        w.writerow([r['schema_name'],r['table_name'],'auth_identity' if t==A else 'table',r['ordinal'],c,r['data_type'],'NO' if r['not_null'] else 'YES',flags(t,c),ref[0]+'.'+ref[1] if ref else '', 'See catalog indexes' if t!=A else ''])
for r in D['view_columns']:
    w.writerow(['public',r['table_name'],'view',r['ordinal_position'],r['column_name'],r['data_type']+' ('+r['udt_name']+')' if r['data_type']=='USER-DEFINED' else r['data_type'],r['is_nullable'],'','',''])
save('review/SUPABASE_DATA_DICTIONARY.csv',f.getvalue())
# Keep view dependencies in a technical register, not as ERD foreign keys.
deps=defaultdict(list)
for d in D['view_dependencies']:
    deps[d['view_name']].append(d['dependency_schema']+'.'+d['dependency_name'])
rows=['# Deployed views','', '| View | Columns | Direct relation dependencies |','|---|---:|---|']
for r in D['relations']:
    if r['kind']=='v':
        name=r['table_name']
        rows.append('| '+name+' | '+str(r['columns'])+' | '+(', '.join(deps[name]) or 'No application-table dependency in the inspected catalog')+' |')
save('review/SUPABASE_VIEW_DEPENDENCIES.md','\n'.join(rows))
receipt={'passed':True,'source':'review/SUPABASE_SCHEMA_CATALOG.json','public_tables':19,'public_table_columns':174,'auth_identity_columns':1,'foreign_keys':18,'overview_tables':len(positions),'overview_foreign_keys':len(used),'diagram_scope':'one-page physical ERD with all attributes, types, key flags, nullability and column-level FK endpoints','diagram_public_columns':len(drawn)-1,'column_level_foreign_keys':len(edge_records),'views':8,'view_columns':88,'view_relation_dependencies':len(D['view_dependencies']),'unique_indexes_including_primary_keys':len(D['indexes'])}
save('review/database_design_validation.json',json.dumps(receipt,indent=2))
parser=argparse.ArgumentParser();parser.add_argument('--check',action='store_true');args=parser.parse_args()
for path,body in out.items():
    p=R/path
    if args.check:
        assert p.read_text()==body, f'Generated schema artifact differs: {path}'
    else:p.write_text(body)
print(json.dumps(receipt,indent=2))
