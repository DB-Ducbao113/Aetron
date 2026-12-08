'use strict';

const {tableData} = require('./deck-html.cjs');
const {compact} = require('./deck-data.cjs');

const color = {
  navy:'1B365D', teal:'087C79', amber:'8F5318', body:'273B50', muted:'43556B',
  border:'D0DAE4', pale:'EDF3F8', light:'F4F7FA', white:'FFFFFF',
};
const palette = [color.navy,color.teal,color.amber,'4A5E77','526F46'];
const width = 13.333333;
const left = 0.52;
const bodyWidth = width - 2*left;
const font = 'Arial';
const asText = (v) => typeof v === 'object' ? v.text : String(v);
const link = (url) => url ? {url} : undefined;

function buildPowerPoint(PptxGenJS, data, logo) {
  const pptx = new PptxGenJS();
  const rect = pptx.ShapeType.rect;
  const line = pptx.ShapeType.line;
  pptx.layout = 'LAYOUT_WIDE';
  pptx.author = 'Nguyen Duc Bao';
  pptx.subject = 'AETRON scientific methodology, algorithm selection and benchmark evaluation';
  pptx.title = 'AETRON — Scientific Methodology, Algorithm Selection & Benchmark Evaluation';
  pptx.company = 'International University — VNU-HCM';
  pptx.lang = 'en-US';
  pptx.theme = {headFontFace:font,bodyFontFace:font,lang:'en-US'};

  const txt = (slide, value, x,y,w,h, opts = {}) => slide.addText(String(value ?? ''), {
    x,y,w,h, fontFace:font, fontSize:17,margin:0,breakLine:false,color:color.body,
    valign:'mid', ...opts,
  });
  const rectangle = (slide,x,y,w,h,fill,stroke=fill) => slide.addShape(rect,{
    x,y,w,h,fill:{color:fill},line:{color:stroke,width:0.75},
  });
  const rule = (slide,x,y,w,stroke=color.border,dashType='solid') => slide.addShape(line,{x,y,w,h:0,line:{color:stroke,width:0.8,dashType}});

  function renderTable(slide, t, x,y,w) {
    const heading = !!t.heading;
    if (heading) txt(slide,t.heading,x,y,w,.34,{bold:true,color:color.navy,fontSize:17});
    const top = y + (heading ? .40 : 0);
    const dense = t.rows.length > 7;
    const rowSize = t.rows.length > 8 ? .34 : dense ? .33 : .49;
    const headSize = .35;
    rectangle(slide,x,top,w,headSize,'EAF0F5');
    let dx = x;
    for (let i=0; i<t.headers.length; i++) {
      const cellW = w*t.widths[i];
      txt(slide,t.headers[i],dx+.07,top+.015,cellW-.14,headSize-.03,{fontSize:dense?11:13,bold:true,color:color.navy});
      dx += cellW;
    }
    t.rows.forEach((row,index)=>{
      const rowTop=top+headSize+index*rowSize;
      let offset=x;
      row.forEach((text,i)=>{
        const cellW=w*t.widths[i];
        txt(slide,asText(text),offset+.07,rowTop+.014,cellW-.14,rowSize-.028,{
          fontSize:dense?10.5:13,color:text?.url ? color.navy:color.body,hyperlink:link(text?.url),
        });
        offset+=cellW;
      });
      rule(slide,x,rowTop+rowSize,w);
    });
    return top+headSize+t.rows.length*rowSize;
  }

  function renderStat(slide,p,x,y,w) {
    txt(slide,p.heading,x,y,w,.35,{bold:true,color:color.navy,fontSize:18});
    const limit = p.statsLimit || (p.chart==='walking-count-parity' ? 2 : p.chart==='p6-regressions' ? 5 : 4);
    const stat = p.groups.flatMap((g)=>g.entries.map((e)=>({entry:e,label:g.entries.length===1?g.label:e.name}))).slice(0,limit);
    const col=(w-.18)/2;
    stat.forEach(({entry,label},i)=>{
      const sx=x+(i%2)*(col+.18);
      const sy=y+.45+Math.floor(i/2)*.73;
      rule(slide,sx,sy,col);
      txt(slide,compact(label,37),sx,sy+.055,col,.18,{fontSize:11.8,color:color.muted});
      txt(slide,entry.display,sx,sy+.28,col,.34,{fontSize:24,color:color.teal,bold:true,hyperlink:link(entry.evidence_url)});
    });
    return y+.45+Math.ceil(stat.length/2)*.73;
  }

  function renderBars(slide,p,x,y,w) {
    txt(slide,p.heading,x,y,w,.35,{bold:true,color:color.navy,fontSize:17});
    const items=p.groups.flatMap((g)=>g.entries);
    const names=[...new Set(items.map((e)=>e.name))];
    const scale=p.scale || Math.max(...items.map((e)=>e.value || 0));
    const lead=w>7 ? 1.90 : 1.53;
    const tail=.83;
    const track=w-lead-tail-.15;
    let cursor=y+.43;
    for (const g of p.groups) {
      if(p.groups.length>1) {
        txt(slide,g.label,x,cursor,w,.22,{fontSize:11.5,bold:true,color:color.navy});
        cursor+=.24;
      }
      for (const e of g.entries) {
        const common={fontSize:11.2,color:color.navy};
        const value=e.value || 0;
        txt(slide,compact(e.name,26),x,cursor,lead-.06,.24,common);
        rectangle(slide,x+lead,cursor+.08,track,.095,'EDF2F5');
        if(value) rectangle(slide,x+lead,cursor+.08,track*value/scale,.095,palette[names.indexOf(e.name)]);
        txt(slide,e.display,x+lead+track+.08,cursor,tail-.10,.24,{
          ...common,align:'right',hyperlink:link(e.evidence_url),
        });
        cursor+=.265;
      }
      if(p.groups.length>1) cursor+=.07;
    }
    return cursor+.03;
  }

  function drawPanel(slide,p,x,y,w) {
    let end;
    if (p.mode==='table' || p.mode==='fixture') end=renderTable(slide,tableData(p),x,y,w);
    else if (p.mode==='stats') end=renderStat(slide,p,x,y,w);
    else end=renderBars(slide,p,x,y,w);
    txt(slide,compact(p.meta||p.support,126),x,end+.05,w,.36,{fontSize:10.5,color:color.muted,valign:'top'});
    return end+.42;
  }

  function footer(slide,s) {
    if (s.takeaway) {
      rectangle(slide,left,6.45,bodyWidth,.42,color.pale);
      rectangle(slide,left,6.45,.035,.42,color.teal);
      txt(slide,s.takeaway,left+.12,6.46,bodyWidth-.24,.40,{fontSize:13,bold:true,color:color.navy});
    }
    rule(slide,left,6.98,bodyWidth);
    const clips=s.linksResolved.map((source)=>({
      text:source.label,options:{hyperlink:link(source.url),color:color.navy},
    }));
    const runs=clips.flatMap((v,i)=>i?[{text:'   ·   ',options:{color:color.muted}},v]:[v]);
    slide.addText(runs,{x:left,y:7.005,w:bodyWidth,h:.24,fontFace:font,fontSize:9.6,margin:0,valign:'mid',color:color.navy});
  }

  for (const s of data) {
    const slide = pptx.addSlide();
    slide.background = {color:color.white};
    rectangle(slide,0,0,width,s.cover?.15:.11,color.navy);
    txt(slide,s.section,left,.39,10,.32,{fontSize:15,bold:true,color:color.teal});
    if (!s.cover) txt(slide,String(s.index).padStart(2,'0')+' / '+data.length,11.58,.40,1.16,.28,{fontSize:11,align:'right',color:color.muted});
    if (s.cover) {
      slide.addImage({data:logo,x:11.32,y:1.03,w:1.1,h:1.05,altText:'International University logo'});
      txt(slide,s.heading,left,1.51,10,.85,{fontSize:57,bold:true,color:color.navy});
      txt(slide,s.sub,left,2.44,11.30,.40,{fontSize:25,bold:true,color:color.navy});
      s.identity.forEach((info,i)=>txt(slide,info,left,3.45+i*.38,11,.32,{fontSize:i===0?19:15,bold:i===0}));
    } else {
      txt(slide,s.heading,left,.80,bodyWidth,.68,{fontSize:s.heading.length>66?23.3:s.heading.length>54?25.2:29,bold:true,color:color.navy});
      txt(slide,s.sub,left,1.54,bodyWidth,.34,{fontSize:15.5,color:color.muted});
      let end=2.06;
      if (s.flow) {
        const gap=.22;
        const block=(bodyWidth-gap*(s.flow.length-1))/s.flow.length;
        s.flow.forEach((item,i)=>{
          const x=left+i*(block+gap);
          rectangle(slide,x,end,block,.76,'F1F5F8','A1B1C3');
          txt(slide,item,x+.055,end+.05,block-.11,.66,{fontSize:14,bold:true,color:color.navy,align:'center'});
          if(i>0) txt(slide,'→',x-gap,end+.17,gap,.38,{fontSize:12,align:'center',color:color.navy});
        });
        if (s.branch) {
          const branchX=left+s.branch.from*(block+gap);
          txt(slide,'↓',branchX+(block-.25)/2,end+.76,.25,.21,{fontSize:13,align:'center',color:color.navy});
          rectangle(slide,branchX,end+.985,block,.38,'F1F5F8','A1B1C3');
          txt(slide,s.branch.label,branchX+.03,end+1.00,block-.06,.34,{fontSize:12,bold:true,color:color.navy,align:'center'});
        }
        end+=s.branch?1.58:.98;
      }

      const bodyItems=(s.tables||[]).map((table)=>({table})).concat(s.panels.map((panel)=>({panel})));
      if (bodyItems.length) {
        const cols=bodyItems.length;
        const gap=.27;
        const panWidth=cols===1?(s.panels.length?9.15:bodyWidth):(bodyWidth-gap)/cols;
        end=Math.max(...bodyItems.map((item,i)=>{
          const x=left+i*(panWidth+gap);
          return item.table ? renderTable(slide,item.table,x,end,panWidth) : drawPanel(slide,item.panel,x,end,panWidth);
        }));
      }
      if (s.points.length) {
        const cols=s.points.length;
        const gap=.23;
        const block=(bodyWidth-gap*(cols-1))/cols;
        const top=Math.min(end+.18,bodyItems.length?5.67:4.8);
        const large=!bodyItems.length && !s.flow;
        for (const [i,p] of s.points.entries()) {
          const x=left+i*(block+gap);
          const stroke = ['warn','defer'].includes(p.tone)?color.amber:(p.tone==='advice'?color.teal:color.border);
          rule(slide,x,top,block,stroke,p.tone==='defer'?'dot':(p.tone==='advice'||p.tone==='experiment'?'dash':'solid'));
          txt(slide,p.heading,x,top+.08,block,.18,{fontSize:large?17:13.5,bold:true,color:color.navy});
          const noteH=large ? .88 : .51;
          txt(slide,p.body,x,top+.31,block,noteH,{fontSize:large?17:12.6,valign:'top'});
        }
        end=top+(large?1.30:.86);
      }
      if(s.math?.length) {
        s.math.forEach((m,i)=>txt(slide,m.label+' · '+m.formula,left,end+.05+i*.36,bodyWidth,.34,{fontSize:13,hyperlink:link(m.url)}));
      }
      if(s.bibliography) {
        const rows=Math.ceil(s.bibliography.length/2),col=(bodyWidth-.30)/2;
        s.bibliography.forEach((r,i)=>{
          const x=left+Math.floor(i/rows)*(col+.30), y=2.03+(i%rows)*.86;
          rule(slide,x,y,col);
          txt(slide,r.title,x,y+.04,col,.30,{fontSize:12.8,bold:true,color:color.navy,hyperlink:link(r.url)});
          txt(slide,r.meta,x,y+.38,col,.17,{fontSize:9.5,color:color.body});
          txt(slide,r.locator,x,y+.57,col,.24,{fontSize:9.2,color:color.muted,valign:'top'});
        });
      }
    }
    footer(slide,s);
    slide.addNotes(s.note+'\n\nNguồn đối chiếu:\n'+s.linksResolved.map(({label,url})=>label+' — '+url).join('\n'));
  }
  return pptx;
}

module.exports = {buildPowerPoint};
