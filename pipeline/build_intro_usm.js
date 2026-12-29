/**
 * PES 2017 CRI Sofdec2 (.usm) Video Compiler & Muxer
 * Converts MP4/video -> MPEG-1 (Sofdec Prime, 1280x720, 29.97fps, closed GOP=13)
 *                     + CRI ADX (48kHz Stereo, v4 288-byte header)
 *                     -> Unencrypted Konami PES 2017 .usm (CRID + @SFV + @SFA + VIDEO_SEEKINFO)
 *
 * Usage:
 *   node pipeline/build_intro_usm.js [--input <path.mp4>] [--output <path.usm>] [--target pv|wepes_ci] [--bitrate 8500k] [--start 0] [--duration 5.0] [--no-audio] [--skip-blank]
 */
const fs = require('fs');
const path = require('path');
const os = require('os');
const { spawnSync } = require('child_process');
const { parseUtf } = require('./cpk_tool');

const TYPE_SIZE = { 0:1, 1:1, 2:2, 3:2, 4:4, 5:4, 6:8, 7:8, 8:4, 9:8, 10:4, 11:8 };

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
    case 10: buf.writeUInt32BE(val >>> 0, pos); return 4;
    default: throw new Error('Unsupported @UTF column type: ' + type);
  }
}

// Build unencrypted CRI @UTF table (8-byte aligned, exact Konami PES 2017 USM layout)
function buildUsmUtf(tableName, columns, rows) {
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

  const colMeta = columns.map(c => ({
    ...c,
    storage: c.storage ?? 0x50,
    nameOff: addStr(c.name)
  }));

  const preparedRows = rows.map(r => {
    const pr = {};
    for (const c of colMeta) {
      pr[c.name] = (c.type === 10) ? addStr(r[c.name]) : r[c.name];
    }
    return pr;
  });

  let schemaSize = 0;
  let rowLength = 0;
  for (const c of colMeta) {
    schemaSize += 1 + 4;
    rowLength += TYPE_SIZE[c.type];
  }

  const rowsOffsetAbs = 32 + schemaSize;
  const rowsTotalSize = rowLength * rows.length;
  const stringsOffsetAbs = rowsOffsetAbs + rowsTotalSize;
  const stringsBuf = Buffer.concat(strChunks);
  const rawTotal = stringsOffsetAbs + stringsBuf.length;
  const paddedTotal = (rawTotal + 7) & ~7;

  const buf = Buffer.alloc(paddedTotal, 0);
  buf.write('@UTF', 0, 'ascii');
  buf.writeUInt32BE(paddedTotal - 8, 4);
  buf.writeUInt32BE(rowsOffsetAbs - 8, 8);
  buf.writeUInt32BE(stringsOffsetAbs - 8, 12);
  buf.writeUInt32BE(paddedTotal - 8, 16);
  buf.writeUInt32BE(tableNameOff, 20);
  buf.writeUInt16BE(colMeta.length, 24);
  buf.writeUInt16BE(rowLength, 26);
  buf.writeUInt32BE(rows.length, 28);

  let pos = 32;
  for (const c of colMeta) {
    buf[pos++] = (c.storage & 0xf0) | (c.type & 0x0f);
    buf.writeUInt32BE(c.nameOff, pos); pos += 4;
  }

  for (let i = 0; i < preparedRows.length; i++) {
    let rpos = rowsOffsetAbs + i * rowLength;
    for (const c of colMeta) {
      rpos += writeUtfVal(buf, rpos, c.type, preparedRows[i][c.name]);
    }
  }

  stringsBuf.copy(buf, stringsOffsetAbs);
  return buf;
}

function align32(n) { return (n + 31) & ~31; }
function align2048(n) { return (n + 2047) & ~2047; }

