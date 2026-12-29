/**
 * PES 2017 CPK Extractor & WESYS/TXP2 Inspector
 * Read-only terhadap file game asli di folder Data\.
 */
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

function decryptUtf(buf) {
  if (buf.slice(0, 4).toString('ascii') === '@UTF') return buf;
  const out = Buffer.from(buf);
  let m = 0x655f;
  const t = 0x4115;
  for (let i = 0; i < out.length; i++) {
    out[i] ^= (m & 0xff);
    m = (m * t) & 0xffff;
  }
  if (out.slice(0, 4).toString('ascii') !== '@UTF') {
    throw new Error('Header @UTF tidak valid');
  }
  return out;
}

function readCString(buf, offset) {
  let end = offset;
  while (end < buf.length && buf[end] !== 0) end++;
  return buf.slice(offset, end).toString('utf8');
}

function readValue(buf, pos, type, stringsOffset, dataOffset) {
  switch (type) {
    case 0: return { val: buf.readUInt8(pos), size: 1 };
    case 1: return { val: buf.readInt8(pos), size: 1 };
    case 2: return { val: buf.readUInt16BE(pos), size: 2 };
    case 3: return { val: buf.readInt16BE(pos), size: 2 };
    case 4: return { val: buf.readUInt32BE(pos), size: 4 };
    case 5: return { val: buf.readInt32BE(pos), size: 4 };
    case 6: return { val: Number(buf.readBigUInt64BE(pos)), size: 8 };
    case 7: return { val: Number(buf.readBigInt64BE(pos)), size: 8 };
    case 8: return { val: buf.readFloatBE(pos), size: 4 };
    case 9: return { val: buf.readDoubleBE(pos), size: 8 };
    case 10: {
      const off = buf.readUInt32BE(pos);
      return { val: readCString(buf, stringsOffset + off), size: 4 };
    }
    case 11: {
      const off = buf.readUInt32BE(pos);
      const len = buf.readUInt32BE(pos + 4);
      return { val: buf.slice(dataOffset + off, dataOffset + off + len), size: 8 };
    }
    default:
      throw new Error('Tipe kolom UTF tidak dikenal: ' + type);
  }
}

function parseUtf(rawBuf) {
  const buf = decryptUtf(rawBuf);
  const rowsOffset = buf.readUInt32BE(8) + 8;
  const stringsOffset = buf.readUInt32BE(12) + 8;
  const dataOffset = buf.readUInt32BE(16) + 8;
  const numCols = buf.readUInt16BE(24);
  const rowLength = buf.readUInt16BE(26);
  const numRows = buf.readUInt32BE(28);

  const cols = [];
  let pos = 32;
  for (let i = 0; i < numCols; i++) {
    const flags = buf.readUInt8(pos++);
    const nameOff = buf.readUInt32BE(pos); pos += 4;
    const storage = flags & 0xf0;
    const type = flags & 0x0f;
    const col = { name: readCString(buf, stringsOffset + nameOff), storage, type, constant: null };
    if (storage === 0x30) {
      const { val, size } = readValue(buf, pos, type, stringsOffset, dataOffset);
      col.constant = val;
      pos += size;
    }
    cols.push(col);
  }

  const rows = [];
  for (let r = 0; r < numRows; r++) {
    let rpos = rowsOffset + r * rowLength;
    const row = {};
    for (const col of cols) {
      if (col.storage === 0x10) {
        row[col.name] = null;
      } else if (col.storage === 0x30) {
        row[col.name] = col.constant;
      } else if (col.storage === 0x50) {
        const { val, size } = readValue(buf, rpos, col.type, stringsOffset, dataOffset);
        row[col.name] = val;
        rpos += size;
      }
    }
    rows.push(row);
  }
  return rows;
}

function readCpkHeader(fd, offset) {
  const hdr = Buffer.alloc(16);
  fs.readSync(fd, hdr, 0, 16, offset);
  const size = hdr.readUInt32LE(8);
  const body = Buffer.alloc(size);
  fs.readSync(fd, body, 0, size, offset + 16);
  return parseUtf(body);
}

function extractCpk(cpkPath, outDir, filterFn = null) {
  const fd = fs.openSync(cpkPath, 'r');
  let count = 0;
  try {
    const info = readCpkHeader(fd, 0)[0];
    const toc = readCpkHeader(fd, info.TocOffset);
    const baseOff = Math.min(info.TocOffset, info.ContentOffset);

    for (const row of toc) {
      const rel = (row.DirName ? row.DirName + '/' : '') + row.FileName;
      if (filterFn && !filterFn(rel)) continue;
      const dest = path.join(outDir, rel);
      fs.mkdirSync(path.dirname(dest), { recursive: true });
      const buf = Buffer.alloc(row.FileSize);
      fs.readSync(fd, buf, 0, buf.length, baseOff + row.FileOffset);
      fs.writeFileSync(dest, buf);
      count++;
    }
  } finally {
    fs.closeSync(fd);
  }
  return count;
}

