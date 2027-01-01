/**
 * PES 2017 - Automatic Read-Only Vanilla Template Extractor (Stage 0)
 * Ensures `workspace/vanilla_backup/` and `workspace/vanilla_backup/matchday_overhaul/`
 * contain every required original PES 2017 template extracted read-only from the user's
 * own PES 2017 `Data\` folder.
 *
 * - On an already initialized workspace: verifies sentinels and exits in < 50ms.
 * - On a fresh GitHub clone or Portable Release ZIP: automatically populates missing
 *   vanilla templates in ~3 seconds so Full Rebuild works out of the box without shipping
 *   copyrighted Konami files.
 *
 * Usage:
 *   node pipeline/ensure_vanilla_backup.js
 */
const fs = require('fs');
const path = require('path');
const { extractCpk } = require('./cpk_tool');

const MOD_ROOT = path.resolve(__dirname, '..');
function resolvePesDataDir() {
  if (process.env.PES2017_DATA_DIR && fs.existsSync(process.env.PES2017_DATA_DIR))
    return process.env.PES2017_DATA_DIR;
  const candidates = [
    'D:\\G A M E\\Pro Evolution Soccer 2017\\Data',
    'C:\\Program Files (x86)\\Pro Evolution Soccer 2017\\Data',
    'C:\\Program Files (x86)\\Steam\\steamapps\\common\\Pro Evolution Soccer 2017\\Data',
    'D:\\Games\\Pro Evolution Soccer 2017\\Data',
    'C:\\Games\\Pro Evolution Soccer 2017\\Data'
  ];
  return candidates.find(p => fs.existsSync(p)) || process.env.PES2017_DATA_DIR || candidates[0];
}
const DATA_DIR = resolvePesDataDir();
const BKP_DIR  = path.join(MOD_ROOT, 'workspace', 'vanilla_backup');
const MD_DIR   = path.join(BKP_DIR, 'matchday_overhaul');

const GENERIC_BILL_PREFIXES = [
  'common/bg/model/bg/bill/90systemad/',
  'common/bg/model/bg/bill/konami/',
  'common/bg/model/bg/bill/myclub/',
  'common/bg/model/bg/bill/olc/',
  'common/bg/model/bg/bill/st001/',
  'common/bg/model/bg/bill/st002/',
  'common/bg/model/bg/bill/st014/',
  'common/bg/model/bg/bill/st016/',
  'common/bg/model/bg/bill/st023/',
  'common/bg/model/bg/bill/st027/',
  'common/bg/model/bg/bill/st028/'
];

const DEMO_PREFIXES = [
  'common/demo/fixdemoobj/board_mvp_asia_hi/',
  'common/demo/fixdemoobj/board_mvp_south_hi/',
  'common/demo/fixdemoobj/board_mvp_world_hi/',
  'common/demo/fixdemoobj/cupstand_cmn/',
  'common/demo/fixdemoobj/item_bg_honor/',
  'common/demo/fixdemoobj/item_bg_transfer/',
  'common/demo/fixdemoobj/item_bg_transfer_02/',
  'common/demo/fixdemoobj/news_bg_cmn_df_001/',
  'common/demo/fixdemoobj/news_bg_cmn_df_002/',
  'common/demo/fixdemoobj/news_bg_cmn_df_003/',
  'common/demo/fixdemoobj/news_bg_cmn_df_004/',
  'common/demo/fixdemoobj/news_bg_cmn_df_f_001/',
  'common/demo/fixdemoobj/news_bg_cmn_df_f_002/',
  'common/demo/fixdemoobj/news_bg_cmn_df_s_001/',
  'common/demo/fixdemoobj/news_bg_cmn_dfs_001/',
  'common/demo/fixdemoobj/news_bg_cmn_dfs_002/',
  'common/demo/fixdemoobj/news_bg_cmn_dfs_003/',
  'common/demo/fixdemoobj/news_bg_sp_derby/',
  'common/demo/fixdemoobj/news_bg_sp_derby_01/',
  'common/demo/fixdemoobj/news_bg_sp_derby_02/',
  'common/demo/fixdemoobj/news_bg_sp_derby_03/',
  'common/demo/fixdemoobj/news_bg_sp_standup/',
  'common/demo/fixdemoobj/winners_platform_common/',
  'common/demo/prop/judgeflagboard/'
];

const BALL_PREFIXES = [
  'common/render/model/ball/ball000/',
  'common/render/model/ball/ball016/',
  'common/render/model/ball/ball018/'
];

const BALL_THUMB_FILES = new Set([
  'common/render/thumbnail/ball/ball_000.dds',
  'common/render/thumbnail/ball/ball_016.dds',
  'common/render/thumbnail/ball/ball_018.dds'
]);

const MATCHDAY_MENU_FILES = new Set([
  'common/menu/general/awardcoach.bin',
  'common/menu/general/awardplayer.bin',
  'common/menu/general/game2dcompewinner.bin',
  'common/menu/general/game2denter.bin',
  'common/menu/general/resultplayerrating.bin',
  'common/menu/general/resultplayerstats.bin',
  'common/menu/general/resultteamrecord.bin',
  'common/menu/general/resulttimeline.bin',
  'common/menu/licence/game2dpes.bin',
  'common/menu/licence/game2dpes_plate.bin',
  'common/menu/licence/game2dpes_platelite.bin',
  'common/menu/licence/game2dpescompewinner.bin',
  'common/menu/licence/game2dpesenter.bin',
  'common/menu/licence/game2dpeslayout.bin',
  'common/menu/licence/game2dpespk.bin',
  'common/menu/licence/licencetexturepes.bin',
  'common/menu/licence/resultteamrecordpes.bin',
  'common/menu/parts/cmniconstatus.bin',
  'common/menu/system/cmniconrankarrow.bin',
  'common/menu/system/cmnplayer.bin'
]);

