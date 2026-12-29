/**
 * PES 2017 - Football Club Global GE2D Vector Color Patcher
 * Patches hardcoded Konami/white/blue GE2D RGBA vector fills across PES 2017 UI bins:
 *   1. common/menu/general/topModeSelectDMM.bin (Main Menu navigation tabs; patches IN-PLACE to preserve DXT5 Football Club badges!):
 *        - topModeSelectDMM_shape20 (Active tab):   0xffffffb2 -> 0x16ff6ee6 (Football Club Volt Green #16FF6E @ 90%)
 *        - topModeSelectDMM_shape21 (Inactive tab): 0xffffff33 -> 0xd4dfeab0 (Brushed Silver #D4DFEA @ 69%)
 *   2. common/menu/system/cmnPartsComposite.bin (Dialog popup overlay):
 *        - cmnDialog_shape31:                       0x233c507f -> 0x12192299 (Deep Football Club Obsidian #121922 @ 60%)
 *   3. common/menu/system/settingList.bin (Settings list panel):
 *        - settingList_shape27:                     0x233c507f -> 0x12192299 (Deep Football Club Obsidian #121922 @ 60%)
 *   4. common/menu/system/cmnPlate.bin (ChoiceEx highlight vector fill; patches IN-PLACE to preserve compiled Football Club texture!):
 *        - cmnPlateChoiceEx_shape20:                0x1e6fe000 -> 0x16ff6e00 (Football Club Volt Green #16FF6E @ 0%)
 *   5. common/menu/licence/game2dPes.bin (In-Match Scoreboard vector base; patches IN-PLACE to preserve compiled Football Club scoreboard!):
 *        - game2d_score_shape35:                    0x0d394400 -> 0x10161e00 (Deep Football Club Obsidian #10161E @ 0%)
 *   6. common/menu/general/modeMainMenuMl.bin (Master League Main Menu slate-blue vector panels):
 *        - modeMainMenuMl_shape30:                  0x344a5fff -> 0x121922ff (Deep Football Club Obsidian #121922)
 *        - modeMainMenuMl_shape44:                  0x46546fff -> 0x18222eff (Football Club Slate Obsidian #18222E)
 *   7. Additional Konami bright-blue GE2D UI highlight boxes (patched IN-PLACE to preserve FontColor patches!):
 *        - common/menu/system/cmnDialogListHeader.bin :: cmnDialogListHeader_shape12 (0x0000ff7f -> 0x16ff6e40)
 *        - common/menu/mode/squadEdit.bin             :: squadEdit_main_shape63 & outside_shape28 (0x00aaffff -> 0x16ff6eff)
 *        - common/menu/mode/trainingMainMenu.bin      :: trainingMainMenu_Tiles_shape27 (0x00aaffff -> 0x16ff6eff)
 *        - common/menu/general/matchList.bin          :: matchList_shape16 (0x1359cbff -> 0x16ff6eff)
 *        - common/menu/mode/avatarEdit.bin            :: avatarEdit_shape3 (0x0099cc64 -> 0x16ff6e64)
 *        - common/menu/mode/playerGetEffect.bin       :: playerGetEffect_shape73 (0x233c507f -> 0x12192299)
 *
 * Usage:
 *   node pipeline/patch_dmm_tabs.js
 */
const fs = require('fs');
const path = require('path');
const { unzlibWesys, zlibWesys } = require('./cpk_tool');

const GE2D_COLOR_PREFIX = Buffer.from('0409ffff', 'hex');

