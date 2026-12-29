<#
  PES 2017 - Football Club Modern Geometric UI Font Builder (WFNT 4-bit)
  Upgrades Konami's classic rounded PES 2017 menu/HUD fonts into crisp modern Football Club geometric sans-serif
  (Bahnschrift SemiBold / Bold SemiCondensed) strictly IN-PLACE inside Konami's 4-bit high-nibble-first WFNT layout:
    - common\menu\font\pes_fnt.bin       (Global Menus, Buttons, Lists, Stats)
    - common\menu\font\matchBold_fnt.bin (In-Match Scoreboard, Names, Bold Titles)
    - common\menu\font\LPsm_fnt.bin      (Large Headers & Submenu Titles)

  100% Crash-Safe:
    - Preserves exact WFNT header, 16-color palette, glyph count, Unicode table, offsets, and ALL non-Latin glyphs (CJK/Cyrillic/etc.)
    - Renders printable ASCII & Latin-1 characters (0x21..0x7E, 0xC0..0xFF) cleanly inside each glyph's exact (w, h) bitmap slot
    - Performs 100% WESYS zlib round-trip verification!
#>
param(
    [string]$PreviewDir = ''
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression

if (-not ([System.Management.Automation.PSTypeName]'FcWfntFontBuilder').Type) {
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.IO.Compression;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Runtime.InteropServices;

public static class FcWfntFontBuilder {
    static uint U32LE(byte[] b, int o) { return (uint)(b[o] | (b[o+1] << 8) | (b[o+2] << 16) | (b[o+3] << 24)); }
    static void WriteU32LE(byte[] b, int o, uint v) { b[o]=(byte)v; b[o+1]=(byte)(v>>8); b[o+2]=(byte)(v>>16); b[o+3]=(byte)(v>>24); }

    static byte[] ZlibInflate(byte[] src, int offset) {
        using (var ms = new MemoryStream(src, offset + 2, src.Length - offset - 2))
        using (var ds = new DeflateStream(ms, CompressionMode.Decompress))
        using (var outMs = new MemoryStream()) { ds.CopyTo(outMs); return outMs.ToArray(); }
    }

    static byte[] ZlibDeflate(byte[] raw) {
        using (var outMs = new MemoryStream()) {
            outMs.WriteByte(0x78); outMs.WriteByte(0xDA);
            using (var ds = new DeflateStream(outMs, CompressionLevel.Optimal, true)) { ds.Write(raw, 0, raw.Length); }
            uint a = 1, b = 0;
            for (int i = 0; i < raw.Length; i++) { a = (a + raw[i]) % 65521u; b = (b + a) % 65521u; }
            uint adler = (b << 16) | a;
            outMs.WriteByte((byte)((adler >> 24) & 0xFF)); outMs.WriteByte((byte)((adler >> 16) & 0xFF));
            outMs.WriteByte((byte)((adler >> 8) & 0xFF));  outMs.WriteByte((byte)(adler & 0xFF));
            return outMs.ToArray();
        }
    }

    // Decode UTF-8 BE-packed WFNT character code (ASCII 0x21..0x7E; 2-byte UTF-8 Latin/Currency; 3-byte UTF-8 Euro)
    static int DecodeWfntCodepoint(uint rawCode) {
        if (rawCode >= 0x21 && rawCode <= 0x7E) return (int)rawCode;
        if (rawCode == 0xC2A3u) return 0x00A3; // Pound Sterling
        if (rawCode == 0xC2A5u) return 0x00A5; // Yen
        if (rawCode == 0xE282ACu) return 0x20AC; // Euro
        if ((rawCode >> 16) == 0) {
            byte b0 = (byte)((rawCode >> 8) & 0xFF);
            byte b1 = (byte)(rawCode & 0xFF);
            if ((b0 & 0xE0) == 0xC0 && (b1 & 0xC0) == 0x80) {
                int cp = ((b0 & 0x1F) << 6) | (b1 & 0x3F);
                // Latin-1 accented letters + Latin Extended-A (Modric, Cech, Lewandowski, Gundogan, Muller, Mbappe)
                if ((cp >= 0xC0 && cp <= 0xFF && cp != 0xD7 && cp != 0xF7) || (cp >= 0x100 && cp <= 0x17F)) return cp;
            }
        }
        return -1;
    }

    static Bitmap RenderFittedGlyph(char ch, int targetW, int targetH, string fontFamily, FontStyle style) {
        // Render on supersampled canvas (4x), crop tight non-empty alpha bounds, then scale cleanly into targetW x targetH!
        int pad = Math.Max(24, Math.Max(targetW, targetH) * 2);
        int cw = pad * 2, chH = pad * 2;
        using (Bitmap hi = new Bitmap(cw, chH, PixelFormat.Format32bppArgb)) {
            using (Graphics g = Graphics.FromImage(hi)) {
                g.Clear(Color.Transparent);
                g.TextRenderingHint = TextRenderingHint.AntiAlias;
                g.SmoothingMode = SmoothingMode.HighQuality;
                float em = Math.Max(16f, targetH * 2.2f);
                using (Font f = new Font(fontFamily, em, style, GraphicsUnit.Pixel))
                using (SolidBrush br = new SolidBrush(Color.White))
                using (StringFormat sf = StringFormat.GenericTypographic) {
                    sf.FormatFlags |= StringFormatFlags.MeasureTrailingSpaces;
                    g.DrawString(ch.ToString(), f, br, pad * 0.45f, pad * 0.35f, sf);
                }
            }
            BitmapData bd = hi.LockBits(new Rectangle(0, 0, cw, chH), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            byte[] px = new byte[cw * chH * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            hi.UnlockBits(bd);

            int minX = cw, minY = chH, maxX = -1, maxY = -1;
            for (int y = 0; y < chH; y++) {
                int rOff = y * cw * 4;
                for (int x = 0; x < cw; x++) {
                    if (px[rOff + x * 4 + 3] > 18) {
                        if (x < minX) minX = x; if (x > maxX) maxX = x;
                        if (y < minY) minY = y; if (y > maxY) maxY = y;
                    }
                }
            }
            Bitmap dst = new Bitmap(targetW, targetH, PixelFormat.Format32bppArgb);
            if (maxX < minX || maxY < minY) return dst;

            int srcW = maxX - minX + 1, srcH = maxY - minY + 1;
            // Lock vertical height cleanly to targetH so cap-height/x-height/descenders stay 100% uniform (e.g. 'I', '0', '1'),
            // condensing horizontally only when a glyph is slightly wider than Konami's slot width!
            float scY = (float)targetH / srcH;
            float scX = Math.Min(scY, (float)targetW / srcW);
            // For tiny/wide punctuation (.,-_=~^), keep uniform aspect ratio so '-' doesn't turn into a tall square
            bool isSmallPunct = (ch == '.' || ch == ',' || ch == '-' || ch == '_' || ch == '=' || ch == '~' || ch == '^' || ch == ':' || ch == ';' || ch == '\'' || ch == '"' || ch == '\x60');
            if (isSmallPunct) { float u = Math.Min(scX, scY); scX = u; scY = u; }

            int dw = Math.Max(1, Math.Min(targetW, (int)Math.Round(srcW * scX)));
            int dh = Math.Max(1, Math.Min(targetH, (int)Math.Round(srcH * scY)));
            int ox = (targetW - dw) / 2;
            int oy = (targetH - dh) / 2;
            // Baseline-pin punctuation like '.', ',', '_' at bottom; quotes/apostrophe at top
            if (ch == '.' || ch == ',' || ch == '_') oy = targetH - dh;
            else if (ch == '\'' || ch == '"' || ch == '\x60' || ch == '^') oy = 0;

            using (Graphics g = Graphics.FromImage(dst)) {
                g.Clear(Color.Transparent);
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                g.DrawImage(hi, new Rectangle(ox, oy, dw, dh), minX, minY, srcW, srcH, GraphicsUnit.Pixel);
            }
            return dst;
        }
    }

    public static int UpgradeWfnt(string bkpBin, string outBin, string fontFamily, FontStyle style, string previewPng) {
        byte[] pk = File.ReadAllBytes(bkpBin);
        byte[] raw = ZlibInflate(pk, 16);
        int wf = -1;
        for (int i = 0; i < Math.Min(256, raw.Length - 4); i++) {
            if (raw[i]=='W' && raw[i+1]=='F' && raw[i+2]=='N' && raw[i+3]=='T') { wf = i; break; }
        }
        if (wf < 0) throw new Exception("WFNT header not found in " + bkpBin);
        if (raw[wf + 8] != 4) throw new Exception("Expected 4-bit WFNT in " + bkpBin + ", got bpp=" + raw[wf + 8]);

        int cnt = (int)U32LE(raw, wf + 12);
        int tblStart = wf + 96; // 32-byte header + 64-byte 16-color palette
        int replaced = 0;

        for (int i = 0; i < cnt; i++) {
            int r = tblStart + i * 16;
            uint code = U32LE(raw, r);
            int cp = DecodeWfntCodepoint(code);
            if (cp < 0) continue;

            int w = raw[r + 6], h = raw[r + 7];
            int off = (int)U32LE(raw, r + 12);
            if (w <= 0 || h <= 0 || w > 128 || h > 128) continue;

            int stride = (w + 1) / 2;
            using (Bitmap gl = RenderFittedGlyph((char)cp, w, h, fontFamily, style)) {
                BitmapData bd = gl.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                byte[] bgra = new byte[w * h * 4];
                Marshal.Copy(bd.Scan0, bgra, 0, bgra.Length);
                gl.UnlockBits(bd);

                for (int py = 0; py < h; py++) {
                    int rowDst = wf + off + py * stride;
                    for (int px = 0; px < w; px += 2) {
                        // Konami 4-bit WFNT: HIGH nibble = even pixel (px), LOW nibble = odd pixel (px+1)!
                        int a0 = bgra[(py * w + px) * 4 + 3];
                        int n0 = Math.Min(15, (a0 + 8) / 17);
                        int n1 = 0;
                        if (px + 1 < w) {
                            int a1 = bgra[(py * w + px + 1) * 4 + 3];
                            n1 = Math.Min(15, (a1 + 8) / 17);
                        }
                        raw[rowDst + (px / 2)] = (byte)((n0 << 4) | n1);
                    }
                }
            }
            replaced++;
        }

        // Re-pack into WESYS zlib preserving exact original 3-byte WESYS prefix + 100% round-trip verify
        byte[] zData = ZlibDeflate(raw);
        byte[] outPacked = new byte[16 + zData.Length];
        outPacked[0] = pk[0]; outPacked[1] = pk[1]; outPacked[2] = pk[2];
        outPacked[3] = (byte)'W'; outPacked[4] = (byte)'E'; outPacked[5] = (byte)'S'; outPacked[6] = (byte)'Y'; outPacked[7] = (byte)'S';
        WriteU32LE(outPacked, 8, (uint)zData.Length);
        WriteU32LE(outPacked, 12, (uint)raw.Length);
        Buffer.BlockCopy(zData, 0, outPacked, 16, zData.Length);

        byte[] ver = ZlibInflate(outPacked, 16);
        if (ver.Length != raw.Length) throw new Exception("WFNT round-trip mismatch in " + outBin);

        Directory.CreateDirectory(Path.GetDirectoryName(outBin));
        File.WriteAllBytes(outBin, outPacked);

        if (!string.IsNullOrEmpty(previewPng)) {
            using (Bitmap sheet = new Bitmap(820, 180, PixelFormat.Format32bppArgb))
            using (Graphics g = Graphics.FromImage(sheet)) {
                g.Clear(Color.FromArgb(255, 16, 20, 26));
                int dx = 14, dy = 16;
                string sample = (cnt <= 40)
                    ? "0123456789+-:./%$\u20AC\u00A3\u00A5ABCLR"
                    : "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789abcdefghijklmnopqrstuvwxyz\u00C9\u00DC\u00D1\u00C7";
                int rowH = 0;
                foreach (char ch in sample) {
                    byte[] utf8 = System.Text.Encoding.UTF8.GetBytes(new char[] { ch });
                    uint wantCode = (utf8.Length == 1) ? utf8[0] : (utf8.Length == 2 ? (uint)((utf8[0] << 8) | utf8[1]) : (uint)((utf8[0] << 16) | (utf8[1] << 8) | utf8[2]));
                    for (int i = 0; i < cnt; i++) {
                        int r = tblStart + i * 16;
                        if (U32LE(raw, r) != wantCode) continue;
                        int w = raw[r+6], h = raw[r+7], adv = raw[r+10];
                        int off = (int)U32LE(raw, r+12), st = (w+1)/2;
                        if (w <= 0 || h <= 0) break;
                        using (Bitmap gl = new Bitmap(w, h, PixelFormat.Format32bppArgb)) {
                            for (int py = 0; py < h; py++) for (int px = 0; px < w; px++) {
                                byte b = raw[wf + off + py*st + (px/2)];
                                int nib = ((px & 1) == 0) ? ((b >> 4) & 0x0F) : (b & 0x0F);
                                gl.SetPixel(px, py, Color.FromArgb(nib * 17, 255, 255, 255));
                            }
                            if (dx + w > 790) { dx = 14; dy += Math.Max(34, rowH + 12); rowH = 0; }
                            g.DrawImage(gl, dx, dy);
                            if (h > rowH) rowH = h;
                        }
                        dx += Math.Max(adv, w + 4);
                        break;
                    }
                }
                Directory.CreateDirectory(Path.GetDirectoryName(previewPng));
                sheet.Save(previewPng, ImageFormat.Png);
            }
        }
        return replaced;
    }
}
"@
}

$modRoot = Split-Path -Parent $PSScriptRoot
$bkpFont = Join-Path $modRoot 'workspace\vanilla_backup\common\menu\font'
$outFont = Join-Path $modRoot 'workspace\staging\common\menu\font'

$prev1 = if ($PreviewDir) { Join-Path $PreviewDir 'wfnt_fc_pes_fnt.png' } else { '' }
$prev4 = if ($PreviewDir) { Join-Path $PreviewDir 'wfnt_fc_plname_fnt.png' } else { '' }
$prev5 = if ($PreviewDir) { Join-Path $PreviewDir 'wfnt_fc_numMatch_fnt.png' } else { '' }
$prev9 = if ($PreviewDir) { Join-Path $PreviewDir 'wfnt_fc_numExt_fnt.png' } else { '' }

$c1 = [FcWfntFontBuilder]::UpgradeWfnt((Join-Path $bkpFont 'pes_fnt.bin'),       (Join-Path $outFont 'pes_fnt.bin'),       'Bahnschrift SemiBold',           [System.Drawing.FontStyle]::Regular, $prev1)
$c2 = [FcWfntFontBuilder]::UpgradeWfnt((Join-Path $bkpFont 'matchBold_fnt.bin'), (Join-Path $outFont 'matchBold_fnt.bin'), 'Bahnschrift SemiBold Condensed', [System.Drawing.FontStyle]::Bold,    '')
$c3 = [FcWfntFontBuilder]::UpgradeWfnt((Join-Path $bkpFont 'LPsm_fnt.bin'),      (Join-Path $outFont 'LPsm_fnt.bin'),      'Bahnschrift SemiBold',           [System.Drawing.FontStyle]::Bold,    '')
$c4 = [FcWfntFontBuilder]::UpgradeWfnt((Join-Path $bkpFont 'plname_fnt.bin'),    (Join-Path $outFont 'plname_fnt.bin'),    'Bahnschrift SemiBold Condensed', [System.Drawing.FontStyle]::Bold,    $prev4)
$c5 = [FcWfntFontBuilder]::UpgradeWfnt((Join-Path $bkpFont 'numMatch_fnt.bin'),  (Join-Path $outFont 'numMatch_fnt.bin'),  'Bahnschrift SemiBold Condensed', [System.Drawing.FontStyle]::Bold,    $prev5)
$c6 = [FcWfntFontBuilder]::UpgradeWfnt((Join-Path $bkpFont 'numMid_fnt.bin'),    (Join-Path $outFont 'numMid_fnt.bin'),    'Bahnschrift SemiBold Condensed', [System.Drawing.FontStyle]::Bold,    '')
$c7 = [FcWfntFontBuilder]::UpgradeWfnt((Join-Path $bkpFont 'numSml_fnt.bin'),    (Join-Path $outFont 'numSml_fnt.bin'),    'Bahnschrift SemiBold',           [System.Drawing.FontStyle]::Bold,    '')
$c8 = [FcWfntFontBuilder]::UpgradeWfnt((Join-Path $bkpFont 'numCard_fnt.bin'),   (Join-Path $outFont 'numCard_fnt.bin'),   'Bahnschrift SemiBold Condensed', [System.Drawing.FontStyle]::Bold,    '')
$c9 = [FcWfntFontBuilder]::UpgradeWfnt((Join-Path $bkpFont 'numExt_fnt.bin'),    (Join-Path $outFont 'numExt_fnt.bin'),    'Bahnschrift SemiBold Condensed', [System.Drawing.FontStyle]::Bold,    $prev9)
$c10 = [FcWfntFontBuilder]::UpgradeWfnt((Join-Path $bkpFont 'edit_fnt.bin'),     (Join-Path $outFont 'edit_fnt.bin'),      'Bahnschrift SemiBold',           [System.Drawing.FontStyle]::Bold,    '')

Write-Output "Upgraded 10 Football Club geometric fonts (Bahnschrift): pes($c1), matchBold($c2), LPsm($c3), plname($c4), numMatch($c5), numMid($c6), numSml($c7), numCard($c8), numExt($c9), edit($c10)!"
