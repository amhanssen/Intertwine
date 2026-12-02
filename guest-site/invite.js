// Invite templates: the look a couple picks for their guests' invite pages and for the
// invite card they send with each guest's link. Starter designs from the brand colors;
// swap in new ones by adding to STYLES and to the [data-style] colors in styles.css.
// The app draws the same cards (Intertwine/Shared/InviteCard.swift): keep them in step.

import { esc, fmt, photoParts } from "./shared.js?v=1";

export const STYLES = [
  {
    id: "classic", name: "Classic", blurb: "Cream and slate with a fine double border.",
    bg: "#FCF5E5", surface: "#FFFDFB", accent: "#3F5562", text: "#202B31", muted: "#716C71",
    heading: '700 {size}px "elido", "Elido", "Alegreya Sans", sans-serif', shape: "rect",
  },
  {
    id: "garden", name: "Garden", blurb: "Soft sage and an arched photo, for daytime and outdoors.",
    bg: "#F3F4EC", surface: "#FDFDF9", accent: "#4D6B53", text: "#1F2B22", muted: "#6B6F67",
    heading: '700 {size}px "Alegreya", Georgia, serif', shape: "arch",
  },
  {
    id: "blush", name: "Blush", blurb: "Warm rose, a round photo and graceful italics.",
    bg: "#FBF1EE", surface: "#FFFCFB", accent: "#8E4A48", text: "#3A2524", muted: "#7A6866",
    heading: 'italic 600 {size}px "Cormorant Garamond", Georgia, serif', shape: "circle",
  },
];

/** The saved style, or Classic for anything unknown (or a database set up before styles). */
export const styleFor = (id) => STYLES.find((s) => s.id === id) ?? STYLES[0];

/** Colors and heading font for the whole page (see [data-style] in styles.css). */
export function applyStyle(id) {
  const style = styleFor(id);
  document.documentElement.dataset.style = style.id;
  document.querySelector('meta[name="theme-color"]')?.setAttribute("content", style.bg);
}

const longDate = (day) => fmt(day, { weekday: "long", month: "long", day: "numeric", year: "numeric" });

/** The invitation at the top of a guest's Home, in the couple's style. Also the picker's previews. */
export function inviteHero({ names, date, venue, photo, style, small = false }) {
  const { src, pos } = photoParts(photo);
  return `
    <section class="invite-hero${small ? " small" : ""}" data-style="${styleFor(style).id}" aria-label="Invitation">
      ${photo ? `<img class="invite-photo" src="${esc(src)}" style="object-position:${pos}" alt="">`
        : '<span class="mono invite-mono" aria-hidden="true"></span>'}
      <p class="invite-kicker">You’re invited to the wedding of</p>
      <p class="invite-names">${esc(names)}</p>
      <p class="invite-when">${longDate(date)}${venue ? `<br>${esc(venue)}` : ""}</p>
    </section>`;
}

// ---------- The invite card (an image to send with the link) ----------

const W = 1080, H = 1350;

function loadImage(src, cors) {
  return new Promise((resolve) => {
    const img = new Image();
    if (cors) img.crossOrigin = "anonymous";
    img.onload = () => resolve(img);
    img.onerror = () => resolve(null);
    img.src = src;
  });
}

/** The monogram in the style's accent color, on its own canvas. */
async function monogram(color, width) {
  const img = await loadImage("images/monogram.svg");
  if (!img) return null;
  const height = Math.round(width * (img.naturalHeight / img.naturalWidth || 0.625));
  const c = Object.assign(document.createElement("canvas"), { width, height });
  const g = c.getContext("2d");
  g.drawImage(img, 0, 0, width, height);
  g.globalCompositeOperation = "source-in";
  g.fillStyle = color;
  g.fillRect(0, 0, width, height);
  return c;
}

/** Draws the photo to fill the box (like object-fit: cover), at the couple's chosen position. */
function cover(g, img, x, y, w, h, px, py) {
  const scale = Math.max(w / img.naturalWidth, h / img.naturalHeight);
  const sw = w / scale, sh = h / scale;
  const sx = (img.naturalWidth - sw) * (px / 100), sy = (img.naturalHeight - sh) * (py / 100);
  g.drawImage(img, sx, sy, sw, sh, x, y, w, h);
}

function shapePath(g, shape, x, y, w, h) {
  g.beginPath();
  if (shape === "circle") g.arc(x + w / 2, y + h / 2, Math.min(w, h) / 2, 0, Math.PI * 2);
  else if (shape === "arch") {
    const r = w / 2;
    g.moveTo(x, y + h);
    g.lineTo(x, y + r);
    g.arc(x + r, y + r, r, Math.PI, 0);
    g.lineTo(x + w, y + h);
    g.closePath();
  } else g.roundRect(x, y, w, h, 24);
}

