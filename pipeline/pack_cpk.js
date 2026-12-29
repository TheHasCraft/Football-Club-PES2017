/**
 * PES 2017 CRI CPK Packer & Integrity Verifier
 * Produces exact Konami PES 2017 Version 7 CPK archives (CPK + TOC, 2048-byte aligned, XOR @UTF).
 */
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { readCpkHeader } = require('./cpk_tool');

function xorUtf(buf) {
  const out = Buffer.from(buf);
  let m = 0x655f;
  const t = 0x4115;
  for (let i = 0; i < out.length; i++) {
    out[i] ^= (m & 0xff);
    m = (m * t) & 0xffff;
  }
  return out;
}

const TYPE_SIZE = { 0:1, 1:1, 2:2, 3:2, 4:4, 5:4, 6:8, 7:8, 8:4, 9:8, 10:4, 11:8 };

function writeVal(buf, pos, type, val) {
  switch (type) {
    case 0: buf.writeUInt8(val, pos); return 1;
    case 1: buf.writeInt8(val, pos); return 1;
    case 2: buf.writeUInt16BE(val, pos); return 2;
    case 3: buf.writeInt16BE(val, pos); return 2;
    case 4: buf.writeUInt32BE(val >>> 0, pos); return 4;
    case 5: buf.writeInt32BE(val, pos); return 4;
    case 6: buf.writeBigUInt64BE(BigInt(val), pos); return 8;
    case 7: buf.writeBigInt64BE(BigInt(val), pos); return 8;
    case 10: buf.writeUInt32BE(val >>> 0, pos); return 4;
    default: throw new Error('Unsupported UTF type: ' + type);
  }
}

function buildUtfTable(tableName, columns, rows) {
  // String pool starts with "<NULL>\0" at offset 0
  const strMap = new Map();
  const strChunks = [];
  let strLen = 0;
  function addStr(s) {
    if (strMap.has(s)) return strMap.get(s);
    const off = strLen;
    const b = Buffer.from(s + '\0', 'utf8');
    strChunks.push(b);
    strMap.set(s, off);
    strLen += b.length;
    return off;
  }
  addStr('<NULL>');
  const tableNameOff = addStr(tableName);

  // Register column names + constant strings
  const colMeta = columns.map(c => {
    const nameOff = addStr(c.name);
    let constVal = c.constant;
    if (c.storage === 0x30 && c.type === 10) constVal = addStr(c.constant);
    return { ...c, nameOff, constVal };
  });

  // Register row string values
  const preparedRows = rows.map(r => {
    const pr = {};
    for (const c of colMeta) {
      if (c.storage === 0x50) {
        pr[c.name] = (c.type === 10) ? addStr(r[c.name]) : r[c.name];
      }
    }
    return pr;
  });

  // Compute schema section size
  let schemaSize = 0;
  let rowLength = 0;
  for (const c of colMeta) {
    schemaSize += 1 + 4;
    if (c.storage === 0x30) schemaSize += TYPE_SIZE[c.type];
    if (c.storage === 0x50) rowLength += TYPE_SIZE[c.type];
  }

  const rowsOffsetAbs = 32 + schemaSize;
  const rowsTotalSize = rowLength * rows.length;
  const stringsOffsetAbs = rowsOffsetAbs + rowsTotalSize;
  const stringsBuf = Buffer.concat(strChunks);
  const rawTotal = stringsOffsetAbs + stringsBuf.length;
  const paddedTotal = (rawTotal + 15) & ~15;

  const buf = Buffer.alloc(paddedTotal, 0);
  buf.write('@UTF', 0, 'ascii');
  buf.writeUInt32BE(paddedTotal - 8, 4);
  buf.writeUInt32BE(rowsOffsetAbs - 8, 8);
  buf.writeUInt32BE(stringsOffsetAbs - 8, 12);
  buf.writeUInt32BE(paddedTotal - 8, 16); // dataOffset at end (no binary blobs)
  buf.writeUInt32BE(tableNameOff, 20);
  buf.writeUInt16BE(colMeta.length, 24);
  buf.writeUInt16BE(rowLength, 26);
  buf.writeUInt32BE(rows.length, 28);

  let pos = 32;
  for (const c of colMeta) {
    buf[pos++] = (c.storage & 0xf0) | (c.type & 0x0f);
    buf.writeUInt32BE(c.nameOff, pos); pos += 4;
    if (c.storage === 0x30) pos += writeVal(buf, pos, c.type, c.constVal);
  }

  for (let i = 0; i < preparedRows.length; i++) {
    let rpos = rowsOffsetAbs + i * rowLength;
    for (const c of colMeta) {
      if (c.storage === 0x50) {
        rpos += writeVal(buf, rpos, c.type, preparedRows[i][c.name]);
      }
    }
  }

  stringsBuf.copy(buf, stringsOffsetAbs);
  return buf;
}

