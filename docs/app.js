"use strict";
// Streakly for the web. Same streak rules as Streakly/Core/Stats.swift. Data lives in this browser.
const COLORS = { orange: "#ff9500", red: "#ff3b30", green: "#34c759", blue: "#007aff", purple: "#af52de", teal: "#30b0c7", pink: "#ff2d55", indigo: "#5856d6", mint: "#00c7be", yellow: "#ffcc00", brown: "#a2845e", graphite: "#5c6373" };
const EMOJIS = "✅💧📚🚶🧘💪📵✍️🦷🏃🥗🍎😴🎸🎨💊🧹🌱☀️🙏💰📝🧠🚭🍷☕️🛏️📞🐶🚴🏊".match(/\p{Extended_Pictographic}\uFE0F?/gu);
const STARTERS = [["Drink water", "💧", "blue", { t: "daily" }, 8], ["Read 10 pages", "📚", "purple", { t: "daily" }, 1], ["Walk 8,000 steps", "🚶", "green", { t: "daily" }, 1], ["Meditate", "🧘", "teal", { t: "daily" }, 1],
  ["Work out", "💪", "red", { t: "week", n: 3 }, 1], ["No phone in bed", "📵", "purple", { t: "daily" }, 1], ["Journal", "✍️", "orange", { t: "days", d: [2, 3, 4, 5, 6] }, 1], ["Floss", "🦷", "red", { t: "daily" }, 1]];
const WD = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
let habits = K.get("habits", null), tab = "today", sel = K.iso(new Date()), detail = null;
const save = () => K.set("habits", habits);
const $ = document.getElementById("app");
const today = () => K.iso(new Date());
const wday = (key) => K.parse(key).getDay() + 1; // 1 = Sunday
const isDue = (h, key) => h.sched.t !== "days" || h.sched.d.includes(wday(key));
const count = (h, key) => h.log[key] || 0, done = (h, key) => count(h, key) >= h.target;
function summary(s) {
  if (s.t === "daily") return "Every day";
  if (s.t === "week") return s.n === 1 ? "Once a week" : `${s.n}× a week`;
  const d = s.d.slice().sort().join(); if (d === "2,3,4,5,6") return "Weekdays"; if (d === "1,7") return "Weekends"; if (s.d.length === 7) return "Every day";
  return s.d.slice().sort().map((x) => WD[x - 1]).join(", ");
}
const MILESTONES = [3, 7, 14, 30, 50, 100, 200, 365];
function tapHabit(h, key) {
  const c = count(h, key), v = c >= h.target ? 0 : c + 1; if (v) h.log[key] = v; else delete h.log[key]; save(); K.buzz(v >= h.target ? [15, 30, 15] : 8);
  if (v >= h.target && key === today()) { const s = streak(h); if (MILESTONES.includes(s)) { setTimeout(() => { confetti(); K.toast(`${h.emoji} ${s}-${h.sched.t === "week" ? "week" : "day"} streak! Milestone unlocked 🏅`); }, 250); } }
}
function badges(h) {
  const b = best(h);
  return `<div class="badges">${MILESTONES.map((m) => `<div class="${b >= m ? "on" : ""}"><span>${b >= m ? "🏅" : "🔒"}</span>${m}${h.sched.t === "week" ? "w" : "d"}</div>`).join("")}</div>`;
}
function firstDay(h) { const ks = Object.keys(h.log).sort(); return ks[0] && ks[0] < h.created ? ks[0] : h.created; }
function periods(h) {
  const t = today(), start = [firstDay(h), K.iso(K.addDays(new Date(), -3 * 366))].sort()[1], days = [];
  for (let d = K.parse(start); K.iso(d) <= t; d = K.addDays(d, 1)) days.push(K.iso(d));
  if (h.sched.t !== "week") return days.filter((k) => isDue(h, k)).map((k) => ({ ok: done(h, k), cur: k === t }));
  const weeks = [];
  for (const k of days) { const d = K.parse(k), ws = K.iso(K.addDays(d, -((d.getDay() + 6) % 7))), dn = done(h, k) ? 1 : 0; if (weeks.length && weeks[weeks.length - 1].s === ws) weeks[weeks.length - 1].n += dn; else weeks.push({ s: ws, n: dn }); }
  return weeks.map((w, i) => ({ ok: w.n >= h.sched.n, cur: i === weeks.length - 1 }));
}
function streak(h) { let c = 0; for (const p of periods(h).reverse()) { if (p.ok) c++; else if (p.cur) continue; else break; } return c; }
function best(h) { let b = 0, r = 0; for (const p of periods(h)) { if (p.ok) { r++; b = Math.max(b, r); } else if (!p.cur) r = 0; } return b; }
const unit = (h, n) => (h.sched.t === "week" ? (n === 1 ? "1 week" : `${n} weeks`) : n === 1 ? "1 day" : `${n} days`);
function rate(h, days = 30) {
  const t = today(), from = [firstDay(h), K.iso(K.addDays(new Date(), -(days - 1)))].sort()[1], span = [];
  for (let d = K.parse(from); K.iso(d) <= t; d = K.addDays(d, 1)) span.push(K.iso(d));
  if (h.sched.t === "week") { const dn = span.filter((k) => done(h, k)).length; return Math.min(1, dn / Math.max(1, Math.ceil(span.length / 7 * h.sched.n))); }
  let due = 0, dn = 0; for (const k of span) { if (!isDue(h, k)) continue; const c = done(h, k); if (k === t && !c) continue; due++; if (c) dn++; }
  return due ? dn / due : 0;
}
const total = (h) => Object.values(h.log).filter((v) => v >= h.target).length;
const active = () => habits.filter((h) => !h.archived);