function unzlibWesys(buf) {
  if (buf.length >= 16 && buf.slice(3, 8).toString('ascii') === 'WESYS') {
    return { isWesys: true, header: buf.slice(0, 16), data: zlib.inflateSync(buf.slice(16)) };
  }
  return { isWesys: false, header: null, data: buf };
}

function zlibWesys(rawBuf) {
  const compressed = zlib.deflateSync(rawBuf, { level: 9 });
  const hdr = Buffer.alloc(16);
  // PES 2017 WESYS header: ff 10 51 'W' 'E' 'S' 'Y' 'S' + uint32 compressedSize + uint32 uncompressedSize
  hdr[0] = 0xff;
  hdr[1] = 0x10;
  hdr[2] = 0x51;
  hdr.write('WESYS', 3, 'ascii');
  hdr.writeUInt32LE(compressed.length, 8);
  hdr.writeUInt32LE(rawBuf.length, 12);
  return Buffer.concat([hdr, compressed]);
}

function inspectBin(binPath) {
  const buf = fs.readFileSync(binPath);
  const { isWesys, data } = unzlibWesys(buf);
  const info = {
    file: path.basename(binPath),
    packedSize: buf.length,
    isWesys,
    rawSize: data.length,
    apkName: null,
    txp2Offset: data.indexOf('TXP2'),
    headerHex: data.slice(0, 128).toString('hex')
  };
  // PES 2017 container header: [count][tableOff][dataOff][dataSize]...
  if (data.length >= 20) {
    const count = data.readUInt32LE(0);
    if (count >= 1 && count <= 64) {
      const firstNameOff = data.readUInt32LE(16);
      if (firstNameOff < data.length) {
        info.apkName = readCString(data, firstNameOff);
      }
    }
  }
  if (info.txp2Offset !== -1) {
    const t = data.slice(info.txp2Offset, Math.min(data.length, info.txp2Offset + 256));
    info.txp2Hex = t.toString('hex');
  }
  return info;
}

function resolvePesInstallDir() {
  const candidates = [
    'C:\\Program Files (x86)\\Pro Evolution Soccer 2017',
    'C:\\Program Files (x86)\\Steam\\steamapps\\common\\Pro Evolution Soccer 2017',
    'D:\\Games\\Pro Evolution Soccer 2017',
    'C:\\Games\\Pro Evolution Soccer 2017',
    'D:\\G A M E\\Pro Evolution Soccer 2017'
  ];
  return candidates.find(d => fs.existsSync(path.join(d, 'Data')) || fs.existsSync(path.join(d, 'PES2017.exe'))) || candidates[0];
}

function resolvePesDataDir() {
  if (process.env.PES2017_DATA_DIR && fs.existsSync(process.env.PES2017_DATA_DIR)) return process.env.PES2017_DATA_DIR;
  return process.env.PES2017_DATA_DIR || path.join(resolvePesInstallDir(), 'Data');
}

function resolvePesDownloadDir() {
  if (process.env.PES2017_DOWNLOAD_DIR && fs.existsSync(path.dirname(process.env.PES2017_DOWNLOAD_DIR))) return process.env.PES2017_DOWNLOAD_DIR;
  return process.env.PES2017_DOWNLOAD_DIR || path.join(resolvePesInstallDir(), 'download');
}

module.exports = {
  decryptUtf,
  readCString,
  readValue,
  parseUtf,
  readCpkHeader,
  extractCpk,
  unzlibWesys,
  zlibWesys,
  inspectBin,
  resolvePesInstallDir,
  resolvePesDataDir,
  resolvePesDownloadDir
};

// CLI
if (require.main === module) {
  const cmd = process.argv[2];
  const GAME_DATA = resolvePesDataDir();
  const MOD_ROOT = path.resolve(__dirname, '..');

  if (cmd === 'extract-base') {
    console.log('Mengekstrak file menu asli dari PES 2017 (read-only)...');
    const backupDir = path.join(MOD_ROOT, 'workspace/vanilla_backup');

    const c1 = extractCpk(path.join(GAME_DATA, 'dt11_win.cpk'), backupDir);
    const c2 = extractCpk(path.join(GAME_DATA, 'dt00_win.cpk'), backupDir, f => f.startsWith('common/menu/'));
    const c3 = extractCpk(path.join(GAME_DATA, 'dt20_eng_win.cpk'), backupDir, f => f.startsWith('eng/menu/'));
    console.log(`Selesai backup asli: dt11 (${c1}), dt00 menu (${c2}), dt20_eng menu (${c3}) file.`);
  } else if (cmd === 'inspect') {
    const target = process.argv[3];
    if (!target) {
      console.error('Usage: node cpk_tool.js inspect <file.bin>');
      process.exit(1);
    }
    console.log(JSON.stringify(inspectBin(target), null, 2));
  } else {
    console.log('Usage: node cpk_tool.js [extract-base | inspect <file.bin>]');
  }
}
