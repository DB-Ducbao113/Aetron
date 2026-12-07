"""Compare actual Dart outputs; private SVG/PNG plots use translated local metres."""
import json
import math
import sys
import time
from collections import defaultdict
from pathlib import Path

import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt


def project(route, origin):
    lat, lng = origin
    sx = 111320 * math.cos(math.radians(lat))
    return [np.array([[(p['lng'] - lng)*sx,(p['lat'] - lat)*111320] for p in s]) for s in route if s]


def edges(route):
    # Include singletons as zero-length edges.
    starts = np.concatenate([s[:-1] if len(s)>1 else s for s in route])
    ends = np.concatenate([s[1:] if len(s)>1 else s for s in route])
    return starts, ends


def samples(route, spacing=1.0):
    a,b=edges(route)
    n=np.maximum(1,np.ceil(np.linalg.norm(b-a,axis=1)/spacing).astype(int))
    return np.concatenate([x+(y-x)*np.linspace(0,1,k+1)[:,None] for x,y,k in zip(a,b,n)])


def nearest(points, route):
    # Exact uniform-grid index over edge bounding boxes. Expand until the
    # rectangle boundary proves that all excluded edges are farther away.
    a,b=edges(route); v=b-a; d=(v*v).sum(axis=1); d=np.where(d==0,1,d)
    cell=20.0; index=defaultdict(list)
    lo=np.floor(np.minimum(a,b)/cell).astype(int);hi=np.floor(np.maximum(a,b)/cell).astype(int)
    for j,(lower,upper) in enumerate(zip(lo,hi)):
        for x in range(lower[0],upper[0]+1):
            for y in range(lower[1],upper[1]+1):index[x,y].append(j)
    groups=defaultdict(list)
    for j,key in enumerate(np.floor(points/cell).astype(int)):groups[tuple(key)].append(j)
    values=np.empty(len(points))
    for (x,y),js in groups.items():
        q=points[js];radius=1
        while True:
            ids=sorted({j for u in range(x-radius,x+radius+1) for w in range(y-radius,y+radius+1) for j in index.get((u,w),())})
            if ids:
                aa=a[ids]; vv=v[ids]
                delta=q[:,None,:]-aa[None,:,:]
                t=np.clip(np.einsum('ijk,jk->ij',delta,vv)/d[ids],0,1)
                err=delta-t[:,:,None]*vv
                best=np.sqrt(np.min(np.einsum('ijk,ijk->ij',err,err),axis=1))
                lower=np.array([x-radius,y-radius])*cell;upper=np.array([x+radius+1,y+radius+1])*cell
                outside=np.minimum(q-lower,upper-q).min(axis=1)
                if np.all(best<=outside):values[js]=best;break
            radius*=2
    return values


def turns(s):
    d=np.diff(s,axis=0); lens=np.linalg.norm(d,axis=1); d=d[lens>1e-7]
    if len(d)<2:return np.array([])
    return np.degrees(np.abs(np.arctan2(d[:-1,0]*d[1:,1]-d[:-1,1]*d[1:,0],np.einsum('ij,ij->i',d[:-1],d[1:]))))


def angle(a,b):
    return abs(math.atan2(a[0]*b[1]-a[1]*b[0],float(a@b)))


def cubic_route(route, mode, budget=2.4):
    # Cubic Hermite and centripetal Catmull-Rom, converted to Bezier.
    # Keep hard corners, constrain controls to a chord capsule and monotonic
    # progress along the edge; fall back if the bound cannot be proven.
    out=[]; fallbacks=0
    for s in route:
        if len(s)<3: out.append(s.copy()); continue
        result=[s[0]]
        for i in range(len(s)-1):
            b,c=s[i:i+2]; chord=c-b; length=np.linalg.norm(chord)
            if length<1e-6: result.append(c); continue
            a=s[i-1] if i>0 else b-chord
            d=s[i+2] if i+2<len(s) else c+chord
            l0=np.linalg.norm(b-a); l2=np.linalg.norm(d-c)
            if min(l0,l2)<1e-6: result.append(c); fallbacks+=1; continue
            if mode=='hermite':
                m1=(c-a)*.5; m2=(d-b)*.5
            else:
                t0,t1,t2=np.sqrt([l0,length,l2])
                m1=((b-a)/t0-(c-a)/(t0+t1)+(c-b)/t1)*t1
                m2=((c-b)/t1-(d-b)/(t1+t2)+(d-c)/t2)*t1
            if angle(b-a,chord)>=math.radians(75):m1=chord
            if angle(chord,d-c)>=math.radians(75):m2=chord
            controls=np.array([b,b+m1/3,c-m2/3,c]); u=(controls-b)@chord/(length*length)
            # Convexity of distance-to-segment guarantees the complete curve
            # fits the capsule. Ordered control projections prevent backtracking.
            dev=np.linalg.norm(controls-b-u[:,None]*chord,axis=1)
            if np.any(np.diff(u)<-1e-10) or dev.max()>budget:
                result.append(c); fallbacks+=1; continue
            for t in np.linspace(0,1,9)[1:]:
                result.append((1-t)**3*b+3*(1-t)**2*t*controls[1]+3*(1-t)*t*t*controls[2]+t**3*c)
        out.append(np.array(result))
    return out,fallbacks


