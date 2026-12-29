/**
 * PES 2017 -> Football Club In-Game Text Rebrander & Title Screen Cleaner
 * 100% Pure-CPK (never modifies PES2017.exe or Documents save folder!):
 *   1) Patches `eng/string/all.str` & `use/string/all.str` (from dt20_eng_win.cpk / dt20_use_win.cpk):
 *        - Replaces all 4 current-game title macros (0x11+ri, 0x11+rg, 0x11+re, 0x11+rh:
 *          "PES 2017" / "PRO EVOLUTION SOCCER 2017") with `brand.gameName` ("Football Club")
 *        - Preserves prequel macros (0x11+rp, 0x11+rn = PES 2016) & all PS5 button/color codes intact!
 *        - Replaces `Title1C#1` ("©%d Konami Digital Entertainment") with `brand.titleCopyright` ("© TheHasCraft")
 *        - Replaces generic WEPES/PES literal labels (`WEPES CLUB OPEN`, `WEPES CHAMPIONSHIP`, etc.)
 *        - Self-verifies 100% bit-exact vanilla round-trip before writing patched output!
 *   2) Patches `workspace/staging/common/menu/general/titlePressStart.bin` IN-PLACE:
 *        - Hides `dp_value` ("Version 1.04.01" / Data Pack label at bottom-right) when `brand.hideTitleVersion` is true
 *        - Keeps `copyRight` ("© TheHasCraft") and `pressStart` ("Press Any Button") perfectly aligned!
 *
 * Usage:
 *   node pipeline/patch_fc_strings_and_title.js
 */
const fs = require('fs');
const path = require('path');
const { readCpkHeader, unzlibWesys, zlibWesys, resolvePesDataDir } = require('./cpk_tool');

const MOD_ROOT = path.resolve(__dirname, '..');
const DATA_DIR = resolvePesDataDir();
const CFG_PATH = path.join(MOD_ROOT, 'assets', 'theme_config.json');
const TITLE_BIN = path.join(MOD_ROOT, 'workspace/staging', 'common', 'menu', 'general', 'titlePressStart.bin');

const cfg = JSON.parse(fs.readFileSync(CFG_PATH, 'utf8'));
const brand = cfg.brand || {};
const GAME_NAME       = brand.gameName       || 'Football Club';
const GAME_NAME_UPPER = brand.gameNameUpper  || GAME_NAME.toUpperCase();
const TITLE_COPYRIGHT = brand.titleCopyright || '© TheHasCraft';
const HIDE_VERSION    = brand.hideTitleVersion !== false;

// =========================================================================
// Helper: Exact parser & bit-exact serializer for PES 2017 `all.str`
// =========================================================================
function parseSubFile(subBuf) {
  const n = subBuf.readUInt32LE(0);
  const tid = subBuf.readUInt32LE(4);
  const records = [];
  for (let i = 0; i < n; i++) {
    const k = 8 + i * 12;
    const id = subBuf.readUInt32LE(k);
    const bl = subBuf.readUInt16LE(k + 4);
    const cl = subBuf.readUInt16LE(k + 6);
    const so = subBuf.readUInt32LE(k + 8);
    const rawBytes = Buffer.from(subBuf.subarray(so, so + Math.max(0, bl - 1)));
    records.push({ id, bl, cl, rawBytes });
  }
  return { tid, records };
}

function packSubFile(parsed) {
  const n = parsed.records.length;
  const headerSize = 8 + n * 12;
  let totalSize = headerSize;
  for (const r of parsed.records) totalSize += r.rawBytes.length + 1;
  const out = Buffer.alloc(totalSize);
  out.writeUInt32LE(n, 0);
  out.writeUInt32LE(parsed.tid, 4);
  let cur = headerSize;
  for (let i = 0; i < n; i++) {
    const r = parsed.records[i];
    const bl = r.rawBytes.length + 1;
    // Code point count matches vanilla PES 2017 cl across all 11,116 strings (0 mismatches)
    const cl = [...r.rawBytes.toString('utf8')].length;
    const k = 8 + i * 12;
    out.writeUInt32LE(r.id, k);
    out.writeUInt16LE(bl, k + 4);
    out.writeUInt16LE(cl, k + 6);
    out.writeUInt32LE(cur, k + 8);
    r.rawBytes.copy(out, cur);
    out[cur + r.rawBytes.length] = 0;
    cur += bl;
  }
  return out;
}

