/**
 * PES 2017 - Football Club Global Menu FontColor Patcher
 * Eliminates Konami's hardcoded blue menu typography across ALL non-licensed PES 2017 Flash/AFP UI screens
 * via two mathematically exact, same-byte-length patches inside verified AFP (0xC1D0B20B) -> ABC (0x0010002E) blocks:
 *
 *   1) uirText.FontColor Bytecode Enum Patcher (per-AFP multiname-resolved, adjacency-verified):
 *      - FontColor = 4 (Konami Dark Navy Blue #2B488E on listHeader bars)   -> FontColor = 3 (Crisp Pure White #FFFFFF)
 *      - FontColor = 5 (Konami Ice/Sky Blue on dark *B listHeader bars)     -> FontColor = 3 (Crisp Pure White #FFFFFF)
 *      - FontColor = 6 (Konami Bright Royal Blue #1357E0 scores/values)     -> FontColor = 2 (Deep Obsidian Charcoal #202423)
 *      - FontColor = 7 (Konami Bright Cyan-Blue values on dark panels)      -> FontColor = 3 (Crisp Pure White #FFFFFF)
 *
 *   2) Full ABC Constant-Pool 24-bit RGB Patcher (exact cpBase = abc + 0x2c + intRel):
 *      - Vivid Electric/Cyan Blue (#1E6FE0, #1C64DD, #1C5DCC, #05A0F9)      -> Football Club Volt/Emerald (#16FF6E / #24F07D / #34F58A)
 *      - Konami Steel/Ice/Sky Blue (#4D6E8D, #A8C2DD, #BAD2E2, #9EB9CC, #CED9DF) -> Clean Brushed Silver / Platinum
 *      - Konami Dark Navy (#223E57)                                         -> Deep Charcoal Slate (#26303A)
 *
 * 100% Safe & Reproducible:
 *   - Never touches licensed competition broadcast bins (Ucl/Uel/Acl/Ccl/Usc/EngF)
 *   - Zero bytecode length change (exact 1-byte pushbyte immediate replacement -> zero branch/offset shifts)
 *   - Auto-extracts missing vanilla templates read-only from game dt11_win.cpk -> workspace/vanilla_backup\
 *   - Patches existing files in workspace/staging\ IN-PLACE so modded textures & GE2D fills are preserved
 *   - Performs 100% WESYS zlib round-trip verification on every file
 *
 * Usage:
 *   node pipeline/patch_font_colors.js
 */
const fs = require('fs');
const path = require('path');
const { readCpkHeader, unzlibWesys, zlibWesys, resolvePesDataDir } = require('./cpk_tool');

const MOD_ROOT = path.resolve(__dirname, '..');
const BKP      = path.join(MOD_ROOT, 'workspace/vanilla_backup');
const LIVE     = path.join(MOD_ROOT, 'workspace/staging');
const DATA_DIR = resolvePesDataDir();
const DT11     = path.join(DATA_DIR, 'dt11_win.cpk');

// Load central theme_config.json (respects optional PES2017_THEME_PRESET env override)
function loadThemeRgb(key, fallbackHex) {
  try {
    const cfg = JSON.parse(fs.readFileSync(path.join(MOD_ROOT, 'assets', 'theme_config.json'), 'utf8'));
    const pName = process.env.PES2017_THEME_PRESET || cfg.preset;
    const cols = { ...cfg.colors, ...(pName && cfg.presets && cfg.presets[pName] ? cfg.presets[pName] : {}) };
    return parseInt((cols[key] || fallbackHex).replace('#', ''), 16);
  } catch {
    return parseInt(fallbackHex.replace('#', ''), 16);
  }
}
const THEME_VOLT    = loadThemeRgb('accentVolt',    '#16FF6E');
const THEME_PRIMARY = loadThemeRgb('accentPrimary', '#11E86A');
const THEME_EMERALD = loadThemeRgb('accentEmerald', '#0F9A4E');
const THEME_DEEP    = loadThemeRgb('accentEmeraldDeep', '#0B562E');

const AFP_MAGIC = Buffer.from('c1d0b20b', 'hex');
const ABC_MAGIC = Buffer.from('0010002e', 'hex');

// Exact verified Konami blue uirText.FontColor enum indices -> Football Club high-contrast replacements
const ENUM_BLUE_MAP = new Map([
  [4, 3], // Dark Navy Blue (#2B488E) on dark emerald uirPlateListHeader -> Pure White (#FFFFFF)
  [5, 3], // Ice/Sky Blue on dark *B list headers                        -> Pure White (#FFFFFF)
  [6, 2], // Bright Royal Blue (#1357E0) numbers/scores on light panels  -> Deep Charcoal (#202423)
  [7, 3], // Bright Cyan-Blue values/counters on dark panels             -> Pure White (#FFFFFF)
]);

