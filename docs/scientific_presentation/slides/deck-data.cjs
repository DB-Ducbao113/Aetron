'use strict';
const fs = require('node:fs');
const { resolve, basename } = require('node:path');

const evidence = resolve(__dirname, '../evidence');
const load = (name) => JSON.parse(fs.readFileSync(resolve(evidence, name + '.json'), 'utf8'));
const shortMethods = new Map(Object.entries({
  'Raw GPS chords':'Raw GPS chords', 'Aetron recorded distance':'Recorded distance',
  'Dart Oak core vs Python author':'Core vs author',
  'Xu published Table 5':'Published Xu', 'Independent offline reconstruction':'Offline Y′',
  'Shipping Aetron Xu':'Shipping Xu', 'Historical count window':'Count window',
  'Height-ratio baseline':'Height ratio', 'Adaptive height–frequency':'Adaptive',
  'Aetron iOS profile':'AETRON', 'Aetron iOS-profile':'AETRON', 'CAP-ALSTM comparator':'CAP-ALSTM', 'Frozen runtime':'Runtime',
  'PDR inherited heading':'Inherited heading', 'PDR gyro heading':'Gyro PDR',
}));

const compact = (s, length = 112) => {
  const str = String(s ?? '');
  if (str.length <= length) return str;
  const words = str.slice(0, length + 1).split(' ');
  words.pop();
  return (words.join(' ') || str.slice(0, length - 1)) + '…';
};
const count = (val, places = 0) => Number(val).toLocaleString('en-US', {maximumFractionDigits:places, minimumFractionDigits:places});
const display = (entry) => {
  if (entry.value === null) return 'Unavailable';
  if (entry.value !== 0 && Math.abs(entry.value) < 1e-6) return entry.value.toExponential().replace('e-', 'e−');
  const places = entry.display_decimals ?? (Number.isInteger(entry.value) ? 0 : (Math.abs(entry.value) < 100 ? 2 : 1));
  if (entry.denominator != null && ['fraction', 'checks', 'trials', 'records', 'bouts', 'routes', 'vectors', 'epochs'].includes(entry.unit)) {
    return count(entry.value, places) + '/' + count(entry.denominator);
  }
  if (entry.denominator != null && Number.isInteger(entry.value) && !['s','m','ms','%','steps/min','cm','spm','steps'].includes(entry.unit)) {
    return count(entry.value, places) + '/' + count(entry.denominator);
  }
  return count(entry.value, places) + (entry.unit === '%' ? '%' : '');
};
const authority = 'https://github.com/DB-Ducbao113/Aetron/blob/ca18f524b72b4911fe390758a5cc2c425835e168/docs/research/RESEARCH_EXECUTION_STATUS.md';
const evidenceHead = 'https://github.com/DB-Ducbao113/Aetron/blob/60e6380a7ca27fd06857a25ac98cf62e42281c21/docs/research/';
const protocol = evidenceHead + 'P8_IPHONE_FUNCTIONAL_PROTOCOL_20261201.md';
const freeze = 'https://github.com/DB-Ducbao113/Aetron/blob/5cfbbacbc699a59643e5cb94f261e9e337f2b613/docs/research/P7_FINAL_INDEPENDENT_VERIFICATION_20261201.md';

const abbreviate = (citation) => {
  const author = citation.authors.replace(/[{}]/g, '').split(/ and | & |;/)[0].split(',')[0];
  return compact(author, 19) + (citation.year ? ' ' + citation.year : '');
};