function parseAllStr(buf) {
  const cnt = buf.readUInt32LE(0);
  const tblOff = buf.readUInt32LE(4);
  const firstOff = buf.readUInt32LE(tblOff);
  // Preserve exact header + name string table block [0..firstOff)
  const nameRegionStart = tblOff + cnt * 12;
  const nameRegion = Buffer.from(buf.subarray(nameRegionStart, firstOff));
  const subs = [];
  for (let i = 0; i < cnt; i++) {
    const o = tblOff + i * 12;
    const off = buf.readUInt32LE(o);
    const sz = buf.readUInt32LE(o + 4);
    const nameOff = buf.readUInt32LE(o + 8);
    let e = nameOff;
    while (e < buf.length && buf[e] !== 0) e++;
    const name = buf.subarray(nameOff, e).toString('ascii');
    subs.push({ name, nameOff, parsed: parseSubFile(buf.subarray(off, off + sz)) });
  }
  return { cnt, tblOff, firstOff, nameRegionStart, nameRegion, subs };
}

function packAllStr(container) {
  const align16 = v => (v + 15) & ~15;
  const subBufs = container.subs.map(s => packSubFile(s.parsed));
  let cur = container.firstOff;
  const offs = [];
  for (const sb of subBufs) {
    offs.push(cur);
    cur = align16(cur + sb.length);
  }
  const out = Buffer.alloc(cur);
  out.writeUInt32LE(container.cnt, 0);
  out.writeUInt32LE(container.tblOff, 4);
  container.nameRegion.copy(out, container.nameRegionStart);
  for (let i = 0; i < container.subs.length; i++) {
    const o = container.tblOff + i * 12;
    out.writeUInt32LE(offs[i], o);
    out.writeUInt32LE(subBufs[i].length, o + 4);
    out.writeUInt32LE(container.subs[i].nameOff, o + 8);
    subBufs[i].copy(out, offs[i]);
  }
  return out;
}

// Replace 3-byte control macros (0x11 + 2 ASCII chars) inside raw UTF-8 byte buffer cleanly
function replaceMacroBytes(buf, codes, replacementUtf8) {
  const rep = Buffer.from(replacementUtf8, 'utf8');
  const codeSet = new Set(codes);
  const parts = [];
  let start = 0, hits = 0;
  for (let i = 0; i < buf.length; i++) {
    if (buf[i] === 0x11 && i + 2 < buf.length) {
      const code = String.fromCharCode(buf[i + 1], buf[i + 2]);
      if (codeSet.has(code)) {
        if (i > start) parts.push(buf.subarray(start, i));
        parts.push(rep);
        i += 2;
        start = i + 1;
        hits++;
      } else {
        i += 2; // skip non-target control code cleanly
      }
    }
  }
  if (hits === 0) return { buf, hits: 0 };
  if (start < buf.length) parts.push(buf.subarray(start));
  return { buf: Buffer.concat(parts), hits };
}

function ensureBackupFromCpk(cpkName, innerPath, bkpPath) {
  if (fs.existsSync(bkpPath)) return;
  const cpkPath = path.join(DATA_DIR, cpkName);
  if (!fs.existsSync(cpkPath)) throw new Error('Missing CPK: ' + cpkPath);
  const fd = fs.openSync(cpkPath, 'r');
  try {
    const h = readCpkHeader(fd, 0)[0];
    const toc = readCpkHeader(fd, h.TocOffset);
    const base = Math.min(h.TocOffset, h.ContentOffset);
    const want = innerPath.replace(/\\/g, '/').toLowerCase();
    const row = toc.find(r => (((r.DirName ? r.DirName + '/' : '') + r.FileName).toLowerCase() === want));
    if (!row) throw new Error(`Entry ${innerPath} not found in ${cpkName}`);
    const raw = Buffer.alloc(row.FileSize);
    fs.readSync(fd, raw, 0, raw.length, base + row.FileOffset);
    fs.mkdirSync(path.dirname(bkpPath), { recursive: true });
    fs.writeFileSync(bkpPath, raw);
  } finally {
    fs.closeSync(fd);
  }
}

