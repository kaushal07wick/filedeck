const $ = (selector) => document.querySelector(selector)
const esc = (text) =>
  String(text).replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;')
const paths = {
  sidebar: 'M5 4h14q3 0 3 3v10q0 3-3 3H5q-3 0-3-3V7q0-3 3-3M9 4v16M5 8h1m-1 4h1',
  inspector: 'M5 4h14q3 0 3 3v10q0 3-3 3H5q-3 0-3-3V7q0-3 3-3M15 4v16M18 8h1m-1 4h1',
  home: 'M2 11 12 2l10 9M5 9v11h5v-6h4v6h5V9',
  desktop: 'M4 4h16q2 0 2 2v12q0 2-2 2H4q-2 0-2-2V6q0-2 2-2M3 7h18M7 17h10',
  download: 'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M12 6v11m-4-4 4 4 4-4',
  doc: 'M5 3q0-1 2-1h7l5 5v13q0 2-2 2H7q-2 0-2-2ZM14 2v6h5',
  photo: 'M4 4h16q2 0 2 2v12q0 2-2 2H4q-2 0-2-2V6q0-2 2-2M2 17l5-5 4 4 5-6 6 7M10 9a1 1 0 1 1-2 0 1 1 0 1 1 2 0',
  grid: 'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
  material: 'M2 4h8v6H2zM14 4h8v6h-8zM2 14h8v6H2zM14 14h8v6h-8z',
  list: 'M3 6h.5M3 12h.5M3 18h.5M8 6h13M8 12h13M8 18h13',
  columns: 'M2 4h20v16H2zM9 4v16M15 4v16',
  layout: 'M2 4h20v16H2z',
  split: 'M2 4h20v16H2zM12 4v16',
  sort: 'M7 20V4M2 9l5-5 5 5M17 4v16m-5-5 5 5 5-5',
  tray: 'M2 13l4-8h12l4 8v6H2zM2 13h6l2 3h4l2-3h6',
  bookmark: 'M6 21V4q0-2 2-2h8q2 0 2 2v17l-6-4z',
  plus: 'M4 12h16M12 4v16',
  add: 'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M7 12h10M12 7v10',
  drive: 'M2 15l3-9h14l3 9v4H2zM2 14h20M6 16.5h1',
  code: 'm6 7-5 5 5 5m12-10 5 5-5 5M15 3l-6 18',
  cloud: 'M7 19a5 5 0 0 1-1-10 7 7 0 0 1 13 1 4.5 4.5 0 0 1-1 9Z',
  folder: 'M2 6q0-2 2-2h5l3 3h8q2 0 2 2v9q0 2-2 2H4q-2 0-2-2zM2 9h20',
  back: 'm15 4-8 8 8 8',
  forward: 'm9 4 8 8-8 8',
  up: 'M12 21V3M5 10l7-7 7 7',
  down: 'm4 9 8 8 8-8',
  search: 'M17 10a7 7 0 1 1-14 0 7 7 0 0 1 14 0M15 15l6 6',
  more: 'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M7 12h.4m4.4 0h.4m4.4 0h.4',
  eye: 'M1 12Q12-3 23 12 12 27 1 12ZM15 12a3 3 0 1 1-6 0 3 3 0 1 1 6 0',
  note: 'M3 4h18v16H3zM3 8h18M7 12h9M7 16h6',
  close: 'M6 6l12 12M18 6 6 18'
}
const icon = (name, cls = '') =>
  `<svg class="${cls}" viewBox="0 0 24 24" aria-hidden="true"><path d="${paths[name]}"/></svg>`
const cmd = (action, title, symbol, attrs = '') =>
  `<button data-action="${action}" aria-label="${esc(title)}" title="${esc(title)}" ${attrs}>${icon(symbol)}${action.startsWith('menu-') && !['menu-more', 'menu-scope'].includes(action) ? icon('down', 'tiny') : ''}</button>`