function wrapCriBlock(magic4, utfBuf) {
  const enc = xorUtf(utfBuf);
  const hdr = Buffer.alloc(16, 0);
  hdr.write(magic4, 0, 'ascii');
  hdr.writeUInt32LE(enc.length, 8);
  return Buffer.concat([hdr, enc]);
}

function walkFiles(rootDir, baseDir = rootDir, list = []) {
  for (const ent of fs.readdirSync(rootDir, { withFileTypes: true })) {
    const full = path.join(rootDir, ent.name);
    if (ent.isDirectory()) walkFiles(full, baseDir, list);
    else {
      const rel = path.relative(baseDir, full).replace(/\\/g, '/');
      const idx = rel.lastIndexOf('/');
      const dirName = idx >= 0 ? rel.slice(0, idx) : '';
      const fileName = idx >= 0 ? rel.slice(idx + 1) : rel;
      const data = fs.readFileSync(full);
      list.push({ rel, dirName, fileName, data, sha256: crypto.createHash('sha256').update(data).digest('hex') });
    }
  }
  return list;
}

function align2048(n) { return (n + 2047) & ~2047; }

function packCpk(sourceDir, outCpkPath) {
  const files = walkFiles(sourceDir);
  // Sort case-insensitively by uppercase fullPath (exact Konami PES 2017 CPKMC2.21.10 Sorted=1 toupper rule: A-Z < '_')
  files.sort((a, b) => {
    const ka = a.rel.toUpperCase();
    const kb = b.rel.toUpperCase();
    return ka < kb ? -1 : (ka > kb ? 1 : 0);
  });

  const tocCols = [
    { name: 'DirName',     storage: 0x50, type: 10 },
    { name: 'FileName',    storage: 0x50, type: 10 },
    { name: 'FileSize',    storage: 0x50, type: 4  },
    { name: 'ExtractSize', storage: 0x50, type: 4  },
    { name: 'FileOffset',  storage: 0x50, type: 6  },
    { name: 'ID',          storage: 0x50, type: 4  },
    { name: 'UserString',  storage: 0x30, type: 10, constant: '<NULL>' }
  ];

  // First build a dummy TOC to measure exact TocSize and ContentOffset
  const dummyRows = files.map((f, i) => ({
    DirName: f.dirName, FileName: f.fileName,
    FileSize: f.data.length, ExtractSize: f.data.length,
    FileOffset: 0, ID: i
  }));
  const dummyTocUtf = buildUtfTable('CpkTocInfo', tocCols, dummyRows);
  const tocOffset = 2048;
  const tocUtfSize = dummyTocUtf.length;
  const tocSize = 16 + tocUtfSize; // CRITICAL: CRI CpkHeader.TocSize includes the 16-byte "TOC " packet header!
  const contentOffset = align2048(tocOffset + tocSize);

  // Assign 2048-byte aligned file offsets relative to TocOffset (matching Konami PES 2017 dt*.cpk!)
  let curAbs = contentOffset;
  let sumFileSizes = 0;
  const realTocRows = files.map((f, i) => {
    const fileOffsetRelToc = curAbs - tocOffset;
    const row = {
      DirName: f.dirName, FileName: f.fileName,
      FileSize: f.data.length, ExtractSize: f.data.length,
      FileOffset: fileOffsetRelToc, ID: i
    };
    sumFileSizes += f.data.length;
    curAbs += align2048(f.data.length);
    return row;
  });
  const contentSize = curAbs - contentOffset;
  const realTocUtf = buildUtfTable('CpkTocInfo', tocCols, realTocRows);
  if (realTocUtf.length !== tocUtfSize) throw new Error('TOC size changed unexpectedly');

  // Exact 35-column Konami PES 2017 CpkHeader schema (cloned from dt42_win.cpk)
  const cpkCols = [
    { name: 'UpdateDateTime',    storage: 0x50, type: 6  },
    { name: 'FileSize',          storage: 0x10, type: 6  },
    { name: 'ContentOffset',     storage: 0x50, type: 6  },
    { name: 'ContentSize',       storage: 0x50, type: 6  },
    { name: 'TocOffset',         storage: 0x50, type: 6  },
    { name: 'TocSize',           storage: 0x50, type: 6  },
    { name: 'TocCrc',            storage: 0x10, type: 4  },
    { name: 'EtocOffset',        storage: 0x10, type: 6  },
    { name: 'EtocSize',          storage: 0x10, type: 6  },
    { name: 'ItocOffset',        storage: 0x10, type: 6  },
    { name: 'ItocSize',          storage: 0x10, type: 6  },
    { name: 'ItocCrc',           storage: 0x10, type: 4  },
    { name: 'GtocOffset',        storage: 0x10, type: 6  },
    { name: 'GtocSize',          storage: 0x10, type: 6  },
    { name: 'GtocCrc',           storage: 0x10, type: 4  },
    { name: 'EnabledPackedSize', storage: 0x50, type: 6  },
    { name: 'EnabledDataSize',   storage: 0x50, type: 6  },
    { name: 'TotalDataSize',     storage: 0x10, type: 6  },
    { name: 'Tocs',              storage: 0x10, type: 4  },
    { name: 'Files',             storage: 0x50, type: 4  },
    { name: 'Groups',            storage: 0x50, type: 4  },
    { name: 'Attrs',             storage: 0x50, type: 4  },
    { name: 'TotalFiles',        storage: 0x10, type: 4  },
    { name: 'Directories',       storage: 0x10, type: 4  },
    { name: 'Updates',           storage: 0x10, type: 4  },
    { name: 'Version',           storage: 0x50, type: 2  },
    { name: 'Revision',          storage: 0x50, type: 2  },
    { name: 'Align',             storage: 0x50, type: 2  },
    { name: 'Sorted',            storage: 0x50, type: 2  },
    { name: 'EID',               storage: 0x10, type: 2  },
    { name: 'CpkMode',           storage: 0x50, type: 4  },
    { name: 'Tvers',             storage: 0x50, type: 10 },
    { name: 'Comment',           storage: 0x10, type: 10 },
    { name: 'Codec',             storage: 0x50, type: 4  },
    { name: 'DpkItoc',           storage: 0x50, type: 4  }
  ];

  const cpkRow = [{
    UpdateDateTime: 0,
    ContentOffset: contentOffset,
    ContentSize: contentSize,
    TocOffset: tocOffset,
    TocSize: tocSize,
    EnabledPackedSize: sumFileSizes * 2,
    EnabledDataSize: sumFileSizes * 2,
    Files: files.length,
    Groups: 0,
    Attrs: 0,
    Version: 7,
    Revision: 0,
    Align: 2048,
    Sorted: 1,
    CpkMode: 1,
    Tvers: 'CPKMC2.21.10, DLL3.00.00',
    Codec: 0,
    DpkItoc: 0
  }];

  const cpkUtf = buildUtfTable('CpkHeader', cpkCols, cpkRow);
  const cpkBlock = wrapCriBlock('CPK ', cpkUtf);
  const tocBlock = wrapCriBlock('TOC ', realTocUtf);

  // Assemble full CPK file
  const sector0 = Buffer.alloc(2048, 0);
  cpkBlock.copy(sector0, 0);
  sector0.write('(c)CRI', 0x7fa, 'ascii');

  const tocSection = Buffer.alloc(contentOffset - tocOffset, 0);
  tocBlock.copy(tocSection, 0);

  fs.mkdirSync(path.dirname(outCpkPath), { recursive: true });
  const fd = fs.openSync(outCpkPath, 'w');
  try {
    fs.writeSync(fd, sector0);
    fs.writeSync(fd, tocSection);
    for (const f of files) {
      const paddedLen = align2048(f.data.length);
      if (paddedLen === f.data.length) {
        fs.writeSync(fd, f.data);
      } else {
        const pad = Buffer.alloc(paddedLen - f.data.length, 0);
        fs.writeSync(fd, f.data);
        fs.writeSync(fd, pad);
      }
    }
  } finally {
    fs.closeSync(fd);
  }

  return { files, totalBytes: curAbs, contentOffset, tocSize };
}

