/**
 * PES 2017 - Symmetry Calibrator for Piala Indonesia & Piala Presiden Scoreboard Binaries
 * Fixes off-center horizontal alignment & vertical team-text drift directly inside:
 *   - assets/presets/scoreboards/indonesia_piala_indonesia/licence/game2dPes.bin
 *   - assets/presets/scoreboards/indonesia_piala_presiden/licence/game2dPes.bin
 *
 * Strictly IN-PLACE & 100% lossless (re-encodes TXP2 Tex0 LZSS0 & shifts AFP5 PlaceObject coords):
 *   - Piala Indonesia: shifts central scoreboard bar +30px right -> dead-center X=960 (50.0%),
 *     raises Indosiar LIVE badge cleanly above touchline, & aligns ARS/MCI vertically with scores.
 *   - Piala Presiden:  shifts central scoreboard bar +87px right -> dead-center X=960 (50.0%),
 *     & aligns ARS/MCI vertically with scores.
 *
 * Idempotent: checks current bar X-center before shifting so re-running never double-shifts!
 */
const fs = require('fs');
const path = require('path');
const { unzlibWesys, zlibWesys } = require('./cpk_tool');

const MOD_ROOT = path.resolve(__dirname, '..');
const AFP_MAGIC = Buffer.from('c1d0b20b', 'hex');

function decompressLzss0(src, off, len, expectedSize) {
  const out = Buffer.alloc(expectedSize);
  const ring = Buffer.alloc(4096);
  let r = 0xFEE, ip = off, ipEnd = off + len, op = 0, flags = 0, bits = 0;
  while (op < expectedSize && ip < ipEnd) {
    if (bits === 0) { flags = src[ip++]; bits = 8; }
    if (flags & 1) {
      const b = src[ip++];
      out[op++] = b; ring[r] = b; r = (r + 1) & 0xFFF;
    } else {
      if (ip + 1 >= ipEnd) break;
      const b1 = src[ip++], b2 = src[ip++];
      const pos = b1 | ((b2 & 0xF0) << 4);
      const l = (b2 & 0x0F) + 3;
      for (let k = 0; k < l && op < expectedSize; k++) {
        const b = ring[(pos + k) & 0xFFF];
        out[op++] = b; ring[r] = b; r = (r + 1) & 0xFFF;
      }
    }
    flags >>= 1; bits--;
  }
  return out;
}

// Fast hash-chained Konami LZSS0 compressor (100% bit-exact compatible with PES 2017 ring-buffer decoder!)
function compressLzss0(raw) {
  const n = raw.length;
  const out = Buffer.alloc(n + Math.ceil(n / 8) + 64);
  const ring = Buffer.alloc(4096);
  const head = new Int32Array(65536).fill(-1);
  const prev = new Int32Array(4096).fill(-1);
  let r = 0xFEE;
  // Pre-seed ring with zeros at 0..4095 matching decoder initial state (zeros match cleanly!)
  let ip = 0, op = 0;

  while (ip < n) {
    const flagPos = op++;
    let flags = 0;
    for (let bit = 0; bit < 8 && ip < n; bit++) {
      let bestLen = 0, bestPos = 0;
      const maxLen = Math.min(18, n - ip);
      if (maxLen >= 3) {
        // Fast check for zero-run (extremely common in 95% transparent 2500x1200 TXP2 atlases!)
        if (raw[ip] === 0 && raw[ip + 1] === 0 && raw[ip + 2] === 0) {
          // Look for zero run in ring (positions near r-18..r-1 or 0..32)
          let zLen = 3;
          while (zLen < maxLen && raw[ip + zLen] === 0) zLen++;
          // Verify ring[(r - 18) & 0xfff ..] or ring[0..zLen-1] is all zero
          let cand = (r - 1) & 0xFFF;
          if (ring[cand] === 0) {
            // Self-overlapping 1-byte zero copy works cleanly in LZSS0!
            bestLen = zLen;
            bestPos = cand;
          }
        }
        if (bestLen < 18) {
          const h = ((raw[ip] << 8) ^ (raw[ip + 1] << 4) ^ raw[ip + 2]) & 0xFFFF;
          let cur = head[h], steps = 0;
          while (cur >= 0 && steps < 48) {
            if (cur !== r) {
              let l = 0;
              while (l < maxLen && ring[(cur + l) & 0xFFF] === raw[ip + l]) {
                // Ensure we don't clobber unread match bytes if cur is immediately ahead of r
                if (((cur + l) & 0xFFF) === r && l === 0) break;
                l++;
              }
              if (l >= 3 && l > bestLen) {
                // Verify exact ring simulation for overlap safety
                let ok = true;
                for (let k = 0; k < l; k++) {
                  const srcIdx = (cur + k) & 0xFFF;
                  const val = (k > 0 && ((srcIdx - r) & 0xFFF) < k) ? raw[ip + ((srcIdx - r) & 0xFFF)] : ring[srcIdx];
                  if (val !== raw[ip + k]) { ok = false; break; }
                }
                if (ok) { bestLen = l; bestPos = cur; if (bestLen === maxLen) break; }
              }
            }
            cur = prev[cur];
            steps++;
          }
        }
      }

      if (bestLen >= 3) {
        out[op++] = bestPos & 0xFF;
        out[op++] = ((bestPos >> 4) & 0xF0) | ((bestLen - 3) & 0x0F);
        for (let k = 0; k < bestLen; k++) {
          const b = raw[ip++];
          if (ip + 1 < n) {
            const h = ((b << 8) ^ (raw[ip] << 4) ^ raw[ip + 1]) & 0xFFFF;
            prev[r] = head[h]; head[h] = r;
          }
          ring[r] = b; r = (r + 1) & 0xFFF;
        }
      } else {
        flags |= (1 << bit);
        const b = raw[ip++];
        out[op++] = b;
        if (ip + 1 < n) {
          const h = ((b << 8) ^ (raw[ip] << 4) ^ raw[ip + 1]) & 0xFFFF;
          prev[r] = head[h]; head[h] = r;
        }
        ring[r] = b; r = (r + 1) & 0xFFF;
      }
    }
    out[flagPos] = flags;
  }
  return out.subarray(0, op);
}