const glass = '<span class="glass"><i></i></span>'
const size = (kb) => (kb >= 1000 ? (kb / 1000).toFixed(1) + ' MB' : kb + ' KB')
const date = (item) => item.day + ' Dec 2026'
const count = (items) => items.length + (items.length === 1 ? ' item' : ' items')
const views = [
  ['grid', 'Glass icons'],
  ['material', 'Material Texture'],
  ['list', 'List'],
  ['columns', 'Columns']
]
const newPane = (dir) => ({ dir, selected: [], back: [], forward: [], query: '', scope: 'This folder' })
const menu = $('#menu'),
  dialog = $('#dialog')
const layouts = {
  single: ['Single', 1, 1],
  split: ['Side by side', 2, 2],
  stacked: ['Stacked', 2, 1],
  three: ['Three columns', 3, 3],
  four: ['Four panes', 4, 2]
}
const newTab = (dir) => ({ panes: [newPane(dir)], active: 0, layout: 'single' })
const tabs = [newTab(downloads)]
let tab = tabs[0],
  pane = tab.panes[0],
  view = 'grid',
  sort = 'Name',
  reverse = false,
  hidden = false
let showInfo = innerWidth >= 900,
  showSide = innerWidth >= 740
pane.selected = [coast]

function items(p = pane) {
  let all = p.dir.items
  if (p.query && p.scope !== 'This folder') {
    const walk = (dir) => dir.items.flatMap((i) => (i.items ? [i, ...walk(i)] : [i]))
    all = p.scope === 'This Mac' ? [...walk(disk), ...walk(cloud)] : walk(p.dir)
  }
  return all
    .filter(
      (i) =>
        (hidden || !i.name.startsWith('.')) &&
        (p.scope === 'File contents' && p.query ? i.text : i.name).toLowerCase().includes(p.query.toLowerCase())
    )
    .sort(
      (a, b) =>
        Number(!!b.items) - Number(!!a.items) ||
        (reverse ? -1 : 1) *
          ((sort === 'Size' && b.kb - a.kb) ||
            (sort === 'Modified' && b.day - a.day) ||
            (sort === 'Kind' && a.kind.localeCompare(b.kind)) ||
            a.name.localeCompare(b.name, 'en', { numeric: true }))
    )
}