function makeUsmChunk(stmid, dataType, frameTime, frameRate, payload, minTotalSize = 0) {
  const rawTotal = 32 + payload.length;
  const totalSize = Math.max(minTotalSize, align32(rawTotal));
  const padSize = totalSize - rawTotal;
  const chunkSize = totalSize - 8;

  const out = Buffer.alloc(totalSize, 0);
  out.write(stmid, 0, 4, 'ascii');
  out.writeUInt32BE(chunkSize, 4);
  out.writeUInt16BE(24, 8);        // dataOff
  out.writeUInt16BE(padSize, 10);  // padSize
  out[12] = 0;                     // chno
  out[13] = 0;
  out[14] = 0;
  out[15] = dataType;              // 0=stream, 1=header, 2=end, 3=metadata
  out.writeUInt32BE(frameTime >>> 0, 16);
  out.writeUInt32BE(frameRate >>> 0, 20);
  out.writeUInt32BE(0, 24);
  out.writeUInt32BE(0, 28);
  payload.copy(out, 32);
  return out;
}

const END_HEADER   = Buffer.from('#HEADER END     ===============\0', 'ascii');
const END_METADATA = Buffer.from('#METADATA END   ===============\0', 'ascii');
const END_CONTENTS = Buffer.from('#CONTENTS END   ===============\0', 'ascii');

function findFfmpeg(binName) {
  const probe = spawnSync(binName, ['-version'], { encoding: 'utf8' });
  if (probe.status === 0) return binName;
  const localAppData = process.env.LOCALAPPDATA || path.join(os.homedir(), 'AppData', 'Local');
  const wingetLink = path.join(localAppData, 'Microsoft', 'WinGet', 'Links', binName + '.exe');
  if (fs.existsSync(wingetLink)) return wingetLink;
  throw new Error(`${binName} tidak ditemukan di PATH maupun WinGet Links. Install FFmpeg terlebih dahulu.`);
}

// Split raw MPEG-1 elementary stream into per-picture access units (keyframe chunks begin at 00 00 01 B3)
function splitMpeg1Frames(m1vBuf) {
  const starts = [];
  let inSeqPrefix = false;
  for (let i = 0; i <= m1vBuf.length - 4; i++) {
    if (m1vBuf[i] === 0 && m1vBuf[i + 1] === 0 && m1vBuf[i + 2] === 1) {
      const code = m1vBuf[i + 3];
      if (code === 0xb3) {
        starts.push({ off: i, isKey: true });
        inSeqPrefix = true;
      } else if (code === 0x00) {
        if (inSeqPrefix) {
          inSeqPrefix = false; // This I-picture belongs to the 0xB3 chunk that already started
        } else {
          starts.push({ off: i, isKey: false });
        }
      }
    }
  }
  if (starts.length === 0) throw new Error('Tidak ada frame MPEG-1 ditemukan di stream .m1v');

  const frames = [];
  for (let i = 0; i < starts.length; i++) {
    const end = (i + 1 < starts.length) ? starts[i + 1].off : m1vBuf.length;
    let data = m1vBuf.subarray(starts[i].off, end);
    if (i === starts.length - 1) {
      // Ensure MPEG-1 Sequence End Code (00 00 01 B7) at end of final frame (matches Konami pv.usm)
      const tail = data.length >= 4 ? data.subarray(data.length - 4) : Buffer.alloc(0);
      if (!(tail[0] === 0 && tail[1] === 0 && tail[2] === 1 && tail[3] === 0xb7)) {
        data = Buffer.concat([data, Buffer.from([0x00, 0x00, 0x01, 0xb7])]);
      }
    }
    frames.push({ data, isKey: starts[i].isKey });
  }
  return frames;
}