// =========================================================================
// 1) PATCH `eng/string/all.str` & `use/string/all.str`
// =========================================================================
const TITLE_MACROS = ['ri', 'rg', 're', 'rh']; // Current game title macros ("PES 2017" / "PRO EVOLUTION SOCCER 2017")
const LITERAL_OVERRIDES = {
  'Title1C#1':     TITLE_COPYRIGHT,
  'Lcx1C#239':     `${GAME_NAME_UPPER} OPEN`,
  'Lcx1C#240':     'FC NATIONAL OPEN',
  'Lcx1C#241':     `${GAME_NAME_UPPER} CHAMPIONSHIP`,
  'TermpesC#181':  GAME_NAME_UPPER,
};

let patchedLangs = 0;
for (const [lang, cpkName] of [['eng', 'dt20_eng_win.cpk'], ['use', 'dt20_use_win.cpk']]) {
  const inner = `${lang}/string/all.str`;
  const bkpPath = path.join(MOD_ROOT, 'workspace/vanilla_backup', lang, 'string', 'all.str');
  const outPath = path.join(MOD_ROOT, 'workspace/staging', lang, 'string', 'all.str');
  if (!fs.existsSync(bkpPath) && !fs.existsSync(path.join(DATA_DIR, cpkName))) {
    console.log(`  [SKIP] ${inner} (${cpkName} not present on this installation)`);
    continue;
  }
  ensureBackupFromCpk(cpkName, inner, bkpPath);

  const vanPacked = fs.readFileSync(bkpPath);
  const { isWesys, data: vanRaw } = unzlibWesys(vanPacked);
  if (!isWesys) throw new Error(`${inner} is not WESYS`);

  // Step A: 100% bit-exact vanilla round-trip self-test BEFORE patching!
  const container = parseAllStr(vanRaw);
  const roundTrip = packAllStr(container);
  if (!roundTrip.equals(vanRaw)) {
    throw new Error(`Vanilla round-trip mismatch for ${inner}! (${roundTrip.length} vs ${vanRaw.length})`);
  }

  // Step B: Apply Football Club & copyright string patches
  let macroCount = 0, literalCount = 0, copyrightPatched = false;
  for (const sub of container.subs) {
    for (const rec of sub.parsed.records) {
      const key = `${sub.name}#${rec.id}`;
      if (Object.prototype.hasOwnProperty.call(LITERAL_OVERRIDES, key)) {
        rec.rawBytes = Buffer.from(LITERAL_OVERRIDES[key], 'utf8');
        literalCount++;
        if (key === 'Title1C#1') copyrightPatched = true;
        continue;
      }
      if (key === 'Helpbody1C#117') {
        const curTxt = rec.rawBytes.toString('utf8');
        const nextTxt = curTxt.replace(/\bbasics of PES gameplay\b/g, `basics of ${GAME_NAME} gameplay`);
        if (nextTxt !== curTxt) {
          rec.rawBytes = Buffer.from(nextTxt, 'utf8');
          literalCount++;
        }
      }
      const { buf: nextBuf, hits } = replaceMacroBytes(rec.rawBytes, TITLE_MACROS, GAME_NAME);
      if (hits > 0) {
        rec.rawBytes = nextBuf;
        macroCount += hits;
      }
    }
  }
  if (!copyrightPatched) throw new Error(`Title1C#1 not found in ${inner}!`);
  if (macroCount < 40) throw new Error(`Expected >= 40 title macros in ${inner}, patched only ${macroCount}`);

  const modRaw = packAllStr(container);
  const packed = zlibWesys(modRaw);
  packed[0] = vanPacked[0]; packed[1] = vanPacked[1]; packed[2] = vanPacked[2];
  const { data: verify } = unzlibWesys(packed);
  if (!verify.equals(modRaw)) throw new Error(`WESYS round-trip verify failed for ${inner}`);

  fs.mkdirSync(path.dirname(outPath), { recursive: true });
  fs.writeFileSync(outPath, packed);
  patchedLangs++;
  console.log(`  [OK] ${inner} patched (${macroCount} title macros -> "${GAME_NAME}", ${literalCount} literals incl. Title1C#1 -> "${TITLE_COPYRIGHT}", ${packed.length}B WESYS)`);
}
if (patchedLangs === 0) {
  throw new Error(`No English language pack (dt20_eng_win.cpk or dt20_use_win.cpk) found in ${DATA_DIR}`);
}