function texture(dir, files, caption, card = false) {
  const kb = files.reduce((n, i) => n + i.kb, 0)
  return `<span class="texture">${files
    .slice(0, 3)
    .map((i, n) => `<span class="sheet" style="--i:${n}"><span class="truncate">${esc(i.name)}</span></span>`)
    .join('')}
    <span class="pocket"><strong class="truncate">${esc(dir.name)}</strong>${caption}
    <span class="amount">${
      card
        ? date(dir) + icon('folder')
        : `<span><b>${files.length}</b> ${files.length === 1 ? 'item' : 'items'}</span>${kb ? size(kb) : ''}`
    }</span></span></span>`
}
function glyph(i) {
  if (i.items) return glass
  if (i.palette) return `<span class="thumb ${i.palette}"><i></i></span>`
  return `<span class="paper"><b>${esc(i.ext.slice(0, 5))}</b></span>`
}
function side() {
  const place = ([dir, symbol]) =>
    `<button class="place" data-open="${dir.id}" ${dir === pane.dir ? 'aria-current="page"' : ''}>${icon(symbol)}<span class="truncate">${esc(dir.name)}</span></button>`
  $('#places').innerHTML = `<h3>Library</h3>${library.map(place).join('')}
    ${pinned.length ? '<h3>Pinned</h3>' + pinned.map((i) => place([i, 'folder'])).join('') : ''}
    <h3>Workspaces${spaces.length ? cmd('workspace', 'Add Workspace', 'plus') : ''}</h3>
    ${spaces.length ? spaces.map((i) => place([i, 'grid'])).join('') : `<button class="place" data-action="workspace">${icon('add')}New Workspace…</button>`}
    <h3>Tools</h3><button class="place" data-action="storage">${icon('drive')}Storage</button>
    <button class="place" data-action="developer">${icon('code')}Developer</button>
    <h3>Locations</h3>${place([disk, 'drive'])}${place([cloud, 'cloud'])}`
}
function chrome() {
  $('#sidebar').hidden = !showSide
  $('#inspector').hidden = !showInfo || tab.panes.length > 1
  $('#toolbar').innerHTML = `${showSide ? '' : cmd('sidebar', 'Show sidebar', 'sidebar')}
    ${cmd('back', 'Back', 'back', pane.back.length ? '' : 'disabled')}
    ${cmd('forward', 'Forward', 'forward', pane.forward.length ? '' : 'disabled')}
    ${cmd('up', 'Up', 'up', pane.dir.parent ? '' : 'disabled')}
    <span class="truncate window-title">${esc(pane.dir.name)}</span>
    ${cmd('menu-new', 'New', 'plus', 'class="tool"')}
    ${views.map(([symbol, title]) => cmd(symbol, title, symbol, `class="tool" aria-pressed="${view === symbol}"`)).join('')}
    ${cmd('menu-sort', 'Sort', 'sort', 'class="tool"')}
    ${cmd('menu-layout', 'Layout', tab.panes.length > 1 ? 'split' : 'layout', 'class="tool"')}
    ${cmd('inspector', 'Inspector', 'inspector', tab.panes.length > 1 ? 'disabled' : '')}`
  $('#tabs').hidden = tabs.length === 1
  $('#tabs').innerHTML =
    tabs
      .map(
        (t, n) =>
          `<span class="${tab === t ? 'current' : ''}"><button data-action="tab-${n}">${glass}<span class="truncate">${esc(t.panes[t.active].dir.name)}</span></button>${cmd('close-' + n, 'Close Tab', 'close')}</span>`
      )
      .join('') + cmd('tab', 'New Tab', 'plus')
}
function info() {
  const all = items(),
    sel = pane.selected,
    item = sel.length === 1 && sel[0]
  $('#status').innerHTML = `<span>${count(all)}</span>${sel.length ? `<span>${sel.length} selected</span>` : ''}`
  const panel = $('#inspector')
  if (panel.hidden) return
  if (item) {
    panel.innerHTML = `${item.items ? texture(item, item.items, 'Folder preview') : preview(item)}
      <p>${esc(pathOf(item.parent || pane.dir))}</p><hr>
      <dl><dt>Kind</dt><dd>${item.items ? 'Folder' : esc(item.kind)}</dd>
      ${item.items ? '' : `<dt>Size</dt><dd>${size(item.kb)}</dd>`}
      <dt>Modified</dt><dd>${date(item)}</dd></dl><hr>
      <button data-action="preview">${icon('eye')}Quick Look</button>
      <button data-action="shelf">${icon('tray')}${shelf.items.includes(item) ? 'Remove from Shelf' : 'Add to Shelf'}</button>`
  } else {
    const set = sel.length ? sel : all
    const groups = {}
    for (const i of set) groups[i.kind] = (groups[i.kind] || 0) + 1
    panel.innerHTML =
      texture(pane.dir, set, sel.length ? 'Selected items' : pane.query ? 'Search results' : 'Folder overview') +
      (set.length ? '<h3>Contents</h3>' : '') +
      Object.entries(groups)
        .sort((a, b) => b[1] - a[1])
        .map(
          ([kind, n]) =>
            `<button data-kind="${kind}">${kind}<span class="bar"><i style="width:${(n / set.length) * 100}%"></i></span><span>${n}</span></button>`
        )
        .join('') +
      `<hr><button data-action="organize">${icon('grid')}Organize by Kind…</button><button data-action="note">${icon('note')}Folder Note…</button>`
  }
}
function pathOf(dir) {
  return dir === home ? '~' : (dir.parent ? pathOf(dir.parent) + '/' : '') + dir.name
}
function tile(i, p) {
  const card = view === 'material' && i.items
  return `<button data-item="${i.id}" class="item" draggable="true" aria-label="${esc(i.name)}" title="${esc(i.name)}" aria-pressed="${p.selected.includes(i)}">
    ${card ? texture(i, i.items, 'Folder', true) : glyph(i) + `<span class="name">${esc(i.name)}</span>`}
    ${view === 'list' ? `<span>${date(i)}</span><span>${i.items ? '—' : size(i.kb)}</span>` : ''}</button>`
}
function files(p) {
  const visible = items(p)
  const heading =
    view === 'list'
      ? `<div class="headings">${['Name', 'Modified', 'Size']
          .map(
            (name) =>
              `<button data-action="order-${name}">${name}${sort === name ? icon(reverse ? 'down' : 'up') : ''}</button>`
          )
          .join('')}</div>`
      : ''
  const main = `<div class="files ${view === 'material' ? 'grid material' : view}">${heading}${visible.map((i) => tile(i, p)).join('') || `<span class="empty">${p.query ? 'No results' : 'Empty folder'}</span>`}</div>`
  if (view !== 'columns') return main
  return `<div class="column-view">${p.dir.parent && tab.panes.length === 1 ? column(p.dir.parent, p.dir) : ''}${main}<div class="children">${childColumn(p)}</div></div>`
}
function column(dir, current) {
  return `<div class="neighbors">${dir.items
    .filter((i) => hidden || !i.name.startsWith('.'))
    .map(
      (i) =>
        `<button data-open="${i.id}" ${i === current ? 'aria-current="page"' : ''}>${glyph(i)}<span class="truncate">${esc(i.name)}</span></button>`
    )
    .join('')}</div>`
}
function childColumn(p) {
  return p.selected.length === 1 && p.selected[0].items ? column(p.selected[0]) : ''
}
function render() {
  side()
  chrome()
  $('#panes').style.setProperty('--cols', layouts[tab.layout][2])
  $('#panes').style.setProperty('--rows', tab.panes.length)
  $('#panes').innerHTML = tab.panes
    .map(
      (p, n) => `<section class="pane ${p === pane ? 'active' : ''}" data-pane="${n}">
    <div class="controls"><button class="path" data-action="menu-path">${icon('down')}<span class="truncate">${esc(p.dir.name)}</span></button>
    <div class="search">${icon('search')}<input type="search" aria-label="Search" placeholder="Search" value="${esc(p.query)}">${cmd('menu-scope', 'Search in', p.scope === 'This folder' ? 'down' : 'search')}</div>
    ${cmd('menu-more', 'Folder Actions', 'more', 'class="more"')}</div>
    ${p.dir.note ? `<button class="note" data-action="note">${icon('note')}<span class="truncate">${esc(p.dir.note)}</span></button>` : ''}
    ${files(p)}</section>`
    )
    .join('')
  info()
}
function go(dir) {
  if (!dir.items) return quickLook(dir)
  if (innerWidth < 740) showSide = false
  if (dir !== pane.dir) {
    pane.back.push(pane.dir)
    pane.forward = []
  }
  Object.assign(pane, { dir, selected: [], query: '', scope: 'This folder' })
  render()
}
function select(selection) {
  pane.selected = selection
  document
    .querySelectorAll(`[data-pane="${tab.active}"] [data-item]`)
    .forEach((b) => b.setAttribute('aria-pressed', selection.includes(entries[b.dataset.item])))
  if (view === 'columns') activePane().querySelector('.children').innerHTML = childColumn(pane)
  info()
}
function preview(i) {
  return `<div class="preview">${i.items ? texture(i, i.items, 'Folder preview') : glyph(i)}</div><h3>${esc(i.name)}</h3>`
}
function quickLook(i) {
  if (!i) return
  const detail = i.items ? i.items.map((child) => child.name).join('\n') : i.text
  modal(i.name, `${preview(i)}<pre>${esc(detail)}</pre>`)
}
document.addEventListener('click', (e) => {
  const b = e.target.closest('button')
  if (!b) return
  if (b.dataset.open) return go(entries[b.dataset.open])
  if (b.dataset.item) {
    const i = entries[b.dataset.item]
    select(
      e.metaKey || e.ctrlKey
        ? pane.selected.includes(i)
          ? pane.selected.filter((j) => j !== i)
          : [...pane.selected, i]
        : [i]
    )
    return
  }
  if (b.dataset.kind) return select(items().filter((i) => i.kind === b.dataset.kind))
  const a = b.dataset.action
  if (views.some((v) => v[0] === a)) {
    view = a
    render()
  } else if (a === 'up') go(pane.dir.parent)
  else if (a === 'back' || a === 'forward') {
    pane[a === 'back' ? 'forward' : 'back'].push(pane.dir)
    Object.assign(pane, { dir: pane[a].pop(), query: '', selected: [], scope: 'This folder' })
    render()
  } else if (a === 'sidebar') {
    showSide = !showSide
    chrome()
  } else if (a === 'inspector') {
    showInfo = !showInfo
    chrome()
    info()
  } else if (a === 'preview') quickLook(pane.selected[0])
  else if (a === 'dismiss') $('#dialog').close()
  else handle(a, b)
})
document.addEventListener('dblclick', (e) => {
  const b = e.target.closest('[data-item]')
  if (b) go(entries[b.dataset.item])
})
document.addEventListener('input', (e) => {
  if (e.target.type !== 'search') return
  pane.query = e.target.value
  pane.selected = []
  e.target.closest('.pane').querySelector('.column-view, .files').outerHTML = files(pane)
  info()
})
function popup(anchor, rows, point) {
  menu.innerHTML = rows
    .map((row) => {
      if (!row) return '<hr>'
      const [action, label, checked = false] = row
      return `<button data-action="${action}"><span>${checked ? '✓' : ''}</span>${esc(label)}</button>`
    })
    .join('')
  menu.hidden = false
  const r = anchor.getBoundingClientRect()
  menu.style.left = Math.max(6, Math.min(point?.x ?? r.left, innerWidth - menu.offsetWidth - 8)) + 'px'
  menu.style.top = Math.max(6, Math.min(point?.y ?? r.bottom + 5, innerHeight - menu.offsetHeight - 8)) + 'px'
}
function menus(a, b) {
  const creation = [
    ['folder', 'New Folder…'],
    ['file', 'New File…']
  ]
  const locations = []
  for (let i = pane.dir; i; i = i.parent) locations.push(['go-' + i.id, i.name, i === pane.dir])
  const rows = {
    'menu-path': [...locations, null, ['path', 'Go to Folder…']],
    'menu-scope': ['This folder', 'Include subfolders', 'File contents', 'This Mac'].map((name) => [
      'scope-' + name,
      name,
      name === pane.scope
    ]),
    'menu-layout': Object.entries(layouts).map(([id, [name]]) => [id, name, id === tab.layout]),
    'menu-sort': [
      ...['Name', 'Modified', 'Size', 'Kind'].map((name) => ['sort-' + name, name, sort === name]),
      null,
      ['reverse', 'Reverse Order', reverse],
      ['hidden', 'Show Hidden Files', hidden]
    ],
    'menu-new': [['tab', 'New Tab'], ...creation, ['workspace', 'New Workspace…']],
    'menu-more': [
      ['tab', 'Open in New Tab'],
      ['path', 'Go to Folder…'],
      ...creation,
      null,
      ['note', 'Folder Note…'],
      ['pin', pinned.includes(pane.dir) ? 'Unpin Folder' : 'Pin Folder'],
      ['organize', 'Organize by Kind…'],
      null,
      ['theme', 'Light Appearance', document.documentElement.classList.contains('light')],
      ['reset', 'Reset Sample Data']
    ]
  }
  popup(b, rows[a])
}
function modal(title, body) {
  dialog.innerHTML = `<div class="modal-head"><h2 id="dialog-title">${esc(title)}</h2>${cmd('dismiss', 'Close', 'close')}</div>${body}`
  dialog.showModal()
}
function form(title, value, submit, apply, multiline = false) {
  const field = multiline ? `<textarea rows="6">${esc(value)}</textarea>` : `<input value="${esc(value)}" required>`
  modal(
    title,
    `<form><label>${field}</label><div class="error" role="alert"></div><div class="buttons"><button type="button" data-action="dismiss">Cancel</button><button class="default">${submit}</button></div></form>`
  )
  const input = dialog.querySelector('input,textarea')
  input.setAttribute('aria-label', title)
  input.select()
  dialog.querySelector('form').onsubmit = (e) => {
    e.preventDefault()
    const error = apply(input.value.trim())
    if (error) {
      dialog.querySelector('.error').textContent = error
      return
    }
    dialog.close()
    render()
  }
}
function edit(a) {
  const current = pane.selected[0]
  if (a === 'note')
    return form(
      'Folder Note',
      pane.dir.note || '',
      'Save',
      (value) => {
        pane.dir.note = value
      },
      true
    )
  if (a === 'path')
    return form('Go to Folder', pathOf(pane.dir), 'Go', (value) => {
      const target = entries.find(
        (i) => i.items && [pathOf(i), i.name].some((s) => s.toLowerCase() === value.toLowerCase())
      )
      if (!target) return 'Choose a folder in this sample library.'
      go(target)
    })
  if (a === 'rename' && !current) return
  const names = { rename: 'Rename', file: 'New File', folder: 'New Folder', workspace: 'New Workspace' }
  form(
    names[a],
    a === 'rename' ? current.name : a === 'file' ? 'Untitled.txt' : '',
    a === 'rename' ? 'Rename' : 'Create',
    (value) => {
      if (!value || value.includes('/') || value === '.' || value === '..') return 'Enter a valid name.'
      const siblings =
        a === 'workspace' ? spaces : a === 'rename' ? current.parent?.items || pane.dir.items : pane.dir.items
      if (siblings.some((i) => i.name.toLowerCase() === value.toLowerCase() && !(a === 'rename' && i === current)))
        return 'That name is already in use.'
      if (a === 'rename') {
        current.name = value
        if (!current.items) {
          current.ext = value.split('.').pop().toLowerCase()
          current.kind = kinds[current.ext] || 'Documents'
        }
      } else if (a === 'workspace') {
        const space = folder(value)
        spaces.push(space)
        go(space)
      } else {
        const i = a === 'folder' ? folder(value) : file(value)
        i.parent = pane.dir
        pane.dir.items.push(i)
        pane.selected = [i]
        pane.query = ''
      }
    }
  )
}
function switchTab(next) {
  tab = next
  pane = tab.panes[tab.active]
  render()
}
function openTab(dir) {
  const next = newTab(dir)
  tabs.push(next)
  switchTab(next)
}
function toggle(list, item) {
  if (list.includes(item)) list.splice(list.indexOf(item), 1)
  else list.push(item)
}
function handle(a, b) {
  if (!a) return
  if (a.startsWith('menu-')) return menus(a, b)
  if (a.startsWith('go-')) return go(entries[a.slice(3)])
  if (a.startsWith('tab-')) return switchTab(tabs[a.slice(4)])
  if (a.startsWith('close-')) {
    const [old] = tabs.splice(Number(a.slice(6)), 1)
    return switchTab(old === tab ? tabs.at(-1) : tab)
  }
  if (a.startsWith('sort-')) sort = a.slice(5)
  if (a.startsWith('order-')) {
    reverse = sort === a.slice(6) ? !reverse : false
    sort = a.slice(6)
  }
  if (a.startsWith('scope-')) {
    pane.scope = a.slice(6)
    pane.selected = []
  }
  if (Object.hasOwn(layouts, a)) {
    const [, count] = layouts[a]
    tab.layout = a
    if (tab.active >= count) {
      tab.panes[0] = pane
      tab.active = 0
    }
    tab.panes = tab.panes.slice(0, count)
    const candidates = [documents, pictures, desktop, downloads].filter(
      (dir) => !tab.panes.some((p) => p.dir === dir)
    )
    while (tab.panes.length < count) tab.panes.push(newPane(candidates.shift()))
  }
  switch (a) {
    case 'tab':
      return openTab(pane.dir)
    case 'open-tab':
      return openTab(pane.selected[0])
    case 'open':
      return go(pane.selected[0])
    case 'reverse':
      reverse = !reverse
      break
    case 'hidden':
      hidden = !hidden
      if (!hidden)
        for (const t of tabs)
          for (const p of t.panes) p.selected = p.selected.filter((i) => !i.name.startsWith('.'))
      break
    case 'theme':
      document.documentElement.classList.toggle('light')
      return
    case 'reset':
      location.reload()
      return
    case 'shelf':
      toggle(shelf.items, pane.selected[0])
      if (pane.dir === shelf) pane.selected = []
      break
    case 'pin':
      toggle(pinned, pane.dir)
      break
    case 'rename':
    case 'folder':
    case 'workspace':
    case 'file':
    case 'note':
    case 'path':
      return edit(a)
    case 'storage':
    case 'developer':
    case 'organize':
      return tools(a)
    case 'close':
    case 'minimize':
      $('#window').hidden = true
      $('#restore').hidden = false
      return
    case 'restore':
      $('#window').hidden = false
      $('#restore').hidden = true
      return
    case 'zoom':
      $('#window').classList.toggle('inset')
      return
  }
  render()
  if (a.startsWith('scope-')) activePane().querySelector('input').focus()
}
function activePane() {
  return document.querySelector(`[data-pane="${tab.active}"]`)
}
function activate(element) {
  const section = element.closest('.pane')
  if (!section || Number(section.dataset.pane) === tab.active) return
  tab.active = Number(section.dataset.pane)
  pane = tab.panes[tab.active]
  side()
  chrome()
  info()
  document.querySelectorAll('.pane').forEach((el) => el.classList.toggle('active', el === section))
}
document.addEventListener('pointerdown', (e) => {
  if (!menu.contains(e.target)) menu.hidden = true
  activate(e.target)
  if (e.target.matches('.files')) select([])
})
document.addEventListener('focusin', (e) => activate(e.target))
menu.addEventListener('click', () => {
  menu.hidden = true
})
document.addEventListener('contextmenu', (e) => {
  const b = e.target.closest('[data-item]')
  if (!b) return
  e.preventDefault()
  const i = entries[b.dataset.item]
  select([i])
  popup(
    b,
    [
      ['open', 'Open'],
      ...(i.items ? [['open-tab', 'Open in New Tab']] : []),
      ['preview', 'Quick Look'],
      null,
      ['rename', 'Rename…'],
      ['shelf', shelf.items.includes(i) ? 'Remove from Shelf' : 'Add to Shelf']
    ],
    e
  )
})
document.addEventListener('keydown', (e) => {
  if (dialog.open) return
  if (e.key === 'Escape') {
    if (!menu.hidden) menu.hidden = true
    else if (pane.query) {
      pane.query = ''
      render()
    } else select([])
    return
  }
  if (!menu.hidden || $('#window').hidden) return
  if ((e.metaKey || e.ctrlKey) && e.key === 'f') {
    e.preventDefault()
    return activePane().querySelector('input').select()
  }
  if (e.target.matches('input,textarea') || e.target.closest('button:not(.item)')) return
  if (e.key === ' ' && pane.selected.length) {
    e.preventDefault()
    return quickLook(pane.selected[0])
  }
  if (e.key === 'Enter' && pane.selected.length === 1) {
    e.preventDefault()
    return edit('rename')
  }
  if ((e.metaKey || e.ctrlKey) && e.key === 'a') {
    e.preventDefault()
    return select(items())
  }
  if (e.key === 'ArrowUp' && e.metaKey && pane.dir.parent) {
    e.preventDefault()
    return go(pane.dir.parent)
  }
  if (e.key === 'ArrowDown' && e.metaKey && pane.selected.length) {
    e.preventDefault()
    return go(pane.selected[0])
  }
  const buttons = [...activePane().querySelectorAll('[data-item]')]
  if (e.key.startsWith('Arrow') && buttons.length) {
    e.preventDefault()
    const across = buttons.filter((b) => b.offsetTop === buttons[0].offsetTop).length
    const delta = { ArrowRight: 1, ArrowLeft: -1, ArrowDown: across, ArrowUp: -across }[e.key]
    const current = items().indexOf(pane.selected.at(-1))
    const target = buttons[current === -1 ? 0 : current + delta]
    if (target) {
      select([entries[target.dataset.item]])
      target.focus()
    }
  }
})