const UIR_TEXT_SIBLING_PROPS = new Set([
  'FontScale', 'Decoration', 'Template', 'AlignH', 'AlignV',
  'TextID', 'TextName', 'FontPitch', 'Parallel', 'Shadow', 'WidthOver', 'Kind'
]);

// Exact verified Konami blue 24-bit RGB intPool constants (driven by theme_config.json!)
const PRIMARY_BLUE_MAP = new Map([
  [0x001e6fe0, THEME_VOLT],    // Konami Electric Blue -> Theme Volt Accent
  [0x001c64dd, THEME_VOLT],    // Konami Royal Blue    -> Theme Volt Accent
  [0x001c5dcc, THEME_PRIMARY], // Konami Bright Blue   -> Theme Primary Accent
  [0x0005a0f9, THEME_VOLT],    // Konami Vivid Cyan    -> Theme Volt Accent
  [0x004d6e8d, 0x0094a3b2],    // Konami Steel Blue    -> Neutral Cool Silver
  [0x00a8c2dd, 0x00d8e2ec],    // Konami Sky Blue      -> Brushed Silver-White
  [0x00bad2e2, 0x00e4ecf2],    // Konami Ice Blue      -> Crisp White-Silver
  [0x00ced9df, 0x00dce4ec],    // Konami Cool BlueGray -> Clean Platinum
  [0x00223e57, 0x0026303a],    // Konami Dark Navy     -> Deep Charcoal Slate
]);

// Exact verified Konami blue 100% Flash PlaceObject (1fc0) CXFORM tints (mul=000000xx, add=RRGGBB00)
const CXFORM_BLUE_TINT_MAP = new Map([
  [0x264780, 0xffffff],        // gamePlan#4 titleHeadline ("Simple Settings Menu") -> Crisp Pure White
  [0x1458cb, THEME_EMERALD],   // tournament scores, cmnTeamSelect divisionPoint, editFontSelect -> Theme Emerald
  [0x1f70df, THEME_PRIMARY],   // gamePlan / inputPrice / portSetting / tournament arrows -> Theme Primary
  [0x0143b0, THEME_DEEP],      // gamePlan#42 tactical bars & squadEdit -> Theme Deep Emerald
  [0x0144b0, THEME_DEEP],      // keyConfig blue highlight -> Theme Deep Emerald
  [0x00a9fe, THEME_PRIMARY],   // gamePlan / pdMatch / playerList / trainingResults / netRank cyan bars
  [0x00a1fe, THEME_PRIMARY],   // negotiation / playerListInfoGraph cyan highlight
  [0x0080fe, THEME_PRIMARY],   // playerGraph radar pentagon
  [0x006bfe, THEME_PRIMARY],   // negotiation / playerListInfoGraph graph_2
  [0x5f8ab2, 0xb8c4d0],        // trainingResults prev_score_text -> Neutral Cool Silver
  [0x97acc9, 0xc8d0d8],        // cmnIconTacticalConcept neutral tint -> Neutral Silver
  [0x7ebefe, THEME_PRIMARY],   // cmnPartsComposite highlight -> Theme Primary
  [0x001e1e, 0x0b0f14],        // game2dPes / Enter / CompeWinner / resultTeamRecordPes teal tint -> Matte Obsidian
]);

const ALL_BLUE_MAP = new Map([
  ...PRIMARY_BLUE_MAP,
  [0x009eb9cc, 0x00d6e0ea], // Konami Pale Ice-Blue -> Neutral Brushed Silver
]);

// Core global bins always included for backup & cleanup
const ALWAYS_INCLUDE = new Set([
  'common/menu/system/cmnpartsprimitive.bin',
  'common/menu/system/cmnpartscomposite.bin',
  'common/menu/system/cmnheaderonly.bin',
  'common/menu/system/cmnheaderteamcolor.bin',
  'common/menu/system/cmnpartshud.bin',
  'common/menu/system/cmndialoglistheader.bin',
  'common/menu/system/firstbind.bin',
  'common/menu/system/loadingbg.bin',
  'common/menu/system/settinglist.bin',
  'common/menu/general/titlepressstart.bin',
  'common/menu/general/topmodeselectdmm.bin',
  'common/menu/general/matchlist.bin',
  'common/menu/mode/pdselect.bin',
  'common/menu/mode/squadedit.bin',
  'common/menu/mode/trainingmainmenu.bin',
  'common/menu/mode/avataredit.bin',
  'common/menu/mode/playergeteffect.bin',
]);

