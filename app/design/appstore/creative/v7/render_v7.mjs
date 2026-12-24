#!/usr/bin/env node
/**
 * Render Bhagavad Gita App Store Creative v7 (EN + HI):
 *  - en/Gita_header_3840x1646.png                 (Exact Apple Product Page Header)
 *  - en/Gita_search_3840x2560.png                 (Exact Apple Search Results Banner)
 *  - en/Gita_in_app_event_card_1920x1080.png      (16:9 In-App Event Card)
 *  - en/Gita_in_app_event_detail_1080x1920.png    (9:16 In-App Event Details)
 *  - en/Gita_web_social_header_2400x1260.png      (1.91:1 Web / Social Hero)
 *  - en/Gita_search_triptych_preview_1920x1200.png (Light + Dark App Store Search QA)
 *  - hi/Gita_header_3840x1646.png                 (Localized Hindi Product Page Header)
 *  - hi/Gita_search_3840x2560.png                 (Localized Hindi Search Results Banner)
 *  - hi/Gita_in_app_event_card_1920x1080.png      (Localized Hindi 16:9 In-App Event Card)
 *  - hi/Gita_in_app_event_detail_1080x1920.png    (Localized Hindi 9:16 In-App Event Details)
 *
 * Brand palette sourced directly from existing Bhagavad Gita assets:
 *   Marigold #FFD859 -> Saffron #FFA31E -> Orange #F26516 -> Vermillion #D43412
 *   Warm Parchment #FFF9EE -> #F7E2BC, Ink #3A1504, Luminous Gold #FFF2B2
 *   Signature motif: double-layer gold-embossed Kurukshetra ratha (art/chariot-silhouette.png)
 */

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const { chromium } = require("/Users/varunpant/Github/APPS/RigVeda/appstore/store-template/node_modules/playwright");

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const APPSTORE = path.resolve(__dirname, "../..");
const DESIGN = path.resolve(APPSTORE, "..");
const RAW_PHONE = path.join(APPSTORE, "raw/release/phone");
const RAW_DUO = path.join(APPSTORE, "raw/release/duo");
const RAW_ROOT = path.join(APPSTORE, "raw");
const REL_12_IPHONE_EN = path.join(APPSTORE, "release-1.2/iphone/en");
const LOGO_PATH = path.join(DESIGN, "logo/logo-1024.png");
const CHARIOT_PATH = path.join(__dirname, "_chariot_alpha.png");

const FONT_DIR_HALANT = "/Users/varunpant/Github/APPS/RigVeda/appstore/store-template/assets";
const FONT_DIR_APP = "/Users/varunpant/Github/APPS/RigVeda/Swift UI App/RigVeda/RigVeda/Resources/Fonts";

const OUT_EN = path.join(__dirname, "en");
const OUT_HI = path.join(__dirname, "hi");
fs.mkdirSync(OUT_EN, { recursive: true });
fs.mkdirSync(OUT_HI, { recursive: true });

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
    const ext = path.extname(p).toLowerCase();
    const mime = ext === ".jpg" || ext === ".jpeg" ? "image/jpeg" : "image/png";
    dataCache.set(p, `data:${mime};base64,${fs.readFileSync(p).toString("base64")}`);
  }
  return dataCache.get(p);
};

async function snap(page, html, width, height, destPath) {
  await page.setViewportSize({ width, height });
  const tmpHtml = path.join(__dirname, "_tmp_gita_v7.html");
  fs.writeFileSync(tmpHtml, html);
  await page.goto(`file://${tmpHtml}`, { waitUntil: "load" });
  await page.evaluate(() => document.fonts.ready);
  await page.screenshot({ path: destPath, omitBackground: false });
  fs.unlinkSync(tmpHtml);
  console.log(`  rendered ${path.relative(__dirname, destPath)} (${width}x${height})`);
  return destPath;
}

/**
 * Reusable double-layer embossed gold ratha (Kurukshetra chariot) CSS + HTML.
 * Creates a crisp bas-relief coin-embossed silhouette:
 *   - .ratha-shadow: warm deep vermillion bevel offset +3px, +4px
 *   - .ratha-face:   luminous metallic gold leaf gradient
 */
function rathaCss(chariotUrl, { opacity = 0.36, shadowOpacity = 0.24, faceBg = null, shadowColor = "rgba(104, 22, 4, 1)", pos = "center bottom" } = {}) {
  const fill = faceBg || "linear-gradient(180deg, #FFFCE0 0%, #FFE68A 58%, #FFC854 100%)";
  return `
    .ratha { position: absolute; pointer-events: none; }
    .ratha-layer {
      position: absolute; inset: 0;
      -webkit-mask-image: url("${chariotUrl}");
      -webkit-mask-size: contain; -webkit-mask-repeat: no-repeat; -webkit-mask-position: ${pos};
      mask-image: url("${chariotUrl}");
      mask-size: contain; mask-repeat: no-repeat; mask-position: ${pos};
    }
    .ratha-shadow {
      background: ${shadowColor};
      opacity: ${shadowOpacity};
      transform: translate(3px, 4px);
    }
    .ratha-face {
      background: ${fill};
      opacity: ${opacity};
    }
  `;
}