// =========================================================================
// 2) PATCH `titlePressStart.bin` -> HIDE `dp_value` ("Version 1.04.01")
// =========================================================================
if (!fs.existsSync(TITLE_BIN)) throw new Error('Missing compiled titlePressStart.bin: ' + TITLE_BIN);
const tpsPacked = fs.readFileSync(TITLE_BIN);
const { isWesys: tpsWesys, data: tpsRaw } = unzlibWesys(tpsPacked);
if (!tpsWesys) throw new Error('titlePressStart.bin is not WESYS');
const tpsBuf = Buffer.from(tpsRaw);

const AFP_MAGIC = Buffer.from('c1d0b20b', 'hex');
let tpsAfp = null;
{
  let pos = 0;
  while ((pos = tpsBuf.indexOf(AFP_MAGIC, pos)) >= 0) {
    const sz = tpsBuf.readUInt32BE(pos + 4);
    if (sz < 0x40 || pos + sz > tpsBuf.length) { pos += 4; continue; }
    const sl = tpsBuf.subarray(pos, pos + sz);
    const s2o = sl.readUInt32BE(0x30), s2l = sl.readUInt32BE(0x34);
    if (s2o + s2l <= sz) {
      const dec = Buffer.alloc(Math.min(64, s2l));
      for (let i = 0; i < dec.length; i++) dec[i] = (sl[s2o + i] - (0x80 + i)) & 0xff;
      if (dec.toString('ascii').includes('titlePressStart\0')) { tpsAfp = sl; break; }
    }
    pos += sz;
  }
}
if (!tpsAfp) throw new Error('AFP titlePressStart not found in titlePressStart.bin');

// Locate PlaceObject for `dp_value` (d=5, fl=0x526, cid=2) dynamically by string table name!
const s2o = tpsAfp.readUInt32BE(0x30), s2l = tpsAfp.readUInt32BE(0x34);
const decStr = Buffer.alloc(s2l);
for (let i = 0; i < s2l; i++) decStr[i] = (tpsAfp[s2o + i] - (0x80 + i)) & 0xff;
const gs = (o) => { if (!o || o >= decStr.length) return ''; let e = o; while (e < decStr.length && decStr[e] !== 0) e++; return decStr.subarray(o, e).toString('ascii'); };

let dpOff = -1;
const t0 = tpsAfp.readUInt32BE(0x24);
for (let k = t0; k + 32 <= s2o; k += 2) {
  if (tpsAfp[k] === 0x1f && tpsAfp[k + 1] === 0xc0) {
    const len = tpsAfp.readUInt16BE(k + 2);
    if (len === 28 && k + 4 + len <= s2o) {
      const fl = tpsAfp.readUInt32BE(k + 4);
      const d = tpsAfp.readUInt16BE(k + 8);
      if ((fl & 0x522) === 0x522 && d === 5 && gs(tpsAfp.readUInt16BE(k + 14)) === 'dp_value') {
        dpOff = k;
        break;
      }
    }
  }
}
if (dpOff < 0) throw new Error('dp_value PlaceObject (d=5) not found in titlePressStart.bin!');

if (HIDE_VERSION) {
  tpsAfp.writeInt32BE(Math.round(0.01 * 1024), dpOff + 16); // sx
  tpsAfp.writeInt32BE(Math.round(0.01 * 1024), dpOff + 20); // sy
  tpsAfp.writeInt32BE(Math.round(-2000.0 * 20), dpOff + 24); // tx
  tpsAfp.writeInt32BE(Math.round(-2000.0 * 20), dpOff + 28); // ty
} else {
  tpsAfp.writeInt32BE(Math.round(2.07 * 1024), dpOff + 16);
  tpsAfp.writeInt32BE(Math.round(1.00 * 1024), dpOff + 20);
  tpsAfp.writeInt32BE(Math.round(607.0 * 20), dpOff + 24);
  tpsAfp.writeInt32BE(Math.round(435.0 * 20), dpOff + 28);
}

const outTps = zlibWesys(tpsBuf);
outTps[0] = tpsPacked[0]; outTps[1] = tpsPacked[1]; outTps[2] = tpsPacked[2];
const { data: verifyTps } = unzlibWesys(outTps);
if (!verifyTps.equals(tpsBuf)) throw new Error('WESYS round-trip verify failed for titlePressStart.bin');
fs.writeFileSync(TITLE_BIN, outTps);
console.log(`  [OK] titlePressStart.bin patched @0x${dpOff.toString(16)} (dp_value "Version 1.04.01" -> ${HIDE_VERSION ? 'HIDDEN offscreen' : 'VISIBLE'}, ${outTps.length}B WESYS)`);
