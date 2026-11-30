// The pieces both websites share: the guest site (app.js) and the couple site (couple.js).
// Change a header, card, row or box here and it changes on both, so they always match.
// After a change, bump the "?v=" number on "shared.js" at the top of app.js and couple.js.

// ---------- Formatting (matches Format.swift in the app) ----------

export const toDate = (day, time = "12:00") => new Date(`${day}T${(time || "12:00").slice(0, 5)}:00`);
export const fmt = (day, options) => new Intl.DateTimeFormat("en-US", options).format(toDate(day));
export const dayShort = (day) => fmt(day, { weekday: "short", month: "short", day: "numeric" });
export const dayLong = (day) => fmt(day, { weekday: "short", month: "short", day: "numeric", year: "numeric" });

function clock(t) {
  const [h, m] = t.split(":").map(Number);
  return `${h % 12 || 12}${m ? `:${String(m).padStart(2, "0")}` : ""}`;
}
const meridiem = (t) => (Number(t.split(":")[0]) < 12 ? "AM" : "PM");

/** "6–8 PM", or "11 AM–1 PM" when the halves of the day differ. */
export function timeRange(event) {
  if (!event.start) return "Time to be announced";
  if (!event.end) return `${clock(event.start)} ${meridiem(event.start)}`;
  const first = meridiem(event.start) === meridiem(event.end) ? "" : ` ${meridiem(event.start)}`;
  return `${clock(event.start)}${first}–${clock(event.end)} ${meridiem(event.end)}`;
}
/** "Sat, Nov 14 · 7–10 PM" */
export const when = (event) => event.day ? `${dayShort(event.day)} · ${timeRange(event)}` : "Date to be announced";

export const noun = (count, one, many = `${one}s`) => (count === 1 ? one : many);
export const count = (n, one, many) => `${n} ${noun(n, one, many)}`;
export const money = (n) => `$${Number(n).toLocaleString("en-US")}`;

/** Days from today until a date. */
export function daysUntil(day) {
  const today = new Date();
  today.setHours(12, 0, 0, 0);
  return Math.round((toDate(day) - today) / 86_400_000);
}

/** Escapes typed text before it goes into the page. */
export const esc = (text) =>
  String(text ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);

// ---------- Icons (simple line icons, like SF Symbols in the app) ----------

export const icon = (path, size = 24) =>
  `<svg class="icon" width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${path}</svg>`;

export const icons = {
  home: '<path d="M3 11.5 12 4l9 7.5"/><path d="M5.5 9.5V20h13V9.5"/><path d="M10 20v-5h4v5"/>',
  calendar: '<rect x="3.5" y="5" width="17" height="15.5" rx="2.5"/><path d="M3.5 10h17M8 3v4M16 3v4"/>',
  hanger: '<path d="M12 7.5a2 2 0 1 1 2-2"/><path d="M12 7.5v1.5L3.5 15.5a1.4 1.4 0 0 0 .9 2.5h15.2a1.4 1.4 0 0 0 .9-2.5L12 9"/>',
  info: '<circle cx="12" cy="12" r="9"/><path d="M12 11v5.5M12 7.5v.5"/>',
  gift: '<rect x="3.5" y="8" width="17" height="4" rx="1"/><path d="M5 12v8h14v-8M12 8v12"/><path d="M12 8C10.5 4.5 7 4.5 7 6.5S10 8 12 8c2 0 5 .5 5-1.5S13.5 4.5 12 8Z"/>',
  chat: '<path d="M4 5.5h16v10H9l-4 3.5v-3.5H4z"/>',
  chevron: '<path d="m9 6 6 6-6 6"/>',
  back: '<path d="m15 6-6 6 6 6"/>',
  map: '<path d="M9 4 3.5 6v14L9 18l6 2 5.5-2V4L15 6 9 4Z"/><path d="M9 4v14M15 6v14"/>',
  check: '<path d="m5 12.5 4.5 4.5L19 7.5"/>',
  link: '<path d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1"/><path d="M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1"/>',
  bed: '<path d="M3 18v-9M3 14h18v4M21 14v-2.5a2.5 2.5 0 0 0-2.5-2.5H11v5"/><circle cx="7" cy="11.5" r="1.6"/>',
  fund: '<rect x="3" y="6.5" width="18" height="11" rx="2"/><circle cx="12" cy="12" r="2.5"/><path d="M6.5 9.5v5M17.5 9.5v5"/>',
  person: '<circle cx="12" cy="8.5" r="3.5"/><path d="M5 20c.7-3.8 3.4-6 7-6s6.3 2.2 7 6"/>',
  edit: '<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="m13.5 6.5 4 4"/>',
  rings: '<circle cx="9" cy="13" r="5"/><circle cx="15" cy="13" r="5"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  close: '<path d="M6 6l12 12M18 6 6 18"/>',
  camera: '<path d="M4 8h3l1.5-2.5h7L17 8h3v11H4z"/><circle cx="12" cy="13" r="3.5"/>',
  checklist: '<rect x="5" y="4.5" width="14" height="16" rx="2.5"/><path d="M9 3h6v3H9z"/><path d="m9 13 2 2 4-4.5"/>',
  phone: '<path d="M5 4.5h3.5l1.5 4-2 1.5a11 11 0 0 0 6 6l1.5-2 4 1.5V19a1.5 1.5 0 0 1-1.5 1.5A15.5 15.5 0 0 1 3.5 6 1.5 1.5 0 0 1 5 4.5Z"/>',
  mail: '<rect x="3.5" y="5.5" width="17" height="13" rx="2"/><path d="m4 7 8 6 8-6"/>',
  text: '<path d="M4 5.5h16v10H9l-4 3.5v-3.5H4z"/><path d="M8 10.5h8"/>',
  sparkle: '<path d="M12 3v4M12 17v4M3 12h4M17 12h4M6 6l2.5 2.5M15.5 15.5 18 18M6 18l2.5-2.5M15.5 8.5 18 6"/>',
};

