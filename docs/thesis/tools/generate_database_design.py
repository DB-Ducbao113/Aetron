#!/usr/bin/env python3
"""Generate a compact logical ERD and complete technical dictionary from the deployed catalog.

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
def end_label(p,q,text,placement='above'):
    # Text extends away from the endpoint; it cannot be hidden by the table box.
    dx,dy=q[0]-p[0],q[1]-p[1]
    if abs(dx)>1e-9 and abs(dy)<1e-9:
        anchor=('north' if placement=='below' else 'south')+(' west' if dx>0 else ' east')
        return label((p[0]+(.045 if dx>0 else -.045),p[1]),text,anchor)
    # Vertical segment: put label alongside the connector, clear of the box.
    return label((p[0]+.035,p[1]+(.11 if dy>0 else -.11)),text,'south west' if dy>0 else 'north west')
def route(child,col,points,offset=.25,anchor1=None,anchor2=None):
    a,b=cardinality(child,col)
    assert (child,col) in fks
    points=[p for i,p in enumerate(points) if i==0 or p!=points[i-1]]
    return [line(points),
            end_label(points[0],points[1],a,'below' if anchor1=='north' else 'above'),
            end_label(points[-1],points[-2],b,'below' if anchor2=='north' else 'above')]
def header():
    return [r'\begin{tikzpicture}[edge/.style={draw=aetronblue,line width=.55pt},card/.style={font=\fontsize{8}{9}\selectfont,fill=white,inner sep=.7pt,text=aetronblue},heading/.style={font=\small\bfseries,text=aetronblue},every node/.style={inner sep=0pt}]']
def finish(name,s):
    save('figures/tikz/'+name+'.tex','\n'.join(s+[r'\end{tikzpicture}']))
# Overview: each base relation is shown exactly once; auth identity is the only auth node.
A='auth.users'; S=pub('workout_sessions'); J=pub('workout_processing_jobs'); L=pub('workout_processing_logs'); I=pub('workout_ai_insights')
positions={
    A:(0,0), S:(5.1,0), J:(5.1,-10),
    pub('user_profiles'):(0,-2),pub('user_goals'):(0,-4),
    pub('user_recovery_emails'):(0,-6),pub('recovery_email_verifications'):(0,-8),
    I:(10.1,0),pub('raw_gps_points'):(10.1,-2),pub('raw_gps_future_observations'):(10.1,-4),
    pub('raw_step_intervals'):(10.1,-6),pub('workout_segment_audits'):(10.1,-8), L:(10.1,-10),
    pub('users'):(15.3,0),pub('workouts'):(15.3,-3),
    pub('gps_points'):(20.2,-1),pub('gps_tracks'):(20.2,-3),pub('step_sessions'):(20.2,-5),
    pub('api_rate_limits'):(15.3,-8.7),pub('spatial_ref_sys'):(20.2,-8.7),
}
assert set(positions)==set(cols)
ow,oh=3.95,1.64
def port(t,side,delta=0):
    x,y=positions[t]
    return {'L':(x-ow/2,y+delta),'R':(x+ow/2,y+delta),'T':(x+delta,y+oh/2),'B':(x+delta,y-oh/2)}[side]
def compact_name(t):
    s=disp(t)
    if len(s)<=23: return tcode(s)
    cuts=[i for i,c in enumerate(s) if c=='_' and 10<i<21]
    i=min(cuts,key=lambda x:abs(x-len(s)/2))
    return r'\shortstack[l]{'+tcode(s[:i])+r'\\'+tcode(s[i:])+'}'
s=header(); used=set()
def er(child,col,pts,**kwargs):
    assert (child,col) not in used
    used.add((child,col))
    s.extend(route(child,col,pts,**kwargs))
# User/account group uses a shared parent trunk.
for t in ('user_profiles','user_goals','user_recovery_emails','recovery_email_verifications'):
    child=pub(t);a=port(A,'L');b=port(child,'L')
    er(child,'user_id',[a,(-2.88,a[1]),(-2.88,b[1]),b],offset=.21)
er(S,'user_id',[port(A,'R'),port(S,'L')],offset=.24)
er(I,'user_id',[port(A,'T'),(0,1.15),(10.1,1.15),port(I,'T')],anchor1='west',anchor2='west')
for t in ('workout_ai_insights','raw_gps_points','raw_gps_future_observations','raw_step_intervals','workout_segment_audits'):
    child=pub(t);a=port(S,'R');b=port(child,'L')
    er(child,'workout_id',[a,(7.6,a[1]),(7.6,b[1]),b],offset=.2)
er(L,'workout_id',[port(S,'R'),(7.6,0),(7.6,-9.0),(10.1,-9.0),port(L,'T')],anchor2='west')
er(J,'workout_id',[port(S,'B'),port(J,'T')])
er(L,'job_id',[port(J,'R'),port(L,'L')],offset=.22,anchor2='north')
U=pub('users');W=pub('workouts')
er(W,'user_id',[port(U,'B'),port(W,'T')])
for t,dy in [('gps_points',.40),('gps_tracks',0),('step_sessions',-.4)]:
    child=pub(t);a=port(W,'R',dy);b=port(child,'L')
    er(child,'workout_id',[a,(17.75,a[1]),(17.75,b[1]),b],offset=.18,anchor1='south' if dy>=0 else 'north',anchor2='north' if t=='gps_tracks' else 'south')
assert used==set(fks)
for t,(x,y) in positions.items():
    fill='aetronblue!9' if t in (A,S,J,W,U) else 'white'
    if t in (pub('api_rate_limits'),pub('spatial_ref_sys')):fill='black!4'
    s.append(r'\draw[draw=aetronblue,fill='+fill+r',rounded corners=1.5pt] '+coord((x-ow/2,y-oh/2))+' rectangle '+coord((x+ow/2,y+oh/2))+';')
    s.append(r'\node[align=left,anchor=west,font=\fontsize{8.5}{9.1}\selectfont\bfseries] at '+coord((x-ow/2+.13,y+.43))+' {'+compact_name(t)+'};')
    # Key-only entity boxes: primary keys and every foreign key, with
    # full composite membership preserved (not a list of unrelated columns).
    pk=pks[t]
    fk=[col for child,col in fks if child==t]
    lines=[]
    if t==pub('raw_gps_future_observations'):
        lines=['PK/FK workout_id','PK timestamp, latitude','PK longitude, is_recovery']
    elif len(pk)>1:
        lines=['PK '+', '.join(pk)]
    else:
        lines=['PK '+pk[0]]
        for col in fk:
            unique=' / UQ' if [col] in uniques[t] else ''
            nullable=not next(row['not_null'] for row in cols[t] if row['column_name']==col)
            lines.append('FK '+col+unique+(' (opt.)' if nullable else ''))
    shown='; '.join(lines)
    assert all(k in shown for k in pk+fk),(t,shown)
    for i,txt in enumerate(lines):
        s.append(label((x-ow/2+.13,y-.16-i*.25),txt,'west','font=\\fontsize{7.7}{8.6}\\selectfont\\ttfamily'))
s+= [label((4.6,1.80),'Application workout and account tables','south','heading'),
     label((17.75,1.80),'Legacy workout tables','south','heading'),
     label((17.75,-7.7),'Independent support tables (no FK)','south','heading')]
finish('fig04_workout_erd',s)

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
receipt={'passed':True,'source':'review/SUPABASE_SCHEMA_CATALOG.json','public_tables':19,'public_table_columns':174,'auth_identity_columns':1,'foreign_keys':18,'overview_tables':len(positions),'overview_foreign_keys':len(used),'diagram_scope':'one-page key-only ERD; non-key fields retained in dictionary','views':8,'view_columns':88,'view_relation_dependencies':len(D['view_dependencies']),'unique_indexes_including_primary_keys':len(D['indexes'])}
save('review/database_design_validation.json',json.dumps(receipt,indent=2))
parser=argparse.ArgumentParser();parser.add_argument('--check',action='store_true');args=parser.parse_args()
for path,body in out.items():
    p=R/path
    if args.check:
        assert p.read_text()==body, f'Generated schema artifact differs: {path}'
    else:p.write_text(body)
print(json.dumps(receipt,indent=2))
