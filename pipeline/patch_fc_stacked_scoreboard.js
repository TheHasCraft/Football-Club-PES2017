/**
 * PES 2017 -> Exact Vertical Stacked Football Club Live Scoreboard Patcher
 * Patches workspace/staging/common/menu/licence/game2dPes.bin IN-PLACE (exact byte length, zero offset shift)
 * to transform PES 2017's horizontal scoreboard (AFP[5] `game2d_score` + GE2D `game2d_score_shape20`)
 * into the iconic Football Club Vertical Stacked Stepped Scoreboard:
 *
 *   +--------------------------+
 *   |     [FC] FOOTBALL CLUB   |         (Top Matte Black Header #0C0E12, 222x26, x=-168..+54, y=-30..-4)
 *   +------------+-------------+-------+
 *   |    6:31    |     NEW     |   0   | (Col 1: Solid Football Club Green #11E86A + Dark Navy Clock #09121E)
 *   +------------+-------------+       | (Col 2: Pure White #FFFFFF + Bold Black Team Name #0C0F14, 2px gap)
 *   |  (+1' opt) |     CHE     |   0   | (Col 3: Continuous Solid Matte Black #111317 + Bold White Scores)
 *   +------------+-------------+-------+
 *
 * Must run AFTER `pipeline/straighten_broadcast_ge2d.js` so `game2d_score_shape20`'s stacked Row 1 + Row 2
 * vector clipping rectangles are never overwritten.
 *
 * Usage:
 *   node pipeline/patch_fc_stacked_scoreboard.js
 */
const fs = require('fs');
const path = require('path');
const { readCpkHeader, unzlibWesys, zlibWesys, resolvePesDataDir } = require('./cpk_tool');

const MOD_ROOT = path.resolve(__dirname, '..');
const DATA_DIR = resolvePesDataDir();
const DT11_CPK = path.join(DATA_DIR, 'dt11_win.cpk');
const LIVE_BIN = path.join(MOD_ROOT, 'workspace/staging', 'common', 'menu', 'licence', 'game2dPes.bin');
const BKP_LAY  = path.join(MOD_ROOT, 'workspace/vanilla_backup', 'common', 'menu', 'licence', 'game2dPesLayout.bin');
const LIVE_LAY = path.join(MOD_ROOT, 'workspace/staging', 'common', 'menu', 'licence', 'game2dPesLayout.bin');

// Parse optional --tv-bug PESN|FC|None (defaults to theme_config.json brand.tvBugDefault) & clock contrast color
const cliArgs = process.argv.slice(2);
const tvBugIdx = cliArgs.indexOf('--tv-bug');
let tvBugMode = (tvBugIdx >= 0 && cliArgs[tvBugIdx + 1]) ? cliArgs[tvBugIdx + 1].toUpperCase() : '';
let clockTextRgb = 0x09121e;
try {
  const cfg = JSON.parse(fs.readFileSync(path.join(MOD_ROOT, 'assets', 'theme_config.json'), 'utf8'));
  if (!tvBugMode) tvBugMode = String((cfg.brand && cfg.brand.tvBugDefault) || 'PESN').toUpperCase();
  const pName = process.env.PES2017_THEME_PRESET || cfg.preset;
  const cols = { ...cfg.colors, ...(pName && cfg.presets && cfg.presets[pName] ? cfg.presets[pName] : {}) };
  if (cols.darkNavyText && /^#?[0-9a-fA-F]{6}$/.test(cols.darkNavyText.trim())) {
    clockTextRgb = parseInt(cols.darkNavyText.trim().replace('#', ''), 16);
  }
  if (cols.accentPrimary && /^#?[0-9a-fA-F]{6}$/.test(cols.accentPrimary.trim())) {
    const ah = cols.accentPrimary.trim().replace('#', '');
    const lum = (0.299 * parseInt(ah.slice(0, 2), 16) + 0.587 * parseInt(ah.slice(2, 4), 16) + 0.114 * parseInt(ah.slice(4, 6), 16)) / 255;
    if (lum < 0.42) clockTextRgb = 0xffffff; // Auto-flip to crisp white on dark custom accent themes!
  }
} catch {
  if (!tvBugMode) tvBugMode = 'PESN';
}
if (!['PESN', 'FC', 'BEIN', 'ESPN', 'SKYSPORTS', 'TNTSPORTS', 'INDOSIAR', 'DAZN', 'CUSTOM', 'NONE'].includes(tvBugMode)) {
  throw new Error('Invalid --tv-bug mode: ' + tvBugMode);
}