function ring(h, key, size = 52) {
  const p = Math.min(1, count(h, key) / h.target), C = 2 * Math.PI * 22, col = COLORS[h.color];
  return `<div class="ringbtn" onclick="event.stopPropagation();tapHabit(habits.find(x=>x.id==='${h.id}'),'${key}');checkPerfect('${key}');render()"><svg viewBox="0 0 52 52"><circle cx="26" cy="26" r="22" fill="${p >= 1 ? col : "none"}" fill-opacity="${p >= 1 ? 0.2 : 0}" stroke="var(--line)" stroke-width="5"/>
    <circle cx="26" cy="26" r="22" fill="none" stroke="${col}" stroke-width="5" stroke-linecap="round" stroke-dasharray="${C}" stroke-dashoffset="${C * (1 - p)}"/></svg><span>${p >= 1 ? "✓" : h.emoji}</span></div>`;
}
function checkPerfect(key) {
  const due = active().filter((h) => isDue(h, key) && h.sched.t !== "week");
  if (due.length && due.every((h) => done(h, key)) && K.get("perfect", "") !== key) { K.set("perfect", key); confetti(); K.toast("Perfect day! 🎉"); }
}
function confetti() { const c = document.createElement("div"); c.className = "confetti"; for (let i = 0; i < 70; i++) { const p = document.createElement("i"); p.style.left = Math.random() * 100 + "vw"; p.style.background = Object.values(COLORS)[i % 12]; p.style.animationDuration = 1.8 + Math.random() * 2 + "s"; p.style.animationDelay = Math.random() * 0.6 + "s"; c.appendChild(p); } document.body.appendChild(c); setTimeout(() => c.remove(), 4500); }

