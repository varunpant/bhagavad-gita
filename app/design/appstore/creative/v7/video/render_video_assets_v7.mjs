#!/usr/bin/env node
/**
 * Render all studio PNG backdrops, ornate Golden Hindu Temple Borders +
 * double-layer embossed golden Kurukshetra ratha, device frames, rounded screen
 * masks, kinetic captions, callout cards, and 3-stage Reminder/Widget/Share
 * overlays for Bhagavad Gita v7 AI Marketing Promo videos:
 *   - Vertical (1080 x 1920 — Reels / Shorts / TikTok)
 *   - Wide     (1920 x 1080 — YouTube / Website / Product Hunt)
 *
 * Outputs PNGs + layout.json into /tmp/gita-v7-video/overlays/
 */

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const { chromium } = require("/Users/varunpant/Github/APPS/RigVeda/appstore/store-template/node_modules/playwright");

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const APPSTORE = path.resolve(__dirname, "../../..");
const DESIGN = path.resolve(APPSTORE, "..");
const LOGO_PATH = path.join(DESIGN, "logo/logo-1024.png");
const SHARE_CARD_PATH = path.join(APPSTORE, "raw/5-card.png");
const CHARIOT_ALPHA_PATH = "/tmp/gita-v7-video/_chariot_alpha.png";

const OUT_DIR = "/tmp/gita-v7-video/overlays";
fs.mkdirSync(OUT_DIR, { recursive: true });

const FONT_DIR_HALANT = "/Users/varunpant/Github/APPS/RigVeda/appstore/store-template/assets";
const FONT_DIR_APP = "/Users/varunpant/Github/APPS/RigVeda/Swift UI App/RigVeda/RigVeda/Resources/Fonts";

const FONTS_CSS = `
  @font-face {
    font-family: "Halant";
    src: url("file://${path.join(FONT_DIR_HALANT, "Halant-Regular.ttf")}") format("truetype");
    font-weight: 400;
  }
  @font-face {
    font-family: "Halant";
    src: url("file://${path.join(FONT_DIR_HALANT, "Halant-Medium.ttf")}") format("truetype");
    font-weight: 500;
  }
  @font-face {
    font-family: "Halant";
    src: url("file://${path.join(FONT_DIR_HALANT, "Halant-SemiBold.ttf")}") format("truetype");
    font-weight: 600;
  }
  @font-face {
    font-family: "InterApp";
    src: url("file://${path.join(FONT_DIR_APP, "Inter-Variable.ttf")}") format("truetype");
    font-weight: 100 900;
  }
  @font-face {
    font-family: "DevaApp";
    src: url("file://${path.join(FONT_DIR_APP, "NotoSansDevanagari-Variable.ttf")}") format("truetype");
    font-weight: 100 900;
  }
  * { margin: 0; padding: 0; box-sizing: border-box; }
  body { -webkit-font-smoothing: antialiased; text-rendering: geometricPrecision; overflow: hidden; }
`;

const dataCache = new Map();
const F = (p) => {
  if (!dataCache.has(p)) {
    dataCache.set(p, `data:image/png;base64,${fs.readFileSync(p).toString("base64")}`);
  }
  return dataCache.get(p);
};

// Authentic Bhagavad Gita Brand Gradient (Marigold -> Saffron -> Orange -> Deep Vermillion)
const GITA_ROYAL_GRADIENT = `
  radial-gradient(88% 68% at 50% 24%, rgba(255, 246, 178, 0.54) 0%, rgba(255, 214, 82, 0) 64%),
  radial-gradient(75% 60% at 85% 90%, rgba(196, 38, 12, 0.44) 0%, transparent 62%),
  linear-gradient(156deg, #FFD859 0%, #FFA31E 42%, #F26516 74%, #D43412 100%)
`;