if (!fs.existsSync(LIVE_BIN)) {
  throw new Error('Missing compiled live game2dPes.bin: ' + LIVE_BIN);
}

const { isWesys, data: raw } = unzlibWesys(fs.readFileSync(LIVE_BIN));
if (!isWesys) throw new Error('game2dPes.bin is not WESYS');
const buf = Buffer.from(raw);

// Locate TXP2 & AFP[5] (game2d_score) dynamically by signature + size (zero hardcoded fragility!)
const txp = buf.indexOf('TXP2');
if (txp < 0) throw new Error('TXP2 not found in game2dPes.bin');

const AFP_MAGIC = Buffer.from('c1d0b20b', 'hex');
let afpStart = -1, afpSize = 0;
{
  let pos = 0;
  while ((pos = buf.indexOf(AFP_MAGIC, pos)) >= 0) {
    const sz = buf.readUInt32BE(pos + 4);
    if (sz < 0x40 || pos + sz > buf.length) { pos += 4; continue; }
    const slice = buf.subarray(pos, pos + sz);
    const s2o = slice.readUInt32BE(0x30), s2l = slice.readUInt32BE(0x34);
    if (s2o + s2l <= sz) {
      const dec = Buffer.alloc(Math.min(64, s2l));
      for (let i = 0; i < dec.length; i++) dec[i] = (slice[s2o + i] - (0x80 + i)) & 0xff;
      if (dec.toString('ascii').includes('game2d_score\0')) {
        afpStart = pos;
        afpSize = sz;
        break;
      }
    }
    pos += sz;
  }
}
if (afpStart < 0) throw new Error('AFP game2d_score not found in game2dPes.bin');
const afp = buf.subarray(afpStart, afpStart + afpSize);