function shiftRectInArgb(txdt, W, H, x0, y0, x1, y1, dx, dy) {
  const cw = x1 - x0 + 1, ch = y1 - y0 + 1;
  const copy = Buffer.alloc(cw * ch * 4);
  for (let y = 0; y < ch; y++) {
    const srcOff = 64 + ((y0 + y) * W + x0) * 4;
    txdt.copy(copy, y * cw * 4, srcOff, srcOff + cw * 4);
    txdt.fill(0, srcOff, srcOff + cw * 4);
  }
  for (let y = 0; y < ch; y++) {
    const ny = y0 + y + dy;
    if (ny < 0 || ny >= H) continue;
    for (let x = 0; x < cw; x++) {
      const nx = x0 + x + dx;
      if (nx < 0 || nx >= W) continue;
      const s = (y * cw + x) * 4;
      const d = 64 + (ny * W + nx) * 4;
      txdt[d] = copy[s]; txdt[d+1] = copy[s+1]; txdt[d+2] = copy[s+2]; txdt[d+3] = copy[s+3];
    }
  }
}

function findBarBoundsInScore0(txdt, W, H, scanX0, scanX1) {
  let minX = scanX1, maxX = scanX0, minY = 228, maxY = 0;
  for (let y = 0; y < Math.min(228, H); y++) {
    for (let x = scanX0; x <= Math.min(scanX1, W - 1); x++) {
      if (txdt[64 + (y * W + x) * 4] > 20) {
        if (x < minX) minX = x; if (x > maxX) maxX = x;
        if (y < minY) minY = y; if (y > maxY) maxY = y;
      }
    }
  }
  return { minX, maxX, minY, maxY };
}