function readVanillaShapeColor(bkpBinPath, shapeName) {
  if (!bkpBinPath || !fs.existsSync(bkpBinPath)) return null;
  try {
    const { isWesys, data: raw } = unzlibWesys(fs.readFileSync(bkpBinPath));
    if (!isWesys) return null;
    const txpOff = raw.indexOf('TXP2');
    if (txpOff < 0) return null;
    const shapeCount  = raw.readUInt32BE(txpOff + 0x58);
    const shapeTblOff = txpOff + raw.readUInt32BE(txpOff + 0x5c);
    for (let i = 0; i < shapeCount; i++) {
      const rec = shapeTblOff + i * 12;
      const nameOff = raw.readUInt32BE(rec);
      const size    = raw.readUInt32BE(rec + 4);
      const dataOff = raw.readUInt32BE(rec + 8);
      let e = txpOff + nameOff;
      while (e < raw.length && raw[e] !== 0) e++;
      const name = raw.subarray(txpOff + nameOff, e).toString('ascii');
      if (name !== shapeName) continue;
      const sStart = txpOff + dataOff;
      const sBuf = raw.subarray(sStart, sStart + size);
      if (sBuf.subarray(0, 4).toString('ascii') !== 'GE2D') return null;
      const mPos = sBuf.indexOf(GE2D_COLOR_PREFIX);
      if (mPos < 0 || mPos + 12 > sBuf.length || sBuf[mPos + 6] !== 0 || sBuf[mPos + 7] !== 0) return null;
      return raw.subarray(sStart + mPos + 8, sStart + mPos + 12).toString('hex');
    }
  } catch {}
  return null;
}