// =========================================================================
// 1) REMAP GE2D `game2d_score_shape20` (clipDepth=4 mask for scoreGradation_0 Pure White!)
//    Comp 0 -> Row 1 Pure White Home Box: [-50.0 .. +54.0] x [-4.0 .. +35.0]  (104x39)
//    Comp 1 -> Row 2 Pure White Away Box: [-50.0 .. +54.0] x [+37.0 .. +76.0] (104x39, exact 2px gap!)
// =========================================================================
function remapShape20() {
  const shpCnt = buf.readUInt32BE(txp + 0x58);
  const shpTbl = txp + buf.readUInt32BE(txp + 0x5c);

  // Locate shape20 (vCnt === 35 in game2dPes.bin — unique!)
  let sStart = -1, sz = 0;
  for (let i = 0; i < shpCnt; i++) {
    const rec = shpTbl + i * 12;
    const s = txp + buf.readUInt32BE(rec + 8);
    if (buf.subarray(s, s + 4).toString('ascii') === 'GE2D' && buf.readUInt16BE(s + 20) === 35) {
      sStart = s;
      sz = buf.readUInt32BE(rec + 4);
      break;
    }
  }
  if (sStart < 0) throw new Error('game2d_score_shape20 (vCnt=35) not found!');

  const vCnt = buf.readUInt16BE(sStart + 20);
  const vOff = buf.readUInt32BE(sStart + 32);
  const cmdOff = buf.readUInt32BE(sStart + 48);
  const idxOff = buf.readUInt32BE(sStart + cmdOff + 12);

  const pts = [];
  for (let v = 0; v < vCnt; v++) {
    pts.push([buf.readFloatBE(sStart + vOff + v * 8), buf.readFloatBE(sStart + vOff + v * 8 + 4)]);
  }

  // Group into connected components via triangle index buffer
  const par = Array.from({ length: vCnt }, (_, k) => k);
  const find = a => (par[a] === a ? a : (par[a] = find(par[a])));
  const nIdx = Math.floor((sz - idxOff) / 2);
  for (let t = 0; t + 2 < nIdx; t += 3) {
    const a = buf.readUInt16BE(sStart + idxOff + t * 2);
    const b = buf.readUInt16BE(sStart + idxOff + (t + 1) * 2);
    const c = buf.readUInt16BE(sStart + idxOff + (t + 2) * 2);
    if (a < vCnt && b < vCnt && c < vCnt) {
      const ra = find(a);
      par[find(b)] = ra;
      par[find(c)] = ra;
    }
  }
  const comps = [];
  const map = new Map();
  for (let v = 0; v < vCnt; v++) {
    const r = find(v);
    if (!map.has(r)) { map.set(r, []); comps.push(map.get(r)); }
    map.get(r).push(v);
  }
  if (comps.length !== 2) throw new Error('Expected 2 components in shape20, found ' + comps.length);

  // Target exact sharp 90deg rectangles for Row 1 & Row 2 Pure White Team Boxes (IDENTICAL 38.5px height, crisp 2.5px gap!)
  const targets = [
    { minX: -50.0, maxX: 54.0, minY: -3.5, maxY: 35.0 }, // Comp 0: Row 1 Home White Box (104x38.5)
    { minX: -50.0, maxX: 54.0, minY: 37.5, maxY: 76.0 }, // Comp 1: Row 2 Away White Box (104x38.5, exact 2.5px gap!)
  ];

  for (let ci = 0; ci < 2; ci++) {
    const vs = comps[ci];
    const tgt = targets[ci];
    let minX = Infinity, maxX = -Infinity, minY = Infinity, maxY = -Infinity;
    for (const v of vs) {
      const [x, y] = pts[v];
      if (x < minX) minX = x; if (x > maxX) maxX = x;
      if (y < minY) minY = y; if (y > maxY) maxY = y;
    }
    const cx = (minX + maxX) * 0.5, cy = (minY + maxY) * 0.5;
    const hx = (maxX - minX) * 0.5, hy = (maxY - minY) * 0.5;
    const tcx = (tgt.minX + tgt.maxX) * 0.5, tcy = (tgt.minY + tgt.maxY) * 0.5;
    const thx = (tgt.maxX - tgt.minX) * 0.5, thy = (tgt.maxY - tgt.minY) * 0.5;

    // Project onto unit square [-1..1]x[-1..1] then map to target rectangle, preserving winding & snapping 4 corners!
    const mapped = new Map();
    for (const v of vs) {
      const nx = (pts[v][0] - cx) / hx;
      const ny = (pts[v][1] - cy) / hy;
      const s = Math.max(Math.abs(nx), Math.abs(ny));
      const ux = s > 1e-5 ? nx / s : nx;
      const uy = s > 1e-5 ? ny / s : ny;
      mapped.set(v, [tcx + ux * thx, tcy + uy * thy]);
    }
    const corners = [
      [tgt.minX, tgt.minY, -1, -1],
      [tgt.maxX, tgt.minY, +1, -1],
      [tgt.maxX, tgt.maxY, +1, +1],
      [tgt.minX, tgt.maxY, -1, +1],
    ];
    for (const [kx, ky, sx, sy] of corners) {
      let bestV = -1, bestD = Infinity;
      for (const v of vs) {
        const [px, py] = mapped.get(v);
        if ((px - tcx) * sx < 0 || (py - tcy) * sy < 0) continue;
        const d = Math.hypot((px - kx) / thx, (py - ky) / thy);
        if (d < bestD) { bestD = d; bestV = v; }
      }
      if (bestV >= 0) mapped.set(bestV, [kx, ky]);
    }
    for (const [v, [fx, fy]] of mapped.entries()) {
      buf.writeFloatBE(fx, sStart + vOff + v * 8);
      buf.writeFloatBE(fy, sStart + vOff + v * 8 + 4);
    }
  }
  console.log('  [1/4] Remapped GE2D game2d_score_shape20 -> Row 1 [-50..+54]x[-4..+35] & Row 2 [-50..+54]x[+37..+76] (2px gap)');
}

