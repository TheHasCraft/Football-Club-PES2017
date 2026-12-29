/**
 * PES 2017 -> Football Club Ultimate Shield Player Card Layout Patcher
 * Patches workspace/staging/common/menu/system/cmnPlayer.bin IN-PLACE (exact byte length, zero offset shift, 100% idempotent)
 * to align all dynamic player card elements inside our sculpted 128x128 Football Club Shield Card:
 *
 *   - GE2D Shape[2] (`mask_start`, clip=11): Remapped from 100x100 square -> shield-interior trapezoid
 *     stage [(10,12) .. (118,12) .. (99,107) .. (29,107)] so player cutouts NEVER bleed outside angled shield borders!
 *   - AFP d=15 (`ovarAll`):      BIG BOLD OVR moved to TOP-LEFT of shield -> pos=(30.0, 32.5), scale=(1.080, 1.080)
 *   - AFP d=13 (`positionName`): CRISP POSITION moved directly UNDERNEATH OVR -> pos=(8.5, 53.0) (below metallic divider)
 *   - AFP d=3  (`rarity`):       Angular Metallic Tier Crest centered cleanly under POS -> pos=(4.0, 62.0)
 *   - AFP d=7  (`playerImage`):  Player cutout portrait framed cleanly inside shield -> pos=(28.0, 10.0), scale=(1.150, 1.150)
 *
 * Usage:
 *   node pipeline/patch_fc_player_card.js
 */
const fs = require('fs');
const path = require('path');
const { unzlibWesys, zlibWesys } = require('./cpk_tool');

const MOD_ROOT = path.resolve(__dirname, '..');
const LIVE_BIN = path.join(MOD_ROOT, 'workspace/staging', 'common', 'menu', 'system', 'cmnPlayer.bin');
const BKP_BIN  = path.join(MOD_ROOT, 'workspace/vanilla_backup', 'common', 'menu', 'system', 'cmnPlayer.bin');

if (!fs.existsSync(LIVE_BIN)) {
  throw new Error('Missing compiled live cmnPlayer.bin: ' + LIVE_BIN);
}

const origLive = fs.readFileSync(LIVE_BIN);
const { isWesys, data: raw } = unzlibWesys(origLive);
if (!isWesys) throw new Error('cmnPlayer.bin is not WESYS');
const buf = Buffer.from(raw);

// Preserve original 3-byte WESYS prefix from backup if available
let wesysPrefix = [origLive[0], origLive[1], origLive[2]];
if (fs.existsSync(BKP_BIN)) {
  const bkp = fs.readFileSync(BKP_BIN);
  if (bkp.length >= 8 && bkp.subarray(3, 8).toString('ascii') === 'WESYS') {
    wesysPrefix = [bkp[0], bkp[1], bkp[2]];
  }
}

const txp = buf.indexOf('TXP2');
if (txp < 0) throw new Error('TXP2 not found in cmnPlayer.bin');

// =========================================================================
// 1) REMAP GE2D Shape[2] (`cmnPlayer_shape6`, used by mask_start clip=11 at scale=1.28)
//    Exact inner window of our 3D Ornate Gold Shield Card (x=25..103, y=13..105):
//      v[2] (top-left)     -> stage ( 25.0,  13.0)
//      v[0] (top-right)    -> stage (103.0,  13.0)
//      v[1] (bottom-right) -> stage (102.0, 105.0)
//      v[3] (bottom-left)  -> stage ( 26.0, 105.0)
// =========================================================================
const shpCnt = buf.readUInt32BE(txp + 0x58);
const shpTbl = txp + buf.readUInt32BE(txp + 0x5c);
if (shpCnt < 3) throw new Error('Expected >= 3 GE2D shapes in cmnPlayer.bin, found ' + shpCnt);

const shape2Rec = shpTbl + 2 * 12;
const shape2 = txp + buf.readUInt32BE(shape2Rec + 8);
if (buf.subarray(shape2, shape2 + 4).toString('ascii') !== 'GE2D') {
  throw new Error('Shape[2] is not GE2D!');
}
const vCnt = buf.readUInt16BE(shape2 + 20);
const vOff = buf.readUInt32BE(shape2 + 32);
if (vCnt !== 4) throw new Error('Expected vCnt=4 for cmnPlayer Shape[2], got ' + vCnt);