function setTab(t) { tab = t; detail = null; render(); window.scrollTo(0, 0); }
function render() {
  if (!habits) return onboarding();
  K.tabs([["today", "✅", "Today"], ["habits", "📋", "Habits"], ["progress", "📈", "Progress"], ["settings", "⚙️", "Settings"]], tab, setTab);
  if (detail) return habitDetail();
  ({ today: todayView, habits: habitsView, progress, settings })[tab]();
}
function onboarding() {
  const picked = window._picked = window._picked || new Set([0, 1, 4]);
  $.innerHTML = `<div style="text-align:center;padding-top:30px"><div style="font-size:60px">🔥</div><h1>Streakly</h1><p class="sub">Build habits one day at a time. Pick up to three to start with. You can add your own later.</p></div>
    <div class="list">${STARTERS.map((s, i) => `<div class="item" onclick="_picked.has(${i})?_picked.delete(${i}):_picked.size<3&&_picked.add(${i});render()"><div class="icon" style="background:${COLORS[s[2]]}33">${s[1]}</div><div class="grow"><b>${s[0]}</b><span class="small">${summary(s[3])}${s[4] > 1 ? ` · ${s[4]}× a day` : ""}</span></div>${picked.has(i) ? "✅" : "⚪️"}</div>`).join("")}</div>
    <button class="wide" onclick="habits=[..._picked].map(i=>{const s=STARTERS[i];return{id:K.uid(),name:s[0],emoji:s[1],color:s[2],sched:s[3],target:s[4],created:today(),archived:false,log:{}}});save();render()">Get started</button>`;
}
function todayView() {
  const days = [...Array(7)].map((_, i) => K.iso(K.addDays(new Date(), i - 6))), list = active().filter((h) => isDue(h, sel));
  const doneN = list.filter((h) => done(h, sel)).length;
  $.innerHTML = `<header class="top"><h1>${sel === today() ? "Today" : K.fmtDate(K.parse(sel), { weekday: "long" })}</h1><button class="round" onclick="edit()">＋</button></header>
    <div class="week">${days.map((k) => { const due = active().filter((h) => isDue(h, k) && h.sched.t !== "week"), full = due.length && due.every((h) => done(h, k));
      return `<div class="${k === sel ? "on" : ""}" onclick="sel='${k}';render()">${WD[K.parse(k).getDay()].slice(0, 1)}<b>${K.parse(k).getDate()}</b><div class="ring ${full ? "full" : ""}"></div></div>`; }).join("")}</div>
    ${list.length ? `<div class="sub" style="margin:0 4px">${doneN} of ${list.length} done${sel !== today() ? " · filling in a past day" : ""}</div>
      ${list.map((h) => { const s = streak(h); return `<div class="habit" onclick="detail='${h.id}';render()">${ring(h, sel)}<div class="grow"><b>${K.esc(h.name)}</b><span class="small">${h.target > 1 ? `${count(h, sel)} / ${h.target} · ` : ""}${summary(h.sched)}</span></div>
        <div class="right">${s ? `🔥 <b style="display:inline">${s}${h.sched.t === "week" ? "w" : ""}</b>` : ""}</div></div>`; }).join("")}`
      : `<div class="empty"><div class="e">🌤️</div>Nothing due ${sel === today() ? "today" : "that day"}.<br><br><button onclick="edit()">Add a habit</button></div>`}`;
}
function habitsView() {
  const arch = habits.filter((h) => h.archived);
  $.innerHTML = `<header class="top"><h1>Habits</h1><button class="round" onclick="edit()">＋</button></header>
    <div class="list">${active().map((h, i) => `<div class="item" onclick="detail='${h.id}';render()"><div class="icon" style="background:${COLORS[h.color]}33">${h.emoji}</div><div class="grow"><b>${K.esc(h.name)}</b><span class="small">${summary(h.sched)} · 🔥 ${unit(h, streak(h))}</span></div>
      <span onclick="event.stopPropagation();move(${i},-1)" style="padding:4px">▲</span><span onclick="event.stopPropagation();move(${i},1)" style="padding:4px">▼</span></div>`).join("") || `<div class="item"><span class="sub">No habits yet.</span></div>`}</div>
    ${arch.length ? `<div class="sec">Archived</div><div class="list">${arch.map((h) => `<div class="item" onclick="detail='${h.id}';render()" style="opacity:.6"><div class="icon" style="background:${COLORS[h.color]}33">${h.emoji}</div><div class="grow"><b>${K.esc(h.name)}</b></div></div>`).join("")}</div>` : ""}`;
}
function move(i, d) { const a = active(), j = i + d; if (j < 0 || j >= a.length) return; const x = habits.indexOf(a[i]), y = habits.indexOf(a[j]); [habits[x], habits[y]] = [habits[y], habits[x]]; save(); render(); }
function heatmap(h, weeks = 20) {
  const end = K.day(), cells = [];
  const s0 = K.addDays(end, -(weeks * 7) + (6 - ((end.getDay() + 6) % 7)) + 1);
  for (let d = s0; d <= end; d = K.addDays(d, 1)) { const k = K.iso(d), p = Math.min(1, count(h, k) / h.target); cells.push(`<i title="${k}" style="${p ? `background:${COLORS[h.color]};opacity:${0.35 + 0.65 * p}` : ""}"></i>`); }
  return `<div class="heat">${cells.join("")}</div>`;
}
function habitDetail() {
  const h = habits.find((x) => x.id === detail); if (!h) { detail = null; return render(); }
  $.innerHTML = `<header class="top"><button class="ghost" onclick="detail=null;render()">‹ Back</button><button class="ghost" onclick="edit('${h.id}')">Edit</button></header>
    <div style="text-align:center"><div style="font-size:54px">${h.emoji}</div><h1 style="margin:4px 0">${K.esc(h.name)}</h1><div class="sub">${summary(h.sched)}${h.target > 1 ? ` · ${h.target}× a day` : ""}</div></div>
    <div class="grid2" style="margin-top:14px"><div class="card"><div class="small">Current streak</div><b style="font-size:22px">🔥 ${unit(h, streak(h))}</b></div><div class="card"><div class="small">Best streak</div><b style="font-size:22px">🏆 ${unit(h, best(h))}</b></div>
      <div class="card"><div class="small">Last 30 days</div><b style="font-size:22px">${Math.round(rate(h) * 100)}%</b></div><div class="card"><div class="small">Total check-ins</div><b style="font-size:22px">${total(h)}</b></div></div>
    <div class="sec">History</div><div class="card">${heatmap(h)}</div>
    <div class="sec">Milestones</div><div class="card">${badges(h)}</div>
    <button class="gray wide" onclick="const x=habits.find(x=>x.id==='${h.id}');x.archived=!x.archived;save();detail=null;render()">${h.archived ? "Unarchive" : "Archive"}</button>
    <button class="danger wide" onclick="if(confirm('Delete this habit and its history?')){habits=habits.filter(x=>x.id!=='${h.id}');save();detail=null;render()}">Delete habit</button>`;
}
function progress() {
  const days = [...Array(14)].map((_, i) => K.iso(K.addDays(new Date(), i - 13)));
  const pct = days.map((k) => { const due = active().filter((h) => isDue(h, k) && h.sched.t !== "week" && k >= firstDay(h)); return due.length ? due.filter((h) => done(h, k)).length / due.length : 0; });
  const board = active().map((h) => [h, streak(h)]).sort((a, b) => b[1] - a[1]);
  $.innerHTML = `<header class="top"><h1>Progress</h1></header>
    <div class="sec">Daily completion · last 14 days</div><div class="card"><div class="bars">${days.map((k, i) => `<div><i style="height:${pct[i] * 100}%;background:${pct[i] >= 1 ? "var(--green)" : "var(--acc)"}"></i>${K.parse(k).getDate()}</div>`).join("")}</div></div>
    <div class="sec">Streak leaderboard</div><div class="list">${board.map(([h, s], i) => `<div class="item" onclick="detail='${h.id}';render()"><b style="width:22px">${["🥇", "🥈", "🥉"][i] || i + 1}</b><div class="grow"><b>${h.emoji} ${K.esc(h.name)}</b></div><b>${unit(h, s)}</b></div>`).join("") || `<div class="item sub">Add habits to see a leaderboard.</div>`}</div>`;
}
function settings() {
  $.innerHTML = `<header class="top"><h1>Settings</h1></header>
    <div class="list"><div class="item" onclick="exportCSV()">📤<div class="grow">Export check-ins (CSV)</div>›</div>
      <div class="item" onclick="backup()">💾<div class="grow">Back up habits (file)</div>›</div>
      <div class="item" onclick="document.getElementById('restoreFile').click()">📥<div class="grow">Restore from a backup</div>›</div>
      <div class="item" onclick="if(confirm('Delete all habits on this device?')){habits=null;K.set('habits',null);render()}" style="color:var(--red)">🗑️<div class="grow">Reset everything</div></div></div>
    <input type="file" id="restoreFile" accept=".json,application/json" style="display:none" onchange="restore(this.files[0])">
    <p class="small">Backups let you move your habits to another browser or device. Web version of Streakly. Your habits are stored in this browser on this device. All colours and unlimited habits are unlocked here. Reminders are only available in the iPhone app.</p>`;
}
function backup() { K.download(`streakly-backup-${today()}.json`, JSON.stringify({ app: "streakly", version: 1, saved: new Date().toISOString(), habits }, null, 1), "application/json"); K.toast("Backup saved"); }
async function restore(file) {
  if (!file) return;
  try {
    const d = JSON.parse(await file.text());
    const list = Array.isArray(d) ? d : d.habits;
    if (!Array.isArray(list) || !list.every((h) => h && h.id && h.name && h.sched && h.log)) throw new Error("bad");
    if (!confirm(`Replace your habits with the ${list.length} in this backup?`)) return;
    habits = list; save(); K.toast("Habits restored"); render();
  } catch { K.toast("That file isn't a Streakly backup"); }
}
function exportCSV() { const rows = [["Habit", "Date", "Count", "Target", "Done"]]; habits.forEach((h) => Object.keys(h.log).sort().forEach((k) => rows.push([h.name, k, h.log[k], h.target, h.log[k] >= h.target]))); K.download("streakly.csv", K.csv(rows)); }
function edit(id) {
  const ex = habits.find((h) => h.id === id), h = ex ? JSON.parse(JSON.stringify(ex)) : { id: K.uid(), name: "", emoji: "✅", color: "orange", sched: { t: "daily" }, target: 1, created: today(), archived: false, log: {} };
  window._h = h;
  const draw = () => {
    const bg = document.querySelector("#sheet .sheet .body"); if (!bg) return;
    bg.innerHTML = `<div class="form"><div class="field"><label>Name</label><input id="h-name" value="${K.esc(h.name)}" placeholder="Drink water" oninput="_h.name=this.value"></div></div>
      <div class="sec">Icon</div><div class="form"><div class="emojis">${EMOJIS.map((e) => `<span class="${e === h.emoji ? "on" : ""}" onclick="_h.emoji='${e}';_draw()">${e}</span>`).join("")}</div></div>
      <div class="sec">Colour</div><div class="form"><div class="colors">${Object.entries(COLORS).map(([k, c]) => `<i style="background:${c}" class="${k === h.color ? "on" : ""}" onclick="_h.color='${k}';_draw()"></i>`).join("")}</div></div>
      <div class="sec">Schedule</div><div class="seg">${[["daily", "Every day"], ["days", "Weekdays"], ["week", "Per week"]].map(([k, l]) => `<button class="${h.sched.t === k ? "on" : ""}" onclick="_h.sched=${k === "days" ? "{t:'days',d:[2,3,4,5,6]}" : k === "week" ? "{t:'week',n:3}" : "{t:'daily'}"};_draw()">${l}</button>`).join("")}</div>
      ${h.sched.t === "days" ? `<div class="form"><div class="wd">${WD.map((w, i) => `<span class="${h.sched.d.includes(i + 1) ? "on" : ""}" onclick="const d=_h.sched.d,x=${i + 1};_h.sched.d=d.includes(x)?d.filter(y=>y!==x):[...d,x];_draw()">${w[0]}</span>`).join("")}</div></div>` : ""}
      ${h.sched.t === "week" ? `<div class="form"><div class="field"><label>Times a week</label><input type="number" min="1" max="7" value="${h.sched.n}" onchange="_h.sched.n=Math.max(1,Math.min(7,+this.value||1))"></div></div>` : ""}
      <div class="form"><div class="field"><label>Daily target</label><input type="number" min="1" max="50" value="${h.target}" onchange="_h.target=Math.max(1,Math.min(50,+this.value||1))"></div></div>
      <p class="small">A daily target above 1 counts up one tap at a time, like 8 glasses of water.</p>`;
  };
  window._draw = draw;
  K.sheet(ex ? "Edit habit" : "New habit", `<div class="body"></div>`, { onSave: () => {
    if (!h.name.trim()) { K.toast("Give it a name"); return false; }
    if (h.sched.t === "days" && !h.sched.d.length) { K.toast("Pick at least one day"); return false; }
    h.name = h.name.trim(); if (ex) habits[habits.indexOf(ex)] = h; else habits.push(h); save(); render();
  } });
  draw();
}
render();