export const chevron = `<span class="chevron">${icon(icons.chevron, 18)}</span>`;

// ---------- Headers and rows ----------
// Titles and subtitles are HTML: wrap anything a person typed in esc().

/** The top of a page: large title, a line under it (or above it, as `eyebrow`), and an action on the right. */
export const header = (title, subtitle = "", { eyebrow = "", action = "" } = {}) => `
  <header class="screen-header">
    <div class="stack">
      ${eyebrow ? `<p class="subheadline secondary">${eyebrow}</p>` : ""}
      <h1 class="large-title">${title}</h1>
      ${subtitle ? `<p class="subheadline secondary">${subtitle}</p>` : ""}
    </div>
    ${action}
  </header>`;

export const back = (href, label) => `<a class="back" href="${href}">${icon(icons.back, 20)}${label}</a>`;

export function row({ href, title, subtitle, iconPath, trailing = chevron, newTab = false }) {
  return `
    <a class="row" href="${href}" ${newTab ? 'target="_blank" rel="noopener"' : ""}>
      ${iconPath ? icon(iconPath) : ""}
      <span class="text"><span class="headline">${title}</span>${subtitle ? `<span class="subheadline secondary">${subtitle}</span>` : ""}</span>
      ${trailing}
    </a>`;
}

/** A gift or cash fund in the registry list. */
export const giftRow = ({ href, name, fund, subtitle }) =>
  row({ href, title: esc(name), subtitle, iconPath: fund ? icons.fund : icons.gift });

// ---------- Photos ----------

/**
 * A photo address can end in #pos=X,Y: where to centre the photo (in %) when it's cropped.
 * The couple sets it with "Move photo" on Home. The app ignores the end of the address.
 */
export function photoParts(url) {
  const [src, hash = ""] = String(url ?? "").split("#");
  const m = hash.match(/pos=(\d+(?:\.\d+)?),(\d+(?:\.\d+)?)/);
  return { src, x: m ? Number(m[1]) : 50, y: m ? Number(m[2]) : 30, pos: m ? `${m[1]}% ${m[2]}%` : "50% 30%" };
}

export function couplePhoto(url, alt) {
  if (!url) return "";
  const { src, pos } = photoParts(url);
  return `<img class="cover couple-photo" src="${esc(src)}" style="object-position:${pos}" alt="${esc(alt)}">`;
}

const samplePhotos = {
  "welcome party": "EventWelcomeParty", "rehearsal dinner": "EventRehearsalDinner", "engagement party": "EventEngagementParty",
  "bridal shower": "EventBridalShower", "wedding day": "EventWeddingDay", ceremony: "EventWeddingDay", reception: "EventWeddingDay",
};
/** The event's photo. Without one, a sample photo when its name says what it is (guests only get the name, not the type). */
export function eventPhoto(event) {
  const name = (event.name ?? "").toLowerCase();
  const kind = Object.keys(samplePhotos).find((k) => name.includes(k));
  return event.photo || (kind ? `images/${samplePhotos[kind]}.jpg` : "");
}

// ---------- Events ----------
// Events here use the guest site's names (start, dressCode, …). The couple site converts with asEvent().