def metrics(control, route):
    # Bidirectional sampled geometric error, no surveyed ground truth.
    forward=nearest(samples(route),control)
    reverse=nearest(samples(control),route)
    combined=np.r_[forward,reverse]
    hard=np.concatenate([s[1:-1][turns(s)>=75] for s in control if len(s)>2 and len(turns(s))==len(s)-2]) if any(len(s)>2 and len(turns(s))==len(s)-2 for s in control) else np.empty((0,2))
    vertices=np.concatenate(route)
    exact=sum(np.min(np.linalg.norm(vertices-q,axis=1))<.02 for q in hard)
    headings=np.concatenate([turns(s) for s in route]); headings=headings[headings>1e-5]
    return {'max_m':round(float(combined.max()),4),'mean_m':round(float(combined.mean()),4),'forward_max_m':round(float(forward.max()),4),'reverse_max_m':round(float(reverse.max()),4),'hard_corners_exact':int(exact),'hard_corners_total':len(hard),'heading_p95_deg':round(float(np.percentile(headings,95)),3) if len(headings) else 0,'heading_max_deg':round(float(headings.max()),3) if len(headings) else 0,'vertices':sum(map(len,route)),'segments':len(route),'singletons':sum(len(s)==1 for s in route)}


def plot_field(control, routes, directory):
    names=['original_saved','e96b190a','final_z22']
    gap_pairs=[(a[-1],b[0]) for a,b in zip(control,control[1:])]
    corner_candidates=[]
    for s in control:
        if len(s)>2 and len(turns(s))==len(s)-2:
            corner_candidates.extend((theta,q) for theta,q in zip(turns(s),s[1:-1]) if 15<theta<75)
    corner_candidates.sort(key=lambda x:-x[0]); selected=[]
    for theta,q in corner_candidates:
        if all(np.linalg.norm(q-p)>140 for p in selected):selected.append(q)
        if len(selected)==3:break
    gap=max(gap_pairs,key=lambda pair:np.linalg.norm(pair[1]-pair[0]))
    short_gap=max((g for g in gap_pairs if np.linalg.norm(g[1]-g[0])<45),key=lambda pair:np.linalg.norm(pair[1]-pair[0]))
    windows=[('Entire route',None)]+[(f'Curve {i+1}',(q,55)) for i,q in enumerate(selected)]+[('Largest gap',((gap[0]+gap[1])/2, max(100,np.linalg.norm(gap[1]-gap[0])*.65))),('Short gap',((short_gap[0]+short_gap[1])/2,55))]
    for label,window in windows:
        fig,axes=plt.subplots(1,3,figsize=(15,5),layout='constrained')
        for ax,name in zip(axes,names):
            for s in control:
                ax.plot(s[:,0],s[:,1],color='#999999',linewidth=1.0,zorder=1)
                ax.scatter(s[:,0],s[:,1],s=5,color='#777777',alpha=.75,zorder=3)
            for s in routes[name]:
                ax.plot(s[:,0],s[:,1],color='#1675de',linewidth=1.5,zorder=2)
                if len(s)==1:ax.scatter(s[:,0],s[:,1],s=18,color='#1675de',zorder=4)
            shown_gaps=gap_pairs if name!='original_saved' else [(a[-1],b[0]) for a,b in zip(routes[name],routes[name][1:])]
            for a,b in shown_gaps:
                if .5<np.linalg.norm(b-a)<=2000:ax.plot([a[0],b[0]],[a[1],b[1]],'--',color='#d08a25',alpha=.6,lw=.8,zorder=0)
            if window:
                q,r=window;ax.set_xlim(q[0]-r,q[0]+r);ax.set_ylim(q[1]-r,q[1]+r)
            ax.set_aspect('equal',adjustable='box');ax.set_title(name);ax.set_xlabel('Relative east (m)');ax.set_ylabel('Relative north (m)');ax.grid(alpha=.15)
        fig.suptitle(f'{label} — actual filtered route; gray=measurement, blue=display, amber=inferred gap')
        fig.savefig(directory/(label.lower().replace(' ','_')+'.png'),dpi=170);plt.close(fig)