const THEMES = {
  cream: {
    bg: `radial-gradient(115% 70% at 50% -10%, rgba(255, 204, 82, 0.34) 0%, transparent 62%),
         linear-gradient(170deg, #FFF9EE 0%, #F4DFBC 100%)`,
    fg: "#3A1504",
    fgSoft: "#7A5236",
    accent: "#C23C10",
    badgeBg: "rgba(194, 60, 16, 0.11)",
    badgeFg: "#A8300B",
    shadow: "rgba(58, 21, 4, 0.28)",
    bezel: "#1B130E",
    rim: "rgba(255,255,255,0.24)",
  },
  saffron: {
    bg: `radial-gradient(120% 75% at 50% -10%, #FFE887 0%, rgba(255, 210, 74, 0) 62%),
         linear-gradient(168deg, #FFD652 0%, #FFA01E 54%, #EB6414 100%)`,
    fg: "#3A1504",
    fgSoft: "#662809",
    accent: "#8A1E04",
    badgeBg: "rgba(58, 21, 4, 0.12)",
    badgeFg: "#4D1703",
    shadow: "rgba(92, 24, 4, 0.36)",
    bezel: "#1B120D",
    rim: "rgba(255,255,255,0.28)",
  },
  veda: {
    bg: `radial-gradient(115% 75% at 50% -10%, rgba(255, 214, 92, 0.30) 0%, transparent 60%),
         linear-gradient(172deg, #F8EEDB 0%, #E4CCA5 100%)`,
    fg: "#352312",
    fgSoft: "#6E5236",
    accent: "#B44A14",
    badgeBg: "rgba(180, 74, 20, 0.13)",
    badgeFg: "#96390A",
    shadow: "rgba(53, 35, 18, 0.30)",
    bezel: "#21160F",
    rim: "rgba(255,255,255,0.24)",
  },
  obsidian: {
    bg: `radial-gradient(110% 65% at 50% -8%, rgba(235, 92, 24, 0.32) 0%, transparent 62%),
         linear-gradient(170deg, #24130B 0%, #0E0704 100%)`,
    fg: "#FFF5E6",
    fgSoft: "#D1B59B",
    accent: "#FFCA58",
    badgeBg: "rgba(255, 202, 88, 0.15)",
    badgeFg: "#FFD87D",
    shadow: "rgba(0, 0, 0, 0.68)",
    bezel: "#211712",
    rim: "rgba(255,255,255,0.18)",
  },
  vermillion: {
    bg: `radial-gradient(110% 70% at 50% -8%, rgba(255, 206, 82, 0.32) 0%, transparent 60%),
         linear-gradient(168deg, #D95416 0%, #9E2A0C 58%, #631606 100%)`,
    fg: "#FFF7EB",
    fgSoft: "#F5D7BC",
    accent: "#FFD86B",
    badgeBg: "rgba(255, 247, 235, 0.14)",
    badgeFg: "#FFE296",
    shadow: "rgba(42, 10, 2, 0.56)",
    bezel: "#1E110C",
    rim: "rgba(255,255,255,0.22)",
  },
};