// =========================================================================
// Helper: Strictly verified PlaceObject (0x1fc0) in-place patcher
// =========================================================================
function patchPlaceObj(relOff, expectDepth, expectCid, opts) {
  if (afp[relOff] !== 0x1f || afp[relOff + 1] !== 0xc0) {
    throw new Error(`Expected 1fc0 tag at afp+0x${relOff.toString(16)}`);
  }
  const flags = afp.readUInt32BE(relOff + 4);
  const depth = afp.readUInt16BE(relOff + 8);
  if (depth !== expectDepth) {
    throw new Error(`Depth mismatch at afp+0x${relOff.toString(16)}: got ${depth}, expected ${expectDepth}`);
  }
  let cur = relOff + 12;
  if (flags & 0x0002) {
    const cid = afp.readUInt16BE(cur);
    if (expectCid !== null && cid !== expectCid && (opts.newCid === undefined || cid !== opts.newCid)) {
      throw new Error(`CharId mismatch at afp+0x${relOff.toString(16)}: got 0x${cid.toString(16)}, expected 0x${expectCid.toString(16)}`);
    }
    if (opts.newCid !== undefined) afp.writeUInt16BE(opts.newCid, cur);
    cur += 4;
  } else if (expectCid !== null) {
    throw new Error(`Expected INIT charId at afp+0x${relOff.toString(16)} but hasChar=0`);
  }
  if (flags & 0x0100) {
    if (opts.sx !== undefined) afp.writeInt32BE(Math.round(opts.sx * 1024), cur);
    if (opts.sy !== undefined) afp.writeInt32BE(Math.round(opts.sy * 1024), cur + 4);
    cur += 8;
  } else if (opts.sx !== undefined || opts.sy !== undefined) {
    throw new Error(`Tag at afp+0x${relOff.toString(16)} has no scale field (flags=0x${flags.toString(16)})`);
  }
  if (flags & 0x0200) cur += 8;
  if (flags & 0x0400) {
    if (opts.tx !== undefined) afp.writeInt32BE(Math.round(opts.tx * 20), cur);
    if (opts.ty !== undefined) afp.writeInt32BE(Math.round(opts.ty * 20), cur + 4);
    cur += 8;
  } else if (opts.tx !== undefined || opts.ty !== undefined) {
    throw new Error(`Tag at afp+0x${relOff.toString(16)} has no translate field`);
  }
  if (flags & 0x2000) cur += 4;
  if (flags & 0x4000) {
    if (opts.cxRgb !== undefined) {
      // Mul (4B) stays at cur-4? Wait: in Konami 1fc0, when flags has 0x2000+0x4000:
      // 0x2000 = mulRGBA (4 bytes: 00 00 00 ff), 0x4000 = addRGBA (4 bytes: R G B 00) + optional filter!
      // Verify current addRGB is f1 f1 f1 00!
      afp[cur]     = (opts.cxRgb >> 16) & 0xff;
      afp[cur + 1] = (opts.cxRgb >> 8) & 0xff;
      afp[cur + 2] = opts.cxRgb & 0xff;
    }
  }
}

remapShape20();

// =========================================================================
// 2) REPOSITION `plateScore_team_2` BACKGROUND BLOCKS
// =========================================================================
// d=2: hudTexPes_scoreGradation_0 (Pure White swatch, clipped by shape20 into Row 1 & Row 2 White Team Boxes!)
patchPlaceObj(0x3414, 2, 0x13, { sx: 22.0, sy: 1.70, tx: -53.0, ty: -6.0 });
// d=3: hudTexPes_scoreGradation_1 (Unused clock fill -> hide offscreen)
patchPlaceObj(0x3434, 3, 0x12, { sx: 0.01, sy: 0.01, tx: -2000.0, ty: -2000.0 });
// d=5: Switch cid 0x11 (score_0, now dedicated to Replay!) -> 0x04 (hudTexPes_score_logo_0) for Top Black Scoreboard Header (222x26)!
patchPlaceObj(0x3454, 5, 0x11, { newCid: 0x04, tx: -168.0, ty: -30.0 });
// d=6: hudTexPes_score_1 (Left Solid Football Club Green Clock Box 118x39 -> x=[-168..-50], y=[-4..+35], auto-fades when clock hides!)
patchPlaceObj(0x346c, 6, 0x10, { tx: -168.0, ty: -4.0 });
// d=7: Switch cid 0x0f (score_4) -> 0x02 (hudTexPes_score_logo_1) for TOP-RIGHT TRANSLUCENT TV WATERMARK (or hide if --tv-bug None!)
// Exact 1920x1080 screen math: game2dPesLayout.X=88, ROOT main.X=168 -> plateScore_team origin X=256.
// At tx=+1316 -> sprite left X=1572, visible "LIVE | PESN" (+14..+244) lands at X=1586..1816 (exact Konami right safe margin 1816px!)
// Full sprite width (+329) = local x=1484..1813 -> strictly inside widened stageW=1824 AND game2dPesLayout W=1824 (zero scissor/cull clip!).
const SCORE_STAGE_W = (tvBugMode === 'NONE') ? 474 : 1824;
afp.writeUInt32BE(SCORE_STAGE_W, 0x10); // Widen game2d_score stageW (474 -> 1824) so top-right TV bug is NEVER clipped/culled!
if (tvBugMode === 'NONE') {
  patchPlaceObj(0x3484, 7, 0x0f, { newCid: 0x02, tx: -2000.0, ty: -2000.0 });
} else {
  patchPlaceObj(0x3484, 7, 0x0f, { newCid: 0x02, tx: 1316.0, ty: -26.0 });
}
// d=8, d=10, d=12: teamColor_home, teamColor_away, scoreParts_1 (left) -> hide offscreen for clean pure-white Football Club boxes!
patchPlaceObj(0x349c, 8,  0x15, { tx: -2000.0, ty: -2000.0 });
patchPlaceObj(0x34b4, 10, 0x15, { sx: 0.01, sy: 0.01, tx: -2000.0, ty: -2000.0 });
patchPlaceObj(0x34d4, 12, 0x0d, { tx: -2000.0, ty: -2000.0 });
// d=13: hudTexPes_scoreParts_1 (20x44 Solid Matte Black #111317) -> Continuous Right Score Column flush with Row 1 top (-3.0) & Row 2 bottom (+76.0)!
patchPlaceObj(0x34ec, 13, 0x0d, { sx: 2.85, sy: 1.720, tx: 53.5, ty: -2.5 });
console.log('  [2/4] Repositioned plateScore_team_2 into Vertical Stacked Football Club geometry');

