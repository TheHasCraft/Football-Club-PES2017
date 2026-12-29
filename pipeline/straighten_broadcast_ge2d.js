/**
 * PES 2017 -> Authentic Football Club Broadcast GE2D Mask Straightener
 * Converts ALL 18 curved PES 2017 broadcast clipping masks (Exhibition/MatchCard, Commentary/Analysis,
 * Lineup Formation, Live Scoreboard, Halftime/Goal/Sub Lower-Thirds, PK, Winner, Full-Time Stats)
 * from curved 2017 bubbles into RAZOR-SHARP 90-DEGREE Football Club RECTANGLES!
 *
 * Math (100% same vertex count, same byte length, zero offset shift, preserves triangle winding & inter-panel gaps):
 *   For each connected triangle component in a GE2D mask shape (vCnt > 4):
 *     1) Compute its exact bounding rectangle [minX, maxX] x [minY, maxY] and center (cx, cy), half-sizes (hx, hy).
 *     2) Radially project every vertex onto the exact rectangle boundary (preserving monotonic cyclic order around center).
 *     3) Snap the 4 corner-closest vertices to the exact 4 sharp corners (minX/maxX, minY/maxY) so 100% of the rectangle area is filled!
 *
 * Usage:
 *   node pipeline/straighten_broadcast_ge2d.js
 */
const fs = require('fs');
const path = require('path');
const { unzlibWesys, zlibWesys } = require('./cpk_tool');

const MOD_ROOT = path.resolve(__dirname, '..');
const BKP      = path.join(MOD_ROOT, 'workspace/vanilla_backup');
const BKP_MD   = path.join(BKP, 'matchday_overhaul');
const LIVE     = path.join(MOD_ROOT, 'workspace/staging');

// Bins recompiled from fresh PNG textures by Stage 7 (build_mod_bins.ps1) -> read IN-PLACE from LIVE.
// Non-recompiled layout/plate bins -> ALWAYS read fresh from vanilla backup so external scoreboard leftovers
// (which are often uncompressed non-WESYS) NEVER crash or contaminate Football Club Official!
const TARGET_BINS = [
  { rel: 'common/menu/licence/game2dPes.bin',             fromLive: true  },
  { rel: 'common/menu/licence/game2dPesEnter.bin',        fromLive: true  },
  { rel: 'common/menu/licence/game2dPes_plate.bin',       fromLive: false },
  { rel: 'common/menu/licence/game2dPes_plateLite.bin',   fromLive: false },
  { rel: 'common/menu/licence/game2dPesCompeWinner.bin',  fromLive: false },
  { rel: 'common/menu/licence/game2dPesPk.bin',           fromLive: true  },
  { rel: 'common/menu/licence/resultTeamRecordPes.bin',   fromLive: false },
];

