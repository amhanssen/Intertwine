// Invite designs: the look a couple picks for their guests' invite pages and for the
// invite card they send with each guest's link. Three ready-made designs, or "Make your own"
// (the couple picks two colors, a font and a photo shape; invite_style "custom" with the
// choices in invite_custom). Amanda can also set a design she made for one wedding the same way
// ("by": "amanda"). The app has the same rules (WidgetShared/InviteStyle.swift): keep them in step.

import { esc, fmt, photoParts } from "./shared.js?v=1";

/** Heading fonts couples can choose. `css` for pages, `canvas` for the invite card. */
export const FONTS = {
  modern: { name: "Modern", css: '"elido", "Elido", "Alegreya Sans", sans-serif', canvas: '700 {size}px "elido", "Elido", "Alegreya Sans", sans-serif' },
  serif: { name: "Classic serif", css: '"Alegreya", Georgia, serif', canvas: '700 {size}px "Alegreya", Georgia, serif' },
  romantic: { name: "Romantic italic", css: '"Cormorant Garamond", Georgia, serif', canvas: 'italic 600 {size}px "Cormorant Garamond", Georgia, serif', italic: true },
  elegant: { name: "Elegant", css: '"Playfair Display", Georgia, serif', canvas: '700 {size}px "Playfair Display", Georgia, serif' },
};

export const SHAPES = { rect: "Wide photo, double border", arch: "Arched photo, rounded border", circle: "Round photo, fine border" };

/** The ready-made designs, with colors picked by hand. */
export const STYLES = [
  {
    id: "classic", name: "Classic", blurb: "Cream and slate with a fine double border.", font: "modern", shape: "rect",
    bg: "#FCF5E5", surface: "#FFFDFB", accent: "#3F5562", pressed: "#2C3C45", subtle: "#E0E7E9",
    text: "#202B31", secondary: "#3F5562", muted: "#716C71", borderSubtle: "#D6D0C3", borderDefault: "#697A85",
  },
  {
    id: "garden", name: "Garden", blurb: "Soft sage and an arched photo, for daytime and outdoors.", font: "serif", shape: "arch",
    bg: "#F3F4EC", surface: "#FDFDF9", accent: "#4D6B53", pressed: "#3A5240", subtle: "#DFE8DC",
    text: "#1F2B22", secondary: "#4D6B53", muted: "#6B6F67", borderSubtle: "#D3D8CB", borderDefault: "#7A8A7C",
  },
  {
    id: "blush", name: "Blush", blurb: "Warm rose, a round photo and graceful italics.", font: "romantic", shape: "circle",
    bg: "#FBF1EE", surface: "#FFFCFB", accent: "#8E4A48", pressed: "#733937", subtle: "#F3DEDA",
    text: "#3A2524", secondary: "#8E4A48", muted: "#7A6866", borderSubtle: "#E5D2CD", borderDefault: "#A4807B",
  },
];

/** What "Make your own" starts from. */
export const CUSTOM_START = { bg: "#FBF6EE", accent: "#6B4E71", font: "elegant", shape: "arch" };

// ---------- Colors ----------

const hex = (c) => /^#[0-9a-f]{6}$/i.test(c ?? "") ? c.toUpperCase() : null;
const rgb = (c) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16));
const toHex = (v) => "#" + v.map((n) => Math.round(Math.min(255, Math.max(0, n))).toString(16).padStart(2, "0")).join("").toUpperCase();
/** `a` moved toward `b` by `t` (0 = a, 1 = b). */
const mix = (a, b, t) => toHex(rgb(a).map((n, i) => n + (rgb(b)[i] - n) * t));
function luminance(c) {
  const [r, g, b] = rgb(c).map((n) => { const s = n / 255; return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4; });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}
const contrast = (a, b) => { const [x, y] = [luminance(a), luminance(b)].sort((m, n) => n - m); return (x + 0.05) / (y + 0.05); };
/** Darkens `c` until it reads on `against` (WCAG 4.5:1). */
function readable(c, against) {
  let out = c;
  for (let i = 0; i < 20 && contrast(out, against) < 4.5; i++) out = mix(out, "#000000", 0.1);
  return out;
}

/** A couple's own colors, made safe to read: a light background and an accent dark enough for
 *  white button text. Everything else is worked out from those two. */
