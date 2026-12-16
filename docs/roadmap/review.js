const $ = id => document.getElementById(id);
const values = ['Love it', 'Keep', 'Discuss', 'Later', 'Reject'];
const paths = {
  home: 'M3 3h7v7H3z M14 3h7v7h-7z M3 14h7v7H3z M14 14h7v7h-7z',
  notes: 'M4 4h16v13H9l-5 4z M8 9h8M8 12h5',
  export: 'M12 3v12m-5-5 5 5 5-5M4 15v5h16v-5',
  next: 'M4 12h16m-6-6 6 6-6 6',
  back: 'M20 12H4m6-6-6 6 6 6',
  m24: 'M2 7l10-5 10 5-10 5z M2 12l10 5 10-5M2 17l10 5 10-5',
  m25: 'M5 21C4 10 9 6 21 3c-1 12-5 17-15 15M3 22 16 9M11 14l-1-4m1 4 5 1',
  'm25.1': 'M3 3v18h18M7 17v-5m5 5V7m5 10V9M5 8l7-5 6 2 3-3',
  'm25.2': 'M2 5l7-3 6 3 7-3v17l-7 3-6-3-7 3zM9 2v17m6-14v17',
  'm25.3': 'M3 6h7m4 0h7M3 12h12m4 0h2M3 18h3m4 0h11M10 4h4v4h-4zM15 10h4v4h-4zM6 16h4v4H6z',
  'm25.4': 'M4 21h16M7 21l1-10-3-3V3h3v3h3V3h2v3h3V3h3v5l-3 3 1 10M8 11h8M12 21v-5',
  m26: 'M12 2c3 9-6 8-3 12 2-1 5-2 7-8 8 9 3 16-4 16C3 22 2 13 6 9c0 3 1 3 2 3 M10 21q-2-3 3-6 3 4 1 6',
  m27: 'M9 6V4a3 3 0 0 1 6 0v2M8 6h8l3 4H5zM7 10l1 9h8l1-9M6 22h12M12 13v3',
  m28: 'M3 21h18M6 21l1-10h10l1 10M5 11V5h3v3h2V5h4v3h2V5h3v6zM11 21v-5h2v5',
  m29: 'M2 12 12 3l10 9M5 10v11h14V10M10 21v-7h4v7M16 6V4h2v4',
  m30: 'M20 16A9 9 0 0 1 8 3a10 10 0 1 0 12 13zM16 3v8m-4-4h8m0 4v3m-2-1.5h4',
  m31: 'M12 2v20M3 7l18 10M3 17 21 7M9 4l3 3 3-3M9 20l3-3 3 3M4 10l3-1-1-4M18 19l-1-4 3-1M4 14l3 1-1 4M18 5l-1 4 3 1',
  m32: 'M12 12C2-3-3 27 12 12S22 27 12 12z',
  'm32.1': 'M2 21h20M4 21v-8h16v8M4 13a8 8 0 0 1 16 0M10 21v-5h4v5M12 13l5-10M19 2h4m-2-2v4',
  m33: 'M10 4Q11 12 18 13Q11 14 10 22Q9 14 2 13Q9 12 10 4zM19 2v6m-3-3h6M18 18v4m-2-2h4',
  m34: 'M4 4h16v12H4z M8 21h8m-4-5v5M8 10h8m-3-3 3 3-3 3',
  m35: 'M2 17h20M6 21h12M6 17a6 6 0 1 1 12 0M12 2v5M2 7l3 3m17-3-3 3',
  m36: 'M5 7V5a3 3 0 0 1 6 0v2M3 7h10l-1 12H4zM8 11v4M16 12V10a2 2 0 1 1 4 0v2M15 12h6l-1 9h-4zM18 15v2',
  m37: 'M8 7a3 3 0 1 1-6 0 3 3 0 1 1 6 0M22 7a3 3 0 1 1-6 0 3 3 0 1 1 6 0M2 20v-4a3 3 0 0 1 6 0v4M16 20v-4a3 3 0 0 1 6 0v4M11 8h2m-2 4h2m-2 4h2'
};
const icon = key => `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="${paths[key]}"/></svg>`;
const esc = s => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
const badge = m => `<span class="badge" style="--accent:${m.color}">${icon(m.id)}</span>`;
const code = m => m.id.toUpperCase();
const fileMode = location.protocol === 'file:';
const key = 'little-last-light.roadmap.v1';
const all = milestones.flatMap(m => [m, ...m.ideas]);
let notes = {}, etag, dirty = false, busy = false, timer, conflict = false;
let filter = 'All', search = '';
const decided = id => notes[id]?.decision;
const touched = id => Boolean(decided(id) || notes[id]?.comment?.trim());
const total = () => all.filter(item => touched(item.id)).length;