const maskVerts = [
  [103.0 / 1.28,  13.0 / 1.28], // v[0]: top-right inside inner gold rail
  [102.0 / 1.28, 105.0 / 1.28], // v[1]: bottom-right above bottom hex crest
  [ 25.0 / 1.28,  13.0 / 1.28], // v[2]: top-left inside inner gold rail
  [ 26.0 / 1.28, 105.0 / 1.28], // v[3]: bottom-left above bottom hex crest
];
for (let i = 0; i < 4; i++) {
  buf.writeFloatBE(maskVerts[i][0], shape2 + vOff + i * 8);
  buf.writeFloatBE(maskVerts[i][1], shape2 + vOff + i * 8 + 4);
}

// =========================================================================
// 2) REPOSITION AFP PlaceObjects INSIDE `cmnPlayer_fla.main_1`
// =========================================================================
const AFP_MAGIC = Buffer.from('c1d0b20b', 'hex');
const afpStart = buf.indexOf(AFP_MAGIC);
if (afpStart < 0) throw new Error('AFP not found in cmnPlayer.bin');
const afpSize = buf.readUInt32BE(afpStart + 4);
if (afpSize < 0x40 || afpStart + afpSize > buf.length) throw new Error('Invalid AFP size in cmnPlayer.bin');
const afp = buf.subarray(afpStart, afpStart + afpSize);

function patchPlaceObj(off, expectedDepth, expectedCid, opts) {
  if (afp[off] !== 0x1f || afp[off + 1] !== 0xc0) {
    throw new Error(`Expected PlaceObject tag 1fc0 at afp+0x${off.toString(16)}`);
  }
  const flags = afp.readUInt32BE(off + 4);
  const depth = afp.readUInt16BE(off + 8);
  const cid = afp.readUInt16BE(off + 12);
  if (depth !== expectedDepth || cid !== expectedCid) {
    throw new Error(`Unexpected PlaceObj at 0x${off.toString(16)}: depth=${depth}(exp ${expectedDepth}), cid=0x${cid.toString(16)}(exp 0x${expectedCid.toString(16)})`);
  }
  let p = off + 16;
  if (flags & 0x0040) p += 4; // clipDepth
  if (flags & 0x0100) {
    if (opts.sx !== undefined) afp.writeInt32BE(Math.round(opts.sx * 1024), p);
    if (opts.sy !== undefined) afp.writeInt32BE(Math.round(opts.sy * 1024), p + 4);
    p += 8;
  }
  if (flags & 0x0400) {
    if (opts.tx !== undefined) afp.writeInt32BE(Math.round(opts.tx * 20), p);
    if (opts.ty !== undefined) afp.writeInt32BE(Math.round(opts.ty * 20), p + 4);
    p += 8;
  }
}

// d=3  (rarity):       Sleek Metallic Tier Crest centered at (40.0, 84.0) cleanly inside left inner gold rail
patchPlaceObj(0x1b48, 3,  0x13, { tx: 13.0, ty: 57.0 });
// d=7  (playerImage):  Cutout portrait framed cleanly inside gleaming 3D Gold inner window
patchPlaceObj(0x1b7c, 7,  0x05, { sx: 1.020, sy: 1.020, tx: 32.0, ty: 12.0 });
// d=13 (positionName): Crisp POS code centered directly UNDERNEATH OVR & gold divider inside inner gold rail
patchPlaceObj(0x1bb4, 13, 0x02, { tx: 16.5, ty: 49.5 });
// d=15 (ovarAll):      BIG BOLD OVR at TOP-LEFT inside inner gold rail above gold divider
patchPlaceObj(0x1bd0, 15, 0x14, { sx: 0.940, sy: 0.940, tx: 40.0, ty: 31.0 });

// =========================================================================
// 3) PACK & ROUND-TRIP VERIFY WESYS (preserving original 3-byte WESYS prefix)
// =========================================================================
const packed = zlibWesys(buf);
packed[0] = wesysPrefix[0];
packed[1] = wesysPrefix[1];
packed[2] = wesysPrefix[2];

const { data: verify } = unzlibWesys(packed);
if (!verify.equals(buf)) throw new Error('WESYS round-trip verification failed for cmnPlayer.bin!');
fs.writeFileSync(LIVE_BIN, packed);

console.log(
  'Patched Football Club Ultimate Shield Card -> cmnPlayer.bin ' +
  '(GE2D trapezoid mask + TOP-LEFT OVR/POS + Tier Crest + Framed Portrait; ' +
  packed.length + 'B WESYS, exact raw ' + buf.length + 'B)!'
);