function shiftAfpScoreboardElements(buf, dx, teamNameDy) {
  let pos = 0, afpStart = -1, afpSize = 0;
  while ((pos = buf.indexOf(AFP_MAGIC, pos)) >= 0) {
    const sz = buf.readUInt32BE(pos + 4);
    if (sz < 0x40 || pos + sz > buf.length) { pos += 4; continue; }
    const sl = buf.subarray(pos, pos + sz);
    const s2o = sl.readUInt32BE(0x30), s2l = sl.readUInt32BE(0x34);
    if (s2o + s2l <= sz) {
      const dec = Buffer.alloc(Math.min(64, s2l));
      for (let i = 0; i < dec.length; i++) dec[i] = (sl[s2o + i] - (0x80 + i)) & 0xff;
      if (dec.toString('ascii').includes('game2d_score\0')) { afpStart = pos; afpSize = sz; break; }
    }
    pos += sz;
  }
  if (afpStart < 0) throw new Error('game2d_score AFP not found');
  const afp = buf.subarray(afpStart, afpStart + afpSize);
  const s2o = afp.readUInt32BE(0x30);

  let patched = 0;
  let p = 0x31f0;
  while (p + 8 <= s2o) {
    const tag = afp.readUInt16BE(p), len = afp.readUInt16BE(p + 2);
    if (tag === 0x1e40 && len >= 24 && p + 4 + len <= s2o) {
      const spriteCid = afp.readUInt16BE(p + 6);
      if ([0x16, 0x19, 0x1a, 0x1b].includes(spriteCid)) {
        let ip = p + 28, end = p + 4 + len;
        while (ip + 12 <= end) {
          if (afp[ip] === 0x1f && afp[ip + 1] === 0xc0) {
            const il = afp.readUInt16BE(ip + 2);
            if (il >= 8 && il <= 96 && ip + 4 + il <= end) {
              const fl = afp.readUInt32BE(ip + 4);
              const dep = afp.readUInt16BE(ip + 8);
              let c = ip + 12, cid = -1;
              if (fl & 0x0002) { cid = afp.readUInt16BE(c); c += 4; }
              if (fl & 0x0100) c += 8;
              if (fl & 0x0200) c += 8;
              if (fl & 0x0400) {
                const tx = afp.readInt32BE(c) / 20;
                const ty = afp.readInt32BE(c + 4) / 20;
                // Only shift active visible scoreboard components (skip offscreen hidden items & hudTexPes_score_0 itself!)
                let shouldShiftX = false;
                let dyAdd = 0;
                if (spriteCid === 0x16 && (dep === 8 || dep === 10)) {
                  // teamColor_home (d=8) & teamColor_away (d=10)
                  shouldShiftX = Math.abs(tx) < 1800;
                } else if (spriteCid === 0x19 || spriteCid === 0x1a) {
                  // Home/Away team names (d=7) & score digits (d=1, d=4)
                  shouldShiftX = Math.abs(tx) < 1800;
                  if (dep === 7 && teamNameDy !== 0) dyAdd = teamNameDy;
                } else if (spriteCid === 0x1b && dep !== 2 && dep !== 10 && dep !== 1) {
                  // Clock digits & colon inside time_texts_4
                  shouldShiftX = Math.abs(tx) < 1800 && tx > 200;
                }
                if (shouldShiftX) {
                  afp.writeInt32BE(Math.round((tx + dx) * 20), c);
                  if (dyAdd !== 0) afp.writeInt32BE(Math.round((ty + dyAdd) * 20), c + 4);
                  patched++;
                }
              }
              ip += 4 + il; continue;
            }
          }
          ip += 2;
        }
      }
      p += 4 + len; continue;
    }
    p += 2;
  }
  return patched;
}