const SENTINELS = [
  path.join(BKP_DIR, 'common', 'menu', 'general', 'titlePressStart.bin'),
  path.join(BKP_DIR, 'common', 'menu', 'font', 'pes_fnt.bin'),
  path.join(BKP_DIR, 'common', 'menu', 'font', 'ext_fnt.bin'),
  path.join(BKP_DIR, 'common', 'menu', 'font', 'edit_fnt.bin'),
  path.join(BKP_DIR, 'common', 'menu', 'system', 'cmnTexturePes.bin'),
  path.join(BKP_DIR, 'eng', 'menu', 'system', 'cmnIcon.bin'),
  path.join(BKP_DIR, 'use', 'menu', 'system', 'cmnIcon.bin'),
  path.join(MD_DIR,  'common', 'menu', 'licence', 'game2dPes.bin'),
  path.join(MD_DIR,  'common', 'bg', 'model', 'bg', 'bill', 'konami', 'texture', 'bill_face_my_01_00.dds'),
  path.join(MD_DIR,  'common', 'demo', 'fixdemoobj', 'winners_platform_common', 'platform_common_clm.dds'),
  path.join(MD_DIR,  'common', 'render', 'model', 'ball', 'ball018', 'ball018_c.dds'),
  path.join(MD_DIR,  'common', 'render', 'model', 'ball', 'ball018', 'ball.model'),
  path.join(MD_DIR,  'common', 'render', 'thumbnail', 'ball', 'ball_018.dds'),
  path.join(MD_DIR,  'common', 'render', 'model', 'game2d', 'd2_power_gauge', 'mask.dds')
];

function hasSaveIconTemplates() {
  const dir = path.join(BKP_DIR, 'common', 'menu', 'saveicon', 'pes');
  try {
    return fs.existsSync(dir) && fs.readdirSync(dir).filter(f => f.toLowerCase().endsWith('.png')).length >= 30;
  } catch {
    return false;
  }
}

function extractMissing(cpkName, outDir, predicate) {
  const cpkPath = path.join(DATA_DIR, cpkName);
  if (!fs.existsSync(cpkPath)) {
    throw new Error(`Original PES 2017 archive not found: ${cpkPath} (check PES 2017 folder in Studio Overview)`);
  }
  return extractCpk(cpkPath, outDir, (rel) => {
    const low = rel.toLowerCase();
    if (!predicate(low)) return false;
    return !fs.existsSync(path.join(outDir, rel));
  });
}

function run() {
  const missing = SENTINELS.filter(p => !fs.existsSync(p));
  if (missing.length === 0 && hasSaveIconTemplates()) {
    console.log('[0/11] Vanilla templates verified in workspace\\vanilla_backup\\.');
    return;
  }

  console.log(`[0/11] Initializing missing vanilla PES 2017 templates read-only from ${DATA_DIR}...`);
  if (!fs.existsSync(DATA_DIR)) {
    throw new Error(`PES 2017 Data folder not found: ${DATA_DIR}`);
  }

  let total = 0;
  total += extractMissing('dt11_win.cpk', BKP_DIR, low => low.startsWith('common/menu/'));
  total += extractMissing('dt00_win.cpk', BKP_DIR, low => low.startsWith('common/menu/'));

  const hasEngCpk = fs.existsSync(path.join(DATA_DIR, 'dt20_eng_win.cpk'));
  const hasUseCpk = fs.existsSync(path.join(DATA_DIR, 'dt20_use_win.cpk'));
  if (hasEngCpk) {
    total += extractMissing('dt20_eng_win.cpk', BKP_DIR, low => low.startsWith('eng/menu/'));
  }
  if (hasUseCpk) {
    total += extractMissing('dt20_use_win.cpk', BKP_DIR, low => low.startsWith('use/menu/'));
  }

  // Matchday Overhaul vanilla backups (Packages A-D)
  total += extractMissing('dt11_win.cpk', MD_DIR, low => MATCHDAY_MENU_FILES.has(low));
  total += extractMissing('dt30_win.cpk', MD_DIR, low => low.endsWith('.dds') && GENERIC_BILL_PREFIXES.some(p => low.startsWith(p)));
  total += extractMissing('dt12_win.cpk', MD_DIR, low => low.endsWith('.dds') && DEMO_PREFIXES.some(p => low.startsWith(p)));
  total += extractMissing('dt15_win.cpk', MD_DIR, low =>
    (low.endsWith('.dds') && (
      low.startsWith('common/render/model/game2d/')
      || BALL_PREFIXES.some(p => low.startsWith(p))
      || BALL_THUMB_FILES.has(low)
    ))
    || (low.endsWith('/ball.model') && BALL_PREFIXES.some(p => low.startsWith(p)))
  );

  // Bidirectional cmnIcon.bin fallback for single-language installs (UK-only OR US-only!)
  const useIcon = path.join(BKP_DIR, 'use', 'menu', 'system', 'cmnIcon.bin');
  const engIcon = path.join(BKP_DIR, 'eng', 'menu', 'system', 'cmnIcon.bin');
  if (!fs.existsSync(useIcon) && fs.existsSync(engIcon)) {
    fs.mkdirSync(path.dirname(useIcon), { recursive: true });
    fs.copyFileSync(engIcon, useIcon);
    total++;
  } else if (!fs.existsSync(engIcon) && fs.existsSync(useIcon)) {
    fs.mkdirSync(path.dirname(engIcon), { recursive: true });
    fs.copyFileSync(useIcon, engIcon);
    total++;
  }

  console.log(`  Extracted ${total} vanilla template files into workspace\\vanilla_backup\\ (original game Data\\ untouched).`);
}

if (require.main === module) run();
module.exports = { run };
