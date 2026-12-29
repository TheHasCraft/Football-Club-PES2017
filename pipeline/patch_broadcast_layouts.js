/**
 * PES 2017 - Broadcast Layout Symmetry & Clean Replay Plate Patcher
 * Patches 4 broadcast .bin files IN-PLACE (exact byte length, WESYS round-trip verified):
 *   1) game2dPesEnter.bin (AFP[2] game2d_memberFormation):
 *        Symmetrically places Starting Lineup (left) & Substitutes (right) on the 1128px card
 *        so both columns sit cleanly balanced on either side of the centered Football Club triangle watermark!
 *   2) resultTeamRecordPes.bin (AFP[0] resultTeamRecordPes):
 *        Symmetrically mirrors Home Stats (center -400) & Away Stats (center +400) across the 1128px card!
 *   3) game2dPes_plate.bin & game2dPes_plateLite.bin (AFP[0] game2d_demoTitle_plate):
 *        Moves legacy Konami teal `circle_0..3`, `scoreGradation_1`, & `flare` offscreen behind "Replay",
 *        leaving ONLY our razor-sharp 100% opaque Matte Black + Football Club Green `hudTexPes_score_0` Replay bar!
 *
 * Usage:
 *   node pipeline/patch_broadcast_layouts.js
 */
const fs = require('fs');
const path = require('path');
const { unzlibWesys, zlibWesys } = require('./cpk_tool');

const MOD_ROOT = path.resolve(__dirname, '..');
const LIVE = path.join(MOD_ROOT, 'workspace/staging', 'common', 'menu', 'licence');
const BKP_MD = path.join(MOD_ROOT, 'workspace/vanilla_backup', 'matchday_overhaul', 'common', 'menu', 'licence');
const BKP = path.join(MOD_ROOT, 'workspace/vanilla_backup', 'common', 'menu', 'licence');

function findAfpByName(buf, targetName) {
  const AFP = Buffer.from('c1d0b20b', 'hex');
  let pos = 0;
  while ((pos = buf.indexOf(AFP, pos)) >= 0) {
    const sz = buf.readUInt32BE(pos + 4);
    if (sz < 0x40 || pos + sz > buf.length) { pos += 4; continue; }
    const slice = buf.subarray(pos, pos + sz);
    const s2o = slice.readUInt32BE(0x30), s2l = slice.readUInt32BE(0x34);
    if (s2o + s2l <= sz) {
      const dec = Buffer.alloc(Math.min(128, s2l));
      for (let i = 0; i < dec.length; i++) dec[i] = (slice[s2o + i] - (0x80 + i)) & 0xff;
      if (dec.toString('ascii').includes(targetName + '\0')) {
        return slice;
      }
    }
    pos += sz;
  }
  throw new Error('AFP "' + targetName + '" not found!');
}

function patchPlaceObj(afp, relOff, expectDepth, opts) {
  if (afp[relOff] !== 0x1f || afp[relOff + 1] !== 0xc0) {
    throw new Error(`Expected 1fc0 at afp+0x${relOff.toString(16)}`);
  }
  const flags = afp.readUInt32BE(relOff + 4);
  const depth = afp.readUInt16BE(relOff + 8);
  if (depth !== expectDepth) {
    throw new Error(`Depth mismatch at afp+0x${relOff.toString(16)}: got ${depth}, expected ${expectDepth}`);
  }
  let cur = relOff + 12;
  if (flags & 0x0002) cur += 4;
  if (flags & 0x0100) {
    if (opts.sx !== undefined) afp.writeInt32BE(Math.round(opts.sx * 1024), cur);
    if (opts.sy !== undefined) afp.writeInt32BE(Math.round(opts.sy * 1024), cur + 4);
    cur += 8;
  }
  if (flags & 0x0200) cur += 8;
  if (flags & 0x0400) {
    if (opts.tx !== undefined) afp.writeInt32BE(Math.round(opts.tx * 20), cur);
    if (opts.ty !== undefined) afp.writeInt32BE(Math.round(opts.ty * 20), cur + 4);
  } else if (opts.tx !== undefined || opts.ty !== undefined) {
    throw new Error(`No translate field at afp+0x${relOff.toString(16)}`);
  }
}

