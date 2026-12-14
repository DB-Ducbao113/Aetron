'use strict';

const deck = document.querySelector('#deck');
const frames = [...deck.querySelectorAll('.slide')];
const previous = document.querySelector('#prev');
const next = document.querySelector('#next');
const select = document.querySelector('#jump');
const indicator = document.querySelector('#indicator');
const notes = JSON.parse(document.querySelector('#speaker-data').textContent);
const dialog = document.querySelector('#notesDialog');
const notesOpen = document.querySelector('#notesBtn');
const zoom = document.querySelector('#zoom');
let actualSize = false;
let current = 1;

function setScale() {
  const display = actualSize ? 1 : Math.min((innerWidth - 24) / 1280, Math.max(0.28,(innerHeight - 115) / 720), 1);
  deck.style.width = 1280 * display + 'px';
  deck.style.height = 720 * display + 'px';
  frames.forEach((frame)=>{frame.style.transform = 'scale('+display+')';});
}

function show(value, update, focus) {
  current = Math.min(frames.length, Math.max(1, value));
  frames.forEach((frame, index)=>{frame.hidden = current !== index+1;});
  previous.disabled = current === 1;
  next.disabled = current === frames.length;
  select.value = String(current);
  indicator.textContent = current + ' / ' + frames.length;
  document.querySelector('#notesBody').textContent = notes[current-1];
  if (update) history.replaceState(null,'','#slide-'+current);
  if (focus) frames[current-1].focus({preventScroll:true});
}
const openFromHash = () => show(Number(location.hash.match(/^#slide-(\d+)$/)?.[1] || 1),false,false);
previous.addEventListener('click',()=>show(current-1,true,false));
next.addEventListener('click',()=>show(current+1,true,false));
select.addEventListener('change',()=>show(Number(select.value),true,false));
notesOpen.addEventListener('click',()=>dialog.showModal());
zoom.addEventListener('click',()=>{
  actualSize = !actualSize;
  zoom.setAttribute('aria-pressed', String(actualSize));
  zoom.textContent = actualSize ? 'Fit to screen' : 'Actual size';
  setScale();
  if (!actualSize) window.scrollTo(0,window.scrollY);
});

document.querySelector('#closeNotes').addEventListener('click',()=>dialog.close());
dialog.addEventListener('close',()=>notesOpen.focus());
window.addEventListener('hashchange',openFromHash);
window.addEventListener('resize',setScale);
window.addEventListener('keydown',(event)=>{
  if (dialog.open || event.altKey || event.ctrlKey || event.metaKey || /^(SELECT|INPUT|BUTTON|A)$/.test(event.target.tagName)) return;
  const relative = {'ArrowLeft':-1,'PageUp':-1,'ArrowRight':1,'PageDown':1,' ':1};
  if (event.key in relative || event.key==='Home' || event.key==='End') {
    event.preventDefault();
    show(event.key==='Home' ? 1 : event.key==='End' ? frames.length : current+relative[event.key],true,true);
  }
});
openFromHash();
setScale();