export function eventCard(event, { badge, note, date = when(event) }) {
  const photo = eventPhoto(event);
  return `
    <a class="card event-card" href="#/event/${event.id}">
      <div class="top">
        ${photo ? `<img class="thumb" src="${esc(photo)}" alt="" loading="lazy">`
          : `<span class="thumb" aria-hidden="true">${icon(icons.calendar, 24)}</span>`}
        <div class="stack tight">
          <span class="title3">${esc(event.name)}</span>
          <span class="subheadline secondary">${date}</span>
          ${event.venue ? `<span class="subheadline secondary">${esc(event.venue)}</span>` : ""}
        </div>
      </div>
      <div class="bottom">${badge}<span class="footnote secondary">${note}</span></div>
    </a>`;
}

/** The large card for the next event on Home: photo on top, then the details. */
export function nextEventCard(event, { note = "" } = {}) {
  const photo = eventPhoto(event);
  const days = daysUntil(event.day);
  const soon = days < 0 ? "" : days === 0 ? "Today" : days === 1 ? "Tomorrow" : `In ${count(days, "day")}`;
  return `
    <a class="card next-event" href="#/event/${event.id}">
      ${photo ? `<img src="${esc(photo)}" alt="">` : ""}
      <div class="stack">
        ${soon ? `<span class="footnote secondary">${soon}</span>` : ""}
        <span class="title2">${esc(event.name)}</span>
        <span class="headline secondary">${when(event)}</span>
        ${event.venue ? `<span class="subheadline secondary">${esc(event.venue)}</span>` : ""}
        ${note ? `<div class="subheadline">${note}</div>` : ""}
      </div>
    </a>`;
}

/** The photo at the top of an event page. */
export const eventCover = (event) => {
  const photo = eventPhoto(event);
  return photo ? `<img class="cover" src="${esc(photo)}" alt="">` : "";
};

/** An event page's name, time and welcome message. */
export const eventHeader = (event, { badge = "", level = 1 } = {}) => `
  <header class="stack">
    ${badge ? `<div>${badge}</div>` : ""}
    <h${level} class="title1">${esc(event.name)}</h${level}>
    <span class="headline secondary">${when(event)}</span>
    ${event.welcomeMessage ? `<p>${esc(event.welcomeMessage)}</p>` : ""}
  </header>`;

const isApple = /iPhone|iPad|iPod|Macintosh/.test(navigator.userAgent);
/** Opens the place in Apple Maps on Apple devices and Google Maps everywhere else. */
export const mapsLink = (place) => isApple
  ? `https://maps.apple.com/?q=${encodeURIComponent(place)}`
  : `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(place)}`;

export const directionsLink = (place) => place
  ? `<a class="link-button" href="${mapsLink(place)}" target="_blank" rel="noopener">Get directions</a>` : "";

/** The "Where" box on an event page. */
export const wherePanel = (event) => `
  <section class="panel">
    <h2 class="title3">Where</h2>
    <p>${event.venue ? esc(event.venue) : "Place to be announced"}</p>
    ${event.directions ? `<p class="subheadline secondary">${esc(event.directions)}</p>` : ""}
    ${directionsLink(event.venue)}
  </section>`;

/** Mood board photos: square, three across. With `links`, each opens full size. */
export function moodGrid(urls, links = false) {
  if (!urls?.length) return "";
  return `<div class="mood-grid">${urls.map((url) => {
    const img = `<img src="${esc(url)}" alt="" loading="lazy">`;
    return links ? `<a href="${esc(url)}" target="_blank" rel="noopener" aria-label="Open mood board photo">${img}</a>` : img;
  }).join("")}</div>`;
}

/** "See the Pinterest board" for a Pinterest link, otherwise "See more ideas". */
export function boardButton(url) {
  if (!/^https?:\/\//i.test(url ?? "")) return "";
  const label = /pinterest\.|pin\.it/i.test(url) ? "See the Pinterest board" : "See more ideas";
  return `<a class="link-button" href="${esc(url)}" target="_blank" rel="noopener">${label}</a>`;
}

/** The "What to wear" box on an event page. `extra` goes before the board button (the guest site's Pinterest preview). */
export const wearPanel = (event, { extra = "" } = {}) => `
  <section class="panel">
    <h2 class="title3">What to wear</h2>
    <p>${event.dressCode ? esc(event.dressCode) : "Dress code to be announced"}</p>
    ${event.dressGuidance ? `<p class="subheadline secondary">${esc(event.dressGuidance)}</p>` : ""}
    ${moodGrid(event.moodPhotos, true)}
    ${extra}
    ${boardButton(event.moodLink)}
  </section>`;