/** Writes one line, made smaller until it fits `max` wide. Returns the line height used. */
function fitText(g, text, font, size, x, y, max) {
  let s = size;
  do { g.font = font.replace("{size}", s); s -= 4; } while (g.measureText(text).width > max && s > 24);
  g.fillText(text, x, y);
  return s + 4;
}

/** Draws the invite card for one guest. Resolves to a 1080×1350 canvas. */
export async function drawCard({ style: id, names, date, venue, photo, guest }) {
  const s = styleFor(id);
  const heading = s.heading;
  const ui = '{size}px -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif';
  await Promise.all([heading.replace("{size}", 96), ui.replace("{size}", 36)].map((f) => document.fonts.load(f).catch(() => {})));

  const c = Object.assign(document.createElement("canvas"), { width: W, height: H });
  const g = c.getContext("2d");
  g.fillStyle = s.bg;
  g.fillRect(0, 0, W, H);

  // Frame
  g.strokeStyle = s.accent;
  if (s.id === "classic") {
    g.lineWidth = 4; g.strokeRect(40, 40, W - 80, H - 80);
    g.lineWidth = 1.5; g.strokeRect(58, 58, W - 116, H - 116);
  } else if (s.id === "garden") {
    g.lineWidth = 3; g.beginPath(); g.roundRect(44, 44, W - 88, H - 88, 40); g.stroke();
  } else {
    g.lineWidth = 2; g.strokeRect(48, 48, W - 96, H - 96);
    // Small diamonds in the corners
    g.fillStyle = s.accent;
    for (const [x, y] of [[48, 48], [W - 48, 48], [48, H - 48], [W - 48, H - 48]]) {
      g.beginPath(); g.moveTo(x, y - 12); g.lineTo(x + 12, y); g.lineTo(x, y + 12); g.lineTo(x - 12, y); g.closePath(); g.fill();
    }
  }

  // Photo, or the monogram when there isn't one
  const { src, x: px, y: py } = photoParts(photo);
  const img = photo ? await loadImage(src, /^https?:/.test(src)) : null;
  let top;
  if (img) {
    const box = s.shape === "rect" ? [130, 140, W - 260, 520] : s.shape === "arch" ? [270, 120, 540, 580] : [300, 140, 480, 480];
    g.save();
    shapePath(g, s.shape, ...box);
    g.clip();
    cover(g, img, ...box, px, py);
    g.restore();
    top = box[1] + box[3] + 100;
  } else {
    const mono = await monogram(s.accent, 420);
    if (mono) g.drawImage(mono, (W - mono.width) / 2, 200);
    top = 200 + (mono?.height ?? 260) + 130;
  }

  // Words
  g.textAlign = "center";
  g.textBaseline = "alphabetic";
  const mid = W / 2, max = W - 240;
  let y = top;
  if (guest) {
    g.fillStyle = s.muted;
    g.font = ui.replace("{size}", 36);
    g.fillText(`Dear ${guest},`, mid, y);
    y += 62;
  }
  g.fillStyle = s.accent;
  g.font = ui.replace("{size}", 30);
  if ("letterSpacing" in g) g.letterSpacing = "4px";
  g.fillText("YOU’RE INVITED TO THE WEDDING OF", mid, y);
  if ("letterSpacing" in g) g.letterSpacing = "0px";
  y += 110;
  g.fillStyle = s.text;
  fitText(g, names, heading, 104, mid, y, max);
  y += 80;
  g.fillStyle = s.text;
  fitText(g, longDate(date), ui, 38, mid, y, max);
  if (venue) {
    y += 54;
    g.fillStyle = s.muted;
    fitText(g, venue, ui, 34, mid, y, max);
  }
  g.fillStyle = s.muted;
  g.font = ui.replace("{size}", 28);
  g.fillText("RSVP and every detail at your personal link", mid, H - 110);
  return c;
}

/** The card as a PNG file, ready to share. Make it before the tap: phones only open the
 *  share sheet straight after a tap, not after waiting for a drawing. */
export async function cardFile(canvas, fileName) {
  const blob = await new Promise((resolve) => canvas.toBlob(resolve, "image/png"));
  return new File([blob], fileName, { type: "image/png" });
}

/** Sends the card with the link (the share sheet on phones), or downloads it and copies the link. */
export async function shareCard(file, { text, link }) {
  if (navigator.canShare?.({ files: [file] })) {
    try {
      await navigator.share({ files: [file], text: `${text} ${link}` });
      return "shared";
    } catch (error) {
      if (error.name === "AbortError") return "cancelled";
    }
  }
  const a = Object.assign(document.createElement("a"), { href: URL.createObjectURL(file), download: file.name });
  document.body.append(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 10000);
  try { await navigator.clipboard.writeText(link); return "downloaded-copied"; } catch { return "downloaded"; }
}