function isExcludedLicensedBin(lowRel) {
  if (!lowRel.startsWith('common/menu/')) return true;
  if (!lowRel.endsWith('.bin')) return true;
  if (lowRel.includes('_tex/')) return true;
  if (lowRel.startsWith('common/menu/font/')) return true;
  // Preserve authentic licensed competition broadcast bins (UCL/UEL/ACL/CCL/USC/EngF); allow generic PES broadcast bins
  const allowedGenericLicence = new Set([
    'common/menu/licence/game2dpes.bin',
    'common/menu/licence/game2dpesenter.bin',
    'common/menu/licence/game2dpescompewinner.bin',
    'common/menu/licence/game2dpespk.bin',
    'common/menu/licence/resultteamrecordpes.bin',
  ]);
  if (lowRel.startsWith('common/menu/licence/') && !allowedGenericLicence.has(lowRel)) return true;
  return false;
}

function decSec2(buf) {
  const out = Buffer.alloc(buf.length);
  for (let i = 0; i < buf.length; i++) out[i] = (buf[i] - (0x80 + i)) & 0xff;
  return out;
}

function readU30(buf, pos) {
  let v = 0, shift = 0, n = 0;
  while (pos + n < buf.length && n < 5) {
    const b = buf[pos + n++];
    v |= (b & 0x7f) << shift;
    if ((b & 0x80) === 0) break;
    shift += 7;
  }
  return { val: v, len: n };
}

function parseAfpAbc(afp) {
  const abcRel = afp.indexOf(ABC_MAGIC);
  if (abcRel < 0 || abcRel + 0x58 > afp.length) return null;

  const sec1   = afp.readUInt32BE(0x24);
  const sec2   = afp.readUInt32BE(0x30);
  const sec2Sz = afp.readUInt32BE(0x34);
  const cpBase = abcRel + 0x2c;

  const intCount = afp.readUInt16BE(abcRel + 0x30);
  const strCount = afp.readUInt16BE(abcRel + 0x38);
  const mnCount  = afp.readUInt16BE(abcRel + 0x40);
  const intRel   = afp.readUInt16BE(abcRel + 0x42);
  const strRel   = afp.readUInt16BE(abcRel + 0x4a);
  const mnRel    = afp.readUInt16BE(abcRel + 0x52);
  const codeRel  = afp.readUInt32BE(abcRel + 0x24);

  const intOff = cpBase + intRel;
  const strOff = cpBase + strRel;
  const mnOff  = cpBase + mnRel;
  const codeOff = abcRel + codeRel;

  let strings = null;
  let multinames = null;
  if (sec2 > 0 && sec2 + sec2Sz <= afp.length && strOff + strCount * 2 <= afp.length && mnOff + mnCount * 4 <= afp.length) {
    const dec = decSec2(afp.subarray(sec2, sec2 + sec2Sz));
    const getStrAt = (o) => {
      if (o >= dec.length) return '';
      let e = o;
      while (e < dec.length && dec[e] !== 0) e++;
      return dec.subarray(o, e).toString('ascii');
    };
    strings = new Array(strCount);
    for (let i = 0; i < strCount; i++) {
      strings[i] = getStrAt(afp.readUInt16BE(strOff + i * 2));
    }
    multinames = new Array(mnCount);
    for (let i = 0; i < mnCount; i++) {
      const sIdx = afp.readUInt32BE(mnOff + i * 4) & 0x3fff;
      multinames[i] = sIdx < strCount ? strings[sIdx] : '';
    }
  }

  return { abcRel, sec1, intOff, intCount, codeOff, strings, multinames };
}

function collectAfpBlocks(buf) {
  const blocks = [];
  let pos = 0;
  while ((pos = buf.indexOf(AFP_MAGIC, pos)) >= 0) {
    if (pos + 0x50 > buf.length) break;
    const sz = buf.readUInt32BE(pos + 4);
    const end = Math.min(buf.length, pos + sz);
    blocks.push({ pos, sz, end });
    pos += 4;
  }
  return blocks;
}