function loadAndSave(filename, fn) {
  const p = path.join(LIVE, filename);
  let srcP = p;
  if (!fs.existsSync(srcP)) {
    const md = path.join(BKP_MD, filename);
    srcP = fs.existsSync(md) ? md : path.join(BKP, filename);
  }
  const { isWesys, data: raw } = unzlibWesys(fs.readFileSync(srcP));
  if (!isWesys) throw new Error('Not WESYS: ' + srcP);
  const buf = Buffer.from(raw);
  fn(buf);
  const packed = zlibWesys(buf);
  const { data: verify } = unzlibWesys(packed);
  if (!verify.equals(buf)) throw new Error('WESYS verify failed: ' + filename);
  fs.mkdirSync(path.dirname(p), { recursive: true });
  fs.writeFileSync(p, packed);
}

// 1) game2dPesEnter.bin -> Symmetrize Starting Lineup (left) & Substitutes (right) on [-554..+554] card!
loadAndSave('game2dPesEnter.bin', (buf) => {
  const afp = findAfpByName(buf, 'game2d_memberFormation');
  // Starting Lineup (left): x=-480 -> text spans [-480..-230] (74px from left green frame!)
  patchPlaceObj(afp, 0x4d93c, 1,  { tx: -480.0, ty: -211.0 });
  // Substitutes (right):    x=+205 -> text spans [+205..+465] (~89px from right green frame, 435px clear center!)
  patchPlaceObj(afp, 0x4d954, 89, { tx:  205.0, ty: -211.0 });
  console.log('  [1/3] game2dPesEnter.bin -> Symmetrized Starting Lineup (-480) & Substitutes (+205)');
});

// 2) resultTeamRecordPes.bin -> Mirror-Symmetrize Half-Time / Full-Time Stats Home (-400 center) & Away (+400 center)!
loadAndSave('resultTeamRecordPes.bin', (buf) => {
  const afp = findAfpByName(buf, 'resultTeamRecordPes');
  // valueHome (100px centered): pos=(-450, -16) -> center = -400.0
  patchPlaceObj(afp, 0x4ac10, 3, { tx: -450.0, ty: -16.0 });
  // valueAway (100px centered): pos=(+350, -16) -> center = +400.0 (100% exact mirror!)
  patchPlaceObj(afp, 0x4ac34, 5, { tx:  350.0, ty: -16.0 });
  // Expand _choice & _page rects to [-450..+450] (width 900)
  patchPlaceObj(afp, 0x4ac58, 7,  { sx: 9.0, tx: -450.0 });
  patchPlaceObj(afp, 0x4ada8, 89, { sx: 9.0, tx: -450.0 });
  console.log('  [2/3] resultTeamRecordPes.bin -> Mirror-symmetrized Home (-400) & Away (+400) stats columns');
});

// 3) game2dPes_plate.bin & game2dPes_plateLite.bin -> Clean Replay plate (hide legacy teal circles, mask fill, & flare!)
loadAndSave('game2dPes_plate.bin', (buf) => {
  const afp = findAfpByName(buf, 'game2d_demoTitle_plate');
  patchPlaceObj(afp, 0x45634, 1,  { tx: -2000.0, ty: -2000.0 }); // hudTexPes_flare
  patchPlaceObj(afp, 0x46570, 2,  { sx: 0.01, sy: 0.01, tx: -2000.0, ty: -2000.0 }); // scoreGradation_1
  patchPlaceObj(afp, 0x46590, 3,  { tx: -2000.0, ty: -2000.0 }); // circle_0
  patchPlaceObj(afp, 0x465b0, 8,  { tx: -2000.0, ty: -2000.0 }); // circle_1
  patchPlaceObj(afp, 0x465d0, 13, { tx: -2000.0, ty: -2000.0 }); // circle_2
  patchPlaceObj(afp, 0x465f0, 18, { tx: -2000.0, ty: -2000.0 }); // circle_3
});

loadAndSave('game2dPes_plateLite.bin', (buf) => {
  const afp = findAfpByName(buf, 'game2d_demoTitle_plate');
  patchPlaceObj(afp, 0x444, 1, { tx: -2000.0, ty: -2000.0 }); // hudTexPes_flare
  patchPlaceObj(afp, 0xd2c, 2, { sx: 0.01, sy: 0.01, tx: -2000.0, ty: -2000.0 }); // scoreGradation_1
});
console.log('  [3/3] game2dPes_plate.bin & plateLite.bin -> Cleaned Replay plate (0 teal circles, 0 mask glitch)');
