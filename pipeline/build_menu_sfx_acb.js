/**
 * PES 2017 - Football Club / PS5 DualSense Minimalist UI Sound Effects Builder (SE_System.acb)
 * Synthesizes crisp, modern studio UI SFX (hover/select, confirm, cancel, tab swoosh, error, pause, help)
 * at 48 kHz, encodes to CRI ADX (EncodeType=0, 1ch/2ch matching vanilla), and surgically rebuilds
 * workspace/staging/common/sound/menu/acb/SE_System.acb while keeping all 5 long stadium/fanfare/looped
 * HCA waveforms (awb 0, 1, 2, 3, 45) 100% bit-for-bit untouched!
 *
 * Usage:
 *   node pipeline/build_menu_sfx_acb.js
 */
const fs = require('fs');
const path = require('path');
const os = require('os');
const { spawnSync } = require('child_process');
const { readCpkHeader, resolvePesDataDir } = require('./cpk_tool');

const MOD_ROOT = path.resolve(__dirname, '..');
const DATA_DIR = resolvePesDataDir();
const DT40     = path.join(DATA_DIR, 'dt40_all.cpk');
const BKP_ACB  = path.join(MOD_ROOT, 'workspace/vanilla_backup', 'common', 'sound', 'menu', 'acb', 'SE_System.acb');
const OUT_ACB  = path.join(MOD_ROOT, 'workspace/staging', 'common', 'sound', 'menu', 'acb', 'SE_System.acb');

const SR = 48000;
const TYPE_SIZE = { 0:1, 1:1, 2:2, 3:2, 4:4, 5:4, 6:8, 7:8, 8:4, 9:8, 10:4, 11:8 };

function findFfmpeg() {
  const p = spawnSync('ffmpeg', ['-version'], { encoding: 'utf8' });
  if (p.status === 0) return 'ffmpeg';
  const localAppData = process.env.LOCALAPPDATA || path.join(os.homedir(), 'AppData', 'Local');
  const wg = path.join(localAppData, 'Microsoft', 'WinGet', 'Links', 'ffmpeg.exe');
  if (fs.existsSync(wg)) return wg;
  throw new Error('FFmpeg tidak ditemukan di PATH maupun WinGet Links.');
}

// =========================================================================
// 1. CRI @UTF v1 Parser & Builder (ACB Atom Format Ver.1.27.09)
// =========================================================================
function parseAcbUtfFull(buf) {
  if (buf.subarray(0, 4).toString('ascii') !== '@UTF') throw new Error('Invalid @UTF header');
  const ver     = buf[8];
  const enc     = buf[9];
  const rowsOff = buf.readUInt16BE(10) + 8;
  const strOff  = buf.readUInt32BE(12) + 8;
  const dataOff = buf.readUInt32BE(16) + 8;
  const nameOff = buf.readUInt32BE(20);
  const numCols = buf.readUInt16BE(24);
  const rowLen  = buf.readUInt16BE(26);
  const numRows = buf.readUInt32BE(28);
  const cstr = (o) => { let e = o; while (e < buf.length && buf[e] !== 0) e++; return buf.subarray(o, e).toString('utf8'); };
  const tableName = cstr(strOff + nameOff);

  const readVal = (pos, t) => {
    switch (t) {
      case 0: return [buf.readUInt8(pos), 1];
      case 1: return [buf.readInt8(pos), 1];
      case 2: return [buf.readUInt16BE(pos), 2];
      case 3: return [buf.readInt16BE(pos), 2];
      case 4: return [buf.readUInt32BE(pos), 4];
      case 5: return [buf.readInt32BE(pos), 4];
      case 6: return [buf.readBigUInt64BE(pos), 8];
      case 7: return [buf.readBigInt64BE(pos), 8];
      case 8: return [buf.readFloatBE(pos), 4];
      case 9: return [buf.readDoubleBE(pos), 8];
      case 10: return [cstr(strOff + buf.readUInt32BE(pos)), 4];
      case 11: {
        const o = buf.readUInt32BE(pos), l = buf.readUInt32BE(pos + 4);
        return [Buffer.from(buf.subarray(dataOff + o, dataOff + o + l)), 8];
      }
      default: throw new Error('Unsupported @UTF type: ' + t);
    }
  };

  const cols = [];
  let p = 32;
  for (let i = 0; i < numCols; i++) {
    const fl = buf[p++], nOff = buf.readUInt32BE(p); p += 4;
    const storage = fl & 0xf0, type = fl & 0x0f;
    const col = { name: cstr(strOff + nOff), storage, type, constant: null };
    if (storage === 0x30) { const [v, sz] = readVal(p, type); col.constant = v; p += sz; }
    cols.push(col);
  }

  const rows = [];
  for (let r = 0; r < numRows; r++) {
    let rp = rowsOff + r * rowLen;
    const obj = {};
    for (const c of cols) {
      if (c.storage === 0x10) obj[c.name] = null;
      else if (c.storage === 0x30) obj[c.name] = c.constant;
      else if (c.storage === 0x50) { const [v, sz] = readVal(rp, c.type); obj[c.name] = v; rp += sz; }
    }
    rows.push(obj);
  }
  return { ver, enc, tableName, cols, rows, raw: buf, rowsOff, strOff, dataOff, rowLen };
}