function patchAfpFontColors(rawBuf, colorMap, vanillaRawBuf = null) {
  const out = Buffer.from(rawBuf);
  const liveBlocks = collectAfpBlocks(out);
  const vanBlocks = vanillaRawBuf ? collectAfpBlocks(vanillaRawBuf) : null;
  const canPairVanilla = !!(vanBlocks && vanBlocks.length === liveBlocks.length);

  let primaryHits = 0;
  let intPatched = 0;
  let enumPatched = 0;
  let cxformPatched = 0;
  const enumCounts = { 4: 0, 5: 0, 6: 0, 7: 0 };

  for (let bi = 0; bi < liveBlocks.length; bi++) {
    const { pos, sz, end } = liveBlocks[bi];
    const afp = out.subarray(pos, end);
    const vanAfp = (canPairVanilla && vanBlocks[bi].sz === sz)
      ? vanillaRawBuf.subarray(vanBlocks[bi].pos, vanBlocks[bi].end)
      : null;
    const info = parseAfpAbc(afp);

    if (info) {
      // 1) Patch FULL ABC intPool (exact cpBase + intRel, intCount * 4 bytes)
      //    When paired with vanillaAfp, also supports seamless re-patching across theme switches!
      if (info.intCount > 0 && info.intOff + info.intCount * 4 <= afp.length) {
        const base = pos + info.intOff;
        for (let i = 0; i < info.intCount; i++) {
          const curVal = out.readUInt32BE(base + i * 4);
          const refVal = vanAfp ? vanAfp.readUInt32BE(info.intOff + i * 4) : curVal;
          if (PRIMARY_BLUE_MAP.has(refVal) || PRIMARY_BLUE_MAP.has(curVal)) primaryHits++;
          const rep = colorMap.get(refVal) ?? colorMap.get(curVal);
          if (rep !== undefined && curVal !== (rep >>> 0)) {
            out.writeUInt32BE(rep >>> 0, base + i * 4);
            intPatched++;
          }
        }
      }

      // 2) Patch uirText.FontColor bytecode enum assignments (4->3, 5->3, 6->2, 7->3)
      if (info.multinames && info.codeOff > info.abcRel && info.codeOff < info.sec1 && info.sec1 <= afp.length) {
        const fcSet = new Set();
        const sibSet = new Set();
        for (let i = 0; i < info.multinames.length; i++) {
          if (info.multinames[i] === 'FontColor') fcSet.add(i);
          else if (UIR_TEXT_SIBLING_PROPS.has(info.multinames[i])) sibSet.add(i);
        }

        if (fcSet.size > 0 && sibSet.size > 0) {
          const codeAbsStart = pos + info.codeOff;
          const codeLen = info.sec1 - info.codeOff;
          const code = out.subarray(codeAbsStart, codeAbsStart + codeLen);

          for (let i = 5; i < codeLen - 2; i++) {
            if (code[i] !== 0x40) continue; // setproperty
            const fcMn = readU30(code, i + 1);
            if (!fcSet.has(fcMn.val)) continue;
            if (code[i - 2] !== 0x1d) continue; // pushbyte <imm8>

            const curVal = code[i - 1];
            const newVal = ENUM_BLUE_MAP.get(curVal);
            if (newVal === undefined) continue;

            // Verify preceding `73 45 <u30 objMn>` (1-byte or 2-byte u30)
            let objMn = -1;
            if (i >= 5 && code[i - 5] === 0x73 && code[i - 4] === 0x45 && code[i - 3] < 0x80) {
              objMn = code[i - 3];
            } else if (i >= 6 && code[i - 6] === 0x73 && code[i - 5] === 0x45 && (code[i - 4] & 0x80) !== 0 && code[i - 3] < 0x80) {
              objMn = readU30(code, i - 4).val;
            }
            if (objMn < 0) continue;

            // Adjacency guard: confirm another `73 45 <same objMn> ... 40 <sibling uirText prop>` within +/- 48 bytes
            let hasSibling = false;
            const winStart = Math.max(0, i - 48);
            const winEnd   = Math.min(codeLen - 4, i + 48);
            for (let k = winStart; k < winEnd; k++) {
              if (code[k] === 0x73 && code[k + 1] === 0x45) {
                const om = readU30(code, k + 2);
                if (om.val !== objMn) continue;
                // Check next 1..5 bytes for `40 <sibMn>`
                for (let s = k + 2 + om.len; s <= Math.min(codeLen - 2, k + 2 + om.len + 5); s++) {
                  if (code[s] === 0x40 && sibSet.has(readU30(code, s + 1).val)) {
                    hasSibling = true;
                    break;
                  }
                }
                if (hasSibling) break;
              }
            }
            if (!hasSibling) continue;

            // Safe exact 1-byte immediate replacement!
            code[i - 1] = newVal;
            enumPatched++;
            primaryHits++;
            if (enumCounts[curVal] !== undefined) enumCounts[curVal]++;
          }
        }
      }
    }

    // 3) Patch Flash PlaceObject (1fc0) 100% solid blue CXFORM tints inside [sec1, sec2)
    //    Uses vanillaAfp reference when paired so theme switches update all CXFORM tints cleanly!
    const sec1 = out.readUInt32BE(pos + 0x24);
    const sec2 = out.readUInt32BE(pos + 0x30);
    if (sec1 > 0 && sec2 > sec1 && pos + sec2 <= end) {
      const tagBase = pos + sec1;
      const tagLen  = sec2 - sec1;
      for (let i = 0; i + 16 <= tagLen; i += 2) {
        if (out[tagBase + i] !== 0x1f || out[tagBase + i + 1] !== 0xc0) continue;
        const pLen = out.readUInt16BE(tagBase + i + 2);
        if (pLen < 16 || pLen > 128 || i + 4 + pLen > tagLen) continue;
        const payOff = tagBase + i + 4;
        const flags = out.readUInt32BE(payOff);
        if ((flags & 0xfff00000) !== 0 || (flags & 0x6000) !== 0x6000) continue;

        const mulOff = payOff + pLen - 8;
        const addOff = payOff + pLen - 4;
        if (out[mulOff] === 0 && out[mulOff + 1] === 0 && out[mulOff + 2] === 0 && out[mulOff + 3] >= 0x80) {
          const curRgb = (out[addOff] << 16) | (out[addOff + 1] << 8) | out[addOff + 2];
          let refRgb = curRgb;
          if (vanAfp && sec1 + i + 4 + pLen <= vanAfp.length) {
            const vAddOff = sec1 + i + 4 + pLen - 4;
            refRgb = (vanAfp[vAddOff] << 16) | (vanAfp[vAddOff + 1] << 8) | vanAfp[vAddOff + 2];
          }
          const rep = CXFORM_BLUE_TINT_MAP.get(refRgb) ?? CXFORM_BLUE_TINT_MAP.get(curRgb);
          if (rep !== undefined && curRgb !== rep) {
            out[addOff]     = (rep >> 16) & 0xff;
            out[addOff + 1] = (rep >> 8) & 0xff;
            out[addOff + 2] = rep & 0xff;
            cxformPatched++;
            primaryHits++;
          }
        }
      }
    }
  }

  return { out, primaryHits, intPatched, enumPatched, cxformPatched, totalPatched: intPatched + enumPatched + cxformPatched, enumCounts };
}