// =========================================================================
// 3) REPOSITION & RECOLOR HOME/AWAY TEAM NAMES, SCORES, CLOCK, HYPHEN, STOPPAGE, & LOGO
// =========================================================================
// Home Team Name (Row 1 White Box: x=[-50..+54], y=[-3.5..+35] -> optically dead-center at (-36.5, -1.5), PURE BLACK #0C0F14!)
patchPlaceObj(0x3750, 7, 0x0a, { tx: -36.5, ty: -1.5, cxRgb: 0x0c0f14 });
// Home Score Digits (Row 1 Black Score Box: x=[+53.5..+110.5], y=[-3.5..+35], optically dead-center, Pure White!)
patchPlaceObj(0x3714, 1, 0x18, { sx: 0.67, sy: 1.0, tx: 68.5, ty: 0.0 }); // 2-digit tens
patchPlaceObj(0x3738, 4, 0x18, { tx: 72.5, ty: 0.0 });                     // 1-digit center
patchPlaceObj(0x3780, 4, null, { sx: 0.67, sy: 1.0, tx: 84.5, ty: 0.0 }); // 2-digit ones UPD

// Away Team Name (Row 2 White Box: x=[-50..+54], y=[+37.5..+76] -> optically dead-center at (-36.5, +38.5), PURE BLACK #0C0F14!)
patchPlaceObj(0x3818, 7, 0x0a, { tx: -36.5, ty: 38.5, cxRgb: 0x0c0f14 });
// Away Score Digits (Row 2 Black Score Box: x=[+53.5..+110.5], y=[+37.5..+76], optically dead-center, Pure White!)
patchPlaceObj(0x37dc, 1, 0x18, { sx: 0.67, sy: 1.0, tx: 68.5, ty: 39.5 }); // 2-digit tens
patchPlaceObj(0x3800, 4, 0x18, { tx: 72.5, ty: 39.5 });                     // 1-digit center
patchPlaceObj(0x3848, 4, null, { sx: 0.67, sy: 1.0, tx: 84.5, ty: 39.5 }); // 2-digit ones UPD

// Also patch ABC uirText.FontColor pushbyte for teamName_away (afp+0x2bc5) and teamName_home (afp+0x2d91): 3 (White) -> 2 (Obsidian Charcoal)
// Idempotent: allows re-running safely when already patched to 0x02!
for (const off of [0x2bc5, 0x2d91]) {
  if (afp[off - 1] !== 0x1d || (afp[off] !== 0x03 && afp[off] !== 0x02) || afp[off + 1] !== 0x40) {
    throw new Error(`Unexpected ABC FontColor bytecode at afp+0x${off.toString(16)}: ${afp.subarray(off - 1, off + 3).toString('hex')}`);
  }
  afp[off] = 0x02;
}