function writeUtfVal(buf, pos, type, val) {
  switch (type) {
    case 0: buf.writeUInt8(val, pos); return 1;
    case 1: buf.writeInt8(val, pos); return 1;
    case 2: buf.writeUInt16BE(val, pos); return 2;
    case 3: buf.writeInt16BE(val, pos); return 2;
    case 4: buf.writeUInt32BE(val >>> 0, pos); return 4;
    case 5: buf.writeInt32BE(val, pos); return 4;
    case 6: buf.writeBigUInt64BE(BigInt(val), pos); return 8;
    case 7: buf.writeBigInt64BE(BigInt(val), pos); return 8;
    case 8: buf.writeFloatBE(val, pos); return 4;
    case 9: buf.writeDoubleBE(val, pos); return 8;
    case 10: buf.writeUInt32BE(val >>> 0, pos); return 4;
    case 11: buf.writeUInt32BE(val.off >>> 0, pos); buf.writeUInt32BE(val.len >>> 0, pos + 4); return 8;
    default: throw new Error('Unsupported write type: ' + type);
  }
}

function alignN(v, a) { return (v + a - 1) & ~(a - 1); }

function buildAcbUtf(tableName, ver, enc, cols, rows, blobAlign = 32) {
  const strMap = new Map();
  const strChunks = [];
  let strLen = 0;
  function addStr(s) {
    if (strMap.has(s)) return strMap.get(s);
    const off = strLen;
    const b = Buffer.from(s + '\0', 'utf8');
    strChunks.push(b); strMap.set(s, off); strLen += b.length;
    return off;
  }
  addStr('<NULL>');
  const tableNameOff = addStr(tableName);

  const blobChunks = [];
  let blobLen = 0;
  function addBlob(buf) {
    if (!buf || buf.length === 0) return { off: 0, len: 0 };
    const off = alignN(blobLen, blobAlign);
    if (off > blobLen) blobChunks.push(Buffer.alloc(off - blobLen, 0));
    blobChunks.push(buf);
    blobLen = off + buf.length;
    return { off, len: buf.length };
  }

  const colMeta = cols.map(c => {
    const nameOff = addStr(c.name);
    let cv = c.constant;
    if (c.storage === 0x30) {
      if (c.type === 10) cv = addStr(cv || '');
      else if (c.type === 11) cv = addBlob(cv);
    }
    return { ...c, nameOff, cv };
  });

  const prepRows = rows.map(r => {
    const pr = {};
    for (const c of colMeta) {
      if (c.storage !== 0x50) continue;
      if (c.type === 10) pr[c.name] = addStr(r[c.name] || '');
      else if (c.type === 11) pr[c.name] = addBlob(r[c.name]);
      else pr[c.name] = r[c.name];
    }
    return pr;
  });

  let schemaSize = 0, rowLen = 0;
  for (const c of colMeta) {
    schemaSize += 5;
    if (c.storage === 0x30) schemaSize += TYPE_SIZE[c.type];
    if (c.storage === 0x50) rowLen += TYPE_SIZE[c.type];
  }

  const rowsOffAbs = 32 + schemaSize;
  const strOffAbs  = rowsOffAbs + rowLen * rows.length;
  const strBuf     = Buffer.concat(strChunks);
  const dataOffAbs = blobLen > 0 ? alignN(strOffAbs + strBuf.length, blobAlign) : (strOffAbs + strBuf.length);
  const dataBuf    = blobLen > 0 ? Buffer.concat(blobChunks) : Buffer.alloc(0);
  const rawTotal   = dataOffAbs + dataBuf.length;
  const finalTotal = blobLen > 0 ? alignN(rawTotal, 32) : alignN(rawTotal, 8);

  const out = Buffer.alloc(finalTotal, 0);
  out.write('@UTF', 0, 'ascii');
  out.writeUInt32BE(finalTotal - 8, 4);
  out[8] = ver;
  out[9] = enc;
  out.writeUInt16BE(rowsOffAbs - 8, 10);
  out.writeUInt32BE(strOffAbs - 8, 12);
  out.writeUInt32BE(dataOffAbs - 8, 16);
  out.writeUInt32BE(tableNameOff, 20);
  out.writeUInt16BE(colMeta.length, 24);
  out.writeUInt16BE(rowLen, 26);
  out.writeUInt32BE(rows.length, 28);

  let pos = 32;
  for (const c of colMeta) {
    out[pos++] = (c.storage & 0xf0) | (c.type & 0x0f);
    out.writeUInt32BE(c.nameOff, pos); pos += 4;
    if (c.storage === 0x30) pos += writeUtfVal(out, pos, c.type, c.cv);
  }
  for (let i = 0; i < prepRows.length; i++) {
    let rp = rowsOffAbs + i * rowLen;
    for (const c of colMeta) {
      if (c.storage === 0x50) rp += writeUtfVal(out, rp, c.type, prepRows[i][c.name]);
    }
  }
  strBuf.copy(out, strOffAbs);
  if (dataBuf.length > 0) dataBuf.copy(out, dataOffAbs);
  return out;
}