function goldenHinduBorderSvg(W, H, pad = 38) {
  const iw = W - pad * 2;
  const ih = H - pad * 2;
  const inPad = pad + 14;
  const iiw = W - inPad * 2;
  const iih = H - inPad * 2;
  const cx = W / 2;
  const cy = H / 2;
  const mR = Math.round(Math.min(W, H) * 0.42);

  let petals = "";
  for (let i = 0; i < 16; i++) {
    const a = (i * 360) / 16;
    petals += `<g transform="rotate(${a} ${cx} ${cy})">
      <path d="M ${cx} ${cy - mR} Q ${cx + mR * 0.16} ${cy - mR * 0.58} ${cx} ${cy - mR * 0.24} Q ${cx - mR * 0.16} ${cy - mR * 0.58} ${cx} ${cy - mR} Z"
            fill="none" stroke="url(#goldGrad)" stroke-width="2" opacity="0.22"/>
    </g>`;
  }

  const corner = (tx, ty, sx, sy) => `
    <g transform="translate(${tx} ${ty}) scale(${sx} ${sy})">
      <path d="M 0 0 L 128 0 Q 94 14 78 36 Q 62 18 42 18 L 18 18 L 18 42 Q 18 62 36 78 Q 14 94 0 128 Z"
            fill="url(#goldSoft)" stroke="url(#goldGrad)" stroke-width="2.5"/>
      <path d="M 22 22 C 58 22 76 40 94 74 C 60 56 42 38 22 22 Z"
            fill="url(#goldGrad)" opacity="0.88"/>
      <path d="M 22 22 C 22 58 40 76 74 94 C 56 60 38 42 22 22 Z"
            fill="url(#goldGrad)" opacity="0.65"/>
      <circle cx="24" cy="24" r="6" fill="#FFF7C8"/>
      <circle cx="102" cy="14" r="4" fill="#FFE793"/>
      <circle cx="14" cy="102" r="4" fill="#FFE793"/>
      <path d="M 128 14 L 146 14 M 14 128 L 14 146" stroke="url(#goldGrad)" stroke-width="2.5" stroke-linecap="round"/>
      <polygon points="154,14 162,8 170,14 162,20" fill="#FFE99A"/>
      <polygon points="14,154 8,162 14,170 20,162" fill="#FFE99A"/>
    </g>`;

  const centerCrest = (y, flip = 1) => `
    <g transform="translate(${cx} ${y}) scale(1 ${flip})">
      <path d="M -96 0 Q -52 -20 0 -24 Q 52 -20 96 0 Q 52 14 0 18 Q -52 14 -96 0 Z"
            fill="url(#goldSoft)" stroke="url(#goldGrad)" stroke-width="2.2"/>
      <path d="M 0 -20 C 12 -8 12 6 0 14 C -12 6 -12 -8 0 -20 Z" fill="#FFF5C2"/>
      <path d="M -28 -6 C -14 -14 -6 -6 -4 6 C -16 6 -24 2 -28 -6 Z" fill="#FFE182" opacity="0.9"/>
      <path d="M 28 -6 C 14 -14 6 -6 4 6 C 16 6 24 2 28 -6 Z" fill="#FFE182" opacity="0.9"/>
      <circle cx="-116" cy="0" r="4.5" fill="#FFE99A"/>
      <circle cx="116" cy="0" r="4.5" fill="#FFE99A"/>
    </g>`;

  let sideDots = "";
  const steps = Math.max(6, Math.floor((ih - 340) / 76));
  for (let i = 0; i <= steps; i++) {
    const y = pad + 185 + ((ih - 370) * i) / steps;
    sideDots += `<circle cx="${pad + 7}" cy="${y.toFixed(1)}" r="2.8" fill="#FFE898" opacity="0.72"/>`;
    sideDots += `<circle cx="${W - pad - 7}" cy="${y.toFixed(1)}" r="2.8" fill="#FFE898" opacity="0.72"/>`;
  }

  return `<svg style="position:absolute;inset:0;width:100%;height:100%;pointer-events:none;z-index:2;" viewBox="0 0 ${W} ${H}" xmlns="http://www.w3.org/2000/svg">
    <defs>
      <linearGradient id="goldGrad" x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="#FFF5C0"/>
        <stop offset="32%" stop-color="#FFD464"/>
        <stop offset="68%" stop-color="#E5A228"/>
        <stop offset="100%" stop-color="#FFF0A8"/>
      </linearGradient>
      <linearGradient id="goldSoft" x1="0%" y1="0%" x2="100%" y2="100%">
        <stop offset="0%" stop-color="rgba(255,244,186,0.28)"/>
        <stop offset="100%" stop-color="rgba(229,162,40,0.12)"/>
      </linearGradient>
    </defs>
    <circle cx="${cx}" cy="${cy}" r="${mR}" fill="none" stroke="url(#goldGrad)" stroke-width="2" opacity="0.22"/>
    <circle cx="${cx}" cy="${cy}" r="${Math.round(mR * 0.72)}" fill="none" stroke="url(#goldGrad)" stroke-width="1.5" opacity="0.18"/>
    <circle cx="${cx}" cy="${cy}" r="${Math.round(mR * 1.18)}" fill="none" stroke="url(#goldGrad)" stroke-width="1.5" stroke-dasharray="10 10" opacity="0.20"/>
    ${petals}
    <rect x="${pad}" y="${pad}" width="${iw}" height="${ih}" rx="28" fill="none" stroke="url(#goldGrad)" stroke-width="4.5"/>
    <rect x="${inPad}" y="${inPad}" width="${iiw}" height="${iih}" rx="18" fill="none" stroke="url(#goldGrad)" stroke-width="2" opacity="0.82"/>
    ${sideDots}
    ${corner(pad, pad, 1, 1)}
    ${corner(W - pad, pad, -1, 1)}
    ${corner(pad, H - pad, 1, -1)}
    ${corner(W - pad, H - pad, -1, -1)}
    ${centerCrest(pad + 7, 1)}
    ${centerCrest(H - pad - 7, -1)}
  </svg>`;
}

function rathaCss(chariotUrl, { opacity = 0.36, shadowOpacity = 0.24, pos = "center bottom" } = {}) {
  return `
    .ratha { position: absolute; pointer-events: none; z-index: 3; }
    .ratha-layer {
      position: absolute; inset: 0;
      -webkit-mask-image: url("${chariotUrl}");
      -webkit-mask-size: contain; -webkit-mask-repeat: no-repeat; -webkit-mask-position: ${pos};
      mask-image: url("${chariotUrl}");
      mask-size: contain; mask-repeat: no-repeat; mask-position: ${pos};
    }
    .ratha-shadow {
      background: rgba(104, 22, 4, 1);
      opacity: ${shadowOpacity};
      transform: translate(3px, 4px);
    }
    .ratha-face {
      background: linear-gradient(180deg, #FFFCE0 0%, #FFE68A 58%, #FFC854 100%);
      opacity: ${opacity};
    }
  `;
}

const RATHA_HTML = `<div class="ratha"><div class="ratha-layer ratha-shadow"></div><div class="ratha-layer ratha-face"></div></div>`;