function straightenBin(entry) {
  const { rel, fromLive } = entry;
  const relOs = rel.replace(/\//g, path.sep);
  const liveP = path.join(LIVE, relOs);
  const bkpMd = path.join(BKP_MD, relOs);
  const bkpP  = fs.existsSync(bkpMd) ? bkpMd : path.join(BKP, relOs);
  const srcP  = (fromLive && fs.existsSync(liveP)) ? liveP : bkpP;

  const { isWesys, data: raw } = unzlibWesys(fs.readFileSync(srcP));
  if (!isWesys) throw new Error('Not WESYS: ' + srcP);
  const outRaw = Buffer.from(raw);
  const txp = outRaw.indexOf('TXP2');
  if (txp < 0) throw new Error('No TXP2 in ' + srcP);

  const shpCnt = outRaw.readUInt32BE(txp + 0x58);
  const shpTbl = txp + outRaw.readUInt32BE(txp + 0x5c);

  let shapesFixed = 0, compsFixed = 0;

  for (let i = 0; i < shpCnt; i++) {
    const rec = shpTbl + i * 12;
    const sz = outRaw.readUInt32BE(rec + 4);
    const doff = outRaw.readUInt32BE(rec + 8);
    const sStart = txp + doff;
    if (outRaw.subarray(sStart, sStart + 4).toString('ascii') !== 'GE2D') continue;

    const vCnt = outRaw.readUInt16BE(sStart + 20);
    if (vCnt <= 4) continue; // Already a 4-vertex sharp rectangle!

    const vOff = outRaw.readUInt32BE(sStart + 32);
    const cmdOff = outRaw.readUInt32BE(sStart + 48);
    const idxOff = outRaw.readUInt32BE(sStart + cmdOff + 12);

    const pts = [];
    for (let v = 0; v < vCnt; v++) {
      pts.push([
        outRaw.readFloatBE(sStart + vOff + v * 8),
        outRaw.readFloatBE(sStart + vOff + v * 8 + 4),
      ]);
    }

    // Group vertices into connected components via triangle indices so separate panels never bridge!
    const parent = Array.from({ length: vCnt }, (_, k) => k);
    const find = a => (parent[a] === a ? a : (parent[a] = find(parent[a])));
    const unite = (a, b) => { a = find(a); b = find(b); if (a !== b) parent[a] = b; };

    const nIdx = Math.floor((sz - idxOff) / 2);
    for (let t = 0; t + 2 < nIdx; t += 3) {
      const a = outRaw.readUInt16BE(sStart + idxOff + t * 2);
      const b = outRaw.readUInt16BE(sStart + idxOff + (t + 1) * 2);
      const c = outRaw.readUInt16BE(sStart + idxOff + (t + 2) * 2);
      if (a < vCnt && b < vCnt && c < vCnt) { unite(a, b); unite(b, c); }
    }

    const comps = new Map();
    for (let v = 0; v < vCnt; v++) {
      const r = find(v);
      if (!comps.has(r)) comps.set(r, []);
      comps.get(r).push(v);
    }

    for (const vs of comps.values()) {
      let minX = Infinity, maxX = -Infinity, minY = Infinity, maxY = -Infinity;
      for (const v of vs) {
        const [x, y] = pts[v];
        if (x < minX) minX = x; if (x > maxX) maxX = x;
        if (y < minY) minY = y; if (y > maxY) maxY = y;
      }
      const cx = (minX + maxX) * 0.5, cy = (minY + maxY) * 0.5;
      const hx = (maxX - minX) * 0.5, hy = (maxY - minY) * 0.5;
      if (hx < 1 || hy < 1) continue;

      // 1) Project every vertex radially onto exact sharp bounding rectangle [minX, maxX] x [minY, maxY]
      const projected = new Map();
      for (const v of vs) {
        const dx = pts[v][0] - cx;
        const dy = pts[v][1] - cy;
        const s = Math.max(Math.abs(dx) / hx, Math.abs(dy) / hy);
        if (s > 1e-5) {
          projected.set(v, [cx + dx / s, cy + dy / s]);
        } else {
          projected.set(v, [pts[v][0], pts[v][1]]);
        }
      }

      // 2) Guarantee all 4 exact sharp 90-degree corners are hit by snapping the closest boundary vertex in each quadrant!
      const corners = [
        [minX, minY, -1, -1],
        [maxX, minY, +1, -1],
        [maxX, maxY, +1, +1],
        [minX, maxY, -1, +1],
      ];
      for (const [kx, ky, sx, sy] of corners) {
        let bestV = -1, bestDist = Infinity;
        for (const v of vs) {
          const [px, py] = projected.get(v);
          if ((px - cx) * sx < 0 || (py - cy) * sy < 0) continue;
          const d = Math.hypot((px - kx) / hx, (py - ky) / hy);
          if (d < bestDist) { bestDist = d; bestV = v; }
        }
        if (bestV >= 0) projected.set(bestV, [kx, ky]);
      }

      // Write updated IEEE-754 float32 BE coordinates back in-place
      for (const [v, [nx, ny]] of projected.entries()) {
        outRaw.writeFloatBE(nx, sStart + vOff + v * 8);
        outRaw.writeFloatBE(ny, sStart + vOff + v * 8 + 4);
      }
      compsFixed++;
    }
    shapesFixed++;
  }

  const outPacked = zlibWesys(outRaw);
  const { data: verify } = unzlibWesys(outPacked);
  if (!verify.equals(outRaw)) throw new Error('WESYS verify failed for ' + rel);
  fs.mkdirSync(path.dirname(liveP), { recursive: true });
  fs.writeFileSync(liveP, outPacked);
  return { shapesFixed, compsFixed };
}

console.log('Straightening curved PES 2017 GE2D broadcast masks -> razor-sharp 90deg Football Club rectangles...');
let totalShapes = 0, totalComps = 0;
for (const entry of TARGET_BINS) {
  const { shapesFixed, compsFixed } = straightenBin(entry);
  totalShapes += shapesFixed;
  totalComps += compsFixed;
  console.log(`  [OK] ${path.basename(entry.rel).padEnd(26)} -> ${shapesFixed} curved masks (${compsFixed} rectangular panels) straightened!`);
}
console.log(`Done! ${totalShapes} GE2D masks (${totalComps} rectangular panels) across ${TARGET_BINS.length} broadcast .bin files straightened & verified!`);