// =========================================================================
// 2. CRI AFS2 (AWB) Unpacker & Packer (32-byte aligned, exact Atom schema)
// =========================================================================
function unpackAfs2(awb) {
  if (awb.subarray(0, 4).toString('ascii') !== 'AFS2') throw new Error('Not AFS2 AWB');
  const ver = awb[4], offSz = awb[5], idSz = awb[6], subkey = awb[7];
  const cnt = awb.readUInt32LE(8), align = awb.readUInt16LE(12), subkey16 = awb.readUInt16LE(14);
  const idOff = 16, posOff = 16 + cnt * idSz;
  const rOff = (i) => offSz === 4 ? awb.readUInt32LE(posOff + i * 4) : awb.readUInt16LE(posOff + i * 2);
  const entries = [];
  for (let i = 0; i < cnt; i++) {
    const id = idSz === 2 ? awb.readUInt16LE(idOff + i * 2) : awb.readUInt32LE(idOff + i * 4);
    let st = rOff(i); if (st % align !== 0) st = Math.ceil(st / align) * align;
    const en = rOff(i + 1);
    entries.push({ id, data: Buffer.from(awb.subarray(st, en)) });
  }
  return { ver, offSz, idSz, subkey, align, subkey16, entries };
}

function packAfs2(meta, entries) {
  const cnt = entries.length;
  const align = meta.align || 32;
  const hdrLen = 16 + cnt * 2 + (cnt + 1) * 4;
  let cur = alignN(hdrLen, align);
  const starts = [];
  const offsets = [cur]; // offs[0] = aligned start of entry 0 (exact CRI Atom AFS2 spec)
  for (const e of entries) {
    const st = alignN(cur, align);
    starts.push(st);
    cur = st + e.data.length;
    offsets.push(cur); // exact unaligned end of entry i; next entry starts at alignN(offs[i+1], align)
  }
  const totalLen = alignN(cur, align);
  const out = Buffer.alloc(totalLen, 0);
  out.write('AFS2', 0, 'ascii');
  out[4] = meta.ver; out[5] = 4; out[6] = 2; out[7] = meta.subkey || 0;
  out.writeUInt32LE(cnt, 8);
  out.writeUInt16LE(align, 12);
  out.writeUInt16LE(meta.subkey16 || 0, 14);
  let p = 16;
  for (const e of entries) { out.writeUInt16LE(e.id, p); p += 2; }
  for (const o of offsets) { out.writeUInt32LE(o, p); p += 4; }
  for (let i = 0; i < cnt; i++) entries[i].data.copy(out, starts[i]);
  return out;
}

