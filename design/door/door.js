// Four drafts for the picture beside the words while someone types to unlock early.
// Every scene is a pure function of its state, so stills and motion come from the same drawing.
// Colours, sizes and type: docs/design-system/tokens.json.
(function (root) {
  const C = { ground: '#000000', ink: '#ededed', muted: '#8a8a8a', dim: '#5a5a5a', track: '#2b2b2b' };
  const W = 1440, H = 900, CX = W / 2;
  const f = n => (Math.round(n * 100) / 100).toString();
  const lerp = (a, b, t) => a + (b - a) * t;
  const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
  const line = (x1, y1, x2, y2, c, w, cap = 'round') =>
    `<line x1="${f(x1)}" y1="${f(y1)}" x2="${f(x2)}" y2="${f(y2)}" stroke="${c}" stroke-width="${w}" stroke-linecap="${cap}"/>`;
  const circle = (x, y, r, fill, c, w) => `<circle cx="${f(x)}" cy="${f(y)}" r="${f(r)}" fill="${fill}" stroke="${c}" stroke-width="${w}"/>`;
  const text = (x, y, s, size, c, o = {}) =>
    `<text x="${f(x)}" y="${f(y)}" text-anchor="${o.anchor || 'middle'}" fill="${c}" style="font:${o.weight || 400} ${size}px 'Host Grotesk',system-ui,sans-serif;letter-spacing:${o.track || 0}">${s}</text>`;

  // ---- the person, from the side -------------------------------------------------------
  // Joints relative to the door's face (x to the right, y up from the floor).
  // head, neck, hip, then per limb: near/far elbow+hand, knee+ankle+toe.
  const POSES = {
    // back against the door, one sole on it, a hand in the pocket: no effort at all
    easy:  { head: [22, 134], neck: [15, 109], hip: [19, 66], aN: [[14, 86], [27, 70]], aF: [[18, 86], [30, 70]],
             lN: [[43, 48], [12, 27], [7, 37]], lF: [[26, 35], [31, 5], [43, 5]] },
    // still the back, but the heels dig in
    back:  { head: [27, 116], neck: [15, 94], hip: [21, 51], aN: [[21, 71], [8, 54]], aF: [[27, 72], [12, 50]],
             lN: [[52, 45], [66, 5], [77, 9]], lF: [[56, 38], [80, 5], [91, 9]] },
    // turned round, both hands on it
    push:  { head: [36, 113], neck: [44, 92], hip: [76, 62], aN: [[26, 78], [6, 92]], aF: [[28, 92], [6, 106]],
             lN: [[66, 30], [92, 5], [80, 3]], lF: [[104, 36], [130, 6], [119, 2]] },
    // the whole body, almost lying in it
    all:   { head: [22, 89], neck: [38, 74], hip: [80, 52], aN: [[32, 52], [6, 60]], aF: [[20, 58], [6, 78]],
             lN: [[84, 24], [114, 5], [102, 2]], lF: [[116, 34], [150, 7], [140, 1]] },
    // no floor left to stand on
    edge:  { head: [41, 121], neck: [46, 98], hip: [50, 56], aN: [[25, 84], [6, 100]], aF: [[27, 98], [6, 114]],
             lN: [[27, 34], [32, 9], [22, 4]], lF: [[72, 32], [98, 44], [104, 54]] },
  };
  const ORDER = ['easy', 'back', 'push', 'all', 'edge'];
  const mix = (a, b, t) => Array.isArray(a) ? a.map((v, i) => mix(v, b[i], t)) : lerp(a, b, t);
  function pose(i) {
    const k = clamp(Math.floor(i), 0, ORDER.length - 1), n = Math.min(k + 1, ORDER.length - 1), t = i - k;
    const A = POSES[ORDER[k]], B = POSES[ORDER[n]], out = {};
    for (const j in A) out[j] = mix(A[j], B[j], t);
    return out;
  }
  // a step: the legs change places, half way both knees are together
  const walk = (P, t) => ({ ...P, lN: mix(P.lN, P.lF, t), lF: mix(P.lF, P.lN, t) });
  const poseAt = p => p < 0.08 ? 0 : p < 0.3 ? 1 : p < 0.62 ? 2 : p < 0.93 ? 3 : 4;

  function smooth(pts) { // limbs bend like limbs, not like sticks
    if (pts.length < 3) return 'M' + pts.map(p => p.map(f).join(' ')).join('L');
    let d = `M${f(pts[0][0])} ${f(pts[0][1])}`;
    for (let i = 1; i < pts.length - 1; i++) {
      const [a, b, c] = [pts[i - 1], pts[i], pts[i + 1]], r = 0.3;
      d += `L${f(lerp(b[0], a[0], r))} ${f(lerp(b[1], a[1], r))}Q${f(b[0])} ${f(b[1])} ${f(lerp(b[0], c[0], r))} ${f(lerp(b[1], c[1], r))}`;
    }
    const e = pts[pts.length - 1];
    return d + `L${f(e[0])} ${f(e[1])}`;
  }
  // parts: [[points, thickness], …] drawn as one outlined shape: first the line, then the black inside
  const st = (d, c, w) => `<path d="${d}" fill="none" stroke="${c}" stroke-width="${f(w)}" stroke-linecap="round" stroke-linejoin="round"/>`;
  function shape(parts, ink, ground, lw) {
    const ds = parts.map(([p, w]) => [smooth(p), w]);
    return ds.map(([d, w]) => st(d, ink, w + 2 * lw)).join('') + (ground ? ds.map(([d, w]) => st(d, ground, w)).join('') : '');
  }
  function person(P, X, Y, o = {}) {
    const s = o.scale || 1, ink = o.ink || C.ink, g = o.solid ? null : C.ground, lw = o.lw || 2.5;
    const feet = o.feet || 0;                            // how far the soles lag behind the body
    const at = (p, k = 0) => [X + (p[0] + k * feet) * s, Y - p[1] * s];
    const leg = L => [at(P.hip), at(L[0], .5), at(L[1], 1), at(L[2], 1)];
    const arm = A => [at([P.neck[0], P.neck[1] - 5]), at(A[0]), at(A[1])];
    const t = w => w * s;
    return shape([[arm(P.aF), t(7)]], ink, g, lw)
      + shape([[leg(P.lF), t(10)]], ink, g, lw)
      + shape([[[at(P.neck), at(P.hip)], t(18)], [leg(P.lN), t(10)]], ink, g, lw)
      + shape([[arm(P.aN), t(7)]], ink, g, lw)
      + (o.headless ? '' : circle(at(P.head)[0], at(P.head)[1], t(13), g || ink, ink, lw));
  }

  // ---- 1 · side view: the ring has become a floor, the door stands where the light ends -------
  const S1 = { x0: 400, x1: 1008, rest: 32, y: 276, door: 172 };
  function side(s) {
    const lit = lerp(S1.x0, S1.x1, s.p), xd = lit + 7 * s.kick - 16 * s.back, y = S1.y, e = s.end || 0;
    const P = walk(pose(s.pose != null ? s.pose : poseAt(s.p)), s.step || 0);
    if (!e) { // the heels stop where the floor ends, the body goes on
      const room = S1.x1 + S1.rest - xd - 4 - (s.lag || 0);
      for (const [L, r] of [['lN', room - 13], ['lF', room]]) {
        if (P[L][1][1] > 14) continue;
        const over = Math.max(0, P[L][1][0] - Math.max(r, 30));
        P[L] = [[P[L][0][0] - over * .55, P[L][0][1] + over * .06], [P[L][1][0] - over, P[L][1][1]], [P[L][2][0] - over, P[L][2][1]]];
      }
    }
    const fall = clamp((e - .22) / .6), drop = fall * fall * 190, fade = clamp(1.6 - 1.6 * fall); // one moment on nothing, then down
    return line(S1.x0, y, S1.x1 + S1.rest, y, C.track, 1.5)
      + (s.p > 0 ? line(S1.x0, y, lit, y, C.ink, 3) : '')
      + `<g opacity="${f(fade)}">` + person(P, xd + 2 + 18 * clamp(e / .22), y - 3 + drop, { feet: (s.lag || 0) + 14 * s.back - 5 * s.kick, headless: s.headless }) + '</g>'
      + line(xd, y - 2, xd, y - S1.door, C.ink, 3)
      + line(xd - 11, y - 82, xd - 3, y - 82, C.ink, 3);
  }

  // ---- 2 · front view: a door with a round top, light in the gap, someone in the light ----------
  const S2 = { w: 148, top: 64, h: 212 };
  function gap(s) {
    const x = CX - S2.w / 2, r = S2.w / 2, y0 = S2.top + r, y1 = S2.top + S2.h, e = s.end || 0;
    const door = `M${x} ${y1}V${y0}A${r} ${r} 0 0 1 ${x + S2.w} ${y0}V${y1}Z`;
    const g = clamp(s.p * .97 + 0.012 + 0.02 * s.kick - Math.min(.14, s.p * .5) * s.back) * S2.w, ex = x + S2.w - g;
    const P = walk(pose(2), s.step || 0);
    return `<defs><clipPath id="g2"><path d="${door}"/></clipPath><clipPath id="g2l"><rect x="${f(ex)}" y="0" width="${f(g)}" height="${y1}"/></clipPath></defs>`
      + `<g clip-path="url(#g2)"><g clip-path="url(#g2l)"><rect x="${x}" y="${S2.top}" width="${S2.w}" height="${S2.h}" fill="${C.ink}"/>`
      + `<g>` + person(P, x + 1 - 3 * s.kick + 5 * s.back - 200 * e * e, y1 - 1, { scale: 1.12 }) + '</g></g>'
      + '</g>' + `<path d="${door}" fill="none" stroke="${C.track}" stroke-width="1.5"/>`
      + (g < S2.w - 14 ? line(ex - 11, y1 - 92, ex - 11, y1 - 80, C.ink, 3) : '');
  }

  // ---- 3 · from above: the ring is a revolving door --------------------------------------------
  const S3 = { r: 112, y: 64 + 112 };
  function above(s) {
    const R = S3.r, cy = S3.y, e = s.end || 0, a = s.p * 360 + 4 * s.kick - 9 * s.back;
    const pt = (deg, r) => [CX + r * Math.sin(deg * Math.PI / 180), cy - r * Math.cos(deg * Math.PI / 180)];
    let out = circle(CX, cy, R, 'none', C.track, 1.5);
    for (const k of [90, 180, 270]) { const q = pt(a + k, R); out += line(CX, cy, q[0], q[1], C.track, 1.5); }
    if (s.p > 0) { const [x, y] = pt(s.p * 360, R); out += `<path d="M${CX} ${cy - R}A${R} ${R} 0 ${s.p > .5 ? 1 : 0} 1 ${f(x)} ${f(y)}" fill="none" stroke="${C.ink}" stroke-width="3" stroke-linecap="round"/>`; }
    // the person stands on the clockwise side of the leaf, facing it. Local: x along the leaf, y away from it.
    const lean = 1 + .12 * s.back - .1 * s.kick, m = 62 + e * 86;
    const b = [[m - 15, 27 * lean], [m + 15, 27 * lean]];
    const g = `<g transform="translate(${CX} ${f(cy)}) rotate(${f(a - 90)})" opacity="${f(1 - e)}">`
      + shape([[[[m - 8, 34], [m - 9, (60 + 12 * (s.step || 0)) * lean]], 9]], C.ink, C.ground, 2.5) + shape([[[[m + 8, 34], [m + 10, (72 - 12 * (s.step || 0)) * lean]], 9]], C.ink, C.ground, 2.5)
      + shape([[[b[0], [m - 21, 14], [m - 13, 5.5]], 7]], C.ink, C.ground, 2.5) + shape([[[b[1], [m + 21, 14], [m + 13, 5.5]], 7]], C.ink, C.ground, 2.5)
      + shape([[b, 17]], C.ink, C.ground, 2.5) + circle(m, 22 * lean, 12, C.ground, C.ink, 2.5) + '</g>';
    const q = pt(a, R);
    return out + g + line(CX, cy, q[0], q[1], C.ink, 3) + circle(CX, cy, 5, C.ink, C.ink, 0);
  }

  // ---- 4 · the quiet one: the screen is the door, light under it, two feet in the light -----------
  const S4 = { x0: 96, x1: W - 96, y: 792, foot: 72, gap: 40, t: 5 };
  function under(s) {
    const y = S4.y, half = (S4.x1 - S4.x0) / 2, e = s.end || 0, lit = (half - S4.foot) * clamp(s.p + .008 * s.kick - .03 * s.back), reach = lit > half - S4.gap / 2 - S4.foot ? lit + S4.foot : lit; // the feet cover part of the way
    const go = e * 420, w = S4.foot, sp = S4.gap / 2;
    // left foot, right foot: where the light is held back
    const feet = [[CX - sp - w - 26 * s.back + go * 1.1, w], [CX + sp + 10 * s.back + 12 * (s.step || 0) + go, w]].sort((a, b) => a[0] - b[0]);
    const seg = (a, b, c, t) => { // from a to b without the feet
      let out = '', x = a;
      for (const [fx, fw] of feet) { if (fx > x) out += piece(x, Math.min(b, fx), c, t); x = Math.max(x, fx + fw); }
      return out + piece(x, b, c, t);
    };
    const piece = (a, b, c, t) => b - a > .5 ? `<rect x="${f(a)}" y="${f(y - t / 2)}" width="${f(b - a)}" height="${t}" fill="${c}"/>` : '';
    const jamb = x => line(x, 0, x, y + S4.t / 2, C.track, 1.5, 'butt');
    return jamb(S4.x0) + jamb(S4.x1) + seg(S4.x0, S4.x1, C.track, S4.t)
      + (s.p > 0 ? seg(S4.x0, S4.x0 + reach, C.ink, S4.t) + seg(S4.x1 - reach, S4.x1, C.ink, S4.t) : '');
  }

  // ---- the words, as they are today -------------------------------------------------------------
  function words(s) {
    const y = s.y || 462, w = s.word, n = s.typed;
    const x = CX + (s.shake || 0);
    const wordSvg = `<text id="w" x="${f(x)}" y="${y}" text-anchor="middle" style="font:300 104px 'Host Grotesk',system-ui,sans-serif;letter-spacing:-.03em"><tspan fill="${s.wrong ? C.muted : C.ink}">${w.slice(0, n)}</tspan><tspan fill="${C.muted}">${w.slice(n)}</tspan></text>`;
    const hw = (s.width || w.length * 52) / 2;
    return wordSvg
      + (s.prev ? text(CX - hw - 48, y, s.prev, 36, C.dim, { anchor: 'end', weight: 300, track: '-.02em' }) : '')
      + (s.next ? text(CX + hw + 48, y, s.next, 36, C.muted, { anchor: 'start', weight: 300, track: '-.02em' }) : '')
      + text(CX, y + 74, `${s.index} von ${s.total} Wörtern`, 13, C.muted)
      + text(CX, 852, 'Danach 30 Minuten frei · Esc löscht das Wort', 13, C.muted);
  }
  root.Door = { C, W, H, S1, scenes: { side, gap, above, under }, words, pose, poseAt, person, clamp, lerp };
})(typeof window !== 'undefined' ? window : globalThis);