const RATHA_HTML = `<div class="ratha"><div class="ratha-layer ratha-shadow"></div><div class="ratha-layer ratha-face"></div></div>`;

const GITA_BRAND_BG = `
  radial-gradient(58% 92% at 50% 34%, rgba(255, 246, 178, 0.54) 0%, rgba(255, 214, 82, 0) 68%),
  radial-gradient(62% 86% at 88% 92%, rgba(196, 38, 12, 0.44) 0%, transparent 64%),
  radial-gradient(52% 80% at 10% 88%, rgba(232, 86, 18, 0.34) 0%, transparent 62%),
  linear-gradient(124deg, #FFD859 0%, #FFA31E 42%, #F26516 74%, #D43412 100%)
`;

function renderHeaderHtml({ lang, title, tagline, sub, leftShot, duoShot, rightShot }) {
  const logoUrl = F(LOGO_PATH);
  const chariotUrl = F(CHARIOT_PATH);
  const isHi = lang === "hi";
  const h1Font = isHi ? `"DevaApp", "Halant", serif` : `"Halant", Georgia, serif`;
  const h1Size = isHi ? "214px" : "220px";
  const tagFont = isHi ? `"DevaApp", sans-serif` : `"Halant", Georgia, serif`;
  const tagSize = isHi ? "66px" : "74px";

  return `<!doctype html><html><head><meta charset="utf-8"><style>
    ${FONTS_CSS}
    body {
      width: 3840px; height: 1646px; position: relative;
      background: ${GITA_BRAND_BG};
    }
    .halo {
      position: absolute; border-radius: 50%;
      border: 3px solid rgba(255, 246, 200, 0.22);
      left: 50%; top: 50%; transform: translate(-50%, -50%);
    }
    .h1 { width: 1480px; height: 1480px; }
    .h2 { width: 2220px; height: 2220px; opacity: 0.72; }

    ${rathaCss(chariotUrl, { opacity: 0.36, shadowOpacity: 0.24 })}
    .ratha {
      left: 50%; bottom: 26px; transform: translateX(-50%);
      width: 1020px; height: 530px; z-index: 2;
    }

    /* Center Art Safe Area (x: 1100..2740, y: 494..1152) */
    .center-safe {
      position: absolute; left: 50%; top: 45%; transform: translate(-50%, -50%);
      width: 1580px; text-align: center; z-index: 6;
      display: flex; flex-direction: column; align-items: center;
    }
    .logo-box {
      width: 164px; height: 164px; border-radius: 40px; overflow: hidden;
      border: 4px solid #FFF2B2;
      box-shadow: 0 22px 52px rgba(108, 28, 6, 0.34);
      margin-bottom: 24px;
    }
    .logo-box img { width: 100%; height: 100%; object-fit: cover; display: block; }
    h1 {
      font-family: ${h1Font};
      font-size: ${h1Size}; font-weight: ${isHi ? 700 : 600}; line-height: ${isHi ? 1.08 : 0.94};
      letter-spacing: ${isHi ? "0" : "-0.02em"}; color: #FFFDF8;
      text-shadow: 0 8px 34px rgba(108, 26, 6, 0.36);
      white-space: nowrap;
    }
    .tagline {
      font-family: ${tagFont};
      font-size: ${tagSize}; font-weight: 600; line-height: 1.12;
      color: #FFF3B0; margin-top: ${isHi ? "14px" : "10px"};
      text-shadow: 0 4px 20px rgba(108, 26, 6, 0.32);
    }
    .sub {
      font-family: "InterApp", "DevaApp", sans-serif;
      font-size: 34px; font-weight: 700; letter-spacing: ${isHi ? "0.08em" : "0.14em"};
      color: #FFF6D4; margin-top: 22px;
      text-shadow: 0 3px 16px rgba(108, 26, 6, 0.28);
    }

    .device {
      position: absolute;
      background: linear-gradient(145deg, #2D241E 0%, #16100C 55%, #090605 100%);
      border: 4px solid rgba(255, 244, 196, 0.36);
      box-shadow: 0 54px 128px rgba(88, 22, 4, 0.44), 0 14px 36px rgba(0,0,0,0.28);
    }
    .device img { display: block; width: 100%; height: 100%; object-fit: cover; }

    .iphone-left {
      left: 112px; top: 82px; width: 820px; height: 1756px;
      border-radius: 104px; padding: 24px;
      z-index: 3; transform: rotate(4.2deg);
    }
    .iphone-left img { border-radius: 82px; }

    .duo-right {
      right: 430px; top: 146px; width: 730px; height: 1036px;
      border-radius: 52px; padding: 18px;
      z-index: 3; transform: rotate(-3.2deg);
    }
    .duo-right img { border-radius: 36px; }
    .iphone-right {
      right: 78px; top: 310px; width: 560px; height: 1200px;
      border-radius: 76px; padding: 20px;
      z-index: 5; transform: rotate(4.2deg);
    }
    .iphone-right img { border-radius: 58px; }
  </style></head><body>
    <div class="halo h1"></div><div class="halo h2"></div>
    ${RATHA_HTML}
    <div class="device iphone-left"><img src="${F(leftShot)}"></div>
    <div class="center-safe">
      <div class="logo-box"><img src="${logoUrl}"></div>
      <h1>${title}</h1>
      <div class="tagline">${tagline}</div>
      <div class="sub">${sub}</div>
    </div>
    <div class="device duo-right"><img src="${F(duoShot)}"></div>
    <div class="device iphone-right"><img src="${F(rightShot)}"></div>
  </body></html>`;
}

