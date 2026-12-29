<#
  PES 2017 Texture (.bin) Compiler
  Converts PNG artwork -> ARGB8888 (0x11221015), Konami DXT1 (0x11221016), or Konami DXT5 (0x1122101A) TXDT
                       -> Fast Hash-Chain LZSS0 (100% round-trip verified) -> TXP2 -> WESYS (zlib) .bin
#>
param(
    [string]$Filter = ''
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\pes2017_tex_lib.ps1"

if (-not ([System.Management.Automation.PSTypeName]'Pes2017BinCompiler').Type) {
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.IO.Compression;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class Pes2017BinCompiler {
    // Standard Haruhiko Okumura LZSS0 decompressor (ring=4096 init 0x00, r=0xFEE, LSB flags)
    public static byte[] DecompressLzss0(byte[] src, int srcOff, int srcLen, int expectedSize) {
        byte[] output = new byte[expectedSize];
        byte[] ring = new byte[4096];
        int r = 0xFEE;
        int ip = srcOff, ipEnd = srcOff + srcLen, op = 0;
        int flags = 0, bits = 0;
        while (op < expectedSize && ip < ipEnd) {
            if (bits == 0) { flags = src[ip++]; bits = 8; }
            if ((flags & 1) != 0) {
                byte b = src[ip++];
                output[op++] = b;
                ring[r] = b; r = (r + 1) & 0xFFF;
            } else {
                if (ip + 1 >= ipEnd) break;
                int b1 = src[ip++];
                int b2 = src[ip++];
                int pos = b1 | ((b2 & 0xF0) << 4);
                int len = (b2 & 0x0F) + 3;
                for (int k = 0; k < len && op < expectedSize; k++) {
                    byte b = ring[(pos + k) & 0xFFF];
                    output[op++] = b;
                    ring[r] = b; r = (r + 1) & 0xFFF;
                }
            }
            flags >>= 1; bits--;
        }
        if (op != expectedSize) throw new Exception("LZSS0 decompress mismatch: " + op + " != " + expectedSize);
        return output;
    }

    // Fast hash-chain LZSS0 compressor producing 100% spec-compliant streams for PES 2017 TXDT
    public static byte[] CompressLzss0(byte[] data) {
        int n = data.Length;
        byte[] ring = new byte[4096];
        int r = 0xFEE;

        // Hash chain indexed by 3-byte hash -> most recent absolute input index (valid if within 4095 bytes)
        const int HASH_SIZE = 32768;
        int[] head = new int[HASH_SIZE];
        int[] prev = new int[n];
        for (int i = 0; i < HASH_SIZE; i++) head[i] = -1;

        MemoryStream ms = new MemoryStream(n / 2 + 1024);
        byte[] chunk = new byte[17];
        int chunkPos = 1;
        int flagByte = 0;
        int flagBit = 0;

        int pos = 0;
        while (pos < n) {
            int bestLen = 0;
            int bestRingPos = 0;

            if (pos + 3 <= n) {
                int h = ((data[pos] << 5) ^ (data[pos + 1] << 2) ^ data[pos + 2]) & (HASH_SIZE - 1);
                int maxLen = Math.Min(18, n - pos);

                // Special check: all-zero run against untouched zero-initialized ring region (safe while pos < 4000)
                if (pos < 4000 && data[pos] == 0 && data[pos + 1] == 0 && data[pos + 2] == 0) {
                    int zlen = 3;
                    while (zlen < maxLen && data[pos + zlen] == 0) zlen++;
                    bestLen = zlen;
                    bestRingPos = (r + 24) & 0xFFF;
                }

                int cur = head[h];
                int checks = 0;
                while (cur >= 0 && (pos - cur) <= 4077 && checks < 32) {
                    if (data[cur] == data[pos] && data[cur + 1] == data[pos + 1] && data[cur + 2] == data[pos + 2]) {
                        int l = 3;
                        while (l < maxLen && data[cur + l] == data[pos + l]) l++;
                        if (l > bestLen) {
                            bestLen = l;
                            bestRingPos = (r - (pos - cur)) & 0xFFF;
                            if (bestLen == 18) break;
                        }
                    }
                    cur = prev[cur];
                    checks++;
                }
            }

            if (bestLen >= 3) {
                // Backreference (flag bit = 0)
                chunk[chunkPos++] = (byte)(bestRingPos & 0xFF);
                chunk[chunkPos++] = (byte)(((bestRingPos >> 4) & 0xF0) | ((bestLen - 3) & 0x0F));
                for (int k = 0; k < bestLen; k++) {
                    if (pos + 3 <= n) {
                        int h2 = ((data[pos] << 5) ^ (data[pos + 1] << 2) ^ data[pos + 2]) & (HASH_SIZE - 1);
                        prev[pos] = head[h2];
                        head[h2] = pos;
                    }
                    ring[r] = data[pos];
                    r = (r + 1) & 0xFFF;
                    pos++;
                }
            } else {
                // Literal byte (flag bit = 1)
                flagByte |= (1 << flagBit);
                chunk[chunkPos++] = data[pos];
                if (pos + 3 <= n) {
                    int h2 = ((data[pos] << 5) ^ (data[pos + 1] << 2) ^ data[pos + 2]) & (HASH_SIZE - 1);
                    prev[pos] = head[h2];
                    head[h2] = pos;
                }
                ring[r] = data[pos];
                r = (r + 1) & 0xFFF;
                pos++;
            }

            flagBit++;
            if (flagBit == 8) {
                chunk[0] = (byte)flagByte;
                ms.Write(chunk, 0, chunkPos);
                chunkPos = 1;
                flagByte = 0;
                flagBit = 0;
            }
        }
        if (flagBit > 0) {
            chunk[0] = (byte)flagByte;
            ms.Write(chunk, 0, chunkPos);
        }
        return ms.ToArray();
    }

    static byte[] ZlibInflate(byte[] src, int offset) {
        // Skip 2-byte zlib header (78 xx), inflate raw deflate stream
        using (var ms = new MemoryStream(src, offset + 2, src.Length - offset - 2))
        using (var ds = new DeflateStream(ms, CompressionMode.Decompress))
        using (var outMs = new MemoryStream()) {
            ds.CopyTo(outMs);
            return outMs.ToArray();
        }
    }

    static byte[] ZlibDeflate(byte[] raw) {
        using (var outMs = new MemoryStream()) {
            // Standard zlib header (0x78 0xDA = level 9 deflate)
            outMs.WriteByte(0x78);
            outMs.WriteByte(0xDA);
            using (var ds = new DeflateStream(outMs, CompressionLevel.Optimal, true)) {
                ds.Write(raw, 0, raw.Length);
            }
            // Adler-32 checksum (big-endian)
            uint a = 1, b = 0;
            for (int i = 0; i < raw.Length; i++) {
                a = (a + raw[i]) % 65521u;
                b = (b + a) % 65521u;
            }
            uint adler = (b << 16) | a;
            outMs.WriteByte((byte)((adler >> 24) & 0xFF));
            outMs.WriteByte((byte)((adler >> 16) & 0xFF));
            outMs.WriteByte((byte)((adler >> 8) & 0xFF));
            outMs.WriteByte((byte)(adler & 0xFF));
            return outMs.ToArray();
        }
    }

    static uint ReadU32LE(byte[] b, int o) { return (uint)(b[o] | (b[o+1] << 8) | (b[o+2] << 16) | (b[o+3] << 24)); }
    static uint ReadU32BE(byte[] b, int o) { return ((uint)b[o] << 24) | ((uint)b[o+1] << 16) | ((uint)b[o+2] << 8) | b[o+3]; }
    static ushort ReadU16BE(byte[] b, int o) { return (ushort)((b[o] << 8) | b[o+1]); }
    static void WriteU32BE(byte[] b, int o, uint v) { b[o]=(byte)(v>>24); b[o+1]=(byte)(v>>16); b[o+2]=(byte)(v>>8); b[o+3]=(byte)v; }
    static void WriteU32LE(byte[] b, int o, uint v) { b[o]=(byte)v; b[o+1]=(byte)(v>>8); b[o+2]=(byte)(v>>16); b[o+3]=(byte)(v>>24); }

    static ushort PackRgb565(int r, int g, int b) {
        return (ushort)(((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3));
    }

    // High-quality perceptual BC1/DXT1 encoder with exact Konami PES 2017 16-bit word byte-swap (0x11221016)
    static void EncodeKonamiDxt1(byte[] bgra, int W, int H, byte[] dst, int dstOff) {
        int bxCount = W / 4, byCount = H / 4;
        int outPos = dstOff;
        int[] br = new int[16], bg = new int[16], bb = new int[16];
        int[,] pal = new int[4, 3];

        for (int by = 0; by < byCount; by++) {
            for (int bx = 0; bx < bxCount; bx++) {
                int minR = 255, minG = 255, minB = 255;
                int maxR = 0, maxG = 0, maxB = 0;
                int k = 0;
                for (int py = 0; py < 4; py++) {
                    int row = ((by * 4 + py) * W + bx * 4) * 4;
                    for (int px = 0; px < 4; px++) {
                        int b = bgra[row + px * 4];
                        int g = bgra[row + px * 4 + 1];
                        int r = bgra[row + px * 4 + 2];
                        br[k] = r; bg[k] = g; bb[k] = b; k++;
                        if (r < minR) minR = r; if (r > maxR) maxR = r;
                        if (g < minG) minG = g; if (g > maxG) maxG = g;
                        if (b < minB) minB = b; if (b > maxB) maxB = b;
                    }
                }

                // Bounding-box inset (1/16) reduces noise & gives smoother dark gradients
                int insR = (maxR - minR) >> 4;
                int insG = (maxG - minG) >> 4;
                int insB = (maxB - minB) >> 4;
                minR = Math.Min(255, minR + insR); maxR = Math.Max(0, maxR - insR);
                minG = Math.Min(255, minG + insG); maxG = Math.Max(0, maxG - insG);
                minB = Math.Min(255, minB + insB); maxB = Math.Max(0, maxB - insB);

                ushort c0 = PackRgb565(maxR, maxG, maxB);
                ushort c1 = PackRgb565(minR, minG, minB);

                uint bits = 0;
                if (c0 == c1) {
                    // Solid color block: index 0 always selects c0
                    bits = 0;
                } else {
                    if (c0 < c1) { ushort tmp = c0; c0 = c1; c1 = tmp; }
                    pal[0, 0] = ((c0 >> 11) & 31) * 255 / 31;
                    pal[0, 1] = ((c0 >> 5) & 63) * 255 / 63;
                    pal[0, 2] = (c0 & 31) * 255 / 31;
                    pal[1, 0] = ((c1 >> 11) & 31) * 255 / 31;
                    pal[1, 1] = ((c1 >> 5) & 63) * 255 / 63;
                    pal[1, 2] = (c1 & 31) * 255 / 31;
                    for (int ch = 0; ch < 3; ch++) {
                        pal[2, ch] = (2 * pal[0, ch] + pal[1, ch]) / 3;
                        pal[3, ch] = (pal[0, ch] + 2 * pal[1, ch]) / 3;
                    }
                    for (int i = 0; i < 16; i++) {
                        int bestIdx = 0;
                        int bestErr = int.MaxValue;
                        for (int p = 0; p < 4; p++) {
                            int dr = br[i] - pal[p, 0];
                            int dg = bg[i] - pal[p, 1];
                            int db = bb[i] - pal[p, 2];
                            int err = 2 * dr * dr + 4 * dg * dg + db * db;
                            if (err < bestErr) { bestErr = err; bestIdx = p; }
                        }
                        bits |= ((uint)bestIdx << (2 * i));
                    }
                }

                // Konami PES 2017 TXDT 0x11221016: 16-bit word byte-swapped DXT1 block
                dst[outPos]     = (byte)(c0 >> 8);
                dst[outPos + 1] = (byte)(c0 & 0xFF);
                dst[outPos + 2] = (byte)(c1 >> 8);
                dst[outPos + 3] = (byte)(c1 & 0xFF);
                dst[outPos + 4] = (byte)((bits >> 8) & 0xFF);
                dst[outPos + 5] = (byte)(bits & 0xFF);
                dst[outPos + 6] = (byte)((bits >> 24) & 0xFF);
                dst[outPos + 7] = (byte)((bits >> 16) & 0xFF);
                outPos += 8;
            }
        }
    }

    // High-quality BC3/DXT5 encoder with exact Konami PES 2017 16-bit word byte-swap (0x1122101A)
    static void EncodeKonamiDxt5(byte[] bgra, int W, int H, byte[] dst, int dstOff) {
        int bxCount = W / 4, byCount = H / 4;
        int outPos = dstOff;
        int[] br = new int[16], bg = new int[16], bb = new int[16], ba = new int[16];
        int[] aPal = new int[8];
        int[,] cPal = new int[4, 3];
        byte[] blk = new byte[16];

        for (int by = 0; by < byCount; by++) {
            for (int bx = 0; bx < bxCount; bx++) {
                int minA = 255, maxA = 0;
                int minR = 255, minG = 255, minB = 255;
                int maxR = 0, maxG = 0, maxB = 0;
                int visCount = 0;
                int k = 0;
                for (int py = 0; py < 4; py++) {
                    int row = ((by * 4 + py) * W + bx * 4) * 4;
                    for (int px = 0; px < 4; px++) {
                        int b = bgra[row + px * 4];
                        int g = bgra[row + px * 4 + 1];
                        int r = bgra[row + px * 4 + 2];
                        int a = bgra[row + px * 4 + 3];
                        br[k] = r; bg[k] = g; bb[k] = b; ba[k] = a; k++;
                        if (a < minA) minA = a; if (a > maxA) maxA = a;
                        if (a > 0) {
                            visCount++;
                            if (r < minR) minR = r; if (r > maxR) maxR = r;
                            if (g < minG) minG = g; if (g > maxG) maxG = g;
                            if (b < minB) minB = b; if (b > maxB) maxB = b;
                        }
                    }
                }

                // 1) BC3 8-step interpolated alpha block (blk[0..7])
                ulong aBits = 0;
                if (maxA == minA) {
                    blk[0] = (byte)maxA;
                    blk[1] = (byte)maxA;
                    aBits = 0;
                } else {
                    aPal[0] = maxA;
                    aPal[1] = minA;
                    for (int s = 1; s <= 6; s++) aPal[s + 1] = ((7 - s) * maxA + s * minA) / 7;
                    for (int i = 0; i < 16; i++) {
                        int bestAi = 0, bestErr = int.MaxValue;
                        for (int p = 0; p < 8; p++) {
                            int err = Math.Abs(ba[i] - aPal[p]);
                            if (err < bestErr) { bestErr = err; bestAi = p; }
                        }
                        aBits |= ((ulong)bestAi << (3 * i));
                    }
                    blk[0] = (byte)maxA;
                    blk[1] = (byte)minA;
                }
                blk[2] = (byte)(aBits & 0xFF);
                blk[3] = (byte)((aBits >> 8) & 0xFF);
                blk[4] = (byte)((aBits >> 16) & 0xFF);
                blk[5] = (byte)((aBits >> 24) & 0xFF);
                blk[6] = (byte)((aBits >> 32) & 0xFF);
                blk[7] = (byte)((aBits >> 40) & 0xFF);

                // 2) BC1 4-color block ignoring fully transparent pixels so anti-aliased edges stay clean (blk[8..15])
                ushort c0 = 0, c1 = 0;
                uint cBits = 0;
                if (visCount > 0) {
                    int insR = (maxR - minR) >> 4, insG = (maxG - minG) >> 4, insB = (maxB - minB) >> 4;
                    minR = Math.Min(255, minR + insR); maxR = Math.Max(0, maxR - insR);
                    minG = Math.Min(255, minG + insG); maxG = Math.Max(0, maxG - insG);
                    minB = Math.Min(255, minB + insB); maxB = Math.Max(0, maxB - insB);
                    c0 = PackRgb565(maxR, maxG, maxB);
                    c1 = PackRgb565(minR, minG, minB);
                    if (c0 != c1) {
                        if (c0 < c1) { ushort tmp = c0; c0 = c1; c1 = tmp; }
                        cPal[0, 0] = ((c0 >> 11) & 31) * 255 / 31;
                        cPal[0, 1] = ((c0 >> 5) & 63) * 255 / 63;
                        cPal[0, 2] = (c0 & 31) * 255 / 31;
                        cPal[1, 0] = ((c1 >> 11) & 31) * 255 / 31;
                        cPal[1, 1] = ((c1 >> 5) & 63) * 255 / 63;
                        cPal[1, 2] = (c1 & 31) * 255 / 31;
                        for (int ch = 0; ch < 3; ch++) {
                            cPal[2, ch] = (2 * cPal[0, ch] + cPal[1, ch]) / 3;
                            cPal[3, ch] = (cPal[0, ch] + 2 * cPal[1, ch]) / 3;
                        }
                        for (int i = 0; i < 16; i++) {
                            if (ba[i] == 0) continue;
                            int bestCi = 0, bestErr = int.MaxValue;
                            for (int p = 0; p < 4; p++) {
                                int dr = br[i] - cPal[p, 0], dg = bg[i] - cPal[p, 1], db = bb[i] - cPal[p, 2];
                                int err = 2 * dr * dr + 4 * dg * dg + db * db;
                                if (err < bestErr) { bestErr = err; bestCi = p; }
                            }
                            cBits |= ((uint)bestCi << (2 * i));
                        }
                    }
                }
                blk[8]  = (byte)(c0 & 0xFF);
                blk[9]  = (byte)(c0 >> 8);
                blk[10] = (byte)(c1 & 0xFF);
                blk[11] = (byte)(c1 >> 8);
                blk[12] = (byte)(cBits & 0xFF);
                blk[13] = (byte)((cBits >> 8) & 0xFF);
                blk[14] = (byte)((cBits >> 16) & 0xFF);
                blk[15] = (byte)((cBits >> 24) & 0xFF);

                // Konami PES 2017 TXDT 0x1122101A: 16-bit word byte-swapped BC3/DXT5 block
                for (int w = 0; w < 16; w += 2) {
                    dst[outPos + w]     = blk[w + 1];
                    dst[outPos + w + 1] = blk[w];
                }
                outPos += 16;
            }
        }
    }

    public static void CompileBin(string origBinPath, string pngPath, string outBinPath) {
        CompileBinMulti(origBinPath, new int[] { 0 }, new string[] { pngPath }, outBinPath);
    }

    // Generalized multi-texture TXP2 compiler supporting texCount >= 1 and replacing ANY subset of texture indices!
    public static void CompileBinMulti(string origBinPath, int[] texIndices, string[] pngPaths, string outBinPath) {
        if (!File.Exists(origBinPath)) throw new FileNotFoundException("Original backup bin not found", origBinPath);
        if (texIndices.Length != pngPaths.Length || texIndices.Length == 0) throw new ArgumentException("texIndices/pngPaths length mismatch");

        byte[] origPacked = File.ReadAllBytes(origBinPath);
        if (origPacked.Length < 16 || origPacked[3] != 'W' || origPacked[4] != 'E' || origPacked[5] != 'S' || origPacked[6] != 'Y' || origPacked[7] != 'S')
            throw new Exception("Not WESYS bin: " + origBinPath);

        byte[] origRaw = ZlibInflate(origPacked, 16);
        uint outerCount = ReadU32LE(origRaw, 0);
        if (outerCount != 1) throw new Exception("Unsupported multi-entry outer container (count=" + outerCount + ") in " + origBinPath);

        int txpOff = -1;
        for (int i = 0; i < Math.Min(256, origRaw.Length - 4); i++) {
            if (origRaw[i]=='T' && origRaw[i+1]=='X' && origRaw[i+2]=='P' && origRaw[i+3]=='2') { txpOff = i; break; }
        }
        if (txpOff < 0) throw new Exception("No TXP2 header in " + origBinPath);

        int texCount = (int)ReadU32BE(origRaw, txpOff + 0x18);
        if (texCount < 1 || texCount > 16) throw new Exception("Unsupported texCount=" + texCount + " in " + origBinPath);
        int origTxpSize = (int)ReadU32BE(origRaw, txpOff + 0x0c);
        int origNameOff = (int)ReadU32LE(origRaw, 16);
        bool hasTrailingName = (origNameOff >= txpOff + origTxpSize);

        int[] origOffs  = new int[texCount];
        int[] origSizes = new int[texCount];
        int maxEnd = 0;
        for (int t = 0; t < texCount; t++) {
            origSizes[t] = (int)ReadU32BE(origRaw, txpOff + 0x70 + t * 12);
            origOffs[t]  = (int)ReadU32BE(origRaw, txpOff + 0x74 + t * 12);
            if (origOffs[t] + origSizes[t] > maxEnd) maxEnd = origOffs[t] + origSizes[t];
        }
        int checkEnd = hasTrailingName ? origNameOff : origRaw.Length;
        for (int i = txpOff + maxEnd; i < checkEnd; i++) {
            if (origRaw[i] != 0) throw new Exception("Unexpected non-zero trailing data after TXP2 in " + origBinPath);
        }

        // Map target texIdx -> pngPath
        string[] replaceMap = new string[texCount];
        for (int k = 0; k < texIndices.Length; k++) {
            int ti = texIndices[k];
            if (ti < 0 || ti >= texCount) throw new Exception("texIdx " + ti + " out of range (texCount=" + texCount + ") in " + origBinPath);
            if (!File.Exists(pngPaths[k])) throw new FileNotFoundException("Source PNG not found", pngPaths[k]);
            replaceMap[ti] = pngPaths[k];
        }

        // Build each texture slot payload (replaced PNG -> TXDT -> LZSS0 verified, or verbatim original chunk)
        byte[][] payloads = new byte[texCount][];
        for (int t = 0; t < texCount; t++) {
            if (replaceMap[t] == null) {
                payloads[t] = new byte[origSizes[t]];
                Buffer.BlockCopy(origRaw, txpOff + origOffs[t], payloads[t], 0, origSizes[t]);
                continue;
            }
            int dOff = origOffs[t];
            int origUncomp = (int)ReadU32BE(origRaw, txpOff + dOff);
            int origComp   = (int)ReadU32BE(origRaw, txpOff + dOff + 4);
            byte[] origTxdt = DecompressLzss0(origRaw, txpOff + dOff + 8, origComp, origUncomp);
            if (origTxdt[0] != 'T' || origTxdt[1] != 'X' || origTxdt[2] != 'D' || origTxdt[3] != 'T')
                throw new Exception("Payload t" + t + " is not TXDT in " + origBinPath);
            int W = ReadU16BE(origTxdt, 16), H = ReadU16BE(origTxdt, 18);
            uint pixFmt = ReadU32BE(origTxdt, 20);
            bool isArgb = (pixFmt == 0x11221015u && origUncomp == 64 + W * H * 4);
            bool isDxt1 = (pixFmt == 0x11221016u && (W % 4 == 0) && (H % 4 == 0) && origUncomp == 64 + (W / 4) * (H / 4) * 8);
            bool isDxt5 = (pixFmt == 0x1122101Au && (W % 4 == 0) && (H % 4 == 0) && origUncomp == 64 + (W / 4) * (H / 4) * 16);
            if (!isArgb && !isDxt1 && !isDxt5)
                throw new Exception("Unsupported TXDT format 0x" + pixFmt.ToString("X8") + " in " + origBinPath + " t" + t);

            byte[] newTxdt = new byte[origUncomp];
            Buffer.BlockCopy(origTxdt, 0, newTxdt, 0, 64);

            using (Bitmap srcBmp = new Bitmap(replaceMap[t])) {
                Bitmap bmp = srcBmp;
                bool resized = false;
                try {
                    if (srcBmp.Width != W || srcBmp.Height != H) {
                        bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
                        resized = true;
                        using (Graphics g = Graphics.FromImage(bmp)) {
                            g.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.HighQualityBicubic;
                            g.DrawImage(srcBmp, 0, 0, W, H);
                        }
                    }
                    BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                    byte[] bgra = new byte[W * H * 4];
                    try {
                        Marshal.Copy(bd.Scan0, bgra, 0, bgra.Length);
                    } finally {
                        bmp.UnlockBits(bd);
                    }

                    if (isArgb) {
                        int dst = 64;
                        for (int i = 0; i < bgra.Length; i += 4) {
                            newTxdt[dst] = bgra[i + 3]; newTxdt[dst + 1] = bgra[i + 2]; newTxdt[dst + 2] = bgra[i + 1]; newTxdt[dst + 3] = bgra[i];
                            dst += 4;
                        }
                    } else if (isDxt1) {
                        EncodeKonamiDxt1(bgra, W, H, newTxdt, 64);
                    } else {
                        EncodeKonamiDxt5(bgra, W, H, newTxdt, 64);
                    }
                } finally {
                    if (resized && bmp != null) bmp.Dispose();
                }
            }

            byte[] compTxdt = CompressLzss0(newTxdt);
            byte[] verify = DecompressLzss0(compTxdt, 0, compTxdt.Length, newTxdt.Length);
            for (int i = 0; i < newTxdt.Length; i++) {
                if (verify[i] != newTxdt[i]) throw new Exception("Round-trip verification failed at byte " + i + " for " + outBinPath + " t" + t);
            }
            payloads[t] = new byte[8 + compTxdt.Length];
            WriteU32BE(payloads[t], 0, (uint)newTxdt.Length);
            WriteU32BE(payloads[t], 4, (uint)compTxdt.Length);
            Buffer.BlockCopy(compTxdt, 0, payloads[t], 8, compTxdt.Length);
        }

        // Lay out all textures sequentially from origOffs[0] with 4-byte alignment
        int[] newOffs = new int[texCount];
        int cur = origOffs[0];
        for (int t = 0; t < texCount; t++) {
            newOffs[t] = cur;
            cur = (cur + payloads[t].Length + 3) & ~3;
        }
        int newTxpSize = cur;
        int trailNameLen = hasTrailingName ? (origRaw.Length - origNameOff) : 0;
        int totalRawLen = hasTrailingName ? (txpOff + newTxpSize + trailNameLen) : ((txpOff + newTxpSize + 15) & ~15);

        byte[] newRaw = new byte[totalRawLen];
        Buffer.BlockCopy(origRaw, 0, newRaw, 0, txpOff + origOffs[0]);
        WriteU32LE(newRaw, 12, (uint)newTxpSize);
        if (hasTrailingName) WriteU32LE(newRaw, 16, (uint)(txpOff + newTxpSize));
        WriteU32BE(newRaw, txpOff + 0x0c, (uint)newTxpSize);

        for (int t = 0; t < texCount; t++) {
            WriteU32BE(newRaw, txpOff + 0x70 + t * 12, (uint)payloads[t].Length);
            WriteU32BE(newRaw, txpOff + 0x74 + t * 12, (uint)newOffs[t]);
            Buffer.BlockCopy(payloads[t], 0, newRaw, txpOff + newOffs[t], payloads[t].Length);
        }
        if (hasTrailingName) Buffer.BlockCopy(origRaw, origNameOff, newRaw, txpOff + newTxpSize, trailNameLen);

        byte[] zData = ZlibDeflate(newRaw);
        byte[] outPacked = new byte[16 + zData.Length];
        outPacked[0] = origPacked[0]; outPacked[1] = origPacked[1]; outPacked[2] = origPacked[2];
        outPacked[3] = (byte)'W'; outPacked[4] = (byte)'E'; outPacked[5] = (byte)'S'; outPacked[6] = (byte)'Y'; outPacked[7] = (byte)'S';
        WriteU32LE(outPacked, 8, (uint)zData.Length);
        WriteU32LE(outPacked, 12, (uint)newRaw.Length);
        Buffer.BlockCopy(zData, 0, outPacked, 16, zData.Length);

        Directory.CreateDirectory(Path.GetDirectoryName(outBinPath));
        File.WriteAllBytes(outBinPath, outPacked);
    }
}
"@
}

$modRoot   = Split-Path -Parent $PSScriptRoot
$bkp       = Join-Path $modRoot 'workspace\vanilla_backup'
$desDir    = Join-Path $modRoot 'assets'
$tileDir   = Join-Path $desDir  'tiles_all_42'
$inGameDir = Join-Path $desDir  'ingame_ui'
$liveDir   = Join-Path $modRoot 'workspace\staging'

# Build clean map of all PES 2017 ARGB8888, Konami DXT1, and Konami DXT5 UI texture .bin targets -> PNG designs
$jobs = @(
    # Intro Konami (dark silver studio splash) & Start Screen (unchanged FOOTBALL CLUB Ultimate Edition)
    @{ rel='common\menu\general\titleCorporate_tex\titleCorporate_konami.bin'; png="$desDir\konami_intro_dark_silver_v2.png" },
    @{ rel='common\menu\general\titlePressStart_tex\titlePressStart_pes.bin';  png="$desDir\start_screen_football_club_v2.png" },
    @{ rel='common\menu\general\titlePressStart_tex\titlePressStart_we.bin';   png="$desDir\start_screen_football_club_v2.png" },

    # Main Menu & Global Sub-Menu & Loading Backgrounds (incl. South America _sa & ML Favorite Players variants)
    @{ rel='common\menu\system\systemBg_tex\systemBgStart.bin';                png="$desDir\bg_main_menu_v2.png" },
    @{ rel='common\menu\system\systemBgHomeBlind.bin';                         png="$desDir\bg_main_menu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgCommon.bin';               png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgExhibition.bin';           png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgExhibition_sa.bin';        png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgMlMainMenu.bin';           png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgMlMainMenu_sa.bin';        png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgMlFavoritePlayers.bin';    png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgBlMainMenu.bin';           png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgBlMainMenu_sa.bin';        png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgCupMainMenu.bin';          png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgCupMainMenu_sa.bin';       png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgLeagueMainMenu.bin';       png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgLeagueMainMenu_sa.bin';    png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgEdit.bin';                 png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgExtras.bin';               png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgMyclub.bin';               png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgMyclub_sa.bin';            png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBgLoading_tex\systemBgLoadingCommon_0.bin';   png="$desDir\bg_common_submenu_v2.png" },
    # Remaining DXT1 (0x11221016) backgrounds (Training Loading, Online, Demo)
    @{ rel='common\menu\system\systemBgLoading_tex\systemBgLoadingTraining_0.bin'; png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgOnlineMainMenu.bin';       png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgCommonOnline.bin';         png="$desDir\bg_common_submenu_v2.png" },
    @{ rel='common\menu\system\systemBg_tex\systemBgCommonDemo.bin';           png="$desDir\bg_common_submenu_v2.png" },

    # Global UI Chrome (Cursors, Headers, Highlight Bars, Dialogs, Top-Left FC Logo)
    @{ rel='common\menu\system\cmnTexturePes.bin';                             png="$desDir\cmnTexturePes_fc.png" },
    @{ rel='common\menu\system\cmnTexture.bin';                                png="$desDir\cmnTexture_fc.png" },
    @{ rel='common\menu\system\cmnPlate.bin';                                  png="$desDir\cmnPlate_fc.png" },

    # 25 Dark Silver Medallion Icons
    @{ rel='common\menu\general\topModeSelectDMMTileIcon_tex\dmmTileIcon.bin'; png="$desDir\dmmTileIcon_dark_silver_v2.png" },

    # PS5 DualSense Controller Diagrams & Replay HUD (replaces Xbox One controller across Select Sides, Button Config, Replay)
    @{ rel='common\menu\general\sideSelectWin.bin';                            png="$desDir\ps5_sideSelectWin.png" },
    @{ rel='common\menu\mode\sideMatchMembers.bin';                            png="$desDir\ps5_sideMatchMembers.png" },
    @{ rel='common\menu\mode\keyConfig.bin';                                   png="$desDir\ps5_keyConfig.png" },
    @{ rel='common\menu\general\game2dReplayPs3.bin';                          png="$desDir\ps5_game2dReplayPs3.png" },

    # Priority 1-3 & Matchday Package A+B Cohesive Football Club Broadcast, licenceTexturePes (t0+t1+t2), Scoreboard (t0+t1), Pre-Match Walkout, PK, Timeline, Stats, Rank Arrows, Player Cards
    @{ rel='common\menu\licence\licenceTexturePes.bin';                        texIdx=@(0,1,2); pngs=@("$desDir\matchday_pkgA\licenceTexturePes_t0_fc.png","$desDir\matchday_pkgA\licenceTexturePes_t1_fc.png","$desDir\matchday_pkgA\licenceTexturePes_t2_fc.png") },
    @{ rel='common\menu\licence\game2dPes.bin';                                texIdx=@(0,1); pngs=@("$desDir\matchday_pkgA\game2dPes_t0_fc.png","$desDir\matchday_pkgA\game2dPes_t1_fc.png") },
    @{ rel='common\menu\licence\game2dPesEnter.bin';                           png="$desDir\matchday_pkgA\game2dPesEnter_t0_fc.png" },
    @{ rel='common\menu\licence\game2dPesPk.bin';                              png="$desDir\matchday_pkgA\game2dPesPk_t0_fc.png" },
    @{ rel='common\menu\general\resultTimeline.bin';                           png="$desDir\matchday_pkgA\resultTimeline_t0_fc.png" },
    @{ rel='common\menu\general\resultPlayerStats.bin';                        png="$desDir\matchday_pkgA\resultPlayerStats_t0_fc.png" },
    @{ rel='common\menu\system\cmnIconRankArrow.bin';                          png="$desDir\matchday_pkgB\cmnIconRankArrow_t0_fc.png" },
    @{ rel='common\menu\system\cmnPlayer.bin';                                 png="$desDir\matchday_pkgB\cmnPlayer_t0_fc.png" },
    @{ rel='common\menu\general\modeMainMenuFl.bin';                           png="$inGameDir\modeMainMenuFl_fc.png" },
    @{ rel='eng\menu\system\cmnIcon.bin';                                      png="$inGameDir\cmnIcon_fc.png" },
    @{ rel='use\menu\system\cmnIcon.bin';                                      png="$inGameDir\cmnIcon_fc.png" },
    @{ rel='common\menu\general\matchMenu.bin';                                png="$inGameDir\matchMenu_fc.png" },
    @{ rel='common\menu\general\pauseMenu.bin';                                png="$inGameDir\pauseMenu_fc.png" },
    @{ rel='common\menu\general\gamePlan.bin';                                 png="$inGameDir\gamePlan_fc.png" },
    @{ rel='common\menu\general\topModeSelectDMM.bin';                         png="$inGameDir\topModeSelectDMM_tex_fc.png" },
    @{ rel='common\menu\mode\pdSelect.bin';                                    png="$inGameDir\pdSelect_fc.png" },
    @{ rel='common\menu\general\usePlayerSelect.bin';                          png="$inGameDir\usePlayerSelect_fc.png" },
    # Priority 1: ML / BAL / Cup / League Blue Banners & Mode Headers
    @{ rel='common\menu\general\modeMainMenuFl_tex\mainMenu_compe_pes.bin';    png="$inGameDir\mainMenu_compe_pes_fc.png" },
    @{ rel='common\menu\general\modeMainMenu.bin';                             png="$inGameDir\modeMainMenu_fc.png" },
    @{ rel='common\menu\general\staffReport.bin';                              texIdx=@(1); pngs=@("$inGameDir\staffReport_t1_fc.png") },
    @{ rel='common\menu\general\scheduleProceed_tex\scheduleProceed_bg_05.bin'; png="$inGameDir\sched_bg_05_fc.png" },
    @{ rel='common\menu\general\scheduleProceed_tex\scheduleProceed_bg_07.bin'; png="$inGameDir\sched_bg_07_fc.png" },
    @{ rel='common\menu\general\scheduleProceed_tex\scheduleProceed_bg_09.bin'; png="$inGameDir\sched_bg_09_fc.png" },
    @{ rel='common\menu\general\scheduleProceed_tex\scheduleProceed_bg_13.bin'; png="$inGameDir\sched_bg_13_fc.png" },
    @{ rel='common\menu\general\scheduleProceed_tex\scheduleProceed_bg_15.bin'; png="$inGameDir\sched_bg_15_fc.png" },
    # Priority 3: In-Match HUD Radar/Play Badges, Replay Bar & 8 Global Stat Icons
    @{ rel='common\menu\general\game2d.bin';                                   texIdx=@(0,1); pngs=@("$inGameDir\game2d_t0_fc.png","$inGameDir\game2d_t1_fc.png") },
    @{ rel='common\menu\general\game2dReplay.bin';                             png="$inGameDir\game2dReplay_t0_fc.png" },
    @{ rel='common\menu\parts\cmnIconNumGoal.bin';                             png="$inGameDir\cmnIconNumGoal_fc.png" },
    @{ rel='common\menu\parts\cmnIconNumAssist.bin';                           png="$inGameDir\cmnIconNumAssist_fc.png" },
    @{ rel='common\menu\parts\cmnIconNumMatches.bin';                          png="$inGameDir\cmnIconNumMatches_fc.png" },
    @{ rel='common\menu\parts\cmnIconAverageRating.bin';                       png="$inGameDir\cmnIconAverageRating_fc.png" },
    @{ rel='common\menu\parts\cmnIconMOM.bin';                                 png="$inGameDir\cmnIconMOM_fc.png" },
    @{ rel='common\menu\parts\cmnIconMyTeamPlayer.bin';                        png="$inGameDir\cmnIconMyTeamPlayer_fc.png" },
    @{ rel='common\menu\parts\cmnIconRegistered.bin';                          png="$inGameDir\cmnIconRegistered_fc.png" },
    @{ rel='common\menu\parts\cmnIconTacticalConcept.bin';                     png="$inGameDir\cmnIconTacticalConcept_fc.png" },
    # Priority 4: Edit Mode Blue Frames
    @{ rel='common\menu\mode\editImageAdjustment.bin';                         texIdx=@(0,1); pngs=@("$inGameDir\editImgAdj_t0_fc.png","$inGameDir\editImgAdj_t1_fc.png") },
    @{ rel='common\menu\mode\editPaint.bin';                                   png="$inGameDir\editPaint_t0_fc.png" },
    @{ rel='common\menu\system\cmnTextureUcl.bin';                             png="$inGameDir\cmnTextureUcl_fc.png" },
    @{ rel='common\menu\system\cmnTextureUel.bin';                             png="$inGameDir\cmnTextureUel_fc.png" },
    @{ rel='common\menu\system\cmnTextureAcl.bin';                             png="$inGameDir\cmnTextureAcl_fc.png" },
    @{ rel='common\menu\system\cmnTextureCcl.bin';                             png="$inGameDir\cmnTextureCcl_fc.png" },
    @{ rel='common\menu\system\cmnTextureUsc.bin';                             png="$inGameDir\cmnTextureUsc_fc.png" }
)

# Add all 41 Main Menu Tiles automatically by scanning backup folders!
if (-not (Test-Path -LiteralPath $tileDir)) {
    throw "Folder PNG tile tidak ditemukan: $tileDir"
}
$missingTiles = @()
$tileBinCount = 0
$genBkp = Join-Path $bkp 'common\menu\general'
if (Test-Path -LiteralPath $genBkp) {
    Get-ChildItem -LiteralPath $genBkp -Directory -Filter 'topModeSelectDMMTile*_tex' | ForEach-Object {
        if ($_.Name -eq 'topModeSelectDMMTileIcon_tex') { return }
        $subName = $_.Name
        Get-ChildItem -LiteralPath $_.FullName -File -Filter '*.bin' | ForEach-Object {
            $baseName = [System.IO.Path]::GetFileNameWithoutExtension($_.Name)
            $pngPath = Join-Path $tileDir ($baseName + '.png')
            if (Test-Path -LiteralPath $pngPath) {
                $jobs += @{ rel="common\menu\general\$subName\$($_.Name)"; png=$pngPath }
                $tileBinCount++
            } else {
                $missingTiles += $baseName
            }
        }
    }
}
if ($tileBinCount -eq 0) {
    throw "Tidak ada template tile .bin ditemukan di $genBkp (jalankan ensure_vanilla_backup.js terlebih dahulu)"
}
if ($missingTiles.Count -gt 0) {
    throw "Missing $($missingTiles.Count) tile PNG(s) in ${tileDir}: $($missingTiles -join ', ')"
}

# Add 20 Pre-Match/Pause Menu Icons + 10 Generic Compe Logos + 11 Generic Compe Banners (preserving UCL/UEL/USC!)
$mcDir = Join-Path $desDir 'menu_compes'
if (Test-Path -LiteralPath $mcDir) {
    $mcMap = @(
        @{ bkpSub='common\menu\general\matchMenuIcon_tex'; sub='icons' },
        @{ bkpSub='common\menu\parts\compeLogo_tex';       sub='logos' },
        @{ bkpSub='common\menu\parts\compeBanner_tex';     sub='banners' }
    )
    foreach ($grp in $mcMap) {
        $pngFolder = Join-Path $mcDir $grp.sub
        if (-not (Test-Path -LiteralPath $pngFolder)) { continue }
        Get-ChildItem -LiteralPath $pngFolder -File -Filter '*.png' | ForEach-Object {
            $binName = [System.IO.Path]::GetFileNameWithoutExtension($_.Name) + '.bin'
            $relBin = Join-Path $grp.bkpSub $binName
            if (Test-Path -LiteralPath (Join-Path $bkp $relBin)) {
                $jobs += @{ rel=$relBin; png=$_.FullName }
            }
        }
    }
}

if ($Filter) {
    $jobs = @($jobs | Where-Object { $_.rel -like "*$Filter*" })
    if ($jobs.Count -eq 0) { throw "Tidak ada target .bin yang cocok dengan -Filter '$Filter'" }
}

$sw = [System.Diagnostics.Stopwatch]::StartNew()
$ok = 0
foreach ($j in $jobs) {
    $orig = Join-Path $bkp $j.rel
    $out  = Join-Path $liveDir $j.rel
    if ($j.ContainsKey('texIdx')) {
        [Pes2017BinCompiler]::CompileBinMulti($orig, [int[]]$j.texIdx, [string[]]$j.pngs, $out)
    } else {
        [Pes2017BinCompiler]::CompileBin($orig, $j.png, $out)
    }
    $ok++
}
$sw.Stop()
Write-Output ("Compiled & round-trip verified $ok/$($jobs.Count) PES 2017 .bin files in $([Math]::Round($sw.Elapsed.TotalSeconds, 2))s!")

# Deploy tracked menu background effect XML with active theme_config.json Volt Accent color!
$xmlSrc = Join-Path $desDir 'points_lines_triangles_001.xml'
if (-not $Filter -and (Test-Path -LiteralPath $xmlSrc)) {
    $theme  = Get-ModThemeConfig -ModRoot $modRoot
    $voltRgba = '0x' + $theme.colors.accentVolt.Trim().TrimStart('#').ToLowerInvariant() + 'ff'
    $xmlText = Get-Content -LiteralPath $xmlSrc -Raw -Encoding UTF8
    $xmlText = [regex]::Replace($xmlText, '(<param id="pointsColor" type="rgba" value=")0x[0-9a-fA-F]{8}(")', "`${1}$voltRgba`${2}")
    $xmlText = [regex]::Replace($xmlText, '(<param id="trianglesColor" type="rgba" value=")0x[0-9a-fA-F]{8}(")', "`${1}$voltRgba`${2}")
    $xmlDst = Join-Path $liveDir 'common\render\model\effect\points_lines_triangles_001.xml'
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $xmlDst) | Out-Null
    [IO.File]::WriteAllText($xmlDst, $xmlText, (New-Object Text.UTF8Encoding($false)))
    Write-Output "Synced effect XML -> common\render\model\effect\points_lines_triangles_001.xml (accent=$voltRgba)"
}