// Parse FFmpeg CRI ADX output and upgrade header to exact Konami PES 2017 288-byte ADX v4 format
function parseAndPrepareAdx(adxBuf) {
  if (adxBuf.length < 36 || adxBuf.readUInt16BE(0) !== 0x8000) {
    throw new Error('Header ADX tidak valid');
  }
  const origCopyrightOff = adxBuf.readUInt16BE(2);
  const origHdrSize = origCopyrightOff + 4;
  const encodingType = adxBuf[4];
  const blockSize = adxBuf[5];
  const bitdepth = adxBuf[6];
  const channels = adxBuf[7];
  const sampleRate = adxBuf.readUInt32BE(8);
  const totalSamples = adxBuf.readUInt32BE(12);
  const highpassFreq = adxBuf.readUInt16BE(16);

  if (encodingType !== 3 || blockSize !== 18 || bitdepth !== 4 || channels !== 2 || sampleRate !== 48000) {
    throw new Error(`Parameter ADX tidak sesuai PES 2017: enc=${encodingType}, blk=${blockSize}, bits=${bitdepth}, ch=${channels}, sr=${sampleRate}`);
  }

  let body = adxBuf.subarray(origHdrSize);
  let footer = Buffer.from('8001000e0000000000000000000000000000', 'hex');
  if (body.length >= 18 && body[body.length - 18] === 0x80 && body[body.length - 17] === 0x01) {
    footer = Buffer.from(body.subarray(body.length - 18));
    body = body.subarray(0, body.length - 18);
  }
  if (body.length % 36 !== 0) {
    throw new Error(`Ukuran payload ADX stereo (${body.length}) bukan kelipatan 36 byte`);
  }

  // Build exact 288-byte Konami PES 2017 ADX v4 header (copyrightOff=284, version=4, "(c)CRI")
  const hdr288 = Buffer.alloc(288, 0);
  hdr288.writeUInt16BE(0x8000, 0);
  hdr288.writeUInt16BE(284, 2);
  hdr288[4] = 3;
  hdr288[5] = 18;
  hdr288[6] = 4;
  hdr288[7] = 2;
  hdr288.writeUInt32BE(sampleRate, 8);
  hdr288.writeUInt32BE(totalSamples, 12);
  hdr288.writeUInt16BE(highpassFreq, 16);
  hdr288[18] = 4; // ADX version 4 (initial history bytes 20..281 are 0)
  hdr288[19] = 0; // flags
  hdr288.write('(c)CRI', 282, 'ascii');

  return { header: hdr288, body, footer, sampleRate, totalSamples, channels };
}