function walkMenuBins(rootDir, baseDir = rootDir, acc = []) {
  if (!fs.existsSync(rootDir)) return acc;
  for (const ent of fs.readdirSync(rootDir, { withFileTypes: true })) {
    const full = path.join(rootDir, ent.name);
    if (ent.isDirectory()) walkMenuBins(full, baseDir, acc);
    else if (ent.isFile() && ent.name.toLowerCase().endsWith('.bin')) {
      acc.push(path.relative(baseDir, full).replace(/\\/g, '/'));
    }
  }
  return acc;
}

function run() {
  const hasDt11 = fs.existsSync(DT11);
  if (!hasDt11 && !fs.existsSync(path.join(BKP, 'common', 'menu'))) {
    throw new Error('dt11_win.cpk maupun workspace/vanilla_backup/common/menu tidak ditemukan: ' + DT11);
  }
  const fd = hasDt11 ? fs.openSync(DT11, 'r') : null;
  try {
    let entries = [];
    let baseOff = 0;
    if (fd !== null) {
      const hdr = readCpkHeader(fd, 0)[0];
      const toc = readCpkHeader(fd, hdr.TocOffset);
      baseOff = Math.min(hdr.TocOffset, hdr.ContentOffset);
      entries = toc.map(r => ({
        rel: (r.DirName ? r.DirName + '/' : '') + r.FileName,
        FileSize: r.FileSize,
        FileOffset: r.FileOffset
      }));
    } else {
      entries = walkMenuBins(path.join(BKP, 'common', 'menu'), BKP).map(rel => ({ rel, FileSize: 0, FileOffset: 0 }));
    }

    let filesPatched = 0;
    let filesCopiedToBkp = 0;
    let totalIntSlots = 0;
    let totalEnumSlots = 0;
    let totalCxformSlots = 0;
    let inPlaceCount = 0;
    const totalByEnum = { 4: 0, 5: 0, 6: 0, 7: 0 };

    for (const r of entries) {
      const rel = r.rel;
      const low = rel.toLowerCase();
      if (isExcludedLicensedBin(low)) continue;

      const livePath = path.join(LIVE, rel);
      const bkpPath  = path.join(BKP, rel);
      const inLive   = fs.existsSync(livePath);

      let srcPacked;
      let vanillaPacked = null;
      if (inLive) {
        srcPacked = fs.readFileSync(livePath);
        if (fs.existsSync(bkpPath)) vanillaPacked = fs.readFileSync(bkpPath);
      } else if (fs.existsSync(bkpPath)) {
        srcPacked = fs.readFileSync(bkpPath);
        vanillaPacked = srcPacked;
      } else if (fd !== null) {
        vanillaPacked = Buffer.alloc(r.FileSize);
        fs.readSync(fd, vanillaPacked, 0, vanillaPacked.length, baseOff + r.FileOffset);
        srcPacked = vanillaPacked;
      } else {
        continue;
      }

      if (srcPacked.length < 20 || srcPacked.subarray(3, 8).toString('ascii') !== 'WESYS') continue;
      let unz;
      try { unz = unzlibWesys(srcPacked); } catch { continue; }
      if (!unz.isWesys) continue;

      let vanRaw = null;
      if (inLive && vanillaPacked && vanillaPacked.length >= 20 && vanillaPacked.subarray(3, 8).toString('ascii') === 'WESYS') {
        try {
          const vUnz = unzlibWesys(vanillaPacked);
          if (vUnz.isWesys) vanRaw = vUnz.data;
        } catch {}
      }

      // Skip external broadcast scoreboard game2dPes.bin if AFP layout differs from vanilla
      if (low === 'common/menu/licence/game2dpes.bin' && inLive && vanRaw) {
        const lb = collectAfpBlocks(unz.data);
        const vb = collectAfpBlocks(vanRaw);
        if (lb.length !== vb.length || lb.some((b, idx) => b.sz !== vb[idx].sz)) continue;
      }

      const res = patchAfpFontColors(unz.data, ALL_BLUE_MAP, vanRaw);
      const mustInclude = ALWAYS_INCLUDE.has(low);

      if (!inLive && res.primaryHits === 0 && !mustInclude) continue;

      // Ensure vanilla backup exists in workspace/vanilla_backup\ before writing mod copy
      if (!fs.existsSync(bkpPath) && fd !== null) {
        if (!vanillaPacked) {
          vanillaPacked = Buffer.alloc(r.FileSize);
          fs.readSync(fd, vanillaPacked, 0, vanillaPacked.length, baseOff + r.FileOffset);
        }
        fs.mkdirSync(path.dirname(bkpPath), { recursive: true });
        fs.writeFileSync(bkpPath, vanillaPacked);
        filesCopiedToBkp++;
      }

      if (res.totalPatched === 0 && inLive) continue;

      // Pack & 100% round-trip verify WESYS zlib!
      const outPacked = zlibWesys(res.out);
      const ver = unzlibWesys(outPacked);
      if (!ver.data.equals(res.out)) throw new Error('WESYS round-trip failed for ' + rel);

      fs.mkdirSync(path.dirname(livePath), { recursive: true });
      fs.writeFileSync(livePath, outPacked);
      filesPatched++;
      totalIntSlots += res.intPatched;
      totalEnumSlots += res.enumPatched;
      totalCxformSlots += res.cxformPatched;
      for (const k of [4, 5, 6, 7]) totalByEnum[k] += res.enumCounts[k];
      if (inLive) inPlaceCount++;
    }

    console.log(
      `Selesai! ${totalEnumSlots} uirText.FontColor enum biru (FC4->3:${totalByEnum[4]}, FC5->3:${totalByEnum[5]}, FC6->2:${totalByEnum[6]}, FC7->3:${totalByEnum[7]}) ` +
      `+ ${totalCxformSlots} PlaceObject CXFORM tint biru + ${totalIntSlots} intPool RGB slot di ${filesPatched} file menu .bin berhasil dipatch & diverifikasi (${inPlaceCount} in-place, ${filesCopiedToBkp} backup baru).`
    );
  } finally {
    if (fd !== null) fs.closeSync(fd);
  }
}

if (require.main === module) run();
module.exports = { patchAfpFontColors, parseAfpAbc, ENUM_BLUE_MAP, CXFORM_BLUE_TINT_MAP, ALL_BLUE_MAP };
