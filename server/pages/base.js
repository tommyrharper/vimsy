'use strict'
const LOGO = [
  '██╗   ██╗██╗███╗   ███╗███████╗██╗   ██╗',
  '██║   ██║██║████╗ ████║██╔════╝╚██╗ ██╔╝',
  '██║   ██║██║██╔████╔██║███████╗ ╚████╔╝ ',
  '╚██╗ ██╔╝██║██║╚██╔╝██║╚════██║  ╚██╔╝  ',
  ' ╚████╔╝ ██║██║ ╚═╝ ██║███████║   ██║   ',
]
const HUES = ['gold', 'gold', 'orange', 'pink', 'purple']

const el = (tag, props, ...kids) => {
  const e = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v == null || v === false) continue
    if (k === 'html') e.innerHTML = v
    else if (k.startsWith('on')) e.addEventListener(k.slice(2), v)
    else e.setAttribute(k, v === true ? '' : v)
  }
  e.append(...solid(kids))
  return e
}
const solid = kids => kids.flat(9).filter(k => k != null && k !== false && k !== '')

// The letters' filled cells as rectangles: no font draws block characters without seams.
function logo() {
  const NS = 'http://www.w3.org/2000/svg', svg = document.createElementNS(NS, 'svg')
  svg.setAttribute('viewBox', '0 0 40.6 10.6')
  svg.setAttribute('shape-rendering', 'crispEdges')
  for (const shadow of [true, false]) {
    LOGO.forEach((row, y) => {
      for (const run of row.matchAll(/█+/g)) {
        const r = document.createElementNS(NS, 'rect'), at = shadow ? .6 : 0
        r.setAttribute('x', run.index + at)
        r.setAttribute('y', 2 * y + at)
        r.setAttribute('width', run[0].length)
        r.setAttribute('height', 2)
        r.setAttribute('fill', shadow ? '#0f0f14' : `var(--${HUES[y]})`)
        svg.append(r)
      }
    })
  }
  return svg
}

function copier(text, from, label = 'Copy') {
  const b = el('button', { class: 'btn', type: 'button' }, label)
  b.addEventListener('click', async () => {
    let ok = true
    try {
      await navigator.clipboard.writeText(text)
    } catch {
      const t = el('textarea', { style: 'position: absolute; left: -99em' })
      t.value = text
      document.body.append(t)
      t.select()
      ok = document.execCommand('copy')
      t.remove()
    }
    if (!ok && from) getSelection().selectAllChildren(from)
    b.textContent = ok ? 'Copied' : 'Not copied'
    setTimeout(() => (b.textContent = label), 1600)
  })
  return b
}

// The key a link brought along (#key=...), kept in this browser from then on.
function given(name) {
  const key = (location.hash.match(/^#key=([\w-]+)$/) || [])[1] || ''
  try {
    if (key) {
      localStorage.setItem(name, key)
      history.replaceState(null, '', location.pathname)
    }
    return localStorage.getItem(name) || ''
  } catch {
    return key
  }
}

// The scoreboard's rows. Names come from strangers: only ever as text.
const ranks = rows => rows.map(r =>
  el('li', { class: r.me ? 'me' : '' },
    el('span', { class: 'n' }, r.n),
    el('span', { class: 'name' }, el('bdi', {}, r.name), !r.public && el('small', { title: 'Not on the public scoreboard' }, 'private')),
    el('span', { class: 'rank' }, `Lv ${r.level} `, el('small', {}, r.title)),
    el('span', { class: 'stars gold' }, `★ ${r.stars}`),
    el('span', { class: 'xp' }, `${r.xp} xp`)))

// load() now and every 30 seconds while someone is looking, sooner when it fails (answers false).
function every(load) {
  let timer
  const tick = async () => {
    clearTimeout(timer)
    const ok = document.hidden || (await load())
    timer = setTimeout(tick, ok ? 30000 : 5000)
  }
  document.addEventListener('visibilitychange', () => document.hidden || tick())
  tick()
}