def main():
    data=json.loads(Path(sys.argv[1]).read_text()); directory=Path(sys.argv[2]); report={}
    for name,case in data.items():
        first=case['control'][0][0];origin=(first['lat'],first['lng']);control=project(case['control'],origin)
        routes={key:project(v['route'],origin) for key,v in case['versions'].items()}
        results={}
        for key,route in routes.items():
            result=metrics(control,route); result.update({k:v for k,v in case['versions'][key].items() if k!='route'});results[key]=result
        for key in ['hermite','centripetal']:
            start=time.perf_counter();route,fallbacks=cubic_route(control,key);elapsed=(time.perf_counter()-start)*1000
            result=metrics(control,route);result.update({'python_ms':round(elapsed,3),'fallback_edges':fallbacks});results[key]=result
        results['control']=metrics(control,control)
        gaps=[float(np.linalg.norm(a[-1]-b[0])) for a,b in zip(control,control[1:])]
        spacing=np.concatenate([np.linalg.norm(np.diff(s,axis=0),axis=1) for s in control if len(s)>1]) if any(len(s)>1 for s in control) else np.array([])
        report[name]={'methods':results,'original_short_gap_candidates':sum(g<=45 for g in gaps),'input_gap_count':len(gaps),'max_gap_m':round(max(gaps),3) if gaps else 0,'original_solid_gap_merges':sum(len(s)>1 for s in control)-len(routes['original_saved']),'input_spacing_mean_m':round(float(spacing.mean()),3) if len(spacing) else 0,'input_spacing_p95_m':round(float(np.percentile(spacing,95)),3) if len(spacing) else 0}
        if name=='field':
            report[name]['zoom_stability']=[]
            for z in range(12,22):
                r0=routes[f'final_z{z}'];r1=routes[f'final_z{z+1}'];mpp=156543.033928*math.cos(math.radians(origin[0]))/2**z
                shift=max(nearest(samples(r0,.5),r1).max(),nearest(samples(r1,.5),r0).max())
                report[name]['zoom_stability'].append({'transition':f'{z}->{z+1}','max_m':round(float(shift),5),'max_px_at_boundary':round(float(shift/mpp),5)})
        print(name, ' | '.join(f'{k}: max={v["max_m"]:.3f}m n={v["vertices"]} hard={v["hard_corners_exact"]}/{v["hard_corners_total"]}' for k,v in results.items()),flush=True)
        if name=='field':plot_field(control,routes,directory)
    (directory/'metrics.json').write_text(json.dumps(report,indent=2))
    if 'field' in data:
        images=sorted(directory.glob('*.png'))
        html='<!doctype html><html><meta charset="utf-8"><title>Aetron private field comparison</title><style>body{font:16px system-ui;margin:24px;background:#101824;color:#eff6ff}img{width:100%;background:#fff}section{margin:32px 0}a{color:#8ac8ff}table{border-collapse:collapse}td,th{padding:8px 12px;border-bottom:1px solid #526070}</style><h1>Aetron Route Rendering V2</h1><p>Private, translated geometry from the actual filtered route. No basemap or surveyed reference. Gray: measurement, blue: display, amber: inferred gaps.</p>'
        html+='<table><tr><th>Method</th><th>Max deviation (m)</th><th>Mean (m)</th><th>Vertices</th><th>Hard corners</th></tr>'
        for name,value in report['field']['methods'].items():
            html+=f'<tr><td>{name}</td><td>{value["max_m"]}</td><td>{value["mean_m"]}</td><td>{value["vertices"]}</td><td>{value["hard_corners_exact"]}/{value["hard_corners_total"]}</td></tr>'
        html+='</table>'
        for image in images:html+=f'<section><h2>{image.stem.replace("_"," ").title()}</h2><a href="{image.name}"><img src="{image.name}"></a></section>'
        (directory/'index.html').write_text(html+'</html>')

if __name__=='__main__':main()