// =========================================================================
// 3. Studio DSP Synthesizer: Crisp Minimalist Football Club / PS5 DualSense UI SFX
// =========================================================================
function synthSfxSamples(kind, variant, channels) {
  // Deterministic PRNG for subtle silky air transients
  let seed = (kind.charCodeAt(0) * 997 + variant * 131) >>> 0;
  const rand = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return (seed / 0xffffffff) * 2 - 1; };

  let dur = 0.08;
  if (kind === 'select')       dur = 0.048;
  else if (kind === 'detail')  dur = 0.036;
  else if (kind === 'decide')  dur = 0.175;
  else if (kind === 'decSml')  dur = 0.115;
  else if (kind === 'cancel')  dur = 0.130;
  else if (kind === 'tab')     dur = 0.145;
  else if (kind === 'error')   dur = 0.185;
  else if (kind === 'helpIn')  dur = 0.195;
  else if (kind === 'helpOut') dur = 0.165;
  else if (kind === 'pause')   dur = 0.240;
  else if (kind === 'ff')      dur = 0.080;
  else if (kind === 'chat')    dur = 0.230;

  // Pad to multiple of 32 samples (exact CRI ADX 18-byte block alignment!)
  const nSamp = Math.ceil((dur * SR) / 32) * 32;
  const L = new Float64Array(nSamp);
  const R = new Float64Array(nSamp);
  const pitchVar = 1.0 + ((variant % 3) - 1) * 0.025; // subtle organic micro-variation

  // One-pole lowpass state for buttery air/noise transients
  let lpL = 0, lpR = 0;

  for (let i = 0; i < nSamp; i++) {
    const t = i / SR;
    const u = i / nSamp;
    // Ultra-smooth 1.5ms fade-in + 10ms fade-out anti-click guard
    const deClick = Math.min(1, t / 0.0015) * Math.min(1, (dur - t) / 0.010);
    let sL = 0, sR = 0;

    if (kind === 'select') {
      // PS5 / Football Club soft matte wooden-glass tick: fast downward pitch envelope + micro body
      const f = (540 + 1150 * Math.exp(-t * 170)) * pitchVar;
      const env = Math.exp(-t * 95);
      const body = Math.sin(2 * Math.PI * f * t) * env * 0.34;
      const click = Math.sin(2 * Math.PI * 2400 * pitchVar * t) * Math.exp(-t * 280) * 0.12;
      sL = body + click;
      sR = body * 0.96 + click * 1.04;
    } else if (kind === 'detail') {
      // Crisp ultra-short micro detent click
      const f = (820 + 1400 * Math.exp(-t * 240)) * pitchVar;
      const env = Math.exp(-t * 140);
      sL = sR = Math.sin(2 * Math.PI * f * t) * env * 0.28;
    } else if (kind === 'decide') {
      // Signature Football Club / PS5 crisp confirm: tactile base tap + warm fifth glass shimmer (F5 -> C6)
      const tapF = (340 + 780 * Math.exp(-t * 160)) * pitchVar;
      const tap = Math.sin(2 * Math.PI * tapF * t) * Math.exp(-t * 85) * 0.34;
      const n1 = Math.sin(2 * Math.PI * 698.46 * pitchVar * t) * Math.exp(-t * 24) * 0.24;
      const t2 = Math.max(0, t - 0.016);
      const n2Env = t >= 0.016 ? Math.min(1, t2 / 0.003) * Math.exp(-t2 * 22) : 0;
      const n2L = Math.sin(2 * Math.PI * 1046.5 * pitchVar * t2) * n2Env * 0.22;
      const n2R = Math.sin(2 * Math.PI * 1049.5 * pitchVar * t2) * n2Env * 0.22;
      const air = Math.sin(2 * Math.PI * 2093 * pitchVar * t2) * n2Env * 0.04;
      sL = tap + n1 + n2L + air;
      sR = tap + n1 + n2R + air;
    } else if (kind === 'decSml') {
      // Crisp soft toggle confirm
      const f1 = 740 * pitchVar, f2 = 1110 * pitchVar;
      const env = Math.exp(-t * 42);
      const tap = Math.sin(2 * Math.PI * (420 + 600 * Math.exp(-t * 180)) * t) * Math.exp(-t * 110) * 0.26;
      const chime = (Math.sin(2 * Math.PI * f1 * t) * 0.18 + Math.sin(2 * Math.PI * f2 * t) * 0.13) * env;
      sL = tap + chime; sR = tap + chime;
    } else if (kind === 'cancel') {
      // Modern muted downward PS5 back tap (warm & unobtrusive)
      const f = (240 + 420 * Math.exp(-t * 48)) * pitchVar;
      const env = Math.exp(-t * 36);
      const sub = Math.sin(2 * Math.PI * f * t) * env * 0.36;
      const hi  = Math.sin(2 * Math.PI * 520 * Math.exp(-t * 30) * t) * Math.exp(-t * 75) * 0.12;
      sL = sR = sub + hi;
    } else if (kind === 'tab') {
      // Silky Football Club studio air-swoosh + crisp click (L1/R1 tab transition!)
      const nL = rand(), nR = rand();
      const alpha = 0.05 + 0.18 * Math.sin(u * Math.PI);
      lpL += alpha * (nL - lpL);
      lpR += alpha * (nR - lpR);
      const airEnv = Math.sin(u * Math.PI) * Math.exp(-t * 16);
      const click = Math.sin(2 * Math.PI * (620 + 950 * Math.exp(-t * 180)) * t) * Math.exp(-t * 90) * 0.26;
      const tone = Math.sin(2 * Math.PI * (480 + 360 * u) * t) * Math.exp(-t * 28) * 0.10;
      sL = click + tone + lpL * airEnv * 0.42;
      sR = click + tone + lpR * airEnv * 0.42;
    } else if (kind === 'error') {
      // Tasteful muted PS5 double-thump (never harsh)
      const p1 = Math.sin(2 * Math.PI * (165 + 75 * Math.exp(-t * 60)) * t) * Math.exp(-t * 48) * 0.38;
      const t2 = Math.max(0, t - 0.068);
      const p2 = t >= 0.068 ? Math.sin(2 * Math.PI * (145 + 65 * Math.exp(-t2 * 60)) * t2) * Math.min(1, t2 / 0.002) * Math.exp(-t2 * 42) * 0.36 : 0;
      sL = sR = p1 + p2;
    } else if (kind === 'helpIn') {
      // Clean upward studio glass chime
      const n1 = Math.sin(2 * Math.PI * 587.33 * t) * Math.exp(-t * 22) * 0.22;
      const t2 = Math.max(0, t - 0.028);
      const n2 = t >= 0.028 ? Math.sin(2 * Math.PI * 880.0 * t2) * Math.min(1, t2 / 0.004) * Math.exp(-t2 * 18) * 0.22 : 0;
      sL = sR = n1 + n2;
    } else if (kind === 'helpOut') {
      // Clean downward studio glass chime
      const n1 = Math.sin(2 * Math.PI * 783.99 * t) * Math.exp(-t * 26) * 0.20;
      const t2 = Math.max(0, t - 0.024);
      const n2 = t >= 0.024 ? Math.sin(2 * Math.PI * 523.25 * t2) * Math.min(1, t2 / 0.004) * Math.exp(-t2 * 22) * 0.20 : 0;
      sL = sR = n1 + n2;
    } else if (kind === 'pause') {
      // Deep sleek broadcast pause swell + soft chime
      const sub = Math.sin(2 * Math.PI * 196 * t) * Math.exp(-t * 14) * 0.26;
      const mid = Math.sin(2 * Math.PI * 392 * t) * Math.exp(-t * 18) * 0.16;
      const tap = Math.sin(2 * Math.PI * 880 * t) * Math.exp(-t * 80) * 0.18;
      sL = sub + mid + tap;
      sR = sub + mid * 0.94 + tap;
    } else if (kind === 'ff') {
      // Snappy double-click for replay FF
      const c1 = Math.sin(2 * Math.PI * 1250 * t) * Math.exp(-t * 140) * 0.28;
      const t2 = Math.max(0, t - 0.026);
      const c2 = t >= 0.026 ? Math.sin(2 * Math.PI * 1580 * t2) * Math.exp(-t2 * 140) * 0.28 : 0;
      sL = sR = c1 + c2;
    } else if (kind === 'chat') {
      // Warm two-note studio ping
      const n1 = Math.sin(2 * Math.PI * 659.25 * t) * Math.exp(-t * 20) * 0.22;
      const t2 = Math.max(0, t - 0.055);
      const n2 = t >= 0.055 ? Math.sin(2 * Math.PI * 987.77 * t2) * Math.min(1, t2 / 0.003) * Math.exp(-t2 * 16) * 0.22 : 0;
      sL = n1 + n2; sR = n1 * 0.95 + n2 * 1.05;
    }

    L[i] = Math.max(-0.92, Math.min(0.92, sL * deClick));
    R[i] = Math.max(-0.92, Math.min(0.92, sR * deClick));
  }

  // Write standard PCM16 WAV buffer
  const dataBytes = nSamp * channels * 2;
  const wav = Buffer.alloc(44 + dataBytes);
  wav.write('RIFF', 0, 'ascii');
  wav.writeUInt32LE(36 + dataBytes, 4);
  wav.write('WAVEfmt ', 8, 'ascii');
  wav.writeUInt32LE(16, 16);
  wav.writeUInt16LE(1, 20);
  wav.writeUInt16LE(channels, 22);
  wav.writeUInt32LE(SR, 24);
  wav.writeUInt32LE(SR * channels * 2, 28);
  wav.writeUInt16LE(channels * 2, 32);
  wav.writeUInt16LE(16, 34);
  wav.write('data', 36, 'ascii');
  wav.writeUInt32LE(dataBytes, 40);
  let wp = 44;
  for (let i = 0; i < nSamp; i++) {
    if (channels === 1) {
      const m = Math.round(((L[i] + R[i]) * 0.5) * 32767);
      wav.writeInt16LE(m, wp); wp += 2;
    } else {
      wav.writeInt16LE(Math.round(L[i] * 32767), wp);
      wav.writeInt16LE(Math.round(R[i] * 32767), wp + 2);
      wp += 4;
    }
  }
  return { wav, nSamp };
}