const DEVICE_BEATS = [
  {
    id: "02_sanskrit_hindi",
    theme: "cream",
    device: "iphone",
    badge: "701 VERSES · 18 CHAPTERS",
    headline: "Original Sanskrit.<br><em>Clear Hindi meaning.</em>",
    sub: "Every shloka with translation, commentary, and word-by-word breakdown.",
  },
  {
    id: "03_english_wordbyword",
    theme: "saffron",
    device: "iphone",
    badge: "ONE-TAP LANGUAGE SWITCH",
    headline: "Flip to English.<br><em>Every word explained.</em>",
    sub: "Guided IAST pronunciation marks and clear meanings for every Sanskrit term.",
  },
  {
    id: "04_duo_book",
    theme: "veda",
    device: "duo",
    badge: "NATIVE FOR IPHONE DUO",
    headline: "Unfold it<br><em>like a real book.</em>",
    sub: "Shloka and word-by-word translation side by side across the open display.",
  },
  {
    id: "05_search",
    theme: "obsidian",
    device: "iphone",
    badge: "INSTANT OFFLINE SEARCH",
    headline: "Find any verse<br><em>in a heartbeat.</em>",
    sub: "Search by Sanskrit word, English meaning, or chapter — 100% offline.",
  },
  {
    id: "06_progress_goals",
    theme: "cream",
    device: "iphone",
    badge: "READING JOURNEY & 35 GOALS",
    headline: "Read at your pace.<br><em>Build a calm streak.</em>",
    sub: "Track every chapter, bookmark favorite shlokas, and unlock 35 milestones.",
  },
];

async function snap(page, html, w, h, dest, omitBackground = false) {
  await page.setViewportSize({ width: w, height: h });
  const tmpHtml = path.join(OUT_DIR, "_tmp_render.html");
  fs.writeFileSync(tmpHtml, html);
  await page.goto(`file://${tmpHtml}`, { waitUntil: "load" });
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: dest, omitBackground });
  fs.unlinkSync(tmpHtml);
}