function renderSearchHtml({ lang, pillText, title, tagline, leftShot, duoShot, midRightShot, farRightShot, cardHead, rows }) {
  const logoUrl = F(LOGO_PATH);
  const chariotUrl = F(CHARIOT_PATH);
  const isHi = lang === "hi";
  const h1Font = isHi ? `"DevaApp", "Halant", serif` : `"Halant", Georgia, serif`;
  const h1Size = isHi ? "312px" : "332px";
  const tagFont = isHi ? `"DevaApp", sans-serif` : `"Halant", Georgia, serif`;
  const tagSize = isHi ? "100px" : "118px";

  const rowsHtml = rows
    .map(([k, v]) => `<div class="wc-row"><strong>${k}</strong><span>${v}</span></div>`)
    .join("");

  return `<!doctype html><html><head><meta charset="utf-8"><style>
    ${FONTS_CSS}
    body {
      width: 3840px; height: 2560px; position: relative;
      background:
        radial-gradient(65% 75% at 50% 28%, rgba(255, 246, 178, 0.58) 0%, rgba(255, 214, 82, 0) 66%),
        radial-gradient(65% 70% at 86% 88%, rgba(196, 38, 12, 0.44) 0%, transparent 64%),
        linear-gradient(150deg, #FFD859 0%, #FFA31E 42%, #F26516 74%, #D43412 100%);
    }
    .halo {
      position: absolute; border-radius: 50%;
      border: 3px solid rgba(255, 246, 200, 0.22);
      left: 50%; top: 40%; transform: translate(-50%, -50%);
    }
    .h1 { width: 1960px; height: 1960px; }
    .h2 { width: 2740px; height: 2740px; opacity: 0.65; }

    /* Embossed gold Kurukshetra ratha softly glowing behind the top headline */
    ${rathaCss(chariotUrl, { opacity: 0.24, shadowOpacity: 0.16, pos: "center" })}
    .ratha {
      left: 50%; top: 140px; transform: translateX(-50%);
      width: 1460px; height: 758px; z-index: 2;
    }

    /* Bold Top Headline tuned for Apple's live full-frame 3:2 Search Card */
    .headline {
      position: absolute; left: 50%; top: 132px; transform: translateX(-50%);
      width: 3200px; text-align: center; z-index: 6;
      display: flex; flex-direction: column; align-items: center;
    }
    .pill {
      display: inline-flex; align-items: center; gap: 20px;
      background: rgba(102, 24, 6, 0.24);
      border: 2.5px solid rgba(255, 240, 176, 0.62);
      padding: 16px 42px; border-radius: 999px; margin-bottom: 24px;
    }
    .pill img { width: 54px; height: 54px; border-radius: 14px; }
    .pill span {
      font-family: "InterApp", "DevaApp", sans-serif; font-size: 38px; font-weight: 700;
      letter-spacing: ${isHi ? "0.08em" : "0.14em"}; color: #FFF5CE;
    }
    h1 {
      font-family: ${h1Font};
      font-size: ${h1Size}; font-weight: ${isHi ? 700 : 600}; line-height: ${isHi ? 1.04 : 0.88};
      letter-spacing: ${isHi ? "0" : "-0.02em"}; color: #FFFDF8;
      text-shadow: 0 10px 38px rgba(108, 26, 6, 0.40);
      white-space: nowrap;
    }
    .tagline {
      font-family: ${tagFont};
      font-size: ${tagSize}; font-weight: 600; line-height: 1.08;
      color: #FFF4B8; margin-top: ${isHi ? "14px" : "12px"};
      text-shadow: 0 6px 26px rgba(108, 26, 6, 0.34);
    }

    .device {
      position: absolute;
      background: linear-gradient(145deg, #2D241E 0%, #16100C 55%, #090605 100%);
      border: 4px solid rgba(255, 244, 196, 0.36);
      box-shadow: 0 54px 128px rgba(88, 22, 4, 0.44), 0 14px 36px rgba(0,0,0,0.28);
    }
    .device img { display: block; width: 100%; height: 100%; object-fit: cover; }

    .iphone-left {
      left: 72px; top: 820px; width: 740px; height: 1588px;
      border-radius: 94px; padding: 22px;
      z-index: 3; transform: rotate(3.2deg);
    }
    .iphone-left img { border-radius: 74px; }

    .duo-mid {
      left: 930px; top: 960px; width: 1040px; height: 1474px;
      border-radius: 62px; padding: 22px;
      z-index: 4; transform: rotate(-1.5deg);
    }
    .duo-mid img { border-radius: 42px; }

    .iphone-mid-right {
      left: 1920px; top: 1010px; width: 910px; height: 1950px;
      border-radius: 108px; padding: 25px;
      z-index: 5; transform: rotate(1.8deg);
    }
    .iphone-mid-right img { border-radius: 84px; }

    .iphone-far-right {
      right: 72px; top: 820px; width: 740px; height: 1588px;
      border-radius: 94px; padding: 22px;
      z-index: 3; transform: rotate(-3.2deg);
    }
    .iphone-far-right img { border-radius: 74px; }

    .word-card {
      position: absolute; left: 1360px; bottom: 68px; width: 1080px; z-index: 7;
      border-radius: 44px; padding: 40px 52px;
      background: #FFFBF2;
      border: 3px solid #F2C97D;
      box-shadow: 0 42px 98px rgba(84, 22, 4, 0.44);
    }
    .wc-head {
      font-family: "InterApp", "DevaApp", sans-serif;
      font-size: 26px; font-weight: 800; letter-spacing: ${isHi ? "0.08em" : "0.14em"};
      color: #C43A10; margin-bottom: 18px;
    }
    .wc-row {
      display: flex; justify-content: space-between; padding: 13px 0;
      border-bottom: 1.5px solid rgba(58, 21, 4, 0.09);
      font-family: "InterApp", "DevaApp", sans-serif; font-size: 35px;
    }
    .wc-row:last-child { border-bottom: none; }
    .wc-row strong { color: #3A1504; font-weight: 700; }
    .wc-row span { color: #6E4B37; }
  </style></head><body>
    <div class="halo h1"></div><div class="halo h2"></div>
    ${RATHA_HTML}
    <div class="device iphone-left"><img src="${F(leftShot)}"></div>
    <div class="headline">
      <div class="pill"><img src="${logoUrl}"><span>${pillText}</span></div>
      <h1>${title}</h1>
      <div class="tagline">${tagline}</div>
    </div>
    <div class="device duo-mid"><img src="${F(duoShot)}"></div>
    <div class="device iphone-mid-right"><img src="${F(midRightShot)}"></div>
    <div class="device iphone-far-right"><img src="${F(farRightShot)}"></div>
  </body></html>`;
}