// Hide horizontal score hyphen "-" offscreen
patchPlaceObj(0x392c, 1, 0x0c, { tx: -2000.0, ty: -2000.0 });

// Match Clock Digits -> Centered cleanly inside Left Solid Theme Accent Clock Box x=[-168..-50], y=[-3.5..+35]
// Balanced for both 1-digit ("1:33") and 2-digit ("45:00") minutes while still fitting "105:00" cleanly!
patchPlaceObj(0x3964, 18, 0x18, { tx: -169.0, ty: -1.0, cxRgb: clockTextRgb }); // time_min_02
patchPlaceObj(0x3984, 21, 0x18, { tx: -154.0, ty: -1.0, cxRgb: clockTextRgb }); // time_min_01
patchPlaceObj(0x39a4, 24, 0x18, { tx: -137.0, ty: -1.0, cxRgb: clockTextRgb }); // time_min_00
patchPlaceObj(0x39c4, 27, 0x08, { tx: -124.0, ty: -1.0, cxRgb: clockTextRgb }); // colon
patchPlaceObj(0x39e4, 28, 0x18, { tx: -111.0, ty: -1.0, cxRgb: clockTextRgb }); // time_sec_01
patchPlaceObj(0x3a04, 31, 0x18, { tx:  -94.0, ty: -1.0, cxRgb: clockTextRgb }); // time_sec_00

// Patch ALL fade-in/fade-out UPD CXFORM tags in time_texts_4 (0x3a20..0x3fe0) to clockTextRgb!
// Idempotent across vanilla (#F1F1F1), darkNavyText (#09121E), and auto-contrast white (#FFFFFF)!
const cR = (clockTextRgb >> 16) & 0xff, cG = (clockTextRgb >> 8) & 0xff, cB = clockTextRgb & 0xff;
let clockCxPatched = 0, clockCxAlready = 0;
for (let p = 0x3a20; p + 16 <= 0x3fe0; p += 2) {
  if (afp[p] === 0x1f && afp[p + 1] === 0xc0) {
    const len = afp.readUInt16BE(p + 2);
    const flags = afp.readUInt32BE(p + 4);
    if (len === 16 && (flags & 0x6000) === 0x6000 && afp[p + 19] === 0x00) {
      if (afp[p + 16] === cR && afp[p + 17] === cG && afp[p + 18] === cB) {
        clockCxAlready++;
      } else {
        afp[p + 16] = cR;
        afp[p + 17] = cG;
        afp[p + 18] = cB;
        clockCxPatched++;
      }
    }
    if (len >= 4 && len <= 128) p += len + 2;
  }
}
if (clockCxPatched + clockCxAlready < 60) {
  throw new Error('Expected >= 60 clock fade CXFORM tags in time_texts_4, found only ' + (clockCxPatched + clockCxAlready));
}
console.log(`  [3/4] Repositioned Team Names (Pure Black), Scores (White), Clock (#${clockTextRgb.toString(16).padStart(6,'0').toUpperCase()}, ${clockCxPatched} patched / ${clockCxAlready} ok), & TV Bug (${tvBugMode})`);

// Stoppage Time (`+1` directly underneath Green Clock at x=[-168..-50], y=[+37..+76]; running clock right over Green Clock)
patchPlaceObj(0x4004, 2,  0x06, { tx:  -20.0, ty: -17.0 }); // losstime '+' centered vertically
patchPlaceObj(0x4028, 3,  0x18, { tx:   -4.0, ty: -17.0 }); // losstime digit centered vertically
patchPlaceObj(0x4694, 1,  0x1c, { tx: -109.0, ty: 56.0 });  // losstime_contents (+1)
patchPlaceObj(0x46ac, 5,  0x1d, { tx: -109.0, ty: 16.0 });  // losstime_progress (45:23)
patchPlaceObj(0x46c4, 21, 0x21, { tx:   15.0, ty: 104.0 }); // aggregate (below Row 2)