function encodeAdx(ffmpegBin, wavBuf, channels, tmpDir, tag) {
  const wavP = path.join(tmpDir, tag + '.wav');
  const adxP = path.join(tmpDir, tag + '.adx');
  fs.writeFileSync(wavP, wavBuf);
  const enc = spawnSync(ffmpegBin, [
    '-y', '-v', 'error', '-i', wavP,
    '-c:a', 'adpcm_adx', '-ar', String(SR), '-ac', String(channels),
    '-f', 'adx', adxP
  ], { encoding: 'utf8' });
  if (enc.status !== 0) throw new Error('FFmpeg ADX encode failed (' + tag + '): ' + enc.stderr);

  // Verify decode via FFmpeg!
  const dec = spawnSync(ffmpegBin, ['-v', 'error', '-i', adxP, '-f', 'null', '-'], { encoding: 'utf8' });
  if (dec.status !== 0 || (dec.stderr && dec.stderr.trim())) {
    throw new Error('FFmpeg ADX decode verify failed (' + tag + '): ' + dec.stderr);
  }
  const adx = fs.readFileSync(adxP);
  const samples = adx.readUInt32BE(12);
  return { adx, samples };
}

// Map every AWB waveform ID (0..45) to its exact semantic UI SFX role (verified from SE_System.acb cue graph!)
// Preserved untouched HCA: 0, 1, 45 (match fanfare), 2, 3 (looped region_norm ambience)
const PRESERVE_HCA_IDS = new Set([0, 1, 2, 3, 45]);
const AWB_SFX_KIND = {
  4:  'ff',       // SE_SYS_MATCH_FF
  5:  'helpOut',  // SE_SYS_HELP_OUT
  6:  'helpOut',  // SE_SYS_HELP_OUT
  7:  'helpIn',   // SE_SYS_HELP
  8:  'helpOut',  // SE_SYS_HELP_CANCEL
  9:  'helpIn',   // SE_SYS_HELP
  10: 'decide',   // misc decide
  11: 'decide',   // region_decide
  12: 'decide',   // region_decide
  13: 'select',   // region_select
  14: 'select',   // region_select
  15: 'select',   // region_select & region_select_2
  16: 'select',   // region_select
  17: 'decSml',   // region_decide_small
  18: 'detail',   // region_detailed
  19: 'tab',      // region_2D_out / SE_SYS_MATCH_2D
  20: 'decide',   // region_decide
  21: 'cancel',   // region_cancel / SE_SYS_MATCH_INFO
  22: 'decide',   // region_decide / region_decide_small
  23: 'decSml',   // region_decide_small
  24: 'decide',   // region_decide
  25: 'decide',   // region_decide
  26: 'cancel',   // region_cancel
  27: 'cancel',   // region_cancel
  28: 'cancel',   // region_cancel
  29: 'select',   // region_select
  30: 'select',   // region_select & region_select_2
  31: 'select',   // region_select
  32: 'decSml',   // region_decide_small
  33: 'error',    // SE_SYS_ERROR_01 / region_decide_small
  34: 'chat',     // SE_SYS_OL_CHAT
  35: 'detail',   // region_detailed / SE_SYS_ERROR_01
  36: 'detail',   // region_detailed
  37: 'tab',      // region_tab
  38: 'tab',      // region_tab
  39: 'decSml',   // SE_DMM_DECIDE_02
  40: 'cancel',   // SE_SYS_CANCEL_01
  41: 'pause',    // SE_SYS_MATCH_PAUSE_02
  42: 'cancel',   // region_cancel
  43: 'cancel',   // region_cancel
  44: 'cancel',   // SE_SYS_CANCEL_01 / SE_DMM_DECIDE_02
};