function renderEventCardHtml({ duoShot, phoneShot }) {
  const logoUrl = F(LOGO_PATH);
  const chariotUrl = F(CHARIOT_PATH);
  return `<!doctype html><html><head><meta charset="utf-8"><style>
    ${FONTS_CSS}
    body {
      width: 1920px; height: 1080px; position: relative;
      background:
        radial-gradient(85% 75% at 22% 24%, rgba(255, 244, 174, 0.50) 0%, transparent 62%),
        radial-gradient(75% 70% at 88% 85%, rgba(196, 38, 12, 0.44) 0%, transparent 62%),
        linear-gradient(148deg, #FFD859 0%, #FFA31E 44%, #F26516 74%, #D43412 100%);
    }
    ${rathaCss(chariotUrl, { opacity: 0.40, shadowOpacity: 0.26, pos: "left bottom" })}
    .ratha {
      left: 96px; bottom: 264px; width: 690px; height: 358px; z-index: 3;
    }
    .scrim {
      position: absolute; inset: 0;
      background: linear-gradient(180deg, rgba(0,0,0,0) 56%, rgba(52, 14, 4, 0.68) 88%, rgba(32, 8, 2, 0.86) 100%);
      z-index: 2;
    }
    .emblem {
      position: absolute; left: 96px; top: 88px; z-index: 4;
      width: 148px; height: 148px; border-radius: 36px; overflow: hidden;
      border: 4px solid #FFF2B2;
      box-shadow: 0 22px 48px rgba(108, 26, 6, 0.38);
    }
    .emblem img { width: 100%; height: 100%; object-fit: cover; display: block; }
    .duo {
      position: absolute; right: 356px; top: 86px; width: 510px; height: 724px; z-index: 3;
      border-radius: 36px; padding: 13px;
      background: linear-gradient(145deg, #2D241E, #120C08);
      border: 2px solid rgba(255,240,180,0.36);
      box-shadow: 0 36px 84px rgba(88, 22, 4, 0.48);
      transform: rotate(-2.2deg);
    }
    .duo img { width: 100%; height: 100%; object-fit: cover; border-radius: 24px; }
    .iphone {
      position: absolute; right: 86px; top: 68px; width: 326px; height: 690px; z-index: 4;
      border-radius: 48px; padding: 12px;
      background: linear-gradient(145deg, #2D241E, #120C08);
      border: 2px solid rgba(255,240,180,0.40);
      box-shadow: 0 40px 90px rgba(88, 22, 4, 0.54);
      transform: rotate(2.8deg);
    }
    .iphone img { width: 100%; height: 100%; object-fit: cover; border-radius: 37px; }
  </style></head><body>
    <div class="scrim"></div>
    ${RATHA_HTML}
    <div class="emblem"><img src="${logoUrl}"></div>
    <div class="duo"><img src="${F(duoShot)}"></div>
    <div class="iphone"><img src="${F(phoneShot)}"></div>
  </body></html>`;
}

