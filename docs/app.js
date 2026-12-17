"use strict";
// Unsealed for the web. Capsules stay in this browser (localStorage). Plus locks (place, rough days) are unlocked here.
const SEALS = ["#c2293a", "#295c9e", "#2e805c", "#7a3d9e", "#cc8524", "#26262e"];
const KINDS = { date: ["📅", "A date", "Opens on a day you choose."], birthday: ["🎂", "My birthday", "Opens on a future birthday."],
  place: ["📍", "A place", "Opens when you're back at a spot."], roughDays: ["🌧️", "Rough days", "Opens after a streak of days you mark as rough."] };
const MOODS = { good: ["☀️", "Good", "Love that. Maybe seal a note for a rainier day?"], meh: ["⛅️", "Meh", "Logged. Tomorrow's a fresh page."], rough: ["🌧️", "Rough", "Sorry today was hard. Thanks for being honest with future you."] };
let caps = K.get("caps", []), checks = K.get("checks", {}), viewing = null, lastLoc = null;
const save = () => { try { K.set("caps", caps); return true; } catch { K.toast("Browser storage is full. Try a smaller photo."); return false; } };
const $ = document.getElementById("app");
const todayKey = () => K.iso(K.day());
const status = (c) => (c.opened ? "opened" : c.unlocked ? "ready" : "sealed");
function span(a, b) {
  let ms = Math.abs(b - a); const d = Math.floor(ms / 864e5), h = Math.floor((ms % 864e5) / 36e5), m = Math.floor((ms % 36e5) / 6e4);
  if (d >= 365) { const y = Math.floor(d / 365), mo = Math.floor((d % 365) / 30.4); return `${y} year${y > 1 ? "s" : ""}${mo ? `, ${mo} month${mo > 1 ? "s" : ""}` : ""}`; }
  if (d >= 31) { const mo = Math.floor(d / 30.4), dd = Math.round(d % 30.4); return `${mo} month${mo > 1 ? "s" : ""}${dd ? `, ${dd} day${dd > 1 ? "s" : ""}` : ""}`; }
  if (d) return `${d} day${d > 1 ? "s" : ""}${h ? `, ${h} hour${h > 1 ? "s" : ""}` : ""}`;
  if (h) return `${h} hour${h > 1 ? "s" : ""}, ${m} min`; return `${Math.max(1, m)} minute${m > 1 ? "s" : ""}`;
}
function roughStreak(since) {
  const floor = K.day(new Date(since)); let d = K.day();
  if (!checks[K.iso(d)]) d = K.addDays(d, -1);
  let n = 0; while (d >= floor && checks[K.iso(d)] === "rough") { n++; d = K.addDays(d, -1); } return n;
}
function dist(a, b) { const R = 6371e3, r = Math.PI / 180, x = (b.lon - a.lon) * r * Math.cos(((a.lat + b.lat) / 2) * r), y = (b.lat - a.lat) * r; return Math.hypot(x, y) * R; }
function evaluate(loc) {
  const now = Date.now(), fresh = [];
  for (const c of caps) { if (c.unlocked) continue; const L = c.lock; let met = false;
    if (L.kind === "date" || L.kind === "birthday") met = now >= L.at;
    else if (L.kind === "roughDays") met = roughStreak(c.created) >= L.n;
    else if (L.kind === "place" && loc) met = now - c.created > 36e5 && dist(loc, L) <= (L.r || 150) + (loc.acc || 0);
    if (met) { c.unlocked = now; fresh.push(c); } }
  if (fresh.length) { save(); K.notify("Unsealed", fresh.length === 1 ? `“${fresh[0].title}” is ready to open.` : `${fresh.length} capsules are ready to open.`); }
  return fresh;
}
function lockText(c) {
  const L = c.lock, st = status(c);
  if (st === "opened") return `Opened ${K.fmtDate(c.opened, { month: "short", day: "numeric", year: "numeric" })} · sealed for ${span(c.created, c.unlocked || c.opened)}`;
  if (st === "ready") return "Ready to open ✨";
  if (L.kind === "date" || L.kind === "birthday") return `${L.kind === "birthday" ? "🎂 Birthday · " : ""}Opens in ${span(Date.now(), L.at)}`;
  if (L.kind === "place") return `📍 Opens at ${K.esc(L.name || "a saved spot")}`;
  return `🌧️ Opens after ${L.n} rough days in a row · ${roughStreak(c.created)}/${L.n}`;
}
function render() {
  document.getElementById("fab").style.display = viewing ? "none" : "";
  if (viewing) return detail();
  const order = { ready: 0, sealed: 1, opened: 2 }, list = caps.slice().sort((a, b) => order[status(a)] - order[status(b)] || (a.lock.at || 9e15) - (b.lock.at || 9e15));
  const today = checks[todayKey()], week = [...Array(7)].map((_, i) => K.addDays(K.day(), i - 6));
  $.innerHTML = `<header class="top"><h1>Unsealed</h1><button class="ghost" onclick="settings()">⚙︎</button></header>
    <div class="card"><b>How was today?</b><div class="moods" style="margin-top:10px">${Object.entries(MOODS).map(([k, m]) => `<button class="${today === k ? "on" : ""}" onclick="checkIn('${k}')"><span>${m[0]}</span>${m[1]}</button>`).join("")}</div>
      ${today ? `<p class="small" style="margin:10px 0 0">${MOODS[today][2]}</p>` : ""}
      <div class="week">${week.map((d) => `<div>${checks[K.iso(d)] ? MOODS[checks[K.iso(d)]][0] : "·"}<small>${d.toLocaleDateString(undefined, { weekday: "narrow" })}</small></div>`).join("")}</div></div>
    ${caps.some((c) => !c.unlocked && c.lock.kind === "place") ? `<button class="gray wide" onclick="checkPlace()">📍 Check if I'm at a capsule's place</button>` : ""}
    ${list.length ? list.map((c) => `<div class="cap ${status(c)}" onclick="viewing='${c.id}';render();scrollTo(0,0)"><div class="seal" style="--c:${SEALS[c.seal % 6]};${status(c) === "opened" ? "opacity:.45" : ""}">${K.esc((c.title[0] || "U").toUpperCase())}</div>
        <div class="grow"><b>${K.esc(c.title)}</b><span class="small">${lockText(c)}</span></div></div>`).join("")
      : `<div class="empty"><div class="e">💌</div>No capsules yet.<br>Write a letter to future you, seal it,<br>and choose what opens it.<br><br><button onclick="create()">Write your first</button></div>`}
    <div style="height:70px"></div>`;
}
function checkIn(m) { checks[todayKey()] = m; K.set("checks", checks); K.buzz(); const f = evaluate(lastLoc); render(); if (f.length) K.toast("A capsule just unsealed ✨"); }
function checkPlace() {
  if (!navigator.geolocation) return K.toast("Location isn't available in this browser");
  K.toast("Finding you…");
  navigator.geolocation.getCurrentPosition((p) => { lastLoc = { lat: p.coords.latitude, lon: p.coords.longitude, acc: p.coords.accuracy };
    const f = evaluate(lastLoc); render(); K.toast(f.length ? "You're here. A capsule unsealed ✨" : "Not at any capsule's place yet"); }, () => K.toast("Couldn't get your location"), { enableHighAccuracy: true, timeout: 15000 });
}
function detail() {
  const c = caps.find((x) => x.id === viewing); if (!c) { viewing = null; return render(); }
  const st = status(c), back = `<header class="top"><button class="ghost" onclick="viewing=null;render()">‹ Capsules</button><button class="ghost" onclick="capMenu('${c.id}')">•••</button></header>`;
  if (st === "opened") {
    $.innerHTML = back + `<p class="small" style="text-align:center">Sealed ${K.fmtDate(c.created, { month: "long", day: "numeric", year: "numeric" })} · opened ${K.fmtDate(c.opened, { month: "long", day: "numeric", year: "numeric" })}</p>
      <div class="letter"><h2 style="margin:0 0 12px">${K.esc(c.title)}</h2>${K.esc(c.msg)}${c.photo ? `<img src="${c.photo}" alt="">` : ""}</div><div style="height:30px"></div>`;
    return;
  }
  $.innerHTML = back + `<div class="big-seal"><div class="seal" id="bseal" style="--s:150px;--c:${SEALS[c.seal % 6]}">${K.esc((c.title[0] || "U").toUpperCase())}</div>
    <h1 style="margin:0">${K.esc(c.title)}</h1><p class="sub" style="margin:0">Sealed ${K.fmtDate(c.created, { month: "long", day: "numeric", year: "numeric" })}</p>
    <div class="card" style="width:100%">${lockText(c)}${c.lock.kind === "date" || c.lock.kind === "birthday" ? `<div class="small" style="margin-top:4px">${K.fmtDate(c.lock.at, { weekday: "long", month: "long", day: "numeric", year: "numeric" })}</div>` : ""}</div>
    ${st === "ready" ? `<button class="wide" onclick="breakSeal('${c.id}')">Break the seal</button>` : `<p class="small">No peeking. It'll open when the time is right.</p>`}
    ${st === "sealed" && c.lock.kind === "place" ? `<button class="gray wide" onclick="checkPlace()">📍 I'm here, check now</button>` : ""}</div>`;
}
function breakSeal(id) {
  const s = document.getElementById("bseal"); s.classList.add("crack"); K.buzz(30);
  setTimeout(() => { const c = caps.find((x) => x.id === id); c.opened = Date.now(); save(); render(); }, 700);
}
function capMenu(id) {
  const c = caps.find((x) => x.id === id);
  K.sheet("Capsule", `<p class="sub" style="margin:4px">${K.esc(c.title)}</p>
    <button class="danger wide" onclick="if(confirm('Delete this capsule? It can\\'t be recovered.')){caps=caps.filter(x=>x.id!=='${id}');save();K.closeSheet();viewing=null;render()}">Delete capsule</button>`);
}
let draft = null;
function create() {
  draft = { kind: "date", seal: Math.floor(Math.random() * 6), photo: null, place: null };
  const inYear = K.iso(K.addMonths(K.day(), 12));
  K.sheet("New capsule", `<div class="form"><div class="field"><input id="f-t" placeholder="Title (e.g. Dear 30-year-old me)"></div>
      <div class="field"><textarea id="f-m" rows="8" placeholder="Write to future you…"></textarea></div></div>
    <button class="gray wide" onclick="document.getElementById('photo').click()" id="f-ph">📷 Add a photo</button>
    <div class="sec">What opens it?</div><div class="kinds">${Object.entries(KINDS).map(([k, v]) => `<div data-k="${k}" class="${k === "date" ? "on" : ""}" onclick="pickKind('${k}')"><b>${v[0]} ${v[1]}</b><span>${v[2]}</span></div>`).join("")}</div>
    <div id="lockopts" style="margin-top:12px"></div>
    <div class="sec">Wax seal</div><div class="swatches">${SEALS.map((c, i) => `<div class="seal ${i === draft.seal ? "on" : ""}" style="--c:${c}" onclick="draft.seal=${i};document.querySelectorAll('.swatches .seal').forEach((e,j)=>e.classList.toggle('on',j===${i}))"></div>`).join("")}</div>`,
    { saveLabel: "Seal", onSave: seal });
  window._inYear = inYear; pickKind("date");
}
function pickKind(k) {
  draft.kind = k; document.querySelectorAll(".kinds div").forEach((d) => d.classList.toggle("on", d.dataset.k === k));
  const o = document.getElementById("lockopts");
  if (k === "date") o.innerHTML = `<div class="form"><div class="field"><label>Open on</label><input id="f-d" type="date" min="${K.iso(K.addDays(K.day(), 1))}" value="${_inYear}"></div></div>
    <div class="chips">${[["1 month", 1], ["6 months", 6], ["1 year", 12], ["5 years", 60]].map(([l, m]) => `<span class="chip" onclick="document.getElementById('f-d').value=K.iso(K.addMonths(K.day(),${m}))">${l}</span>`).join("")}</div>`;
  else if (k === "birthday") o.innerHTML = `<div class="form"><div class="field"><label>My birthday</label><input id="f-b" type="date" value="${K.get("bday", "")}"></div>
    <div class="field"><label>Open on my</label><select id="f-by">${[1, 2, 3, 5, 10].map((n) => `<option value="${n}">${n === 1 ? "next" : n + (n === 2 ? "nd" : n === 3 ? "rd" : "th") + " from now"} birthday</option>`).join("")}</select></div></div>`;
  else if (k === "place") o.innerHTML = `<button class="gray wide" onclick="usePlace()">📍 Use where I am now</button><div id="f-pl" class="small" style="margin:6px 4px">${draft.place ? "Spot saved ✓" : "It opens when you come back here (at least an hour from now)."}</div>
    <div class="form"><div class="field"><label>Name this place</label><input id="f-pn" placeholder="Grandma's porch"></div>
    <div class="field"><label>Radius</label><select id="f-r">${[100, 150, 300, 1000].map((r) => `<option value="${r}" ${r === 150 ? "selected" : ""}>${r < 1000 ? r + " m" : "1 km"}</option>`).join("")}</select></div></div>`;
  else o.innerHTML = `<div class="form"><div class="field"><label>Rough days in a row</label><select id="f-n">${[2, 3, 4, 5, 7].map((n) => `<option ${n === 3 ? "selected" : ""}>${n}</option>`).join("")}</select></div></div>
    <p class="small" style="margin:6px 4px">Mark days with the check-in on the home screen. Only days after you seal it count.</p>`;
}
function usePlace() {
  if (!navigator.geolocation) return K.toast("Location isn't available here");
  document.getElementById("f-pl").textContent = "Finding you…";
  navigator.geolocation.getCurrentPosition((p) => { draft.place = { lat: p.coords.latitude, lon: p.coords.longitude }; document.getElementById("f-pl").textContent = `Spot saved ✓ (±${Math.round(p.coords.accuracy)} m)`; },
    () => { document.getElementById("f-pl").textContent = "Couldn't get your location. Allow location for this site and try again."; }, { enableHighAccuracy: true, timeout: 15000 });
}
document.getElementById("photo").addEventListener("change", (e) => {
  const f = e.target.files[0]; if (!f) return; const img = new Image();
  img.onload = () => { const s = Math.min(1, 900 / Math.max(img.width, img.height)), cv = document.createElement("canvas"); cv.width = img.width * s; cv.height = img.height * s;
    cv.getContext("2d").drawImage(img, 0, 0, cv.width, cv.height); draft.photo = cv.toDataURL("image/jpeg", 0.75); URL.revokeObjectURL(img.src);
    const b = document.getElementById("f-ph"); if (b) b.textContent = "📷 Photo added ✓"; };
  img.src = URL.createObjectURL(f); e.target.value = "";
});
function seal() {
  const title = K.val("f-t").trim(), msg = K.val("f-m").trim();
  if (!title || !msg) { K.toast("Add a title and a message"); return false; }
  let lock = { kind: draft.kind };
  if (draft.kind === "date") { const d = K.val("f-d"); if (!d || K.parse(d) <= K.day()) { K.toast("Pick a day in the future"); return false; } lock.at = +K.parse(d) + 9 * 36e5; }
  else if (draft.kind === "birthday") { const b = K.val("f-b"); if (!b) { K.toast("Add your birthday"); return false; } K.set("bday", b);
    const bd = K.parse(b), now = K.day(); let at = new Date(now.getFullYear(), bd.getMonth(), bd.getDate()); if (at <= now) at.setFullYear(at.getFullYear() + 1);
    at.setFullYear(at.getFullYear() + (+K.val("f-by") - 1)); lock.at = +at + 9 * 36e5; }
  else if (draft.kind === "place") { if (!draft.place) { K.toast("Save the spot first"); return false; } Object.assign(lock, draft.place, { name: K.val("f-pn").trim() || "a saved spot", r: +K.val("f-r") }); }
  else lock.n = +K.val("f-n");
  caps.push({ id: K.uid(), title, msg, photo: draft.photo, created: Date.now(), lock, seal: draft.seal, unlocked: null, opened: null });
  if (!save()) { caps.pop(); return false; }
  render(); K.toast("Sealed 🔏"); K.notifyPermission();
}
function settings() {
  K.sheet("Settings", `<div class="list"><div class="item" onclick="K.notifyPermission().then(ok=>K.toast(ok?'Notifications on':'Not allowed in this browser'))">🔔<div class="grow">Notify me when a capsule unseals</div></div>
      <div class="item" onclick="K.download('unsealed-backup.json',JSON.stringify({caps,checks}),'application/json')">📦<div class="grow">Download a backup</div></div>
      <div class="item" style="color:var(--red)" onclick="if(confirm('Delete every capsule and check-in on this device?')){caps=[];checks={};save();K.set('checks',checks);K.closeSheet();render()}">🗑️<div class="grow">Delete everything</div></div></div>
    <p class="small" style="text-align:center;margin:14px">Capsules are kept in this browser only. Clearing site data deletes them, so download a backup now and then. Place and rough-day locks are unlocked on the web.<br><a href="https://github.com/mabram12/unsealed" style="color:var(--acc)">Source on GitHub</a></p>`);
}
evaluate(null); render();
setInterval(() => { if (evaluate(lastLoc).length || !viewing) render(); }, 60000);