function tools(action) {
  const line = (label, value) =>
    `<div class="line"><span class="truncate">${esc(label)}</span><span>${esc(value)}</span></div>`
  if (action === 'developer') {
    modal(
      'Developer',
      `<p>Sample environment</p><h3>Listening on this Mac</h3>
      ${line('Web preview', 'localhost:4178')}${line('Design library', 'localhost:6006')}
      <h3>Installed tools and packages</h3>${line('Xcode', 'Swift')}${line('Homebrew', 'Git')}${line('npm', 'TypeScript')}`
    )
    return
  }
  if (action === 'storage') {
    const all = entries.filter((i) => !i.items && i.kb).sort((a, b) => b.kb - a.kb)
    modal(
      'Storage',
      `<p>${count(all)} in the sample library · ${size(all.reduce((sum, i) => sum + i.kb, 0))}</p><h3>Largest files</h3>
      ${all
        .slice(0, 7)
        .map((i) => line(i.name, size(i.kb)))
        .join('')}`
    )
    return
  }
  const dir = pane.dir
  const plan = dir.items.filter((i) => !i.items && !i.name.startsWith('.'))
  const rows = plan.map((i) => line(i.name, '→ ' + i.kind)).join('')
  modal(
    'Organize by Kind',
    `<p>${rows ? 'Review moves in this sample folder.' : 'No loose files to organize.'}</p>
    ${rows}<div class="buttons"><button data-action="dismiss">Cancel</button>
    ${rows ? '<button id="apply" class="default">Move files</button>' : ''}</div>`
  )
  if (!rows) return
  $('#apply').onclick = () => {
    for (const i of plan) {
      let target = dir.items.find((other) => other.name === i.kind && other.items)
      if (!target) {
        target = folder(i.kind)
        target.parent = dir
        dir.items.push(target)
      }
      if (!target.items.includes(i)) target.items.push(i)
      if (i.parent === dir) i.parent = target
    }
    dir.items = dir.items.filter((i) => !plan.includes(i))
    dialog.close()
    go(dir)
  }
}