function status(message, error = false) {
  $('status').textContent = message;
  $('status').classList.toggle('error', error);
  $('save').hidden = !error || conflict || !dirty;
}
function saved() {
  status(fileMode ? 'Browser only · Export to share' : 'Saved on this computer');
}
async function save() {
  clearTimeout(timer);
  if (busy || !dirty || conflict) return;
  busy = true;
  const body = JSON.stringify(notes);
  try {
    if (fileMode) localStorage.setItem(key, body);
    else {
      const response = await fetch('/notes', {method:'PUT', body,
        headers:{'Content-Type':'application/json', 'If-Match':etag}, keepalive:body.length < 16000});
      if (response.status === 412) {
        conflict = true;
        status('Another tab changed the file. Export your edits before reloading.', true);
        return;
      }
      if (!response.ok) throw Error();
      etag = response.headers.get('etag');
    }
    dirty = JSON.stringify(notes) !== body;
    if (!dirty) saved();
    else timer = setTimeout(save, 50);
  } catch {
    status('Unsaved edits · Export a copy', true);
  } finally { busy = false; }
}
function update(id, fields) {
  notes[id] = {...notes[id], ...fields};
  if (!notes[id].comment && !decided(id)) delete notes[id];
  dirty = true;
  if (!conflict) status('Saving…');
  clearTimeout(timer);
  if (fileMode) save();
  else timer = setTimeout(save, 250);
  counts();
}
window.addEventListener('beforeunload', event => {
  if (dirty) { save(); event.preventDefault(); event.returnValue = true; }
});
document.addEventListener('visibilitychange', () => { if (document.hidden) save(); });
$('save').onclick = save;
$('download').innerHTML = icon('export') + 'Export feedback';
$('download').onclick = () => {
  const lines = ['# Little Last Light · Roadmap feedback', ''];
  for (const m of milestones) {
    const items = [m,...m.ideas].filter(item => touched(item.id));
    if (!items.length) continue;
    lines.push('## ' + code(m) + ' · ' + m.name, '');
    for (const item of items) {
      const n = notes[item.id];
      lines.push('### ' + (item === m ? 'Whole milestone' : item.name) + ' — ' + (n.decision || 'Comment'), '', n.comment || '', '');
    }
  }
  const a = document.createElement('a');
  a.href = URL.createObjectURL(new Blob([lines.join('\n')], {type:'text/markdown'}));
  a.download = 'little-last-light-feedback.md';
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
};
const pages = {home:'Overview', notes:'My feedback', ...Object.fromEntries(milestones.map(m=>[m.id, m.name]))};
const route = () => Object.hasOwn(pages, location.hash.slice(1)) ? location.hash.slice(1) : 'home';
function navigation() {
  $('nav').innerHTML = `<a href="#home">${icon('home')}Overview</a>
    <a href="#notes">${icon('notes')}My feedback <span id="count"></span></a>
    <h2 class="label">Milestones</h2>` + milestones.map(m =>
    `<a href="#${m.id}"><small>${code(m)}</small>${m.name}<i data-mark="${m.id}"></i></a>`).join('');
  $('jump').innerHTML = Object.entries(pages).map(([id,name]) =>
    `<option value="${id}">${id.startsWith('m') ? id.toUpperCase() + ' · ' : ''}${name}</option>`).join('');
  $('jump').onchange = () => location.hash = $('jump').value;
}
function counts() {
  $('count').textContent = total();
  $('download').disabled = !total();
  for (const el of document.querySelectorAll('[data-mark]')) {
    const id = el.dataset.mark;
    el.dataset.vote = decided(id) || '';
    el.title = decided(id) || (touched(id) ? 'Commented' : '');
    el.textContent = el.title ? '●' : '';
  }
  if ($('progress')) {
    const n = milestones.filter(m => decided(m.id)).length;
    $('progress').textContent = n + ' of ' + milestones.length + ' milestones rated';
    $('bar').value = n;
  }
}
function overview() {
  return `<section class="hero">
    <div class="label">Little Last Light &nbsp; / &nbsp; Design journal</div>
    <h1>The road to 1.0 and beyond</h1>
    <p>What makes you want to play one more night? Choose what belongs in the $4.99 Steam edition and what to explore after launch.</p>
    <a class="primary" href="#m25.1">Explore M25.1 ${icon('next')}</a>
  </section>
  <div class="heading"><h2>Milestones</h2><div class="progress"><span id="progress"></span><progress id="bar" max="${milestones.length}"></progress></div></div>
  <p class="hint">Rate a whole milestone or pick individual ideas. All priorities are proposals.</p>
  <div class="grid">${milestones.map(m => `<a class="tile" href="#${m.id}">
    ${badge(m)}<div><div class="label">${code(m)} &nbsp;·&nbsp; ${m.priority}</div>
    <h3>${m.name}</h3><p>${m.pitch}</p>
    <div class="meta">${m.ideas.filter(item => item.section !== 'Previous feedback').length} ideas ${touched(m.id) ? ' · ' + (decided(m.id) || 'Commented') : ''}</div>
    </div><span class="arrow">${icon('next')}</span></a>`).join('')}</div>`;
}
function votes(item) {
  return `<div class="votes" role="group" aria-label="Rate ${item.name}">${values.map(v =>
    `<button data-vote="${v}" aria-pressed="${decided(item.id) === v}">${v}</button>`).join('')}</div>`;
}
function review(item, whole = false, compact = false) {
  const note = notes[item.id]?.comment || '';
  const expanded = !!note || (whole && !compact);
  const detail = Array.isArray(item.detail)
    ? `<ul>${item.detail.map(line => `<li>${line}</li>`).join('')}</ul>`
    : `<p>${item.detail}</p>`;
  return `<article data-id="${item.id}" class="${whole ? 'whole' : ''}">
    ${compact && !whole ? '' : `<h3>${whole ? 'Whole milestone' : item.name}</h3>`}
    ${whole ? '' : detail}
    <div class="actions">${votes(item)}<button class="comment" aria-expanded="${expanded}">${icon('notes')}${expanded ? 'Hide note' : 'Comment'}</button></div>
    <textarea aria-label="Comment on ${item.name}" rows="2" placeholder="${whole ? 'What would you keep, change or add?' : 'Write a note or a different idea…'}" ${expanded ? '' : 'hidden'}>${esc(note)}</textarea>
  </article>`;
}
function milestone(m) {
  const i = milestones.indexOf(m), next = milestones[i+1], prev = milestones[i-1];
  const compact = m.id.startsWith('m25');
  let section;
  return `<div class="intro">${badge(m)}<div class="label">${code(m)} &nbsp; / &nbsp; ${m.priority} priority</div>
    <h1>${m.name}</h1><p>${m.question}</p></div>
    <div class="trial"><strong>First playtest</strong> ${m.trial}</div>
    ${review(m,true,compact)}
    <p class="hint">${compact ? 'One vote is enough. Open any topic for examples or a separate comment.' : 'The overall vote leaves each idea open. Select a vote again to clear it.'}</p>
    ${m.ideas.map(item=>{
      if (item.section === 'Previous feedback' && !touched(item.id)) return '';
      const heading = item.section === section ? '' : `<h2 class="${compact ? 'label' : ''}">${item.section}</h2>`;
      section = item.section;
      if (compact) return heading + `<details><summary>${item.name}<i data-mark="${item.id}"></i></summary>${review(item,false,true)}</details>`;
      return heading + review(item);
    }).join('')}
    <footer><a href="#${prev?.id || 'home'}">${icon('back')}${prev?.name || 'Overview'}</a>
    <a href="#${next?.id || 'notes'}">${next?.name || 'My feedback'}${icon('next')}</a></footer>`;
}
function results() {
  let list = '';
  for (const m of milestones) {
    const matches = [m,...m.ideas].filter(item => touched(item.id) &&
      (filter === 'All' || (filter === 'Comments' ? notes[item.id].comment?.trim() : decided(item.id) === filter)) &&
      [code(m),m.name,item.name,notes[item.id].comment].join(' ').toLowerCase().includes(search.toLowerCase()));
    if (!matches.length) continue;
    list += `<h2>${code(m)} · ${m.name}</h2>` + matches.map(item =>
      `<a class="result" data-target="${item.id}" href="#${m.id}">
        <strong>${item === m ? 'Whole milestone' : item.name}</strong>
        <span data-vote="${decided(item.id)}">${decided(item.id) || 'Comment'}</span>
        <p>${esc(notes[item.id].comment || '')}</p></a>`).join('');
  }
  $('results').innerHTML = list || (total() ? '<p>No matching feedback.</p>' :
    '<p>Nothing reviewed yet. <a href="#home">Choose a milestone</a> to get started.</p>');
}
function feedback() {
  return `<h1>My feedback</h1><p>${fileMode ?
    'Saved in this browser only. Export feedback and share the Markdown file in chat.' :
    'Notes are saved to docs/roadmap/feedback.local.json on this computer. Ask me in chat to read the file when you’re ready.'}
    Select any entry to edit it. Export includes all feedback.</p>
    <div class="filters"><input type="search" placeholder="Search feedback" aria-label="Search feedback">
    <select aria-label="Filter feedback">${['All',...values,'Comments'].map(v=>`<option>${v}</option>`).join('')}</select></div>
    <div id="results"></div>`;
}
let target;
function render() {
  const id = route(), m = milestones.find(m => m.id === id);
  $('jump').value = id;
  document.title = pages[id] + ' · Little Last Light';
  $('crumb').innerHTML = id === 'home' ? 'Roadmap overview' : `<a href="#home">Overview</a> &nbsp; / &nbsp; ${pages[id]}`;
  for (const a of $('nav').querySelectorAll('a')) {
    if (a.hash === '#' + id) a.setAttribute('aria-current','page');
    else a.removeAttribute('aria-current');
  }
  $('page').innerHTML = m ? milestone(m) : id === 'notes' ? feedback() : overview();
  if (id === 'notes') {
    const input = $('page').querySelector('input'), select = $('page').querySelector('select');
    input.value = search;
    select.value = filter;
    input.oninput = () => { search = input.value; results(); };
    select.onchange = () => { filter = select.value; results(); };
    results();
  }
  counts();
  $('page').focus({preventScroll:true});
  window.scrollTo(0,0);
  if (target) {
    const row = document.querySelector(`[data-id="${target}"]`);
    const details = row?.closest('details');
    if (details) details.open = true;
    row?.scrollIntoView({block:'center'});
    row?.classList.add('found');
    target = null;
  }
}
$('page').addEventListener('click', event => {
  const link = event.target.closest('[data-target]');
  if (link && !event.ctrlKey && !event.metaKey) target = link.dataset.target;
  const button = event.target.closest('button'), row = button?.closest('article');
  if (!row) return;
  const id = row.dataset.id, vote = button.dataset.vote;
  if (vote) {
    update(id, {decision: decided(id) === vote ? '' : vote});
    for (const b of row.querySelectorAll('[data-vote]')) b.setAttribute('aria-pressed', b.dataset.vote === decided(id));
  } else {
    const field = row.querySelector('textarea');
    field.hidden = !field.hidden;
    button.setAttribute('aria-expanded', !field.hidden);
    button.lastChild.textContent = field.hidden ? (field.value ? 'Show note' : 'Comment') : 'Hide note';
    if (!field.hidden) field.focus();
  }
});
$('page').addEventListener('input', event => {
  if (event.target.matches('textarea')) update(event.target.closest('article').dataset.id, {comment:event.target.value});
});
async function start() {
  if (fileMode) notes = JSON.parse(localStorage.getItem(key) || '{}');
  else {
    const response = await fetch('/notes');
    if (!response.ok) throw Error();
    notes = await response.json();
    etag = response.headers.get('etag');
  }
  if (!notes || notes.constructor !== Object) throw Error();
  navigation();
  window.addEventListener('hashchange', render);
  render();
  saved();
}
start().catch(() => {
  status('Could not open feedback', true);
  $('page').innerHTML = '<h2>Feedback unavailable</h2><p>Check the review server or browser storage and reload. Existing notes have been left alone.</p>';
});