function buildUsm(m1vBuf, adxInfo, outUsmPath, opts = {}) {
  const width = opts.width || 1280;
  const height = opts.height || 720;
  const framerateN = opts.framerateN || 29970;
  const framerateD = opts.framerateD || 1000;
  const chunkFrameRate = Math.round((framerateN * 100) / framerateD); // 2997 for 29.97fps
  const outBaseName = path.basename(outUsmPath);
  const srcStem = path.basename(outUsmPath, path.extname(outUsmPath));
  const hasAudio = Boolean(adxInfo);

  const frames = splitMpeg1Frames(m1vBuf);
  const totalFrames = frames.length;
  const totalM1vBytes = frames.reduce((s, f) => s + f.data.length, 0);
  const maxSfvPay = frames.reduce((m, f) => Math.max(m, f.data.length), 0);
  const maxSfvChunkSize = align32(32 + maxSfvPay);
  const keyFrameCount = frames.filter(f => f.isKey).length;

  // Schemas cloned directly from Konami PES 2017 dt70_win.cpk -> movie/pv.usm
  const cridCols = [
    { name: 'fmtver',   type: 4 },
    { name: 'filename', type: 10 },
    { name: 'filesize', type: 4 },
    { name: 'datasize', type: 4 },
    { name: 'stmid',    type: 4 },
    { name: 'chno',     type: 2 },
    { name: 'minchk',   type: 2 },
    { name: 'minbuf',   type: 4 },
    { name: 'avbps',    type: 4 }
  ];
  const sfvHdrCols = [
    { name: 'width',            type: 4 },
    { name: 'height',           type: 4 },
    { name: 'mat_width',        type: 4 },
    { name: 'mat_height',       type: 4 },
    { name: 'disp_width',       type: 4 },
    { name: 'disp_height',      type: 4 },
    { name: 'scrn_width',       type: 4 },
    { name: 'mpeg_dcprec',      type: 0 },
    { name: 'mpeg_codec',       type: 0 },
    { name: 'alpha_type',       type: 4 },
    { name: 'total_frames',     type: 4 },
    { name: 'framerate_n',      type: 4 },
    { name: 'framerate_d',      type: 4 },
    { name: 'metadata_count',   type: 4 },
    { name: 'metadata_size',    type: 4 },
    { name: 'ixsize',           type: 4 },
    { name: 'pre_padding',      type: 4 },
    { name: 'max_picture_size', type: 4 },
    { name: 'color_space',      type: 4 },
    { name: 'picture_type',     type: 4 }
  ];
  const sfaHdrCols = [
    { name: 'audio_codec',    type: 0 },
    { name: 'sampling_rate',  type: 4 },
    { name: 'total_samples',  type: 4 },
    { name: 'num_channels',   type: 0 },
    { name: 'metadata_count', type: 4 },
    { name: 'metadata_size',  type: 4 },
    { name: 'ixsize',         type: 4 }
  ];
  const seekCols = [
    { name: 'ofs_byte',  type: 6 },
    { name: 'ofs_frmid', type: 5 },
    { name: 'num_skip',  type: 3 },
    { name: 'resv',      type: 3 }
  ];

  // Pass 1: Measure exact header & metadata section sizes
  const dummySeekRows = Array.from({ length: keyFrameCount }, () => ({
    ofs_byte: 0, ofs_frmid: 0, num_skip: 0, resv: 0
  }));
  const dummySeekChunk = makeUsmChunk('@SFV', 3, 0, 30, buildUsmUtf('VIDEO_SEEKINFO', seekCols, dummySeekRows));
  const seekChunkTotalSize = dummySeekChunk.length;

  const sfvHdrChunk = makeUsmChunk('@SFV', 1, 0, 30, buildUsmUtf('VIDEO_HDRINFO', sfvHdrCols, [{
    width, height, mat_width: width, mat_height: height, disp_width: width, disp_height: height,
    scrn_width: 0, mpeg_dcprec: 11, mpeg_codec: 1, alpha_type: 0,
    total_frames: totalFrames, framerate_n: framerateN, framerate_d: framerateD,
    metadata_count: 1, metadata_size: seekChunkTotalSize, ixsize: maxSfvChunkSize,
    pre_padding: 0, max_picture_size: 0, color_space: 0, picture_type: 0
  }]));

  const sfaMinBuf = 27860;
  const sfaHdrChunk = hasAudio
    ? makeUsmChunk('@SFA', 1, 0, 30, buildUsmUtf('AUDIO_HDRINFO', sfaHdrCols, [{
        audio_codec: 2,
        sampling_rate: adxInfo.sampleRate,
        total_samples: adxInfo.totalSamples,
        num_channels: adxInfo.channels,
        metadata_count: 0,
        metadata_size: 0,
        ixsize: sfaMinBuf
      }]))
    : null;

  const sfvHdrEnd = makeUsmChunk('@SFV', 2, 0, 30, END_HEADER);
  const sfaHdrEnd = hasAudio ? makeUsmChunk('@SFA', 2, 0, 30, END_HEADER) : null;
  const sfvMetaEnd = makeUsmChunk('@SFV', 2, 0, 30, END_METADATA);

  const cridTotalSize = 2048; // Konami pads CRID to 2048 bytes
  let headerSectionSize = cridTotalSize + sfvHdrChunk.length + (sfaHdrChunk ? sfaHdrChunk.length : 0)
    + sfvHdrEnd.length + (sfaHdrEnd ? sfaHdrEnd.length : 0)
    + seekChunkTotalSize + sfvMetaEnd.length;

  // Build interleaved @SFV / @SFA stream chunks & collect exact seek byte offsets
  const streamChunks = [];
  const seekRows = [];
  let curOff = headerSectionSize;
  let emittedBlocks = 0;
  let audioBytePos = 0;
  const totalAudioBytes = hasAudio ? adxInfo.body.length : 0;

  for (let i = 0; i < totalFrames; i++) {
    const ft = i * 100;
    if (frames[i].isKey) {
      seekRows.push({ ofs_byte: curOff, ofs_frmid: i, num_skip: 0, resv: 0 });
    }
    const vChunk = makeUsmChunk('@SFV', 0, ft, chunkFrameRate, frames[i].data);
    streamChunks.push(vChunk);
    curOff += vChunk.length;

    if (hasAudio) {
      if (i === 0) {
        const aHdrChunk = makeUsmChunk('@SFA', 0, 0, chunkFrameRate, adxInfo.header);
        streamChunks.push(aHdrChunk);
        curOff += aHdrChunk.length;
      }
      // Exact Bresenham stereo ADX pacing (36 bytes = 32 stereo samples) matching Konami pv.usm
      const targetBlocks = Math.floor(((i + 1) * adxInfo.sampleRate * framerateD) / (framerateN * 32));
      const wantBlocks = Math.max(0, targetBlocks - emittedBlocks);
      const wantBytes = Math.min(totalAudioBytes - audioBytePos, wantBlocks * 36);
      if (wantBytes > 0) {
        const aChunk = makeUsmChunk('@SFA', 0, ft, chunkFrameRate, adxInfo.body.subarray(audioBytePos, audioBytePos + wantBytes));
        streamChunks.push(aChunk);
        curOff += aChunk.length;
        audioBytePos += wantBytes;
        emittedBlocks += wantBytes / 36;
      }
    }
  }

  // Video contents end
  const sfvEndChunk = makeUsmChunk('@SFV', 2, 0, 30, END_CONTENTS);
  streamChunks.push(sfvEndChunk);
  curOff += sfvEndChunk.length;

  // Drain any remaining audio + ADX footer + Audio contents end
  if (hasAudio) {
    let tailFrameIdx = totalFrames;
    while (audioBytePos < totalAudioBytes) {
      const sliceLen = Math.min(1800, totalAudioBytes - audioBytePos);
      const aChunk = makeUsmChunk('@SFA', 0, tailFrameIdx * 100, chunkFrameRate, adxInfo.body.subarray(audioBytePos, audioBytePos + sliceLen));
      streamChunks.push(aChunk);
      curOff += aChunk.length;
      audioBytePos += sliceLen;
      tailFrameIdx++;
    }
    const aFootChunk = makeUsmChunk('@SFA', 0, tailFrameIdx * 100, chunkFrameRate, adxInfo.footer);
    streamChunks.push(aFootChunk);
    curOff += aFootChunk.length;

    const sfaEndChunk = makeUsmChunk('@SFA', 2, 0, 30, END_CONTENTS);
    streamChunks.push(sfaEndChunk);
    curOff += sfaEndChunk.length;
  }

  const totalFileSize = curOff;
  const durationSec = (totalFrames * framerateD) / framerateN;
  const totalAdxBytes = hasAudio ? (adxInfo.header.length + adxInfo.body.length + adxInfo.footer.length) : 0;
  const videoAvbps = Math.round((totalM1vBytes * 8) / durationSec);
  const audioAvbps = hasAudio ? Math.round((totalAdxBytes * 8) / durationSec) : 0;
  const totalAvbps = Math.round((totalFileSize * 8) / durationSec);
  const cridMinBuf = align2048(maxSfvChunkSize + (hasAudio ? sfaMinBuf : 0) + 102400);

  // Pass 2: Build final VIDEO_SEEKINFO and CRID chunks
  const realSeekChunk = makeUsmChunk('@SFV', 3, 0, 30, buildUsmUtf('VIDEO_SEEKINFO', seekCols, seekRows));
  if (realSeekChunk.length !== seekChunkTotalSize) {
    throw new Error('VIDEO_SEEKINFO chunk size mismatch between passes');
  }

  const cridRows = [
    { fmtver: 0, filename: outBaseName, filesize: totalFileSize, datasize: 0, stmid: 0, chno: 65535, minchk: 1, minbuf: cridMinBuf, avbps: totalAvbps },
    { fmtver: 0, filename: srcStem + '.avi', filesize: totalM1vBytes, datasize: 0, stmid: 0x40534656, chno: 0, minchk: 3, minbuf: maxSfvPay, avbps: videoAvbps }
  ];
  if (hasAudio) {
    cridRows.push({ fmtver: 0, filename: srcStem + '.wav', filesize: totalAdxBytes, datasize: 0, stmid: 0x40534641, chno: 0, minchk: 1, minbuf: sfaMinBuf, avbps: audioAvbps });
  }
  const cridChunk = makeUsmChunk('CRID', 1, 0, 30, buildUsmUtf('CRIUSF_DIR_STREAM', cridCols, cridRows), cridTotalSize);
  if (cridChunk.length !== cridTotalSize) {
    throw new Error('CRID chunk exceeded 2048 bytes');
  }

  // Write final .usm file
  fs.mkdirSync(path.dirname(outUsmPath), { recursive: true });
  const fd = fs.openSync(outUsmPath, 'w');
  try {
    fs.writeSync(fd, cridChunk);
    fs.writeSync(fd, sfvHdrChunk);
    if (sfaHdrChunk) fs.writeSync(fd, sfaHdrChunk);
    fs.writeSync(fd, sfvHdrEnd);
    if (sfaHdrEnd) fs.writeSync(fd, sfaHdrEnd);
    fs.writeSync(fd, realSeekChunk);
    fs.writeSync(fd, sfvMetaEnd);
    for (const c of streamChunks) fs.writeSync(fd, c);
  } finally {
    fs.closeSync(fd);
  }

  return {
    totalFileSize,
    totalFrames,
    keyFrameCount,
    durationSec: +durationSec.toFixed(2),
    videoAvbps,
    audioAvbps,
    hasAudio,
    totalSamples: hasAudio ? adxInfo.totalSamples : 0
  };
}