async function main() {
  const browser = await chromium.launch();
  const page = await browser.newPage({ deviceScaleFactor: 1 });
  const logoUrl = F(LOGO_PATH);
  const chariotUrl = F(CHARIOT_ALPHA_PATH);
  const shareCardUrl = F(SHARE_CARD_PATH);

  const layout = { vertical: {}, wide: {} };

  for (const fmt of ["vertical", "wide"]) {
    const isV = fmt === "vertical";
    const W = isV ? 1080 : 1920;
    const H = isV ? 1920 : 1080;

    // -----------------------------------------------------------------------
    // BEAT 1: ROYAL GITA OPENING (Marigold->Vermillion + Hindu Border + Embossed Ratha)
    // -----------------------------------------------------------------------
    await snap(
      page,
      `<!doctype html><html><head><meta charset="utf-8"><style>
        ${FONTS_CSS}
        body { width: ${W}px; height: ${H}px; position: relative; background: ${GITA_ROYAL_GRADIENT}; }
        ${rathaCss(chariotUrl, { opacity: 0.34, shadowOpacity: 0.24 })}
        .ratha {
          left: 50%; bottom: ${isV ? 140 : 68}px; transform: translateX(-50%);
          width: ${isV ? 740 : 620}px; height: ${isV ? 384 : 322}px;
        }
      </style></head><body>${goldenHinduBorderSvg(W, H, isV ? 38 : 34)}${RATHA_HTML}</body></html>`,
      W, H, path.join(OUT_DIR, `bg-${fmt}-01_opening.png`), false
    );

    await snap(
      page,
      `<!doctype html><html><head><meta charset="utf-8"><style>
        ${FONTS_CSS}
        body { width: ${W}px; height: ${H}px; background: transparent; position: relative; }
        .wrap {
          position: absolute; left: 50%; top: ${isV ? 420 : 112}px; transform: translateX(-50%);
          display: flex; flex-direction: column; align-items: center; text-align: center;
        }
        .logo {
          width: ${isV ? 210 : 156}px; height: ${isV ? 210 : 156}px; border-radius: ${isV ? 50 : 38}px;
          overflow: hidden; border: 4px solid #FFF2B2;
          box-shadow: 0 26px 64px rgba(108, 26, 6, 0.42); margin-bottom: 24px;
        }
        .logo img { width: 100%; height: 100%; object-fit: cover; display: block; }
        .kicker {
          font-family: "InterApp", sans-serif; font-size: ${isV ? 26 : 24}px; font-weight: 700;
          letter-spacing: 0.20em; color: #FFF5CE;
          text-shadow: 0 3px 14px rgba(108, 26, 6, 0.35);
        }
      </style></head><body><div class="wrap">
        <div class="logo"><img src="${logoUrl}"></div>
        <div class="kicker">SANSKRIT · HINDI · ENGLISH</div>
      </div></body></html>`,
      W, H, path.join(OUT_DIR, `brand-${fmt}-01_opening.png`), true
    );

    await snap(
      page,
      `<!doctype html><html><head><meta charset="utf-8"><style>
        ${FONTS_CSS}
        body { width: ${W}px; height: ${H}px; background: transparent; position: relative; }
        .wrap {
          position: absolute; left: 50%; top: ${isV ? 730 : 344}px; transform: translateX(-50%);
          width: ${isV ? 880 : 1360}px; text-align: center;
        }
        h1 {
          font-family: "Halant", Georgia, serif;
          font-size: ${isV ? 128 : 136}px; font-weight: 600; line-height: 0.96;
          color: #FFFDF8; letter-spacing: -0.02em;
          text-shadow: 0 8px 34px rgba(108, 26, 6, 0.38);
        }
        p {
          font-family: "Halant", Georgia, serif;
          font-size: ${isV ? 52 : 50}px; font-weight: 600; line-height: 1.18;
          color: #FFF2A8; margin-top: 22px;
          text-shadow: 0 4px 20px rgba(108, 26, 6, 0.32);
        }
      </style></head><body><div class="wrap">
        <h1>Bhagavad Gita</h1>
        <p>Timeless wisdom, made effortless<br>for every single day.</p>
      </div></body></html>`,
      W, H, path.join(OUT_DIR, `head-${fmt}-01_opening.png`), true
    );

    // -----------------------------------------------------------------------
    // BEATS 2-6: DEVICE SCENES (iPhone & Open iPhone Duo)
    // -----------------------------------------------------------------------
    for (const b of DEVICE_BEATS) {
      const th = THEMES[b.theme];
      let spec;
      if (b.device === "iphone") {
        if (isV) {
          const sw = 588, sh = 1276, pad = 18;
          const sx = Math.round((W - sw) / 2);
          const sy = 560;
          spec = { screenX: sx, screenY: sy, screenW: sw, screenH: sh, pad, rad: 64, outerRad: 80 };
        } else {
          const sw = 428, sh = 928, pad = 15;
          const sx = 1220;
          const sy = Math.round((H - sh) / 2);
          spec = { screenX: sx, screenY: sy, screenW: sw, screenH: sh, pad, rad: 48, outerRad: 62 };
        }
      } else {
        // Open iPhone Duo — wide 2-page spread ratio (~2.02:1 for landscape spread OR 0.703:1 for portrait open Duo!)
        // We use the crisp Open iPhone Duo portrait book proportion (0.703:1 -> 2006x2852)
        if (isV) {
          const sw = 804, sh = 1142, pad = 18;
          const sx = Math.round((W - sw) / 2);
          const sy = 640;
          spec = { screenX: sx, screenY: sy, screenW: sw, screenH: sh, pad, rad: 38, outerRad: 54 };
        } else {
          const sw = 656, sh = 932, pad = 16;
          const sx = 1126;
          const sy = Math.round((H - sh) / 2);
          spec = { screenX: sx, screenY: sy, screenW: sw, screenH: sh, pad, rad: 34, outerRad: 48 };
        }
      }
      layout[fmt][b.id] = spec;

      // Backdrop + Device Bezel
      await snap(
        page,
        `<!doctype html><html><head><meta charset="utf-8"><style>
          ${FONTS_CSS}
          body { width: ${W}px; height: ${H}px; position: relative; background: ${th.bg}; }
          .halo {
            position: absolute; border-radius: 50%;
            border: 2px solid ${b.theme === "obsidian" ? "rgba(255,202,88,0.10)" : "rgba(120,42,8,0.08)"};
            left: ${isV ? "50%" : "72%"}; top: ${isV ? "62%" : "50%"}; transform: translate(-50%, -50%);
            width: ${isV ? 980 : 940}px; height: ${isV ? 980 : 940}px;
          }
          .bezel {
            position: absolute;
            left: ${spec.screenX - spec.pad}px; top: ${spec.screenY - spec.pad}px;
            width: ${spec.screenW + spec.pad * 2}px; height: ${spec.screenH + spec.pad * 2}px;
            border-radius: ${spec.outerRad}px;
            background: linear-gradient(145deg, #32261E 0%, ${th.bezel} 56%, #080504 100%);
            border: 3px solid ${th.rim};
            box-shadow: 0 48px 110px ${th.shadow}, 0 14px 32px rgba(0,0,0,0.22);
          }
        </style></head><body><div class="halo"></div><div class="bezel"></div></body></html>`,
        W, H, path.join(OUT_DIR, `bg-${fmt}-${b.id}.png`), false
      );

      // Rounded Screen Mask (white inside rounded rect on black ground)
      await snap(
        page,
        `<!doctype html><html><head><meta charset="utf-8"><style>
          * { margin: 0; padding: 0; }
          body { width: ${spec.screenW}px; height: ${spec.screenH}px; background: #000; }
          .m { width: 100%; height: 100%; background: #fff; border-radius: ${spec.rad}px; }
        </style></head><body><div class="m"></div></body></html>`,
        spec.screenW, spec.screenH, path.join(OUT_DIR, `mask-${fmt}-${b.id}.png`), false
      );

      // Kinetic Headline + Badge Overlay (transparent PNG)
      await snap(
        page,
        `<!doctype html><html><head><meta charset="utf-8"><style>
          ${FONTS_CSS}
          body { width: ${W}px; height: ${H}px; background: transparent; position: relative; }
          .copy {
            position: absolute;
            ${isV
              ? `left: 72px; right: 72px; top: 112px; text-align: center; align-items: center;`
              : b.id === "03_english_wordbyword"
                ? `left: 112px; top: 108px; width: 920px; text-align: left; align-items: flex-start;`
                : `left: 112px; top: 50%; transform: translateY(-50%); width: 920px; text-align: left; align-items: flex-start;`
            }
            display: flex; flex-direction: column;
          }
          .badge {
            font-family: "InterApp", sans-serif;
            font-size: ${isV ? 24 : 22}px; font-weight: 800; letter-spacing: 0.14em;
            padding: 13px 28px; border-radius: 999px;
            background: ${th.badgeBg}; color: ${th.badgeFg};
            margin-bottom: 26px;
          }
          h2 {
            font-family: "Halant", Georgia, serif;
            font-size: ${isV ? 96 : 104}px; font-weight: 600; line-height: 1.02;
            letter-spacing: -0.02em; color: ${th.fg};
          }
          h2 em { font-style: normal; color: ${th.accent}; }
          p {
            font-family: "InterApp", sans-serif;
            font-size: ${isV ? 31 : 30}px; font-weight: 450; line-height: 1.42;
            color: ${th.fgSoft}; margin-top: 20px; max-width: ${isV ? 820 : 800}px;
          }
        </style></head><body><div class="copy">
          <div class="badge">${b.badge}</div>
          <h2>${b.headline}</h2>
          <p>${b.sub}</p>
        </div></body></html>`,
        W, H, path.join(OUT_DIR, `text-${fmt}-${b.id}.png`), true
      );
    }

    // Callout Card for Beat 3 (WORD BY WORD · VERSE 2.47)
    await snap(
      page,
      `<!doctype html><html><head><meta charset="utf-8"><style>
        ${FONTS_CSS}
        body { width: ${W}px; height: ${H}px; background: transparent; position: relative; }
        .card {
          position: absolute;
          ${isV ? `left: 50%; bottom: 88px; transform: translateX(-50%); width: 790px;`
                : `left: 112px; bottom: 96px; width: 690px;`}
          border-radius: 34px; padding: 30px 38px;
          background: #FFFBF2; border: 3px solid #F2C97D;
          box-shadow: 0 32px 76px rgba(72, 18, 4, 0.36);
        }
        .hd {
          font-family: "InterApp", sans-serif; font-size: 20px; font-weight: 800;
          letter-spacing: 0.14em; color: #C23C10; margin-bottom: 14px;
        }
        .row {
          display: flex; justify-content: space-between; padding: 9px 0;
          border-bottom: 1px solid rgba(58,21,4,0.09);
          font-family: "InterApp", sans-serif; font-size: 26px;
        }
        .row:last-child { border-bottom: none; }
        .row strong { color: #3A1504; font-weight: 700; }
        .row span { color: #6E4B37; }
      </style></head><body><div class="card">
        <div class="hd">WORD BY WORD · VERSE 2.47</div>
        <div class="row"><strong>karmaṇi</strong><span>in prescribed duty</span></div>
        <div class="row"><strong>eva</strong><span>only</span></div>
        <div class="row"><strong>adhikāraḥ</strong><span>right, authority</span></div>
        <div class="row"><strong>mā phaleṣu</strong><span>never in the fruits</span></div>
      </div></body></html>`,
      W, H, path.join(OUT_DIR, `callout-${fmt}-words.png`), true
    );

    // -----------------------------------------------------------------------
    // BEAT 7: 3-STAGE REVEAL (DAILY REMINDER + HOME WIDGETS + 2.47 SHARE CARD)
    // -----------------------------------------------------------------------
    const th7 = THEMES.vermillion;
    await snap(
      page,
      `<!doctype html><html><head><meta charset="utf-8"><style>
        ${FONTS_CSS}
        body { width: ${W}px; height: ${H}px; position: relative; background: ${th7.bg}; }
        .copy {
          position: absolute;
          ${isV ? `left: 72px; right: 72px; top: 112px; text-align: center; align-items: center;`
                : `left: 112px; top: 108px; width: 920px; text-align: left; align-items: flex-start;`}
          display: flex; flex-direction: column;
        }
        .badge {
          font-family: "InterApp", sans-serif; font-size: 22px; font-weight: 800;
          letter-spacing: 0.14em; padding: 13px 28px; border-radius: 999px;
          background: ${th7.badgeBg}; color: ${th7.badgeFg}; margin-bottom: 24px;
        }
        h2 {
          font-family: "Halant", Georgia, serif;
          font-size: ${isV ? 94 : 92}px; font-weight: 600; line-height: 1.02; color: ${th7.fg};
        }
        h2 em { font-style: normal; color: ${th7.accent}; }
      </style></head><body><div class="copy">
        <div class="badge">REMINDERS · WIDGETS · SHARE CARDS</div>
        <h2>Carry a verse<br><em>through your day.</em></h2>
      </div></body></html>`,
      W, H, path.join(OUT_DIR, `bg-${fmt}-07_widgets_share.png`), false
    );

    // Stage 1: Daily Reminder Notification Pill
    await snap(
      page,
      `<!doctype html><html><head><meta charset="utf-8"><style>
        ${FONTS_CSS}
        body { width: ${W}px; height: ${H}px; background: transparent; position: relative; }
        .notif {
          position: absolute;
          ${isV ? `left: 50%; top: 500px; transform: translateX(-50%); width: 880px;`
                : `left: 112px; top: 430px; width: 760px;`}
          background: #FFFBF2; border: 2px solid #F2C97D; border-radius: 36px;
          padding: 28px 34px; display: flex; align-items: center; gap: 24px;
          box-shadow: 0 28px 66px rgba(42, 8, 2, 0.44);
        }
        .ic { width: 82px; height: 82px; border-radius: 20px; flex-shrink: 0; }
        .meta { display: flex; justify-content: space-between; align-items: center; margin-bottom: 6px; }
        .app { font-family: "InterApp", sans-serif; font-size: 20px; font-weight: 800; color: #C23C10; letter-spacing: 0.06em; }
        .tm { font-family: "InterApp", sans-serif; font-size: 19px; color: #8A6D57; }
        .ttl { font-family: "InterApp", sans-serif; font-size: 27px; font-weight: 700; color: #2D1105; }
        .bd { font-family: "InterApp", sans-serif; font-size: 23px; color: #5E3F29; margin-top: 4px; }
      </style></head><body><div class="notif">
        <img class="ic" src="${logoUrl}">
        <div style="flex:1">
          <div class="meta"><span class="app">BHAGAVAD GITA · DAILY REMINDER</span><span class="tm">7:00 AM</span></div>
          <div class="ttl">Chapter 2 · Verse 47</div>
          <div class="bd">You have a right to perform your duty, not to the fruits of action.</div>
        </div>
      </div></body></html>`,
      W, H, path.join(OUT_DIR, `feat-${fmt}-reminder.png`), true
    );

    // Stage 2: Home Screen Widgets (Verse of the Day + Streak)
    await snap(
      page,
      `<!doctype html><html><head><meta charset="utf-8"><style>
        ${FONTS_CSS}
        body { width: ${W}px; height: ${H}px; background: transparent; position: relative; }
        .row {
          position: absolute; display: flex; gap: 28px;
          ${isV ? `left: 50%; top: 750px; transform: translateX(-50%); width: 880px;`
                : `left: 112px; top: 650px; width: 760px;`}
        }
        .w1 {
          flex: 1.5; border-radius: 38px; padding: 30px 34px;
          background: linear-gradient(155deg, #FFD859 0%, #F26516 100%);
          border: 2px solid #FFF2B2; color: #3A1504;
          box-shadow: 0 28px 64px rgba(42, 8, 2, 0.42);
        }
        .w2 {
          flex: 1; border-radius: 38px; padding: 30px 30px;
          background: #FFFBF2; border: 2px solid #F2C97D; color: #3A1504;
          box-shadow: 0 28px 64px rgba(42, 8, 2, 0.42);
          display: flex; flex-direction: column; justify-content: space-between;
        }
        .wl { font-family: "InterApp", sans-serif; font-size: 18px; font-weight: 800; letter-spacing: 0.14em; opacity: 0.78; }
        .wq { font-family: "Halant", Georgia, serif; font-size: 36px; font-weight: 600; line-height: 1.15; margin-top: 12px; }
        .ws { font-family: "InterApp", sans-serif; font-size: 20px; font-weight: 600; margin-top: 14px; opacity: 0.85; }
        .num { font-family: "Halant", Georgia, serif; font-size: 86px; font-weight: 600; line-height: 0.9; color: #C23C10; margin-top: 10px; }
      </style></head><body><div class="row">
        <div class="w1">
          <div class="wl">VERSE OF THE DAY · 2.47</div>
          <div class="wq">karmaṇyevādhikāraste mā phaleṣu kadācana</div>
          <div class="ws">Home &amp; Lock Screen Widget</div>
        </div>
        <div class="w2">
          <div class="wl">READING STREAK</div>
          <div class="num">21</div>
          <div class="ws">days · 85 / 701 read</div>
        </div>
      </div></body></html>`,
      W, H, path.join(OUT_DIR, `feat-${fmt}-widgets.png`), true
    );

    // Stage 3: Real Share Card (5-card.png)
    await snap(
      page,
      `<!doctype html><html><head><meta charset="utf-8"><style>
        ${FONTS_CSS}
        body { width: ${W}px; height: ${H}px; background: transparent; position: relative; }
        .card-wrap {
          position: absolute;
          ${isV ? `left: 50%; bottom: 112px; transform: translateX(-50%) rotate(-1.5deg); width: 680px; height: 680px;`
                : `right: 120px; top: 50%; transform: translateY(-50%) rotate(1.8deg); width: 720px; height: 720px;`}
          border-radius: 44px; overflow: hidden;
          border: 4px solid #FFF2B2;
          box-shadow: 0 42px 96px rgba(32, 6, 2, 0.56);
        }
        .card-wrap img { width: 100%; height: 100%; object-fit: cover; display: block; }
      </style></head><body><div class="card-wrap"><img src="${shareCardUrl}"></div></body></html>`,
      W, H, path.join(OUT_DIR, `feat-${fmt}-share.png`), true
    );

    // -----------------------------------------------------------------------
    // BEAT 8: CLOSING CARD (Royal Gita Gradient + Golden Hindu Border + Embossed Ratha)
    // -----------------------------------------------------------------------
    await snap(
      page,
      `<!doctype html><html><head><meta charset="utf-8"><style>
        ${FONTS_CSS}
        body { width: ${W}px; height: ${H}px; position: relative; background: ${GITA_ROYAL_GRADIENT}; }
        ${rathaCss(chariotUrl, { opacity: 0.34, shadowOpacity: 0.24 })}
        .ratha {
          left: 50%; bottom: ${isV ? 128 : 62}px; transform: translateX(-50%);
          width: ${isV ? 740 : 600}px; height: ${isV ? 384 : 312}px;
        }
      </style></head><body>${goldenHinduBorderSvg(W, H, isV ? 38 : 34)}${RATHA_HTML}</body></html>`,
      W, H, path.join(OUT_DIR, `bg-${fmt}-08_closing.png`), false
    );

    await snap(
      page,
      `<!doctype html><html><head><meta charset="utf-8"><style>
        ${FONTS_CSS}
        body { width: ${W}px; height: ${H}px; background: transparent; position: relative; }
        .wrap {
          position: absolute; left: 50%; top: ${isV ? 42 : 37}%; transform: translate(-50%, -50%);
          width: ${isV ? 880 : 1380}px; text-align: center;
          display: flex; flex-direction: column; align-items: center;
        }
        .logo {
          width: ${isV ? 204 : 148}px; height: ${isV ? 204 : 148}px; border-radius: ${isV ? 48 : 36}px;
          overflow: hidden; border: 4px solid #FFF2B2;
          box-shadow: 0 26px 64px rgba(108, 26, 6, 0.42); margin-bottom: ${isV ? 28 : 20}px;
        }
        .logo img { width: 100%; height: 100%; object-fit: cover; display: block; }
        h1 {
          font-family: "Halant", Georgia, serif;
          font-size: ${isV ? 132 : 140}px; font-weight: 600; line-height: 0.94;
          color: #FFFDF8; text-shadow: 0 8px 34px rgba(108, 26, 6, 0.38);
        }
        .tag {
          font-family: "Halant", Georgia, serif;
          font-size: ${isV ? 56 : 54}px; font-weight: 600; color: #FFF3B0; margin-top: 12px;
          text-shadow: 0 4px 20px rgba(108, 26, 6, 0.32);
        }
        .pills { display: flex; flex-wrap: wrap; justify-content: center; gap: 14px; margin-top: 34px; }
        .pill {
          font-family: "InterApp", sans-serif; font-size: ${isV ? 24 : 22}px; font-weight: 700;
          padding: 13px 26px; border-radius: 999px;
          background: rgba(102, 24, 6, 0.24); border: 2px solid rgba(255, 242, 178, 0.58);
          color: #FFF7D6;
        }
      </style></head><body><div class="wrap">
        <div class="logo"><img src="${logoUrl}"></div>
        <h1>Bhagavad Gita</h1>
        <div class="tag">Every verse, explained.</div>
        <div class="pills">
          <span class="pill">iPhone · iPad · iPhone Duo · Mac</span>
          <span class="pill">100% Offline · No Ads</span>
        </div>
      </div></body></html>`,
      W, H, path.join(OUT_DIR, `text-${fmt}-08_closing.png`), true
    );
  }

  fs.writeFileSync(path.join(OUT_DIR, "layout.json"), JSON.stringify(layout, null, 2));
  await browser.close();
  console.log("==> all Bhagavad Gita v7 video graphics rendered ->", OUT_DIR);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