function build() {
  const registry = load('benchmark-registry');
  const citations = new Map(load('citation-registry').map((entry) => [entry.key,entry]));
  const implementations = load('implementation-registry');
  const wpData = load('work-packages');
  const repro = load('reproduction-registry');
  const entries = new Map(registry.entries.map((entry) => [entry.id,entry]));
  const chartMap = new Map(registry.charts.map((chart) => [chart.id,chart]));
  const byWp = (wp) => wpData.find((item) => item.id === wp);
  const implementationIds = {
    'WP-01':'I01-location', 'WP-02':'I02-record', 'WP-03':'I03-nis',
    'WP-04':'I04-heading', 'WP-05':'I05-distance', 'WP-06':'I06-spline',
    'WP-07':'I07-oak', 'WP-08':'I08-xu', 'WP-09':'I09-gate',
    'WP-10':'I10-cadence', 'WP-11':'I11-walking', 'WP-12':'I12-ticker',
    'WP-13':'I13-advice', 'WP-14':'I14-fallback', 'WP-15':'I15-metric',
    'WP-16':'I16-worker',
  };
  const getImplementation = (wp) => implementations.find((item) => item.id === implementationIds[wp]);
  const getRef = (key) => citations.get(key);
  const notes = fs.readFileSync(resolve(__dirname, 'speaker-notes.md'),'utf8').split(/^## /m).slice(1,31)
    .map((item) => item.split('\n').slice(1).join('\n').trim().replace(/\*\*/g, '').replace(/`/g,''));
  const aliases = {
    'running-stationary':'Stationary trace (false steps)',
    'running-nuisance':'ShakeUnlock (false steps/min)',
    'running-retention':'Constrained Running (MAE, steps)',
    'running-nuisance-positive':'ShakeUnlock positives',
  };
  function preparePanel(panel) {
    const chart = chartMap.get(panel.chart);
    if (!chart) throw new Error('Unregistered chart ' + panel.chart);
    const groups = chart.groups.slice(0,panel.limit || chart.groups.length).map((group) => ({
      label: group.label,
      entries: (panel.fixedAlpha ? [
        group.entries[0],
        group.entries[0].replace(/-raw-/, '-fixed-alpha-'),
        group.entries[1],
      ] : group.entries).map((id) => {
        const entry = entries.get(id);
        if (!entry) throw new Error('Unregistered data ' + id);
        return {...entry, display:display(entry), name:shortMethods.get(entry.method)||entry.method};
      }).filter((entry) => {
        const scoped = (entry.name + ' ' + entry.id).toLowerCase();
        return (!panel.choose || panel.choose.some((token) => scoped.includes(token))) && !(panel.hide || []).some((token) => scoped.includes(token));
      }),
    })).filter((group) => group.entries.length);
    if (!groups.length) throw new Error('No selected data for chart ' + panel.chart);
    return {...chart, ...panel, groups};
  }
  function sourceLinks(slide) {
    const seen = new Set();
    const list = [];
    const add = (label,url) => {
      if (url && !seen.has(url)) { seen.add(url); list.push({label,url}); }
    };
    for (const key of slide.refs || []) {
      const c = getRef(key);
      if (!c) throw new Error('Unknown citation ' + key);
      const doiVisible = ['piche2016online','xu2022step'].includes(key);
      add('[' + String(c.number).padStart(2,'0') + '] ' + abbreviate(c) + (doiVisible ? ' · DOI ' + c.doi : ''), c.doi ? 'https://doi.org/' + c.doi : c.url);
    }
    for (const link of slide.links || []) {
      const impl = link.id ? implementations.find((i) => i.id === link.id) : getImplementation(link.wp);
      if (!impl) throw new Error('Unregistered implementation ' + link.wp);
      if (link.text.endsWith(' evidence')) {
        add(link.wp + ' · ' + link.text,byWp(link.wp).evidence_url);
      } else {
        add(link.wp + ' · ' + link.text,impl.url);
      }
    }
    for (const p of (slide.panels || []).concat(slide.metricSources || [])) {
      const entry = p.groups[0].entries[0];
      add('WP-' + entry.work_package.replace(/^WP-/, '') + ' · Evidence',entry.evidence_url);
    }
    if (slide.cover || slide.section === 'Scientific findings' || slide.section === 'Research conclusions') add('Supervisor verdict', authority);
    if (slide.section === 'Methodology') add('P0 tolerances',evidenceHead + 'P0_ACCEPTANCE_TOLERANCES_20261201.md');
    if (slide.section === 'Appendix I · Device') add('P8 field protocol',protocol);
    if (!list.length) add('Accepted research evidence',freeze);
    return list;
  }
  const wpSheet = (wp) => {
    const found = byWp(wp);
    if (!found) throw new Error('Unknown work package ' + wp);
    return found;
  };
  const inlineNumbers = (text) => text.replace(/\{\{([\w-]+)\}\}/g, (_, id) => {
    const item = entries.get(id);
    if (!item) throw new Error('Unknown value token ' + id);
    return display(item);
  });
  const draft = require('./deck-content.cjs');
  return draft.map((initial, index) => {
    const slide = {...initial,index:index+1,note:notes[index]};
    if (!slide.note) throw new Error('Missing Vietnamese note, slide ' + (index+1));
    if (slide.panels?.some((p)=>p.mode==='nuisance')) {
      slide.panels = [preparePanel({heading:aliases['running-stationary'],chart:'running-stationary',mode:'table'}), preparePanel({heading:aliases['running-nuisance'],chart:'running-nuisance',mode:'paired',scale:75,meta:'29 participants · 290 trials per posture'})];
    } else {
      slide.panels = (slide.panels || []).map(preparePanel);
    }
    if (slide.metricTable) {
      const {heading, charts, labels} = slide.metricTable;
      slide.metricSources = charts.map((chart)=>preparePanel({chart,mode:'table'}));
      const headers = ['Measure', ...slide.metricSources[0].groups[0].entries.map((e)=>e.name)];
      slide.tables = [{heading, headers, widths:[.42,...headers.slice(1).map(()=>.58/(headers.length-1))],rows:slide.metricSources.map((p,i)=>[
        labels[i], ...p.groups[0].entries.map((e)=>({text:e.display,url:e.evidence_url})),
      ])}];
    }
    if (slide.physicalRows) {
      const reserved = [
        ['F01','Stand still'],['F02','Shake while stationary'],['F03','100 manually counted steps'],['F04','Known-length route'],
        ['F05','Change Walking speed'],['F06','Walk, stop and resume'],['F07','Shake then walk'],['F10','Outdoor → indoor → outdoor'],
        ['F08','Running · known segment'],['F11','Running · weak GNSS'],['F12','Running · screen lock'],
        ['F09','Cycling · known-length route'],['F13','Cycling · offline/reconnect'],['F14','Cycling · continuous ride'],
      ];
      const physicalTable = (heading, selection) => ({
        heading,headers:['ID','Observation','Status'],widths:[.12,.60,.28],
        rows:selection.map(([id,scenario])=>{
          const item = entries.get('p8-physical-' + id.toLowerCase());
          if (!item || item.value !== null || item.runtime_status !== 'NOT TESTED') throw new Error('Unexpected physical result '+id);
          return [{text:id,url:protocol},scenario,item.runtime_status];
        }),
      });
      slide.tables = [
        physicalTable('R01 Walking',reserved.slice(0,8)),physicalTable('R02 Running / R03 Cycling',reserved.slice(8)),
      ];
    }
    if (slide.wpRange) {
      slide.tables = [{
        heading:'', headers:['Work package','Decision','Claim boundary'],
        widths:[.25,.19,.56],
        rows:Array.from({length:8},(_,n)=>{
          const wp = 'WP-' + String(slide.wpRange[0]+n).padStart(2,'0');
          const match = wpSheet(wp);
          return [{text:wp + ' · ' + compact(match.title,29),url:match.evidence_url},match.decision,compact(match.reason,99)];
        }),
      }];
    }
    if (slide.implementationRows) {
      slide.tables = [{heading:'', headers:['WP','Frozen file','Function / symbol · lines'],widths:[.095,.51,.395],rows:slide.implementationRows.map((wp)=>{
        const impl = getImplementation(wp);
        return [wp,{text:basename(impl.path),url:impl.url},compact(impl.symbol + ' · ' + impl.start + '–' + impl.end,63)];
      })}];
    }
    if (slide.reproductionRows) {
      const detail = [];
      slide.tables = [{heading:'',headers:['WP','Historical run or command','Prerequisite / execution boundary'],widths:[.1,.54,.36],rows:slide.reproductionRows.map((wp)=>{
        const item = repro.find((r)=>r.wp===wp || r.work_package===wp);
        if (!item) throw new Error('No reproduction entry for '+wp);
        detail.push(wp + ': ' + item.id + '\nPin: ' + item.commit + '\nCommand: ' + item.command + '\nĐiều kiện: ' + item.prerequisites + '\nKết quả lịch sử: ' + item.expected + '\n' + item.evidence_url);
        return [wp,{text:compact(item.command || item.title || item.id,110),url:item.url||item.evidence_url||wpSheet(wp).evidence_url},compact(item.prerequisites || item.note || item.limitations || 'Verify the pinned fixture and protocol before execution.',86)];
      })}];
      slide.note += '\n\nLệnh đối chiếu đầy đủ từ registry:\n\n' + detail.join('\n\n');
    }
    if (slide.citationList) {
      slide.bibliography = slide.citationList.map((key)=>{
        const c = getRef(key);
        if (!c) throw new Error('No bibliographic entry for '+key);
        return {title:'['+String(c.number).padStart(2,'0')+'] '+compact(c.title,112), meta:abbreviate(c) + ' · ' + compact(c.venue,48) + (c.doi ? ' · DOI ' + c.doi : ''), locator:compact(c.locator,125),url:c.doi?'https://doi.org/'+c.doi:c.url};
      });
    }
    if (slide.registryMath) {
      slide.math = slide.registryMath.map((wp)=>({label:wp,formula:compact(wpSheet(wp).formula,150),url:wpSheet(wp).evidence_url}));
    }
    slide.sub = inlineNumbers(slide.sub);
    slide.points = (slide.points || []).map((p)=>({...p,body:inlineNumbers(p.body)}));
    slide.linksResolved = sourceLinks(slide);
    return slide;
  });
}
module.exports = {build,display,compact};
