// Every sequence of up to 7 steps on the real src/shared.js, without a browser: limits up and down, watching, posts,
// the next day, a restart. Checks what holds for the limits the extension keeps by itself (without Momban).
// Breadth first, so the sequence it prints is a shortest one.
import { readFileSync } from "node:fs";
import vm from "node:vm";

let now = new Date(2026, 11, 30, 23, 50).getTime();
class FakeDate extends Date {
  constructor(...a) { super(...(a.length ? a : [now])); }
  static now() { return now; }
}
const box = vm.createContext({ Date: FakeDate, navigator: { language: "de" } });
vm.runInContext(readFileSync(new URL("../src/shared.js", import.meta.url), "utf8"), box);
const { LFL } = box;

const FIELDS = ["maxMinutes", "maxPosts", "ytMaxMinutes"];
const change = (what) => (w) => ({ ...w, settings: LFL.changeLimits(w.settings, { ...wish(w), ...what }), wished: { ...wish(w), ...what } });
const wish = (w) => w.wished || { maxMinutes: 20, maxPosts: 20, ytMaxMinutes: 60 };
const use = (ms, posts, yt) => (w) => {
  const s = LFL.normState(w.state), y = LFL.normYt(w.ytState);
  return { ...w, state: { ...s, usedMs: s.usedMs + ms, posts: s.posts + posts }, ytState: { ...y, usedMs: y.usedMs + yt } };
};
const ACTIONS = {
  "limits up": change({ maxMinutes: 60, maxPosts: 60, ytMaxMinutes: 120 }),
  "limits a bit up": change({ maxMinutes: 30, ytMaxMinutes: 90 }),
  "limits down": change({ maxMinutes: 10, maxPosts: 5, ytMaxMinutes: 30 }),
  "10 min feed": use(600000, 0, 0),
  "10 posts, 40 min YouTube": use(0, 10, 2400000),
  "5 min later": (w) => ({ ...w, at: w.at + 300000 }),
  "next day": (w) => ({ ...w, at: w.at + 86400000 }),
  "switch language": (w) => ({ ...w, settings: { ...w.settings, lang: "en" } }),
};
const seen = new Set(), queue = [{ w: { at: now, settings: undefined }, path: [] }], broken = new Map(), reached = { doneToday: 0, freshDay: 0, raisedWaits: 0 };
const look = (w) => { now = w.at; return { day: LFL.today(), limits: LFL.effectiveLimits(w.settings), feed: LFL.summary(w), yt: LFL.ytSummary(w) }; };
const rule = (ok, name, path) => { if (!ok && !broken.has(name)) broken.set(name, path.join(" → ")); };
let steps = 0;
for (let i = 0; i < queue.length; i++) {
  const { w, path } = queue[i], a = look(w);
  if (path.length === 7) continue;
  for (const [name, act] of Object.entries(ACTIONS)) {
    now = w.at;
    const v = JSON.parse(JSON.stringify(act(w))), b = look(v), p = [...path, name]; // as chrome.storage keeps it
    steps++;
    if (a.day === b.day) {
      rule(FIELDS.every((f) => b.limits[f] <= a.limits[f]), "a limit never gets higher on the same day", p);
      rule(FIELDS.every((f) => b.limits[f] <= wish(v)[f]), "a lower limit applies at once", p);
      rule(a.feed.mode !== "done" || b.feed.mode === "done", "a used-up feed stays closed until midnight", p);
      rule(a.yt.mode !== "done" || b.yt.mode === "done", "used-up YouTube stays closed until midnight", p);
      if (b.feed.mode === "done") reached.doneToday++;
      if (FIELDS.some((f) => b.limits[f] < wish(v)[f])) reached.raisedWaits++;
    } else {
      rule(FIELDS.every((f) => b.limits[f] === wish(v)[f]), "the next day has the limits last asked for", p);
      rule(b.feed.mode === "open" && b.yt.usedMs === 0, "the next day starts anew", p);
      reached.freshDay++;
    }
    const key = JSON.stringify(v);
    if (!seen.has(key)) { seen.add(key); queue.push({ w: v, path: p }); }
  }
}
for (const [name, n] of Object.entries(reached)) rule(n > 0, `the walk never reaches: ${name}`, []);
for (const [name, path] of broken) console.log(`FAIL  ${name}  — ${path}`);
console.log(broken.size ? `\n${broken.size} FAILED` : `PASS  limits: ${queue.length} states, ${steps} steps`);
process.exit(broken.size ? 1 : 0);