function collection(target) {
  const id = target.closest('[data-open]')?.dataset.open
  return [shelf, ...spaces].find((i) => String(i.id) === id)
}
document.addEventListener('dragstart', (e) => {
  const item = e.target.closest('[data-item]')
  if (item) e.dataTransfer.setData('application/x-filedeck', item.dataset.item)
})
document.addEventListener('dragover', (e) => {
  if (collection(e.target) && e.dataTransfer.types.includes('application/x-filedeck')) e.preventDefault()
})
document.addEventListener('drop', (e) => {
  const dest = collection(e.target),
    item = entries[e.dataTransfer.getData('application/x-filedeck')]
  if (!dest || !item) return
  e.preventDefault()
  if (!dest.items.includes(item)) dest.items.push(item)
  render()
})

const sidebar = $('#sidebar')
const reflections = matchMedia('(hover: hover) and (prefers-reduced-motion: no-preference)')
sidebar.addEventListener('pointermove', (event) => {
  if (!reflections.matches) return
  const bounds = sidebar.getBoundingClientRect()
  sidebar.style.setProperty('--reflection', `${event.clientX - bounds.left}px ${event.clientY - bounds.top}px`)
})
sidebar.addEventListener('pointerleave', () => sidebar.style.removeProperty('--reflection'))

$('[data-symbol]').innerHTML = icon('sidebar')
render()