// Independently verify structural integrity + seek offsets + FFmpeg decode of the generated .usm
function verifyUsm(usmPath, ffmpegBin, ffprobeBin) {
  const buf = fs.readFileSync(usmPath);
  let off = 0, sfvCount = 0, sfaCount = 0;
  let seekTable = [];
  let videoHdr = null, audioHdr = null, cridHdr = null;
  const sfvOffsets = new Map();

  while (off + 32 <= buf.length) {
    const stmid = buf.subarray(off, off + 4).toString('ascii');
    const chunkSize = buf.readUInt32BE(off + 4);
    const dOff = buf.readUInt16BE(off + 8);
    const pad = buf.readUInt16BE(off + 10);
    const dataType = buf[off + 15];
    const pay = buf.subarray(off + 8 + dOff, off + 8 + chunkSize - pad);

    if (off % 32 !== 0) throw new Error('Chunk not 32-byte aligned at ' + off);
    if (dataType === 1) {
      const rows = parseUtf(pay);
      if (stmid === 'CRID') cridHdr = rows;
      else if (stmid === '@SFV') videoHdr = rows[0];
      else if (stmid === '@SFA') audioHdr = rows[0];
    } else if (dataType === 3 && stmid === '@SFV') {
      seekTable = parseUtf(pay);
    } else if (dataType === 0) {
      if (stmid === '@SFV') {
        sfvOffsets.set(off, { frameIdx: sfvCount, startsWithSeq: pay[0]===0 && pay[1]===0 && pay[2]===1 && pay[3]===0xb3 });
        sfvCount++;
      } else if (stmid === '@SFA') {
        sfaCount++;
      }
    }
    off += 8 + chunkSize;
  }

  if (off !== buf.length) throw new Error(`USM trailing bytes: parsed ${off} != ${buf.length}`);
  if (!cridHdr || cridHdr[0].filesize !== buf.length) throw new Error('CRID filesize mismatch');
  if (!videoHdr || videoHdr.total_frames !== sfvCount) throw new Error(`Frame count mismatch: hdr=${videoHdr?.total_frames} vs chunks=${sfvCount}`);
  for (const s of seekTable) {
    const target = sfvOffsets.get(s.ofs_byte);
    if (!target || target.frameIdx !== s.ofs_frmid || !target.startsWithSeq) {
      throw new Error(`Invalid seek entry: ofs_byte=${s.ofs_byte} ofs_frmid=${s.ofs_frmid}`);
    }
  }

  // Decode entire .usm through FFmpeg native USM demuxer (video + audio) to confirm 0 fatal decode errors!
  const dec = spawnSync(ffmpegBin, ['-v', 'error', '-i', usmPath, '-f', 'null', '-'], { encoding: 'utf8' });
  const fatalStderr = (dec.stderr || '').split(/\r?\n/).filter(l => /error|invalid|corrupt|failed/i.test(l)).join('\n');
  if (dec.status !== 0 || fatalStderr.length > 0) {
    throw new Error('FFmpeg USM decode verification failed:\n' + (dec.stderr || 'exit ' + dec.status));
  }

  const prb = spawnSync(ffprobeBin, ['-v', 'error', '-show_entries', 'stream=codec_type,codec_name,width,height,sample_rate,channels', '-of', 'json', usmPath], { encoding: 'utf8' });
  if (prb.status !== 0) {
    throw new Error('FFprobe verification failed:\n' + (prb.stderr || 'exit ' + prb.status));
  }
  const probed = JSON.parse(prb.stdout || '{}');
  return { sfvCount, sfaCount, seekEntries: seekTable.length, videoHdr, audioHdr, probedStreams: probed?.streams || [] };
}