function ensureBackupAcb() {
  if (fs.existsSync(BKP_ACB)) return;
  if (!fs.existsSync(DT40)) throw new Error('dt40_all.cpk tidak ditemukan: ' + DT40);
  const fd = fs.openSync(DT40, 'r');
  try {
    const h = readCpkHeader(fd, 0)[0];
    const toc = readCpkHeader(fd, h.TocOffset);
    const base = Math.min(h.TocOffset, h.ContentOffset);
    const row = toc.find(r => r.FileName === 'SE_System.acb');
    if (!row) throw new Error('SE_System.acb tidak ditemukan di dt40_all.cpk');
    const buf = Buffer.alloc(row.FileSize);
    fs.readSync(fd, buf, 0, buf.length, base + row.FileOffset);
    fs.mkdirSync(path.dirname(BKP_ACB), { recursive: true });
    fs.writeFileSync(BKP_ACB, buf);
    console.log('Backed up vanilla SE_System.acb -> workspace/vanilla_backup/common/sound/menu/acb/SE_System.acb');
  } finally {
    fs.closeSync(fd);
  }
}

function run() {
  ensureBackupAcb();
  const ffmpegBin = findFfmpeg();
  const origAcb = fs.readFileSync(BKP_ACB);
  const rootUtf = parseAcbUtfFull(origAcb);
  const rootRow = rootUtf.rows[0];

  const wfUtf = parseAcbUtfFull(rootRow.WaveformTable);
  const awbUnpacked = unpackAfs2(rootRow.AwbFile);

  // Map MemoryAwbId -> channel count from WaveformTable
  const chByAwbId = new Map();
  for (const w of wfUtf.rows) chByAwbId.set(w.MemoryAwbId, w.NumChannels);

  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'pes2017_sfx_'));
  let replacedCount = 0, preservedCount = 0;
  const newSamplesByAwbId = new Map();

  try {
    const newEntries = awbUnpacked.entries.map((ent, idx) => {
      if (PRESERVE_HCA_IDS.has(ent.id)) {
        preservedCount++;
        return ent;
      }
      const kind = AWB_SFX_KIND[ent.id] || 'select';
      const ch = chByAwbId.get(ent.id) || 1;
      const { wav } = synthSfxSamples(kind, ent.id, ch);
      const { adx, samples } = encodeAdx(ffmpegBin, wav, ch, tmpDir, `sfx_${ent.id}_${kind}`);
      newSamplesByAwbId.set(ent.id, samples);
      replacedCount++;
      return { id: ent.id, data: adx };
    });

    // Rebuild embedded AFS2 AWB (32-byte aligned)
    const newAwb = packAfs2(awbUnpacked, newEntries);

    // Promote WaveformTable.EncodeType from constant (0x30) -> per-row (0x50) so preserved HCAs keep EncodeType=2 & new SFX use ADX EncodeType=0!
    const newWfCols = wfUtf.cols.map(c =>
      c.name === 'EncodeType' ? { ...c, storage: 0x50, constant: null } : c
    );
    const newWfRows = wfUtf.rows.map(w => {
      if (PRESERVE_HCA_IDS.has(w.MemoryAwbId)) {
        return { ...w, EncodeType: 2 };
      }
      return {
        ...w,
        EncodeType: 0, // CRI ADX (natively supported by PES 2017 StandardVoicePool!)
        LoopFlag: 1,   // CRI Atom Ver.1.27 non-loop one-shot
        NumSamples: newSamplesByAwbId.get(w.MemoryAwbId) || w.NumSamples,
        ExtensionData: 65535
      };
    });
    const newWfTable = buildAcbUtf(wfUtf.tableName, wfUtf.ver, wfUtf.enc, newWfCols, newWfRows, 8);

    // Rebuild root ACB @UTF preserving ALL 64 columns & ALL other 16 binary tables 100% verbatim!
    const newRootRow = { ...rootRow, WaveformTable: newWfTable, AwbFile: newAwb };
    const newAcb = buildAcbUtf(rootUtf.tableName, rootUtf.ver, rootUtf.enc, rootUtf.cols, [newRootRow], 32);

    // Round-trip structural verification!
    const vRoot = parseAcbUtfFull(newAcb);
    const vWf = parseAcbUtfFull(vRoot.rows[0].WaveformTable);
    const vAwb = unpackAfs2(vRoot.rows[0].AwbFile);
    if (vWf.rows.length !== wfUtf.rows.length) throw new Error('Waveform count mismatch');
    if (vAwb.entries.length !== awbUnpacked.entries.length) throw new Error('AWB entry count mismatch');
    for (const w of vWf.rows) {
      const ent = vAwb.entries.find(e => e.id === w.MemoryAwbId);
      if (!ent) throw new Error('Missing AWB entry id=' + w.MemoryAwbId);
      if (w.EncodeType === 2 && ent.data.subarray(0, 4).toString('ascii') !== 'HCA\0') throw new Error('Bad HCA magic id=' + w.MemoryAwbId);
      if (w.EncodeType === 0 && ent.data.readUInt16BE(0) !== 0x8000) throw new Error('Bad ADX magic id=' + w.MemoryAwbId);
    }

    fs.mkdirSync(path.dirname(OUT_ACB), { recursive: true });
    fs.writeFileSync(OUT_ACB, newAcb);
    console.log(
      `Built & verified Football Club / PS5 UI SFX SE_System.acb (${(newAcb.length / 1024).toFixed(1)} KB): ` +
      `${replacedCount} UI SFX synthesized -> CRI ADX + ${preservedCount} stadium/loop HCAs preserved intact!`
    );
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
}

if (require.main === module) run();
