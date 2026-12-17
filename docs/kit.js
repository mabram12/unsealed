"use strict";
// Shared helpers for the web versions of the utility apps.
const K = (() => {
  const ns = document.documentElement.dataset.app || "app";
  const get = (k, d) => { try { const v = localStorage.getItem(ns + "." + k); return v == null ? d : JSON.parse(v); } catch { return d; } };
  const set = (k, v) => { try { localStorage.setItem(ns + "." + k, JSON.stringify(v)); } catch {} };
  const esc = (s) => String(s == null ? "" : s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const uid = () => Math.random().toString(36).slice(2, 10) + Date.now().toString(36);
  let tt;
  function toast(m) { let t = document.querySelector(".toast"); if (!t) { t = document.createElement("div"); t.className = "toast"; document.body.appendChild(t); } t.textContent = m; t.classList.add("on"); clearTimeout(tt); tt = setTimeout(() => t.classList.remove("on"), 1800); }
  function sheet(title, html, { onSave, saveLabel = "Save", onOpen } = {}) {
    closeSheet();
    const bg = document.createElement("div"); bg.className = "sheet-bg"; bg.id = "sheet";
    bg.innerHTML = `<div class="sheet"><div class="bar"><button class="ghost" data-x>Cancel</button><b>${title}</b>${onSave ? `<button class="ghost" data-s style="font-weight:700">${saveLabel}</button>` : "<span style='width:60px'></span>"}</div>${html}</div>`;
    bg.addEventListener("click", (e) => { if (e.target === bg || e.target.hasAttribute("data-x")) closeSheet(); if (e.target.hasAttribute("data-s")) { if (onSave() !== false) closeSheet(); } });
    document.body.appendChild(bg); if (onOpen) onOpen(bg);
    return bg;
  }
  function closeSheet() { const s = document.getElementById("sheet"); if (s) s.remove(); }
  const day = (d = new Date()) => { const x = new Date(d); x.setHours(0, 0, 0, 0); return x; };
  const iso = (d) => { const x = new Date(d); return `${x.getFullYear()}-${String(x.getMonth() + 1).padStart(2, "0")}-${String(x.getDate()).padStart(2, "0")}`; };
  const parse = (s) => { const [y, m, dd] = s.split("-").map(Number); return new Date(y, m - 1, dd); };
  const addDays = (d, n) => { const x = new Date(d); x.setDate(x.getDate() + n); return x; };
  const addMonths = (d, n) => { const x = new Date(d), dd = x.getDate(); x.setDate(1); x.setMonth(x.getMonth() + n); const last = new Date(x.getFullYear(), x.getMonth() + 1, 0).getDate(); x.setDate(Math.min(dd, last)); return x; };
  const diffDays = (a, b) => Math.round((day(b) - day(a)) / 86400000);
  const fmtDate = (d, o = { month: "short", day: "numeric" }) => new Date(d).toLocaleDateString(undefined, o);
  const money = (n, cur = get("currency", "USD")) => { try { return new Intl.NumberFormat(undefined, { style: "currency", currency: cur }).format(n || 0); } catch { return "$" + (n || 0).toFixed(2); } };
  function download(name, text, type = "text/csv") { const a = document.createElement("a"); a.href = URL.createObjectURL(new Blob([text], { type })); a.download = name; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 1000); }
  const csv = (rows) => rows.map((r) => r.map((c) => { const s = String(c == null ? "" : c); return /[",\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s; }).join(",")).join("\n");
  function tabs(list, current, onPick) {
    let nav = document.querySelector("nav.tabs");
    if (!nav) { nav = document.createElement("nav"); nav.className = "tabs"; document.body.appendChild(nav); }
    nav.innerHTML = list.map(([id, icon, label]) => `<button data-t="${id}" class="${id === current ? "on" : ""}"><span>${icon}</span>${label}</button>`).join("");
    nav.querySelectorAll("button").forEach((b) => (b.onclick = () => onPick(b.dataset.t)));
  }
  const buzz = (p) => navigator.vibrate && navigator.vibrate(p);
  const val = (id) => { const el = document.getElementById(id); return el ? (el.type === "checkbox" ? el.checked : el.value) : null; };
  async function notifyPermission() { if (!("Notification" in window)) return false; if (Notification.permission === "granted") return true; try { return (await Notification.requestPermission()) === "granted"; } catch { return false; } }
  function notify(title, body) { try { if ("Notification" in window && Notification.permission === "granted") new Notification(title, { body }); } catch {} }
  return { get, set, esc, uid, toast, sheet, closeSheet, day, iso, parse, addDays, addMonths, diffDays, fmtDate, money, download, csv, tabs, buzz, val, notifyPermission, notify };
})();