function patchGe2dShapes(srcBinPath, outBinPath, shapeTargets, allowAlreadyPatched = false, opts = {}) {
  const packed = fs.readFileSync(srcBinPath);
  let isWesys = false, raw = packed;
  try {
    ({ isWesys, data: raw } = unzlibWesys(packed));
  } catch {
    isWesys = false;
  }
  if (!isWesys) {
    if (opts.optionalIfExternal) {
      console.log(`  [SKIP] ${path.basename(outBinPath)} (non-WESYS preset broadcast eksternal aktif)`);
      return { patched: 0, skipped: true, outBytes: packed.length };
    }
    throw new Error('Bukan file WESYS: ' + srcBinPath);
  }

  const outRaw = Buffer.from(raw);
  const txpOff = outRaw.indexOf('TXP2');
  if (txpOff < 0) {
    if (opts.optionalIfExternal) {
      console.log(`  [SKIP] ${path.basename(outBinPath)} (TXP2 tidak ditemukan — preset broadcast eksternal aktif)`);
      return { patched: 0, skipped: true, outBytes: packed.length };
    }
    throw new Error('TXP2 header tidak ditemukan di ' + srcBinPath);
  }

  const shapeCount  = outRaw.readUInt32BE(txpOff + 0x58);
  const shapeTblOff = txpOff + outRaw.readUInt32BE(txpOff + 0x5c);

  const expectedCount = Object.keys(shapeTargets).length;
  let patched = 0;
  let modified = false;

  for (let i = 0; i < shapeCount; i++) {
    const rec = shapeTblOff + i * 12;
    const nameOff = outRaw.readUInt32BE(rec);
    const size    = outRaw.readUInt32BE(rec + 4);
    const dataOff = outRaw.readUInt32BE(rec + 8);
    let e = txpOff + nameOff;
    while (e < outRaw.length && outRaw[e] !== 0) e++;
    const name = outRaw.subarray(txpOff + nameOff, e).toString('ascii');

    const spec = shapeTargets[name];
    if (!spec) continue;

    const sStart = txpOff + dataOff;
    const sBuf = outRaw.subarray(sStart, sStart + size);
    if (sBuf.subarray(0, 4).toString('ascii') !== 'GE2D') {
      if (opts.optionalIfExternal) {
        console.log(`  [SKIP] ${path.basename(outBinPath)} :: ${name} (bukan GE2D — preset eksternal aktif)`);
        return { patched: 0, skipped: true, outBytes: packed.length };
      }
      throw new Error('Shape bukan GE2D: ' + name);
    }
    const mPos = sBuf.indexOf(GE2D_COLOR_PREFIX);
    if (mPos < 0 || mPos + 12 > sBuf.length || sBuf[mPos + 6] !== 0 || sBuf[mPos + 7] !== 0) {
      if (opts.optionalIfExternal) {
        console.log(`  [SKIP] ${path.basename(outBinPath)} :: ${name} (marker warna GE2D berbeda — preset eksternal aktif)`);
        return { patched: 0, skipped: true, outBytes: packed.length };
      }
      throw new Error('Marker warna GE2D tidak ditemukan pada ' + name);
    }

    const colorOff = sStart + mPos + 8;
    const gotHex = outRaw.subarray(colorOff, colorOff + 4).toString('hex');
    if (gotHex === spec.replacementHex && allowAlreadyPatched) {
      console.log(`  [OK] ${path.basename(outBinPath)} :: ${name} sudah dipatch (0x${gotHex})`);
      patched++;
      continue;
    }

    let canPatch = (gotHex === spec.expectedHex);
    let isThemeSwitch = false;
    if (!canPatch && allowAlreadyPatched && spec.themeDynamic) {
      // Allow seamless re-patching across theme switches (FC_Green <-> FC_Cyan <-> FC_Gold <-> FC_Custom)
      // as long as the alpha byte matches AND (if vanilla backup exists) vanilla backup matches expectedHex!
      const sameAlpha = gotHex.slice(6, 8) === spec.replacementHex.slice(6, 8);
      const bkpColor = readVanillaShapeColor(opts.bkpBinPath, name);
      if (sameAlpha && (bkpColor === null || bkpColor === spec.expectedHex)) {
        canPatch = true;
        isThemeSwitch = true;
      }
    }

    if (!canPatch) {
      if (opts.optionalIfExternal) {
        console.log(`  [SKIP] ${path.basename(outBinPath)} :: ${name} (preset eksternal aktif: 0x${gotHex})`);
        return { patched: 0, skipped: true, outBytes: packed.length };
      }
      throw new Error(`Warna ${name} di ${path.basename(srcBinPath)} tidak cocok: got ${gotHex}, expected ${spec.expectedHex}`);
    }

    Buffer.from(spec.replacementHex, 'hex').copy(outRaw, colorOff);
    const suffix = isThemeSwitch ? ' (theme switch)' : '';
    console.log(`  Patched ${path.basename(outBinPath)} :: ${name} @${colorOff}: 0x${gotHex} -> 0x${spec.replacementHex}${suffix}`);
    patched++;
    modified = true;
  }

  if (patched !== expectedCount) {
    if (opts.optionalIfExternal && patched === 0) {
      console.log(`  [SKIP] ${path.basename(outBinPath)} (preset broadcast eksternal aktif)`);
      return { patched: 0, skipped: true, outBytes: packed.length };
    }
    throw new Error(`Gagal menemukan semua target shape di ${path.basename(srcBinPath)} (patched=${patched}/${expectedCount})`);
  }

  if (!modified && path.resolve(srcBinPath) === path.resolve(outBinPath)) {
    return { patched, outBytes: packed.length };
  }

  // Re-pack into WESYS zlib & round-trip verify!
  const outPacked = zlibWesys(outRaw);
  const { data: verifyRaw } = unzlibWesys(outPacked);
  if (!verifyRaw.equals(outRaw)) throw new Error('Round-trip WESYS verification failed for ' + outBinPath);

  fs.mkdirSync(path.dirname(outBinPath), { recursive: true });
  fs.writeFileSync(outBinPath, outPacked);
  return { patched, outBytes: outPacked.length };
}

module.exports = { patchGe2dShapes };