// Disable kickoff intro logo overlay (`logo_17`) & orbiting flare particles so kickoff NEVER overlaps Row 1 of our stacked scoreboard!
patchPlaceObj(0x5288, 2, 0x25, { tx: -2000.0, ty: -2000.0 }); // plateScore_logoEffect
patchPlaceObj(0x5358, 1, 0x26, { tx: -2000.0, ty: -2000.0 }); // logo_17 (kills kickoff overlap bug!)
console.log('  [4/4] Aligned Stoppage Time (+1 under clock), Top-Right TV LIVE Bug, & Disabled Kickoff Overlap Logo');

// =========================================================================
// 4) PACK & 100% ROUND-TRIP VERIFY WESYS (game2dPes.bin + game2dPesLayout.bin)
// =========================================================================
const packed = zlibWesys(buf);
const { data: verify } = unzlibWesys(packed);
if (!verify.equals(buf)) throw new Error('WESYS round-trip verification failed for game2dPes.bin!');
fs.writeFileSync(LIVE_BIN, packed);
console.log(`  [OK] game2dPes.bin patched & verified (stageW=${SCORE_STAGE_W}, ${packed.length}B WESYS, exact raw ${buf.length}B)`);

// Also widen `game2d_score` uirXYWH width in game2dPesLayout.bin (4.74 -> 18.24) in lockstep with stageW=1824!
// Guarantees exact 1:1 scale (1824/1824 = 1.000, zero stretch) AND full top-bar unclipped viewport (X=88..1912)!
if (!fs.existsSync(BKP_LAY)) {
  if (!fs.existsSync(DT11_CPK)) throw new Error('dt11_win.cpk tidak ditemukan untuk backup game2dPesLayout.bin: ' + DT11_CPK);
  const fd = fs.openSync(DT11_CPK, 'r');
  try {
    const h = readCpkHeader(fd, 0)[0];
    const toc = readCpkHeader(fd, h.TocOffset);
    const base = Math.min(h.TocOffset, h.ContentOffset);
    const row = toc.find(r => r.FileName === 'game2dPesLayout.bin');
    if (!row) throw new Error('game2dPesLayout.bin tidak ditemukan di dt11_win.cpk');
    const rawLay = Buffer.alloc(row.FileSize);
    fs.readSync(fd, rawLay, 0, rawLay.length, base + row.FileOffset);
    fs.mkdirSync(path.dirname(BKP_LAY), { recursive: true });
    fs.writeFileSync(BKP_LAY, rawLay);
  } finally {
    fs.closeSync(fd);
  }
}
const bkpLayPacked = fs.readFileSync(BKP_LAY);
const { isWesys: layWesys, data: layRaw } = unzlibWesys(bkpLayPacked);
if (!layWesys) throw new Error('game2dPesLayout.bin is not WESYS');
const layBuf = Buffer.from(layRaw);
const layAfpStart = layBuf.indexOf(AFP_MAGIC);
if (layAfpStart < 0) throw new Error('AFP not found in game2dPesLayout.bin');
const layAfp = layBuf.subarray(layAfpStart, layAfpStart + layBuf.readUInt32BE(layAfpStart + 4));
// Verify PO @0x72c is d=11 cid=2 (`game2d_score` at pos=(88, 58), sy=1.08)
if (layAfp[0x72c] !== 0x1f || layAfp[0x72c + 1] !== 0xc0 || layAfp.readUInt16BE(0x72c + 8) !== 11 || layAfp.readUInt16BE(0x72c + 12) !== 2) {
  throw new Error('Unexpected PlaceObject at game2dPesLayout afp+0x72c!');
}
layAfp.writeInt32BE(Math.round((SCORE_STAGE_W / 100.0) * 1024), 0x72c + 16);
const packedLay = zlibWesys(layBuf);
packedLay[0] = bkpLayPacked[0]; packedLay[1] = bkpLayPacked[1]; packedLay[2] = bkpLayPacked[2];
const { data: verifyLay } = unzlibWesys(packedLay);
if (!verifyLay.equals(layBuf)) throw new Error('WESYS round-trip verification failed for game2dPesLayout.bin!');
fs.mkdirSync(path.dirname(LIVE_LAY), { recursive: true });
fs.writeFileSync(LIVE_LAY, packedLay);
console.log(`  [OK] game2dPesLayout.bin synced (game2d_score W=${SCORE_STAGE_W} at X=88..${88 + SCORE_STAGE_W}, 1:1 scale, ${packedLay.length}B WESYS)`);