export function customLook(custom = {}) {
  let bg = hex(custom.bg) ?? CUSTOM_START.bg;
  for (let i = 0; i < 20 && luminance(bg) < 0.75; i++) bg = mix(bg, "#FFFFFF", 0.15);
  const surface = mix(bg, "#FFFFFF", 0.65);
  const accent = readable(readable(hex(custom.accent) ?? CUSTOM_START.accent, "#FFFFFF"), bg);
  const text = readable(mix(accent, "#000000", 0.6), bg);
  return {
    id: "custom", by: custom.by === "amanda" ? "amanda" : "",
    name: custom.name || (custom.by === "amanda" ? "Designed by Amanda" : "Your own design"),
    blurb: custom.by === "amanda" ? "Made just for you." : "Your colors, font and photo shape.",
    font: FONTS[custom.font] ? custom.font : CUSTOM_START.font,
    shape: SHAPES[custom.shape] ? custom.shape : CUSTOM_START.shape,
    bg, surface, accent, text, secondary: accent,
    pressed: mix(accent, "#000000", 0.25), subtle: mix(bg, accent, 0.14),
    muted: readable(mix(text, bg, 0.35), bg),
    borderSubtle: mix(bg, text, 0.15), borderDefault: mix(bg, accent, 0.65),
  };
}

/** The look for a wedding: a ready-made design, or their own. Classic for anything unknown. */
export function lookFor(style, custom) {
  if (style === "custom") return customLook(custom ?? {});
  return STYLES.find((s) => s.id === style) ?? STYLES[0];
}

/** The page colors and heading font as CSS variables (styles.css uses them everywhere). */
export function lookVars(look) {
  return [
    ["--bg-canvas", look.bg], ["--bg-surface", look.surface], ["--bg-accent", look.accent],
    ["--bg-accent-pressed", look.pressed], ["--bg-accent-subtle", look.subtle],
    ["--text-primary", look.text], ["--text-secondary", look.secondary], ["--text-tertiary", look.muted],
    ["--border-subtle", look.borderSubtle], ["--border-default", look.borderDefault],
    ["--border-focus", look.accent], ["--icon-inactive", look.muted], ["--font-heading", FONTS[look.font].css],
  ].map(([k, v]) => `${k}:${v}`).join(";");
}

/** Attributes that give an element (and everything in it) this look. */
export const lookAttrs = (look) =>
  `data-style="${look.id}" data-shape="${look.shape}"${FONTS[look.font].italic ? " data-italic" : ""} style='${lookVars(look).replace(/'/g, "")}'`;

/** Colors and heading font for the whole page. */
export function applyLook(look) {
  const root = document.documentElement;
  root.dataset.style = look.id;
  root.dataset.shape = look.shape;
  root.toggleAttribute("data-italic", !!FONTS[look.font].italic);
  root.style.cssText = lookVars(look);
  document.querySelector('meta[name="theme-color"]')?.setAttribute("content", look.bg);
}

const longDate = (day) => fmt(day, { weekday: "long", month: "long", day: "numeric", year: "numeric" });

/** The invitation at the top of a guest's Home, in the couple's look. Also the picker's previews. */
export function inviteHero({ names, date, venue, photo, look, small = false }) {
  const { src, pos } = photoParts(photo);
  return `
    <section class="invite-hero${small ? " small" : ""}" ${lookAttrs(look)} aria-label="Invitation">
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
export async function drawCard({ look: s, names, date, venue, photo, guest }) {
  const heading = FONTS[s.font].canvas;
  const ui = '{size}px -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif';
  await Promise.all([heading.replace("{size}", 96), ui.replace("{size}", 36)].map((f) => document.fonts.load(f).catch(() => {})));

  const c = Object.assign(document.createElement("canvas"), { width: W, height: H });
  const g = c.getContext("2d");
  g.fillStyle = s.bg;
  g.fillRect(0, 0, W, H);

  // Frame
  g.strokeStyle = s.accent;
  if (s.shape === "rect") {
    g.lineWidth = 4; g.strokeRect(40, 40, W - 80, H - 80);
    g.lineWidth = 1.5; g.strokeRect(58, 58, W - 116, H - 116);
  } else if (s.shape === "arch") {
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