function renderEventDetailHtml({ duoShot, phoneShot }) {
  const logoUrl = F(LOGO_PATH);
  const chariotUrl = F(CHARIOT_PATH);
  return `<!doctype html><html><head><meta charset="utf-8"><style>
    ${FONTS_CSS}
    body {
      width: 1080px; height: 1920px; position: relative;
      background:
        radial-gradient(85% 65% at 50% 18%, rgba(255, 244, 176, 0.52) 0%, transparent 62%),
        radial-gradient(80% 60% at 80% 85%, rgba(196, 38, 12, 0.44) 0%, transparent 62%),
        linear-gradient(164deg, #FFD859 0%, #FFA31E 44%, #F26516 74%, #D43412 100%);
    }
    ${rathaCss(chariotUrl, { opacity: 0.36, shadowOpacity: 0.24, pos: "center" })}
    .ratha {
      left: 50%; top: 1200px; transform: translateX(-50%);
      width: 760px; height: 394px; z-index: 3;
    }
    .scrim {
      position: absolute; inset: 0; z-index: 2;
      background: linear-gradient(180deg, rgba(0,0,0,0) 58%, rgba(52, 14, 4, 0.72) 82%, rgba(30, 8, 2, 0.92) 100%);
    }
    .emblem {
      position: absolute; left: 50%; top: 88px; transform: translateX(-50%); z-index: 4;
      width: 148px; height: 148px; border-radius: 36px; overflow: hidden;
      border: 4px solid #FFF2B2;
      box-shadow: 0 22px 48px rgba(108, 26, 6, 0.36);
    }
    .emblem img { width: 100%; height: 100%; object-fit: cover; display: block; }
    .duo {
      position: absolute; left: 56px; top: 344px; width: 540px; height: 766px; z-index: 3;
      border-radius: 38px; padding: 13px;
      background: linear-gradient(145deg, #2D241E, #120C08);
      border: 2px solid rgba(255,240,180,0.36);
      box-shadow: 0 36px 80px rgba(88, 22, 4, 0.48);
      transform: rotate(-3.2deg);
    }
    .duo img { width: 100%; height: 100%; object-fit: cover; border-radius: 26px; }
    .iphone {
      position: absolute; right: 74px; top: 278px; width: 420px; height: 890px; z-index: 4;
      border-radius: 58px; padding: 15px;
      background: linear-gradient(145deg, #2D241E, #120C08);
      border: 2px solid rgba(255,240,180,0.40);
      box-shadow: 0 42px 96px rgba(88, 22, 4, 0.56);
      transform: rotate(2.6deg);
    }
    .iphone img { width: 100%; height: 100%; object-fit: cover; border-radius: 44px; }
  </style></head><body>
    <div class="scrim"></div>
    ${RATHA_HTML}
    <div class="emblem"><img src="${logoUrl}"></div>
    <div class="duo"><img src="${F(duoShot)}"></div>
    <div class="iphone"><img src="${F(phoneShot)}"></div>
  </body></html>`;
}