if (require.main === module) {
  const MOD_ROOT = path.resolve(__dirname, '..');
  const BKP  = path.join(MOD_ROOT, 'workspace/vanilla_backup');
  const LIVE = path.join(MOD_ROOT, 'workspace/staging');

  let accentVoltHex = '16ff6e';
  try {
    const cfg = JSON.parse(fs.readFileSync(path.join(MOD_ROOT, 'assets', 'theme_config.json'), 'utf8'));
    const pName = process.env.PES2017_THEME_PRESET || cfg.preset;
    const cols = { ...cfg.colors, ...(pName && cfg.presets && cfg.presets[pName] ? cfg.presets[pName] : {}) };
    if (cols.accentVolt) {
      const cleaned = cols.accentVolt.replace('#', '').trim().toLowerCase();
      if (/^[0-9a-f]{6}$/.test(cleaned)) accentVoltHex = cleaned;
    }
  } catch {}

  const inPlace = (...segs) => {
    const liveP = path.join(LIVE, ...segs);
    return fs.existsSync(liveP) ? liveP : path.join(BKP, ...segs);
  };
  const bkpOf = (...segs) => path.join(BKP, ...segs);

  const jobs = [
    {
      // Patch compiled topModeSelectDMM.bin IN-PLACE so its Football Club DXT5 corner ribbons & badges are preserved!
      src: inPlace('common', 'menu', 'general', 'topModeSelectDMM.bin'),
      bkp: bkpOf('common', 'menu', 'general', 'topModeSelectDMM.bin'),
      out: path.join(LIVE, 'common', 'menu', 'general', 'topModeSelectDMM.bin'),
      allowAlready: true,
      targets: {
        'topModeSelectDMM_shape20': { expectedHex: 'ffffffb2', replacementHex: accentVoltHex + 'e6', themeDynamic: true },
        'topModeSelectDMM_shape21': { expectedHex: 'ffffff33', replacementHex: 'd4dfeab0' }
      }
    },
    {
      src: inPlace('common', 'menu', 'system', 'cmnPartsComposite.bin'),
      bkp: bkpOf('common', 'menu', 'system', 'cmnPartsComposite.bin'),
      out: path.join(LIVE, 'common', 'menu', 'system', 'cmnPartsComposite.bin'),
      allowAlready: true,
      targets: {
        'cmnDialog_shape31': { expectedHex: '233c507f', replacementHex: '12192299' }
      }
    },
    {
      src: inPlace('common', 'menu', 'system', 'settingList.bin'),
      bkp: bkpOf('common', 'menu', 'system', 'settingList.bin'),
      out: path.join(LIVE, 'common', 'menu', 'system', 'settingList.bin'),
      allowAlready: true,
      targets: {
        'settingList_shape27': { expectedHex: '233c507f', replacementHex: '12192299' }
      }
    },
    {
      // Patch compiled cmnPlate.bin IN-PLACE so its Football Club texture is preserved!
      src: inPlace('common', 'menu', 'system', 'cmnPlate.bin'),
      bkp: bkpOf('common', 'menu', 'system', 'cmnPlate.bin'),
      out: path.join(LIVE, 'common', 'menu', 'system', 'cmnPlate.bin'),
      allowAlready: true,
      targets: {
        'cmnPlateChoiceEx_shape20': { expectedHex: '1e6fe000', replacementHex: accentVoltHex + '00', themeDynamic: true }
      }
    },
    {
      // Patch compiled game2dPes.bin IN-PLACE so its Football Club Scoreboard texture is preserved!
      src: inPlace('common', 'menu', 'licence', 'game2dPes.bin'),
      bkp: bkpOf('common', 'menu', 'licence', 'game2dPes.bin'),
      out: path.join(LIVE, 'common', 'menu', 'licence', 'game2dPes.bin'),
      allowAlready: true,
      optionalIfExternal: true,
      targets: {
        'game2d_score_shape35': { expectedHex: '0d394400', replacementHex: '10161e00' }
      }
    },
    {
      src: inPlace('common', 'menu', 'general', 'modeMainMenuMl.bin'),
      bkp: bkpOf('common', 'menu', 'general', 'modeMainMenuMl.bin'),
      out: path.join(LIVE, 'common', 'menu', 'general', 'modeMainMenuMl.bin'),
      allowAlready: true,
      targets: {
        'modeMainMenuMl_shape30': { expectedHex: '344a5fff', replacementHex: '121922ff' },
        'modeMainMenuMl_shape44': { expectedHex: '46546fff', replacementHex: '18222eff' }
      }
    },
    {
      src: inPlace('common', 'menu', 'system', 'cmnDialogListHeader.bin'),
      bkp: bkpOf('common', 'menu', 'system', 'cmnDialogListHeader.bin'),
      out: path.join(LIVE, 'common', 'menu', 'system', 'cmnDialogListHeader.bin'),
      allowAlready: true,
      targets: {
        'cmnDialogListHeader_shape12': { expectedHex: '0000ff7f', replacementHex: accentVoltHex + '40', themeDynamic: true }
      }
    },
    {
      src: inPlace('common', 'menu', 'mode', 'squadEdit.bin'),
      bkp: bkpOf('common', 'menu', 'mode', 'squadEdit.bin'),
      out: path.join(LIVE, 'common', 'menu', 'mode', 'squadEdit.bin'),
      allowAlready: true,
      targets: {
        'squadEdit_main_shape63':    { expectedHex: '00aaffff', replacementHex: accentVoltHex + 'ff', themeDynamic: true },
        'squadEdit_outside_shape28': { expectedHex: '00aaffff', replacementHex: accentVoltHex + 'ff', themeDynamic: true }
      }
    },
    {
      src: inPlace('common', 'menu', 'mode', 'trainingMainMenu.bin'),
      bkp: bkpOf('common', 'menu', 'mode', 'trainingMainMenu.bin'),
      out: path.join(LIVE, 'common', 'menu', 'mode', 'trainingMainMenu.bin'),
      allowAlready: true,
      targets: {
        'trainingMainMenu_Tiles_shape27': { expectedHex: '00aaffff', replacementHex: accentVoltHex + 'ff', themeDynamic: true }
      }
    },
    {
      src: inPlace('common', 'menu', 'general', 'matchList.bin'),
      bkp: bkpOf('common', 'menu', 'general', 'matchList.bin'),
      out: path.join(LIVE, 'common', 'menu', 'general', 'matchList.bin'),
      allowAlready: true,
      targets: {
        'matchList_shape16': { expectedHex: '1359cbff', replacementHex: accentVoltHex + 'ff', themeDynamic: true }
      }
    },
    {
      src: inPlace('common', 'menu', 'mode', 'avatarEdit.bin'),
      bkp: bkpOf('common', 'menu', 'mode', 'avatarEdit.bin'),
      out: path.join(LIVE, 'common', 'menu', 'mode', 'avatarEdit.bin'),
      allowAlready: true,
      targets: {
        'avatarEdit_shape3': { expectedHex: '0099cc64', replacementHex: accentVoltHex + '64', themeDynamic: true }
      }
    },
    {
      src: inPlace('common', 'menu', 'mode', 'playerGetEffect.bin'),
      bkp: bkpOf('common', 'menu', 'mode', 'playerGetEffect.bin'),
      out: path.join(LIVE, 'common', 'menu', 'mode', 'playerGetEffect.bin'),
      allowAlready: true,
      targets: {
        'playerGetEffect_shape73': { expectedHex: '233c507f', replacementHex: '12192299' }
      }
    },
    {
      src: inPlace('common', 'menu', 'general', 'awardPlayer.bin'),
      bkp: bkpOf('common', 'menu', 'general', 'awardPlayer.bin'),
      out: path.join(LIVE, 'common', 'menu', 'general', 'awardPlayer.bin'),
      allowAlready: true,
      targets: {
        'awardPlayer_shape12': { expectedHex: '8fa5ccff', replacementHex: '1c2633ff' }
      }
    }
  ];

  console.log(`Patching PES 2017 GE2D vector fills across ${jobs.length} menu & broadcast .bin files (accentVolt=#${accentVoltHex.toUpperCase()})...`);
  let total = 0;
  for (const j of jobs) {
    const r = patchGe2dShapes(j.src, j.out, j.targets, j.allowAlready, { bkpBinPath: j.bkp, optionalIfExternal: !!j.optionalIfExternal });
    total += r.patched;
  }
  console.log(`Selesai! ${total} GE2D vector fills di ${jobs.length} file .bin berhasil dipatch & diverifikasi.`);
}