module.exports = { buildUsm, verifyUsm, splitMpeg1Frames, parseAndPrepareAdx };

if (require.main === module) {
  const MOD_ROOT = path.resolve(__dirname, '..');
  const args = process.argv.slice(2);
  function getArg(flag, defVal) {
    const idx = args.indexOf(flag);
    return (idx >= 0 && idx + 1 < args.length) ? args[idx + 1] : defVal;
  }
  const target = getArg('--target', 'pv').toLowerCase();
  const defaultOut = target === 'wepes_ci'
    ? path.join(MOD_ROOT, 'workspace/staging', 'movie', 'WEPES_CI.usm')
    : path.join(MOD_ROOT, 'workspace/staging', 'movie', 'pv.usm');
  const rawIntro  = path.join(MOD_ROOT, 'assets', 'intro_video.mp4');
  const esrbIntro = path.join(MOD_ROOT, 'assets', 'esrb_rating_e_intro.mp4');
  const defaultIn = (target === 'wepes_ci') ? esrbIntro : rawIntro;
  const inputPath = path.resolve(getArg('--input', defaultIn));
  const outputPath = path.resolve(getArg('--output', defaultOut));
  const bitrate = getArg('--bitrate', '8500k');
  const startSec = getArg('--start', null);
  const durationSec = getArg('--duration', null);
  const skipBlank = args.includes('--skip-blank');
  const noAudio = skipBlank || args.includes('--no-audio');

  if (!skipBlank && !fs.existsSync(inputPath)) {
    console.error('File video input tidak ditemukan:', inputPath);
    process.exit(1);
  }

  const ffmpegBin = findFfmpeg('ffmpeg');
  const ffprobeBin = findFfmpeg('ffprobe');
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'pes2017_usm_'));
  const m1vPath = path.join(tmpDir, 'video.m1v');
  const adxPath = path.join(tmpDir, 'audio.adx');

  try {
    let framerateN = 29970;
    let framerateD = 1000;

    if (skipBlank) {
      // Instant-skip valid 2-frame black MPEG-1 @ 30fps (matching Konami WEPES_CI.usm schema, ~0.07s, zero crash)
      framerateN = 30000;
      framerateD = 1000;
      console.log(`Generating instant-skip 2-frame blank MPEG-1 (1280x720, 30fps) untuk ${path.basename(outputPath)}...`);
      const vRes = spawnSync(ffmpegBin, [
        '-y', '-v', 'error',
        '-f', 'lavfi', '-i', 'color=c=black:s=1280x720:r=30:d=0.1',
        '-frames:v', '2',
        '-an',
        '-c:v', 'mpeg1video',
        '-pix_fmt', 'yuv420p',
        '-g', '1', '-bf', '0',
        '-b:v', '1000k',
        '-f', 'mpeg1video',
        m1vPath
      ], { encoding: 'utf8' });
      if (vRes.status !== 0) throw new Error('FFmpeg blank MPEG-1 encode failed:\n' + vRes.stderr);
    } else {
      const isWepes = (target === 'wepes_ci');
      framerateN = isWepes ? 30000 : 29970;
      framerateD = 1000;
      const fpsArg = isWepes ? '30' : '30000/1001';
      console.log(`Encoding MPEG-1 (1280x720, ${isWepes ? '30' : '29.97'}fps, closed GOP=13, ${bitrate}) dari ${path.basename(inputPath)}...`);
      const vArgs = ['-y', '-v', 'error', '-i', inputPath];
      if (startSec) vArgs.push('-ss', startSec);
      if (durationSec) vArgs.push('-t', durationSec);
      const brMatch = /^(\d+(?:\.\d+)?)\s*([kKmM])?$/.exec(String(bitrate).trim());
      const brKbps = brMatch ? Math.round(parseFloat(brMatch[1]) * (brMatch[2] && brMatch[2].toLowerCase() === 'm' ? 1000 : 1)) : 8500;
      const maxRateKbps = Math.max(10000, Math.round(brKbps * 1.2));
      const bufSizeKbps = Math.max(1835, Math.round(maxRateKbps * 0.25));
      vArgs.push(
        '-an',
        '-c:v', 'mpeg1video',
        '-vf', `scale=1280:720:force_original_aspect_ratio=decrease:flags=lanczos,pad=1280:720:(ow-iw)/2:(oh-ih)/2:black,setsar=1,fps=${fpsArg}`,
        '-pix_fmt', 'yuv420p',
        '-g', '13', '-bf', '2', '-sc_threshold', '1000000000', '-flags', '+cgop',
        '-b:v', `${brKbps}k`, '-maxrate', `${maxRateKbps}k`, '-bufsize', `${bufSizeKbps}k`,
        '-f', 'mpeg1video',
        m1vPath
      );
      const vRes = spawnSync(ffmpegBin, vArgs, { encoding: 'utf8' });
      if (vRes.status !== 0) throw new Error('FFmpeg MPEG-1 encode failed:\n' + vRes.stderr);
    }

    let adxInfo = null;
    if (!noAudio) {
      // Check if input actually has an audio stream
      const prbA = spawnSync(ffprobeBin, ['-v', 'error', '-select_streams', 'a', '-show_entries', 'stream=index', '-of', 'csv=p=0', inputPath], { encoding: 'utf8' });
      if (prbA.status === 0 && prbA.stdout && prbA.stdout.trim().length > 0) {
        console.log('Encoding CRI ADX audio (48kHz Stereo, ADX v4 288-byte header)...');
        const aArgs = ['-y', '-v', 'error', '-i', inputPath];
        if (startSec) aArgs.push('-ss', startSec);
        if (durationSec) aArgs.push('-t', durationSec);
        aArgs.push('-vn', '-c:a', 'adpcm_adx', '-ar', '48000', '-ac', '2', '-f', 'adx', adxPath);
        const aRes = spawnSync(ffmpegBin, aArgs, { encoding: 'utf8' });
        if (aRes.status !== 0) throw new Error('FFmpeg ADX encode failed:\n' + aRes.stderr);
        const rawAdx = fs.existsSync(adxPath) ? fs.readFileSync(adxPath) : Buffer.alloc(0);
        if (rawAdx.length >= 36) {
          const parsedAdx = parseAndPrepareAdx(rawAdx);
          if (parsedAdx.totalSamples > 0) {
            adxInfo = parsedAdx;
          } else {
            console.log('Peringatan: segmen audio 0 sample (start melebihi durasi audio); membuat USM video-only.');
          }
        }
      } else {
        console.log('Input tidak memiliki track audio; membuat USM video-only.');
      }
    }

    console.log('Muxing CRI Sofdec2 .usm...');
    const m1vBuf = fs.readFileSync(m1vPath);
    const meta = buildUsm(m1vBuf, adxInfo, outputPath, { framerateN, framerateD });
    console.log('Verifying USM structure, seek table, and full FFmpeg stream decode...');
    const ver = verifyUsm(outputPath, ffmpegBin, ffprobeBin);

    const fpsLabel = (framerateN / framerateD).toFixed(2);
    console.log(`\nSelesai! ${path.basename(outputPath)} (${(meta.totalFileSize / 1024).toFixed(1)} KB / ${(meta.totalFileSize / 1024 / 1024).toFixed(2)} MB) berhasil dibuat & 100% terverifikasi:`);
    console.log(`  Output : ${outputPath}`);
    console.log(`  Video  : ${ver.videoHdr.width}x${ver.videoHdr.height} MPEG-1, ${meta.totalFrames} frames (${meta.durationSec}s @ ${fpsLabel}fps), ${ver.seekEntries} GOP seek points, ${(meta.videoAvbps/1e6).toFixed(2)} Mbps`);
    if (meta.hasAudio) {
      console.log(`  Audio  : CRI ADX v4, ${ver.audioHdr.sampling_rate} Hz, ${ver.audioHdr.num_channels}ch, ${meta.totalSamples} samples, ${ver.sfaCount} chunks`);
    }
    console.log(`  FFprobe: ${JSON.stringify(ver.probedStreams)}`);
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
}
