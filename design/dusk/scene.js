// The time before the lock, four ways. The owner picked the horizon, from five minutes before (2026-12-30);
// it is built in Sources/Core/Dusk.swift with the same numbers. One function of the seconds left, used by the
// film (film.html), the boards (boards.mjs) and the contrast check (check.mjs).
// L > 0: seconds until the lock. L <= 0: seconds since the lock, negative.
(function (root) {
  const W = 1440, H = 900, WARN = 1800, DUSK5 = 300, DIM = 60, NIGHT = 1.5, RING = 450, RY = 432
  const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x))
  const mix = (a, b, t) => a + (b - a) * clamp(t)
  const smooth = t => { t = clamp(t); return t * t * (3 - 2 * t) }
  const out = t => 1 - (1 - clamp(t)) ** 2
  const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16))
  const mixc = (a, b, t) => a.map((v, i) => mix(v, b[i], t))
  const rgba = (c, a) => `rgba(${c.map(Math.round).join(',')},${(+a).toFixed(4)})`
  // The only hues there are.
  const GLOW = hex('#f0583a'), RED = hex('#a5231c'), WINE = hex('#2a070b'), BLACK = [0, 0, 0], CREAM = hex('#fff1e6')
  const DUSK = { GLOW, RED, WINE }

  const colon = L => { L = Math.ceil(L); if (L > 300) return `${Math.ceil(L / 60)} min`; const m = Math.floor(L / 60), s = L % 60; return m ? (s ? `${m} min ${s} s` : `${m} min`) : `${s} s` }
  const sub = L => L <= 60 ? 'Gleich ist Schluss' : L <= 300 ? 'Einmal pro Abend verlängerbar' : 'Zeit, langsam abzuschließen'
  const cream = a => rgba(CREAM, a)

  const glow = (c, a, w, h) => `radial-gradient(${w.toFixed(1)}% ${h.toFixed(1)}% at 50% 100%,${[0, .15, .3, .45, .6, .75, .9, 1].map(t => `${rgba(c, a * (1 - smooth(t)))} ${Math.round(t * 100)}%`).join(',')})`
  // ---- the light on the screen. Each layer is a CSS background; in the app a CAGradientLayer.
  const light = {
    // 1. Horizon: red light along the bottom edge, night comes down from the top.
    horizont(L) {
      if (L >= DUSK5) return []
      const p = clamp((DUSK5 - L) / (DUSK5 - DIM)), q = L < DIM ? smooth(1 - L / DIM) : 0
      const c = mixc(GLOW, RED, mix(p * 0.6, 1, q))
      const a = mix(mix(0, 0.46, p), 0.9, out(q)), h = mix(mix(14, 50, p), 46, q) + 60 * q * (1 - q)
      const na = mix(p * 0.16, 0.97, q), foot = mix(mix(20, 60, p), 108, q), nc = mixc(mixc(BLACK, WINE, q * 5), BLACK, q ** 4)
      const top = [0, .2, .4, .6, .8, 1].map(t => `${rgba(nc, na * (1 - smooth(t) * mix(1, 0.4, q)))} ${(t * foot).toFixed(1)}%`).join(',')
      return [`linear-gradient(180deg,${top})`, glow(c, a, mix(mix(95, 110, p), 130, q), h)]
    },
    // 2. Only the pill: the screen stays as it is; in the last minute it gets dark as today, a little warm.
    pille(L) { const q = L < DIM ? 1 - L / DIM : 0; return [`linear-gradient(${rgba(WINE, 0.68 * q)},${rgba(WINE, 0.68 * q)})`] },
    // 3. Red light: from ten minutes on, evenly over everything.
    rotlicht(L) {
      const p = smooth((600 - L) / (600 - DIM)), q = L < DIM ? smooth(1 - L / DIM) : 0
      const c = mixc(mixc([190, 40, 24], RED, p), WINE, q), a = mix(p * 0.32, 0.84, q)
      return [`linear-gradient(${rgba(c, a)},${rgba(c, a)})`]
    },
    // 4. Eclipse: in the last minute the light closes to a circle, which is the lock's ring.
    finsternis(L) {
      if (L >= DIM) return []
      const q = 1 - L / DIM, r = mix(980, RING / 2, smooth(q) ** 0.8), soft = mix(420, 26, smooth(q)), a = mix(0, 0.94, out(q * 1.5))
      const c = mixc(RED, BLACK, out(q * 1.6)), ia = 0.76 * smooth(q * 1.05), ic = mixc(GLOW, RED, q)
      const st = [0, .25, .5, .75, 1].map(t => `${rgba(mixc(ic, c, t), mix(ia, a, smooth(t)))} ${(r + soft * t).toFixed(1)}px`).join(',')
      return [`radial-gradient(circle at 50% ${RY}px,${rgba(ic, ia)} 0px,${st})`]
    },
  }

  // ---- the pill
  const arc = (r, cx, part, col, w) => part >= 1 ? `<circle cx="${cx}" cy="${cx}" r="${r}" fill="none" stroke="${col}" stroke-width="${w}"/>` :
    `<circle cx="${cx}" cy="${cx}" r="${r}" fill="none" stroke="${col}" stroke-width="${w}" stroke-linecap="round" pathLength="100" stroke-dasharray="${(Math.max(.1, part) * 100).toFixed(2)} 200" transform="rotate(-90 ${cx} ${cx})"/>`
  const usual = { ground: '#000', edge: '#262626', ink: '#ededed', muted: '#8a8a8a', line: '#3a3a3a' }
  function pillLook(v, L) {
    const part = clamp(1 - L / WARN)
    if (v === 'pille') {
      const g = L > DIM ? mixc(hex('#b23a26'), hex('#5e1319'), ((WARN - L) / (WARN - DIM)) ** 1.4) : mixc(hex('#5e1319'), BLACK, 1 - L / DIM)
      return { ground: rgba(g, 1), edge: rgba(mixc(g, CREAM, .12), 1), ink: cream(1), muted: rgba(mixc(g, CREAM, .8), 1), line: rgba(mixc(g, CREAM, .4), 1),
        ring: `<circle cx="11" cy="11" r="9.75" fill="none" stroke="${rgba(mixc(g, CREAM, .28), 1)}" stroke-width="1.5"/>` + arc(9.75, 11, part, '#fff1e6', 2.5) }
    }
    if (v === 'finsternis') { // a sun, covered from the right: the part that is dark is the part that is over
      return { ...usual, ring: `<circle cx="11" cy="11" r="10" fill="${rgba(mixc(GLOW, RED, part * .6), 1)}"/><circle cx="${(11 + 20.6 * (1 - part)).toFixed(2)}" cy="11" r="10.3" fill="#000"/><circle cx="11" cy="11" r="10.25" fill="none" stroke="#2b2b2b" stroke-width="1.5"/>` }
    }
    return { ...usual, ring: `<circle cx="11" cy="11" r="9.75" fill="none" stroke="#2b2b2b" stroke-width="1.5"/>` + arc(9.75, 11, part, '#ededed', 2.5) }
  }
  function pill(v, L) {
    const k = pillLook(v, Math.max(L, .01)), more = L <= 300 && L > 60
    return `<div style="position:absolute;top:44px;right:16px;box-sizing:border-box;min-width:340px;height:60px;border-radius:30px;background:${k.ground};box-shadow:inset 0 0 0 1px ${k.edge};padding:0 12px 0 18px;display:flex;align-items:center;gap:12px;color:${k.ink};white-space:nowrap">` +
      `<svg width="22" height="22" viewBox="0 0 22 22" aria-hidden="true" style="flex:none;overflow:hidden;border-radius:11px">${k.ring}</svg>` +
      `<div style="flex:1"><div style="font-size:15px;line-height:20px">Nachtruhe in ${colon(Math.max(L, 1))}</div><div style="font-size:13px;line-height:18px;color:${k.muted}">${sub(L)}</div></div>` +
      (more ? `<span style="font-size:13px;line-height:26px;padding:0 16px;border-radius:14px;border:1px solid ${k.line}">+5 Minuten</span>` : '') +
      `<svg width="28" height="28" viewBox="0 0 28 28" aria-hidden="true" style="flex:none"><path d="M10 10L18 18M18 10L10 18" stroke="${k.muted}" stroke-width="1.5" stroke-linecap="round"/></svg></div>`
  }

  // ---- a Mac in use: a document, a terminal, colours one has to be able to trust
  const para = ['Die Halle steht ab Montag leer. Bis Mittwoch werden die Böden', 'geschliffen, danach zweimal geölt. Der Aufbau der Regale kann am', 'Freitag beginnen, wenn die Lieferung wie geplant ankommt.', '', 'Offen ist noch, wer am Samstag aufschließt. Die Nachbarn wissen', 'Bescheid, der Aufzug ist von acht bis zwölf Uhr reserviert.']
  const term = [['$ agent run tests', '#e6e6e6'], ['✓ 214 bestanden', '#7ee08a'], ['✗ 2 fehlgeschlagen', '#ff8a80'], ['  checkout.spec.ts:88', '#9a9a9a'], ['→ liest checkout.ts', '#8ab4ff'], ['→ ändert 3 Zeilen', '#8ab4ff'], ['$ agent run tests', '#e6e6e6'], ['  läuft …', '#9a9a9a']]
  const bars = [['#2f6fed', 118], ['#2e9e5b', 84], ['#f2a33a', 148], ['#d64545', 62], ['#7a5bd0', 104]]
  const lights = '<i style="width:12px;height:12px;border-radius:6px;background:#ff5f57"></i><i style="width:12px;height:12px;border-radius:6px;background:#febc2e"></i><i style="width:12px;height:12px;border-radius:6px;background:#28c840"></i>'
  function desk(L, dark) {
    const d = dark ? { wall: '#1c1f24', win: '#1e1e1e', bar: '#2a2a2a', ink: '#e6e6e6', soft: '#a0a0a0', line: '#383838', menu: '#101214', mink: '#e6e6e6', dock: '#2b2e33' }
      : { wall: '#b9c4cf', win: '#ffffff', bar: '#ececec', ink: '#1d1d1f', soft: '#5f5f64', line: '#e0e0e0', menu: '#e9edf1', mink: '#1d1d1f', dock: '#dde3e9' }
    const time = L > 0 ? `21:${String(Math.min(45, 45 - Math.ceil(L / 60))).padStart(2, '0')}` : '21:45'
    return `<div style="position:absolute;inset:0;background:${d.wall}"></div>` +
      `<div style="position:absolute;left:0;right:0;top:0;height:32px;background:${d.menu};color:${d.mink};font-size:13px;display:flex;align-items:center;justify-content:flex-end;gap:20px;padding:0 20px"><span style="display:flex;align-items:center;gap:7px"><svg width="16" height="16" viewBox="0 0 16 16" aria-hidden="true"><circle cx="8" cy="8" r="6.25" fill="none" stroke="currentColor" stroke-opacity=".35" stroke-width="1.5"/><path d="M8 1.75A6.25 6.25 0 0 1 14.25 8" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/></svg>${L > 0 ? Math.ceil(L / 60) + ' min' : ''}</span><span>${time}</span></div>` +
      `<div style="position:absolute;left:72px;top:92px;width:760px;height:660px;border-radius:12px;background:${d.win};color:${d.ink};overflow:hidden;box-shadow:0 12px 40px rgba(0,0,0,.22)"><div style="height:40px;background:${d.bar};display:flex;align-items:center;gap:8px;padding:0 14px">${lights}</div>` +
      `<div style="padding:40px 56px"><div style="font-size:28px;line-height:36px;font-weight:500">Umbau der Halle</div><div style="font-size:13px;line-height:20px;color:${d.soft};margin:4px 0 20px">Zuletzt geändert heute um 21:12</div>` +
      para.map(t => `<div style="font-size:17px;line-height:28px;min-height:14px">${t}</div>`).join('') +
      `<div style="font-size:13px;line-height:20px;color:${d.soft};margin:28px 0 12px">Stunden je Woche</div><div style="display:flex;align-items:flex-end;gap:20px;height:150px;border-bottom:1px solid ${d.line}">${bars.map(b => `<i style="width:64px;height:${b[1]}px;background:${b[0]}"></i>`).join('')}</div></div></div>` +
      `<div style="position:absolute;left:868px;top:150px;width:500px;height:470px;border-radius:12px;background:#16181c;overflow:hidden;box-shadow:0 12px 40px rgba(0,0,0,.3)"><div style="height:40px;background:#24272d;display:flex;align-items:center;gap:8px;padding:0 14px">${lights}</div><div style="padding:24px 28px;font:15px/28px 'SF Mono',ui-monospace,Menlo,monospace">${term.map(t => `<div style="color:${t[1]};white-space:pre">${t[0]}</div>`).join('')}</div></div>` +
      `<div style="position:absolute;left:470px;bottom:14px;width:500px;height:76px;border-radius:22px;background:${d.dock};display:flex;align-items:center;justify-content:center;gap:14px">${['#3b82f6', '#22a565', '#f59e0b', '#ef5a4c', '#8b5cf6', '#64748b', '#eab308'].map(c => `<i style="width:52px;height:52px;border-radius:13px;background:${c}"></i>`).join('')}</div>`
  }

  // ---- the lock, exactly as it is today
  function lock(a, words) {
    return `<div style="position:absolute;inset:0;background:#000;opacity:${a.toFixed(3)}"></div><div style="position:absolute;inset:0;opacity:${words.toFixed(3)};color:#ededed;text-align:center">` +
      `<svg width="460" height="460" viewBox="0 0 460 460" aria-hidden="true" style="position:absolute;left:490px;top:${RY - 230}px"><circle cx="230" cy="230" r="${RING / 2}" fill="none" stroke="#2b2b2b" stroke-width="1.5"/></svg>` +
      `<div style="position:absolute;left:0;right:0;top:${RY - 66}px"><div style="font-size:64px;line-height:68px;font-weight:300;letter-spacing:-.02em">Gute Nacht.</div><div style="font-size:20px;line-height:28px;color:#8a8a8a;margin-top:8px">Nachtruhe bis 06:00</div><div style="font-size:15px;line-height:22px;color:#8a8a8a;margin-top:8px">Deine Agents arbeiten weiter.</div></div>` +
      `<div style="position:absolute;left:0;right:0;bottom:48px;font-size:13px;line-height:18px;color:#8a8a8a">Zum vorzeitigen Entsperren einfach lostippen</div></div>`
  }
  // What the dusk leaves on the black for the second and a half in which the lock closes.
  function after(v, t) {
    const x = clamp(t / NIGHT)
    if (v === 'horizont') return glow(RED, .9 * (1 - smooth(x)), mix(130, 80, x), mix(46, 8, x))
    if (v === 'finsternis') { // the disc is covered, the edge still burns, then only the ring is left
      const r = RING / 2, a = smooth(x / .12) * (1 - smooth((x - .3) / .7)), cover = smooth(x / .4), g = mix(90, 14, smooth(x))
      return `radial-gradient(circle at 50% ${RY}px,${rgba(mixc(RED, BLACK, cover), .62 * a)} ${r - 8}px,${rgba(GLOW, .95 * a)} ${r}px,${rgba(RED, .5 * a)} ${r + g * .3}px,${rgba(RED, 0)} ${r + g}px)`
    }
    return ''
  }

  // Everything over the desktop. o: {warm, dark, fill: one colour in place of the desktop, for check.mjs}
  function over(v, L, o = {}) {
    const t = -L, locked = L <= 0
    const layers = light[v](Math.max(L, 0)).slice(0, locked && v === 'horizont' ? 1 : 9) // its glow then lies over the black, see after()
    let h = layers.map(b => `<div style="position:absolute;inset:0;background:${b}"></div>`).join('')
    if (o.fill);
    else if (!locked) h += pill(v, L)
    else {
      if (t < .3) h += `<div style="opacity:${1 - t / .3}">${pill(v, 0)}</div>`
      h += lock(out(t / NIGHT), out((t - NIGHT / 2) / (NIGHT / 2)))
      const g = after(v, t); if (g) h += `<div style="position:absolute;inset:0;background:${g}"></div>`
    }
    // Warm multiplies red, green and blue in the display's own table: 2300 K, its late phase.
    if (o.warm) h += '<div style="position:absolute;inset:0;background:rgb(255,151,51);mix-blend-mode:multiply"></div>'
    return h
  }
  const under = (L, o = {}) => o.fill ? `<div style="position:absolute;inset:0;background:${o.fill}"></div>` : desk(L, o.dark)
  const frame = `position:relative;width:${W}px;height:${H}px;overflow:hidden;isolation:isolate;font-family:'Host Grotesk',system-ui,sans-serif;text-align:left`
  const scene = (v, L, o = {}) => `<div style="${frame}">${under(L, o)}${over(v, L, o)}</div>`
  const api = { scene, over, under, frame, light, pillLook, DUSK, W, H }
  if (typeof module !== 'undefined') module.exports = api; else root.Dusk = api
})(typeof window === 'undefined' ? globalThis : window)
