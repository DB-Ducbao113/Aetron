'use strict';

const fs = require('node:fs');
const {resolve} = require('node:path');
const {compact} = require('./deck-data.cjs');
const h = (s) => String(s ?? '').replace(/[&<>"]/g, (c) => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
const linked = (cell) => typeof cell === 'object' ? (cell.url ? '<a href="'+h(cell.url)+'">'+h(cell.text)+'</a>' : h(cell.text)) : h(cell);
const integrity = (p) => compact(p.meta || p.support, 135);

function tableHtml(t) {
  const cls = t.rows.length > 8 ? ' compact micro' : (t.rows.length > 4 ? ' compact' : '');
  return '<div class="panel">' + (t.heading ? '<h2>'+h(t.heading)+'</h2>' : '') + '<table class="'+cls+'"><colgroup>' +
    t.widths.map((width)=>'<col style="width:'+100*width+'%">').join('') + '</colgroup><thead><tr>' + t.headers.map((label)=>'<th scope="col">'+h(label)+'</th>').join('') +
    '</tr></thead><tbody>'+t.rows.map((row)=>'<tr>'+row.map((value)=>'<td>'+linked(value)+'</td>').join('')+'</tr>').join('')+'</tbody></table></div>';
}
function tableData(p) {
  const names = [...new Set(p.groups.flatMap((g)=>g.entries.map((e)=>e.name)))];
  if (p.mode === 'fixture') {
    return {heading:p.heading,headers:['Check','Original','Adapted'],widths:[.58,.21,.21],rows:p.groups.map((g)=>[g.label,...g.entries.map((e)=>({text:e.display,url:e.evidence_url}))])};
  }
  if (p.groups.length === 1 || names.length > 4 || p.groups.some((g)=>g.entries.length <= 1)) {
    const rows = p.groups.flatMap((g)=>g.entries.map((e)=>[p.groups.length===1 ? e.name : g.label, {text:e.display,url:e.evidence_url}]));
    return {heading:p.heading,headers:['Comparator / measure',p.unit || 'Value'],widths:[.77,.23],rows};
  }
  return {heading:p.heading,headers:['Measure',...names],widths:[.34,...names.map(()=>.66/names.length)],rows:p.groups.map((g)=>[g.label,...names.map((n)=>{
    const e = g.entries.find((item)=>item.name===n);
    return e ? {text:e.display,url:e.evidence_url} : '—';
  })])};
}
function panelHtml(p) {
  if (p.mode === 'table' || p.mode === 'fixture') return '<div>'+tableHtml(tableData(p))+'<p class="panel source" style="font-size:14px;color:#43556b">'+h(integrity(p))+'</p></div>';
  const pLimit = p.statsLimit || (p.chart === 'walking-count-parity' ? 2 : p.chart === 'p6-regressions' ? 5 : 4);
  if (p.mode === 'stats') {
    const values = p.groups.flatMap((g)=>g.entries.map((e)=>({e,label:g.entries.length===1?g.label:e.name}))).slice(0,pLimit);
    return '<div class="panel"><h2>'+h(p.heading)+'</h2><dl class="stats">'+values.map(({e,label})=>
      '<div><dt>'+h(compact(label,36))+'</dt><dd><a href="'+h(e.evidence_url)+'">'+h(e.display)+'</a></dd></div>').join('')+'</dl><p class="source">'+h(integrity(p))+'</p></div>';
  }
  const names = [...new Set(p.groups.flatMap((g)=>g.entries.map((e)=>e.name)))];
  const max = p.scale || Math.max(...p.groups.flatMap((g)=>g.entries.map((e)=>e.value||0)));
  const row = (e) => '<li class="barrow"><span>'+h(compact(e.name,24))+'</span><span class="track" aria-hidden="true"><span class="measure s'+names.indexOf(e.name)+'" style="width:'+100*(e.value||0)/max+'%"></span></span><a class="barnumber" href="'+h(e.evidence_url)+'">'+h(e.display)+'</a></li>';
  return '<div class="panel"><h2>'+h(p.heading)+'</h2>' + p.groups.map((g)=> (p.groups.length > 1 ? '<p class="group-title">'+h(g.label)+'</p>' : '')+
    '<ul class="bars">'+g.entries.map(row).join('')+'</ul>').join('') + '<p class="source">'+h(integrity(p))+'</p></div>';
}

function buildHtml(slides, logo) {
  const styles = fs.readFileSync(resolve(__dirname,'deck-style.css'), 'utf8');
  function render(s) {
    const panels = (s.tables || []).map(tableHtml).concat(s.panels.map(panelHtml));
    return '<article class="slide'+(s.cover?' cover':'')+'" id="slide-'+s.index+'" tabindex="-1" aria-labelledby="title-'+s.index+'"'+(s.index>1?' hidden':'')+'>'+
      '<div class="topline"><span class="section">'+h(s.section)+'</span>'+(s.cover?'':'<span class="index">'+String(s.index).padStart(2,'0')+' / '+slides.length+'</span>')+'</div>'+
      '<h1 id="title-'+s.index+'">'+h(s.heading)+'</h1><p class="subtitle">'+h(s.sub)+'</p>'+
      (s.cover ? '<img class="logo" alt="International University logo" src="'+logo+'">' : '')+
      '<div class="content">'+(s.identity?'<ul class="identity">'+s.identity.map((info)=>'<li>'+h(info)+'</li>').join('')+'</ul>':'')+
      (s.flow?'<ol class="flow'+(s.branch?' branched':'')+'">'+s.flow.map((f,i)=>'<li>'+h(f)+(s.branch?.from===i?'<span class="branch">'+h(s.branch.label)+'</span>':'')+'</li>').join('')+'</ol>':'')+
      (panels.length?'<div class="grid'+(panels.length===1?' solo'+(s.panels.length?' narrow':''):'')+(s.section==='Outage research · WP-14'?' split':'')+'">'+panels.join('')+'</div>':'')+
      (s.points.length?'<dl class="points point-count-'+s.points.length+(panels.length||s.flow?'':' large')+'">'+s.points.map((x)=>'<div class="'+h(x.tone)+'"><dt>'+h(x.heading)+'</dt><dd>'+h(x.body)+'</dd></div>').join('')+'</dl>':'')+
      (s.math?.length? '<ul>'+s.math.map((m)=>'<li><a href="'+h(m.url)+'">'+h(m.label)+'</a> '+h(m.formula)+'</li>').join('')+'</ul>':'')+
      (s.bibliography? '<ul class="bibliography">'+s.bibliography.map((b)=>'<li><h2><a href="'+h(b.url)+'">'+h(b.title)+'</a></h2><p>'+h(b.meta)+'</p><p>'+h(b.locator)+'</p></li>').join('')+'</ul>':'')+
      '</div>'+(s.takeaway?'<p class="takeaway">'+h(s.takeaway)+'</p>':'')+
      '<footer class="sources" aria-label="Sources">'+s.linksResolved.map((x)=>'<a href="'+h(x.url)+'">'+h(x.label)+'</a>').join('')+'</footer></article>';
  }
  const code = fs.readFileSync(resolve(__dirname,'deck-interaction.js'), 'utf8');
  const notes = JSON.stringify(slides.map((s)=>s.note)).replace(/</g, '\\u003C');
  return '<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">'+
    '<title>AETRON — Scientific Methodology, Algorithm Selection &amp; Benchmark Evaluation</title><style>'+styles+'</style><noscript><style>.slide[hidden]{display:flex}.deck{width:max-content}.slide{margin-bottom:12px}</style></noscript></head>'+
    '<body><main class="deck" id="deck">'+slides.map(render).join('')+'</main>'+
    '<nav class="controls" aria-label="Slide controls"><button type="button" id="prev" aria-label="Previous slide">← Previous</button>'+
    '<label for="jump">Slide</label><select id="jump">'+slides.map((s)=>'<option value="'+s.index+'">'+String(s.index).padStart(2,'0')+' · '+h(s.heading)+'</option>').join('')+'</select>'+
    '<button type="button" id="next" aria-label="Next slide">Next →</button><button id="notesBtn" type="button" aria-haspopup="dialog">Vietnamese notes</button><button id="zoom" type="button" aria-pressed="false">Actual size</button>'+
    '<a href="presentation.pdf">PDF</a><span class="indicator" id="indicator" aria-live="polite"></span></nav>'+
    '<dialog class="notes-overlay" id="notesDialog"><button id="closeNotes" type="button">Close notes</button><h2>Ghi chú thuyết trình</h2><pre id="notesBody" lang="vi"></pre></dialog>'+
    '<script type="application/json" id="speaker-data">'+notes+'</script><script>'+code+'</script></body></html>\n';
}
module.exports = {buildHtml,tableData};