async function main() {
  const browser = await chromium.launch();
  const page = await browser.newPage({ deviceScaleFactor: 1 });

  // 1. ENGLISH PRODUCT PAGE HEADER (3840 x 1646)
  await snap(
    page,
    renderHeaderHtml({
      lang: "en",
      title: "Bhagavad Gita",
      tagline: "Every verse, explained.",
      sub: "SANSKRIT · HINDI · ENGLISH",
      leftShot: path.join(RAW_PHONE, "verse-sa.png"),
      duoShot: path.join(RAW_DUO, "words-en.png"),
      rightShot: path.join(RAW_PHONE, "progress-en.png"),
    }),
    3840,
    1646,
    path.join(OUT_EN, "Gita_header_3840x1646.png")
  );

  // 2. ENGLISH SEARCH RESULTS BANNER (3840 x 2560)
  await snap(
    page,
    renderSearchHtml({
      lang: "en",
      pillText: "SANSKRIT · HINDI · ENGLISH",
      title: "Bhagavad Gita",
      tagline: "Every verse, explained.",
      leftShot: path.join(RAW_PHONE, "verse-sa.png"),
      duoShot: path.join(RAW_DUO, "words-en.png"),
      midRightShot: path.join(RAW_PHONE, "progress-en.png"),
      farRightShot: path.join(RAW_ROOT, "3-search.png"),
      cardHead: "WORD BY WORD · VERSE 2.47",
      rows: [
        ["karmaṇi", "in prescribed duty"],
        ["eva", "only"],
        ["adhikāraḥ", "right, authority"],
        ["mā phaleṣu", "never in the fruits"],
      ],
    }),
    3840,
    2560,
    path.join(OUT_EN, "Gita_search_3840x2560.png")
  );

  // 3. HINDI PRODUCT PAGE HEADER (3840 x 1646)
  await snap(
    page,
    renderHeaderHtml({
      lang: "hi",
      title: "भगवद्गीता",
      tagline: "हर श्लोक, शब्द दर शब्द।",
      sub: "संस्कृत · हिन्दी · अंग्रेजी",
      leftShot: path.join(RAW_PHONE, "verse-sa.png"),
      duoShot: path.join(RAW_DUO, "words-sa.png"),
      rightShot: path.join(RAW_PHONE, "progress-sa.png"),
    }),
    3840,
    1646,
    path.join(OUT_HI, "Gita_header_3840x1646.png")
  );

  // 4. HINDI SEARCH RESULTS BANNER (3840 x 2560)
  await snap(
    page,
    renderSearchHtml({
      lang: "hi",
      pillText: "संस्कृत · हिन्दी · अंग्रेजी",
      title: "भगवद्गीता",
      tagline: "हर श्लोक, शब्द दर शब्द।",
      leftShot: path.join(RAW_PHONE, "verse-sa.png"),
      duoShot: path.join(RAW_DUO, "words-sa.png"),
      midRightShot: path.join(RAW_PHONE, "progress-sa.png"),
      farRightShot: path.join(RAW_PHONE, "contents-sa.png"),
      cardHead: "शब्दार्थ · श्लोक २.४७",
      rows: [
        ["कर्मणि", "कर्म करने में"],
        ["एव", "केवल"],
        ["अधिकारः", "अधिकार"],
        ["मा फलेषु", "फलों में कभी नहीं"],
      ],
    }),
    3840,
    2560,
    path.join(OUT_HI, "Gita_search_3840x2560.png")
  );

  // 5. ENGLISH IN-APP EVENT CARD & DETAILS
  await snap(
    page,
    renderEventCardHtml({
      duoShot: path.join(RAW_DUO, "words-en.png"),
      phoneShot: path.join(RAW_PHONE, "verse-sa.png"),
    }),
    1920,
    1080,
    path.join(OUT_EN, "Gita_in_app_event_card_1920x1080.png")
  );
  await snap(
    page,
    renderEventDetailHtml({
      duoShot: path.join(RAW_DUO, "words-en.png"),
      phoneShot: path.join(RAW_PHONE, "verse-sa.png"),
    }),
    1080,
    1920,
    path.join(OUT_EN, "Gita_in_app_event_detail_1080x1920.png")
  );

  // 6. HINDI IN-APP EVENT CARD & DETAILS
  await snap(
    page,
    renderEventCardHtml({
      duoShot: path.join(RAW_DUO, "words-sa.png"),
      phoneShot: path.join(RAW_PHONE, "verse-sa.png"),
    }),
    1920,
    1080,
    path.join(OUT_HI, "Gita_in_app_event_card_1920x1080.png")
  );
  await snap(
    page,
    renderEventDetailHtml({
      duoShot: path.join(RAW_DUO, "words-sa.png"),
      phoneShot: path.join(RAW_PHONE, "verse-sa.png"),
    }),
    1080,
    1920,
    path.join(OUT_HI, "Gita_in_app_event_detail_1080x1920.png")
  );

  // 7. WEB / SOCIAL / LAUNCH HERO BANNER (2400 x 1260 — 1.91:1)
  {
    const logoUrl = F(LOGO_PATH);
    const chariotUrl = F(CHARIOT_PATH);
    const html = `<!doctype html><html><head><meta charset="utf-8"><style>
      ${FONTS_CSS}
      body {
        width: 2400px; height: 1260px; position: relative;
        background:
          radial-gradient(62% 95% at 18% 18%, #FFE896 0%, rgba(255,216,102,0) 60%),
          radial-gradient(60% 90% at 88% 82%, rgba(232, 86, 22, 0.30) 0%, transparent 64%),
          linear-gradient(124deg, #FFF9EE 0%, #F7E2BC 48%, #F4B648 100%);
        color: #3A1504;
      }
      .halo {
        position: absolute; border-radius: 50%; border: 2px solid rgba(120,42,8,0.08);
        right: 90px; top: 50%; transform: translateY(-50%);
      }
      .h1 { width: 1040px; height: 1040px; }
      .h2 { width: 1460px; height: 1460px; right: -120px; }

      ${rathaCss(chariotUrl, {
        opacity: 0.16,
        shadowOpacity: 0.08,
        faceBg: "linear-gradient(180deg, #B85214 0%, #8C310C 100%)",
        shadowColor: "#FFFDF6",
        pos: "left bottom",
      })}
      .ratha {
        left: 118px; bottom: 26px; width: 610px; height: 316px; z-index: 1;
      }

      .left {
        position: absolute; left: 118px; top: 47%; transform: translateY(-50%);
        width: 1040px; z-index: 3;
      }
      .brand-row { display: flex; align-items: center; gap: 26px; margin-bottom: 34px; }
      .emblem {
        width: 118px; height: 118px; border-radius: 28px; overflow: hidden;
        border: 3px solid #FFE896;
        box-shadow: 0 20px 44px rgba(120, 42, 8, 0.30);
      }
      .emblem img { width: 100%; height: 100%; object-fit: cover; display: block; }
      .b-name { font-family: "Halant", Georgia, serif; font-size: 62px; font-weight: 600; line-height: 1; color: #3A1504; }
      .b-tag { font-family: "InterApp", sans-serif; font-size: 18px; font-weight: 700; letter-spacing: 0.16em; color: #C23C10; margin-top: 6px; }

      h1 {
        font-family: "Halant", Georgia, serif;
        font-size: 102px; font-weight: 600; line-height: 1.02; letter-spacing: -0.02em;
        color: #2E1105; margin-bottom: 24px;
      }
      h1 em { font-style: normal; color: #C23C10; }
      .sub {
        font-family: "InterApp", sans-serif; font-size: 30px; font-weight: 450; line-height: 1.44;
        color: #5E361E; max-width: 860px; margin-bottom: 40px;
      }
      .pills { display: flex; flex-wrap: wrap; gap: 14px; }
      .pill {
        font-family: "InterApp", sans-serif; font-size: 22px; font-weight: 600;
        padding: 13px 24px; border-radius: 999px;
        background: rgba(58, 21, 4, 0.09); border: 1.5px solid rgba(58,21,4,0.14);
        color: #3A1504;
      }

      .stage { position: absolute; right: 70px; top: 0; bottom: 0; width: 1120px; z-index: 3; }
      .dev {
        position: absolute;
        background: linear-gradient(145deg, #2D241E, #120C08);
        border: 3px solid rgba(255,255,255,0.26);
        box-shadow: 0 46px 104px rgba(72, 22, 4, 0.36);
      }
      .dev img { width: 100%; height: 100%; object-fit: cover; display: block; }
      .duo {
        left: 110px; top: 150px; width: 640px; height: 908px;
        border-radius: 44px; padding: 16px;
        transform: rotate(-2.4deg);
        z-index: 3;
      }
      .duo img { border-radius: 30px; }
      .iphone {
        right: 40px; top: 210px; width: 410px; height: 874px;
        border-radius: 56px; padding: 14px;
        transform: rotate(3.2deg);
        z-index: 4;
      }
      .iphone img { border-radius: 44px; }
    </style></head><body>
      <div class="halo h1"></div><div class="halo h2"></div>
      ${RATHA_HTML}
      <div class="left">
        <div class="brand-row">
          <div class="emblem"><img src="${logoUrl}"></div>
          <div>
            <div class="b-name">Bhagavad Gita</div>
            <div class="b-tag">SANSKRIT · HINDI · ENGLISH</div>
          </div>
        </div>
        <h1>Timeless wisdom,<br><em>made effortless</em><br>for every day.</h1>
        <div class="sub">All 701 verses across 18 chapters with word-by-word Sanskrit meanings, Hindi &amp; English translations, instant offline search, reading streaks, and native iPhone Duo layouts.</div>
        <div class="pills">
          <span class="pill">701 Verses · 18 Chapters</span>
          <span class="pill">Word-by-Word Sanskrit</span>
          <span class="pill">iPhone Duo Native</span>
          <span class="pill">100% Offline · No Ads</span>
        </div>
      </div>
      <div class="stage">
        <div class="dev duo"><img src="${F(path.join(RAW_DUO, "words-en.png"))}"></div>
        <div class="dev iphone"><img src="${F(path.join(RAW_PHONE, "verse-sa.png"))}"></div>
      </div>
    </body></html>`;
    await snap(page, html, 2400, 1260, path.join(OUT_EN, "Gita_web_social_header_2400x1260.png"));
  }

  // 8. APP STORE SEARCH RESULTS LIVE-SCALE QA MOCKUP (LIGHT + DARK)
  {
    const slot1 = F(path.join(REL_12_IPHONE_EN, "0-landing.png"));
    const slot2 = F(path.join(REL_12_IPHONE_EN, "1-sanskrit.png"));
    const slot3 = F(path.join(REL_12_IPHONE_EN, "2-switch.png"));
    const icon = F(LOGO_PATH);

    const renderPhoneSearch = (mode) => `
      <div class="phone-card ${mode}">
        <div class="mode-tag">${mode === "light" ? "iOS APP STORE SEARCH · LIGHT MODE" : "iOS APP STORE SEARCH · DARK MODE"}</div>
        <div class="search-bar"><span>⌕</span> bhagavad gita sanskrit</div>
        <div class="app-row">
          <img class="app-icon" src="${icon}">
          <div class="app-info">
            <div class="app-name">Bhagavad Gita</div>
            <div class="app-sub">Sanskrit, Hindi &amp; English</div>
            <div class="app-stars">★★★★★ <span>4.9 · Books</span></div>
          </div>
          <div class="get-btn">GET</div>
        </div>
        <div class="triptych">
          <div class="slot"><img src="${slot1}"><span class="slot-lbl">Slot 1</span></div>
          <div class="slot"><img src="${slot2}"><span class="slot-lbl">Slot 2</span></div>
          <div class="slot"><img src="${slot3}"><span class="slot-lbl">Slot 3</span></div>
        </div>
        <div class="caption-note">Current release-1.2 Slots 1–3 at real ~105 pt iPhone search thumbnail scale.</div>
      </div>`;

    const html = `<!doctype html><html><head><meta charset="utf-8"><style>
      ${FONTS_CSS}
      body {
        width: 1920px; height: 1200px;
        background: linear-gradient(155deg, #F6EFE4 0%, #EADAC2 100%);
        display: flex; flex-direction: column; align-items: center; justify-content: center;
        padding: 46px 64px; gap: 32px;
        font-family: "InterApp", sans-serif;
      }
      .hdr { text-align: center; }
      .hdr h1 { font-family: "Halant", Georgia, serif; font-size: 58px; font-weight: 600; color: #3A1504; line-height: 1.05; }
      .hdr p { font-size: 21px; color: #6E513D; margin-top: 8px; }
      .grid { display: flex; gap: 48px; width: 100%; justify-content: center; }
      .phone-card {
        width: 840px; border-radius: 42px; padding: 34px 36px 32px;
        box-shadow: 0 32px 76px rgba(48, 22, 8, 0.20);
      }
      .phone-card.light { background: #FFFFFF; color: #111113; border: 1px solid rgba(0,0,0,0.08); }
      .phone-card.dark  { background: #0C0C0E; color: #F5F5F7; border: 1px solid rgba(255,255,255,0.10); }
      .mode-tag {
        font-size: 13px; font-weight: 700; letter-spacing: 0.14em; margin-bottom: 18px;
        color: #C95314;
      }
      .phone-card.dark .mode-tag { color: #FFB84D; }
      .search-bar {
        padding: 14px 20px; border-radius: 16px; font-size: 20px; font-weight: 500;
        margin-bottom: 26px; display: flex; align-items: center; gap: 10px;
      }
      .light .search-bar { background: #F1F1F5; color: #1D1D1F; }
      .dark  .search-bar { background: #1C1C1F; color: #F5F5F7; }
      .app-row { display: flex; align-items: center; gap: 18px; margin-bottom: 24px; }
      .app-icon { width: 84px; height: 84px; border-radius: 20px; box-shadow: 0 6px 18px rgba(0,0,0,0.18); }
      .app-info { flex: 1; }
      .app-name { font-size: 26px; font-weight: 700; }
      .app-sub { font-size: 18px; opacity: 0.65; margin-top: 2px; }
      .app-stars { font-size: 16px; color: #F28B1A; margin-top: 4px; font-weight: 600; }
      .app-stars span { opacity: 0.65; color: inherit; }
      .get-btn {
        background: #007AFF; color: #fff; font-size: 18px; font-weight: 700;
        padding: 10px 28px; border-radius: 999px;
      }
      .triptych { display: grid; grid-template-columns: repeat(3, 1fr); gap: 14px; }
      .slot { position: relative; }
      .slot img {
        width: 100%; height: auto; display: block; border-radius: 20px;
        box-shadow: 0 10px 26px rgba(0,0,0,0.16);
      }
      .slot-lbl {
        position: absolute; bottom: 10px; right: 10px;
        background: rgba(0,0,0,0.68); color: #fff; font-size: 12px; font-weight: 700;
        padding: 4px 10px; border-radius: 999px;
      }
      .caption-note { font-size: 15px; opacity: 0.66; margin-top: 20px; text-align: center; }
    </style></head><body>
      <div class="hdr">
        <h1>Bhagavad Gita — App Store Search Live Scale Preview</h1>
        <p>Current release-1.2 iPhone Slots 1–3 checked in Light &amp; Dark mode at real search scale</p>
      </div>
      <div class="grid">
        ${renderPhoneSearch("light")}
        ${renderPhoneSearch("dark")}
      </div>
    </body></html>`;
    await snap(page, html, 1920, 1200, path.join(OUT_EN, "Gita_search_triptych_preview_1920x1200.png"));
  }

  await browser.close();
  console.log("==> all 10 Bhagavad Gita creative/v7 banners rendered successfully");
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