// Self-verify CPK by reading it back through our independent cpk_tool.js reader & checking every SHA-256!
function verifyCpk(cpkPath, expectedFiles) {
  const fd = fs.openSync(cpkPath, 'r');
  try {
    const info = readCpkHeader(fd, 0)[0];
    const toc = readCpkHeader(fd, info.TocOffset);
    if (toc.length !== expectedFiles.length) throw new Error('File count mismatch: ' + toc.length + ' vs ' + expectedFiles.length);
    const baseOff = Math.min(info.TocOffset, info.ContentOffset);
    for (let i = 0; i < toc.length; i++) {
      const r = toc[i];
      const exp = expectedFiles[i];
      const gotRel = (r.DirName ? r.DirName + '/' : '') + r.FileName;
      if (gotRel !== exp.rel) throw new Error('Path mismatch at ' + i + ': ' + gotRel + ' vs ' + exp.rel);
      const buf = Buffer.alloc(r.FileSize);
      fs.readSync(fd, buf, 0, buf.length, baseOff + r.FileOffset);
      const hash = crypto.createHash('sha256').update(buf).digest('hex');
      if (hash !== exp.sha256) throw new Error('SHA-256 mismatch for ' + gotRel);
    }
  } finally {
    fs.closeSync(fd);
  }
}