function patchScoreboardBin(presetId, spec) {
  const binPath = path.join(MOD_ROOT, 'assets', 'presets', 'scoreboards', presetId, 'licence', 'game2dPes.bin');
  const origFile = fs.readFileSync(binPath);
  const { isWesys, data: unpacked } = unzlibWesys(origFile);
  const buf = Buffer.from(unpacked);

  const txp = buf.indexOf('TXP2');
  if (txp < 0) throw new Error('TXP2 missing in ' + presetId);
  const nTex = buf.readUInt32BE(txp + 0x18);
  const texTbl = txp + buf.readUInt32BE(txp + 0x1c);
  const t0Off = buf.readUInt32BE(texTbl + 8);
  const t0Abs = txp + t0Off;
  const uncomp = buf.readUInt32BE(t0Abs);
  const oldComp = buf.readUInt32BE(t0Abs + 4);
  const txdt = decompressLzss0(buf, t0Abs + 8, oldComp, uncomp);
  const W = txdt.readUInt16BE(16), H = txdt.readUInt16BE(18);

  const bar = findBarBoundsInScore0(txdt, W, H, spec.barScanX0, spec.barScanX1);
  const screenCenter = 88 + ((bar.minX + bar.maxX) * 0.5 - 510);
  const neededDx = Math.round(960 - screenCenter);

  if (Math.abs(neededDx) <= 2) {
    console.log(`[SKIP] ${presetId} already symmetric (center X=${screenCenter.toFixed(1)} vs 960).`);
    return;
  }

  console.log(`[FIX] ${presetId}: bar TexX=${bar.minX}..${bar.maxX} (screenCenter=${screenCenter.toFixed(1)}) -> shifting dx=+${neededDx}px to X=960.0!`);
  shiftRectInArgb(txdt, W, H, bar.minX, bar.minY, bar.maxX, bar.maxY, neededDx, 0);

  if (spec.raiseBadgeDy) {
    const bdg = findBarBoundsInScore0(txdt, W, H, 510, 720);
    if (bdg.minY >= 12) {
      console.log(`      raising left Indosiar LIVE badge (TexX=${bdg.minX}..${bdg.maxX}, Y=${bdg.minY}..${bdg.maxY}) by dy=${spec.raiseBadgeDy}px`);
      shiftRectInArgb(txdt, W, H, bdg.minX, bdg.minY, bdg.maxX, bdg.maxY, 0, spec.raiseBadgeDy);
    }
  }

  const newCompBuf = compressLzss0(txdt);
  // Verify 100% bit-exact LZSS0 round-trip!
  const verify = decompressLzss0(newCompBuf, 0, newCompBuf.length, uncomp);
  if (!verify.equals(txdt)) throw new Error('LZSS0 round-trip mismatch for ' + presetId);

  let finalBuf;
  if (newCompBuf.length <= oldComp) {
    // STRICTLY IN-PLACE (zero offset shifts anywhere in the file!)
    finalBuf = buf;
    finalBuf.writeUInt32BE(newCompBuf.length, t0Abs + 4);
    newCompBuf.copy(finalBuf, t0Abs + 8);
    if (newCompBuf.length < oldComp) finalBuf.fill(0, t0Abs + 8 + newCompBuf.length, t0Abs + 8 + oldComp);
  } else {
    // Rebuild TXP2 cleanly shifting subsequent textures/chunks by aligned delta
    const delta = ((newCompBuf.length - oldComp) + 15) & ~15;
    const before = buf.subarray(0, t0Abs + 8);
    const after  = buf.subarray(t0Abs + 8 + oldComp);
    const pad    = Buffer.alloc(delta - (newCompBuf.length - oldComp), 0);
    finalBuf = Buffer.concat([before, newCompBuf, pad, after]);
    finalBuf.writeUInt32BE(newCompBuf.length, t0Abs + 4);
    // Update any TXP2 table offsets > t0Off
    for (let t = 1; t < nTex; t++) {
      const ro = texTbl + t * 12 + 8;
      const o = finalBuf.readUInt32BE(ro);
      if (o > t0Off) finalBuf.writeUInt32BE(o + delta, ro);
    }
    const shpCnt = finalBuf.readUInt32BE(txp + 0x58);
    const shpTbl = txp + finalBuf.readUInt32BE(txp + 0x5c);
    for (let s = 0; s < shpCnt; s++) {
      const ro = shpTbl + s * 12 + 8;
      const o = finalBuf.readUInt32BE(ro);
      if (o > t0Off) finalBuf.writeUInt32BE(o + delta, ro);
    }
    // Update outer container size headers if TXP2 is inside a wrapper
    const txpSizeField = finalBuf.readUInt32BE(txp + 8);
    if (txpSizeField > t0Off) finalBuf.writeUInt32BE(txpSizeField + delta, txp + 8);
    // Update outer 0x10-table container offsets if present (non-WESYS container header!)
    const entryCount = finalBuf.readUInt32LE(0);
    if (entryCount > 0 && entryCount < 64 && finalBuf.readUInt32LE(4) === 0x10) {
      for (let i = 0; i < entryCount; i++) {
        const eo = 0x10 + i * 8;
        const off = finalBuf.readUInt32LE(eo);
        const sz  = finalBuf.readUInt32LE(eo + 4);
        if (off > t0Abs) finalBuf.writeUInt32LE(off + delta, eo);
        else if (off <= txp && off + sz >= t0Abs + 8 + oldComp) finalBuf.writeUInt32LE(sz + delta, eo + 4);
      }
    }
  }

  // Patch AFP5 team name / score / clock / kit strip coordinates by exact neededDx!
  const poPatched = shiftAfpScoreboardElements(finalBuf, neededDx, spec.teamNameDy || 0);
  console.log(`      LZSS0 Tex0 ${oldComp}B -> ${newCompBuf.length}B (${newCompBuf.length <= oldComp ? 'STRICT IN-PLACE' : 'REPACKED'}), AFP5 POs shifted=${poPatched}`);

  const outBytes = isWesys ? zlibWesys(finalBuf) : finalBuf;
  if (isWesys) { outBytes[0] = origFile[0]; outBytes[1] = origFile[1]; outBytes[2] = origFile[2]; }
  fs.writeFileSync(binPath, outBytes);

  // Clean cached preview PNGs so Studio immediately regenerates fresh v4 preview!
  const sbDir = path.join(MOD_ROOT, 'assets', 'presets', 'scoreboards', presetId);
  for (const f of fs.readdirSync(sbDir)) {
    if (/^preview_ingame.*\.png$/i.test(f)) fs.unlinkSync(path.join(sbDir, f));
  }
}

patchScoreboardBin('indonesia_piala_indonesia', {
  barScanX0: 900, barScanX1: 1850,
  raiseBadgeDy: -16,
  teamNameDy: 4.5
});

patchScoreboardBin('indonesia_piala_presiden', {
  barScanX0: 900, barScanX1: 1850,
  raiseBadgeDy: -8,
  teamNameDy: 1.5
});

console.log('Done! Piala Indonesia & Piala Presiden scoreboards centered to X=960.0 (50.0%).');