module.exports = { packCpk, verifyCpk };

if (require.main === module) {
  const MOD_ROOT = path.resolve(__dirname, '..');
  const LIVE_DIR = path.join(MOD_ROOT, 'workspace/staging');
  const OUT_CPK  = path.join(MOD_ROOT, 'workspace/output', 'FootballClub_UI_Mod.cpk');
  const GAME_DL_DIR = require('./cpk_tool').resolvePesDownloadDir();
  const GAME_DL  = path.join(GAME_DL_DIR, 'FootballClub_UI_Mod.cpk');
  const noDeploy = process.argv.includes('--no-deploy');

  // Pre-pack completeness check: verify required USM videos exist in workspace/staging
  const requiredUsms = ['movie/pv.usm', 'movie/WEPES_CI.usm', 'common/menu/fade/WEPESwipe_hd.usm'];
  const missingUsms = requiredUsms.filter(u => !fs.existsSync(path.join(LIVE_DIR, u)));
  if (missingUsms.length > 0) {
    console.warn(`WARNING: Missing ${missingUsms.length} USM video(s) in workspace/staging: ${missingUsms.join(', ')} (run build_all.ps1 -RebuildVideos)`);
  }

  const res = packCpk(LIVE_DIR, OUT_CPK);
  verifyCpk(OUT_CPK, res.files);
  const extCounts = {};
  for (const f of res.files) {
    const ext = path.extname(f.fileName).toLowerCase() || '(none)';
    extCounts[ext] = (extCounts[ext] || 0) + 1;
  }
  const summary = Object.entries(extCounts).sort().map(([k, v]) => `${k}:${v}`).join(', ');
  console.log(`Packed & 100% SHA-256 verified ${res.files.length} files (${summary}) into FootballClub_UI_Mod.cpk (${(res.totalBytes / 1024 / 1024).toFixed(2)} MB)!`);

  if (noDeploy) {
    console.log('Skipped copying to game download folder (--no-deploy).');
  } else if (fs.existsSync(path.dirname(GAME_DL_DIR))) {
    fs.mkdirSync(GAME_DL_DIR, { recursive: true });
    fs.copyFileSync(OUT_CPK, GAME_DL);
    console.log(`Copied to game download folder: ${GAME_DL}`);

    // Clean up any legacy pre-v1.0 z_FootballClub_UI_Mod.cpk if present
    const legacyDl = path.join(GAME_DL_DIR, 'z_FootballClub_UI_Mod.cpk');
    if (fs.existsSync(legacyDl)) { try { fs.unlinkSync(legacyDl); } catch {} }

    // Verify DpFileList.bin lists FootballClub_UI_Mod.cpk at the bottom (highest priority)
    const dpPath = path.join(GAME_DL_DIR, 'DpFileList.bin');
    if (fs.existsSync(dpPath)) {
      const dpBuf = fs.readFileSync(dpPath);
      const entries = [];
      for (let off = 0; off + 48 <= dpBuf.length; off += 48) {
        const name = dpBuf.subarray(off + 16, off + 48).toString('latin1').replace(/\0.*$/, '');
        if (name) entries.push(name);
      }
      const idx = entries.findIndex(e => e.toLowerCase() === 'footballclub_ui_mod.cpk');
      if (idx === -1) {
        console.warn('WARNING: FootballClub_UI_Mod.cpk is NOT listed in DpFileList.bin! Register it at the BOTTOM with Football Club Studio or DpFileList Generator.');
      } else if (idx !== entries.length - 1) {
        console.warn(`WARNING: FootballClub_UI_Mod.cpk is at position #${idx + 1}/${entries.length} in DpFileList.bin (not at the bottom)! Move it to the BOTTOM so other patches do not override UI assets.`);
      } else {
        console.log(`DpFileList.bin verified: FootballClub_UI_Mod.cpk is registered at bottom (#${entries.length}/${entries.length}, highest priority).`);
      }
    } else {
      console.warn(`WARNING: DpFileList.bin not found at ${dpPath}`);
    }
  } else {
    console.warn(`Game folder not found, skipped copy to: ${GAME_DL}`);
  }
}
