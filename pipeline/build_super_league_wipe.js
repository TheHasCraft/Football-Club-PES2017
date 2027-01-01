/**
 * PES 2017 - Official-Style BRI Super League 60fps Replay Wipe Generator (.usm)
 * Extracts the authentic high-resolution BRI Super League crest straight from the bundled
 * `assets/presets/scoreboards/indonesia_super_league/licence/licenceTexturePes.bin` (tex1 4050x2370)
 * and renders a 76-frame (720x480 @ 60fps) dual-stream @SFV + @ALP CRI Sofdec2 transition wipe:
 *   - Royal Blue (#0A2E7E) + Vivid Cobalt (#1456C8) + Indonesian Crimson (#DC1C2E) stepped kinetic blades
 *   - Ice-White broadcast cover backdrop with subtle geometric ribbons + Hero BRI Super League crest punch-in
 * Outputs directly to:
 *   assets/presets/transitions/indonesia_super_league/WEPESwipe_hd.usm
 *   assets/presets/transitions/indonesia_super_league/preset.json
 *
 * Usage:
 *   node pipeline/build_super_league_wipe.js
 */
const fs = require('fs');
const path = require('path');
const os = require('os');
const { spawnSync } = require('child_process');
const { findFfmpeg, buildDualAlphaUsm, verifyDualUsm } = require('./build_wipe_usm');

const MOD_ROOT = path.resolve(__dirname, '..');
const SL_LIC_BIN = path.join(MOD_ROOT, 'assets', 'presets', 'scoreboards', 'indonesia_super_league', 'licence', 'licenceTexturePes.bin');
const OUT_DIR = path.join(MOD_ROOT, 'assets', 'presets', 'transitions', 'indonesia_super_league');
const OUT_USM = path.join(OUT_DIR, 'WEPESwipe_hd.usm');

function renderSuperLeagueFrames(rgbDir, alpDir) {
  const psScript = `
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.IO.Compression;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class SuperLeagueWipeRenderer {
    static uint U32BE(byte[] b, int o) { return ((uint)b[o]<<24)|((uint)b[o+1]<<16)|((uint)b[o+2]<<8)|b[o+3]; }
    static ushort U16BE(byte[] b, int o) { return (ushort)((b[o]<<8)|b[o+1]); }
    static uint U32LE(byte[] b, int o) { return (uint)b[o]|((uint)b[o+1]<<8)|((uint)b[o+2]<<16)|((uint)b[o+3]<<24); }
    static float Clamp01(float v) { return v < 0f ? 0f : (v > 1f ? 1f : v); }
    static float Smooth(float t) { t = Clamp01(t); return t * t * (3f - 2f * t); }
    static float EaseInOutQuad(float t) { t = Clamp01(t); return t < 0.5f ? 2f * t * t : 1f - (float)Math.Pow(-2f * t + 2f, 2) * 0.5f; }
    static float EaseInQuad(float t) { t = Clamp01(t); return t * t; }
    static float EaseOutBack(float t) { t = Clamp01(t); float c1 = 1.25f, c3 = c1 + 1f; float u = t - 1f; return 1f + c3 * u * u * u + c1 * u * u; }

    static byte[] DecompressLzss0(byte[] src, int srcOff, int srcLen, int expectedSize) {
        byte[] output = new byte[expectedSize], ring = new byte[4096];
        int r = 0xFEE, ip = srcOff, ipEnd = srcOff + srcLen, op = 0, flags = 0, bits = 0;
        while (op < expectedSize && ip < ipEnd) {
            if (bits == 0) { flags = src[ip++]; bits = 8; }
            if ((flags & 1) != 0) { byte b = src[ip++]; output[op++] = b; ring[r] = b; r = (r + 1) & 0xFFF; }
            else {
                if (ip + 1 >= ipEnd) break;
                int b1 = src[ip++], b2 = src[ip++], pos = b1 | ((b2 & 0xF0) << 4), len = (b2 & 0x0F) + 3;
                for (int k = 0; k < len && op < expectedSize; k++) { byte b = ring[(pos + k) & 0xFFF]; output[op++] = b; ring[r] = b; r = (r + 1) & 0xFFF; }
            }
            flags >>= 1; bits--;
        }
        return output;
    }

    // Extract the crisp dark royal-blue BRI Super League emblem cleanly onto transparent alpha from licenceTexturePes.bin tex1!
    static Bitmap ExtractSuperLeagueCrest(string licBinPath) {
        byte[] pk = File.ReadAllBytes(licBinPath);
        byte[] raw = pk;
        if (pk.Length >= 16 && pk[3]=='W' && pk[4]=='E' && pk[5]=='S' && pk[6]=='Y' && pk[7]=='S') {
            int csz = (int)U32LE(pk, 8);
            using (var ms = new MemoryStream(pk, 18, csz - 2))
            using (var ds = new DeflateStream(ms, CompressionMode.Decompress))
            using (var o = new MemoryStream()) { ds.CopyTo(o); raw = o.ToArray(); }
        }
        int txp = -1;
        for (int i = 0; i < raw.Length - 4; i++)
            if (raw[i]=='T' && raw[i+1]=='X' && raw[i+2]=='P' && raw[i+3]=='2') { txp = i; break; }
        int tbl = txp + (int)U32BE(raw, txp + 0x1c);
        int off = (int)U32BE(raw, tbl + 1 * 12 + 8); // tex1 (4050x2370)
        int un = (int)U32BE(raw, txp + off), cp = (int)U32BE(raw, txp + off + 4);
        byte[] tx = DecompressLzss0(raw, txp + off + 8, cp, un);
        int W = U16BE(tx, 16), H = U16BE(tx, 18);

        // Scan region around the giant BRI Super League emblem on the top-left card (x=780..1280, y=420..880)
        int rx0 = 780, ry0 = 420, rx1 = Math.Min(W, 1280), ry1 = Math.Min(H, 880);
        int rw = rx1 - rx0, rh = ry1 - ry0;
        byte[] bgra = new byte[rw * rh * 4];
        int minX = rw, maxX = -1, minY = rh, maxY = -1;
        for (int y = 0; y < rh; y++) {
            for (int x = 0; x < rw; x++) {
                int s = 64 + ((ry0 + y) * W + (rx0 + x)) * 4;
                int a = tx[s], r = tx[s+1], g = tx[s+2], b = tx[s+3];
                // Background card is pale lavender-grey (~212,216,232). The BRI Super League emblem is vivid deep royal blue (low R, low G, stronger B).
                // Use smooth linear matte separation on redness (R drops from 212 in card -> 10 in blue emblem!)
                float t = Clamp01((192f - r) / 115f);
                if (b < r + 15) t = 0f;
                int outA = (int)Math.Round(t * 255f);
                int d = (y * rw + x) * 4;
                if (outA > 8) {
                    // Clean pure deep BRI Royal Blue (#0A3C96) without pale card fringe!
                    bgra[d]     = 150; // B
                    bgra[d + 1] = 60;  // G
                    bgra[d + 2] = 10;  // R
                    bgra[d + 3] = (byte)outA;
                    if (outA > 40) {
                        if (x < minX) minX = x; if (x > maxX) maxX = x;
                        if (y < minY) minY = y; if (y > maxY) maxY = y;
                    }
                }
            }
        }
        if (maxX <= minX || maxY <= minY) throw new Exception("Failed to isolate BRI Super League emblem from licenceTexturePes.bin");
        int cw = maxX - minX + 1, ch = maxY - minY + 1;
        var full = new Bitmap(rw, rh, PixelFormat.Format32bppArgb);
        var bd = full.LockBits(new Rectangle(0, 0, rw, rh), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        Marshal.Copy(bgra, 0, bd.Scan0, bgra.Length);
        full.UnlockBits(bd);

        var cropped = new Bitmap(cw + 16, ch + 16, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(cropped)) {
            g.Clear(Color.Transparent);
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.DrawImage(full, new Rectangle(8, 8, cw, ch), minX, minY, cw, ch, GraphicsUnit.Pixel);
        }
        full.Dispose();
        return cropped;
    }

    static PointF[] SteppedRibbon(float xTop, float width, float H, float dxSlant, float notchY, float notchShift) {
        float t = notchY / H;
        float xMidL1 = xTop + dxSlant * t, xMidR1 = xMidL1 + width;
        float xMidL2 = xMidL1 + notchShift, xMidR2 = xMidR1 + notchShift;
        float xBotL = xTop + dxSlant + notchShift, xBotR = xBotL + width;
        return new PointF[] {
            new PointF(xTop, 0f), new PointF(xTop + width, 0f),
            new PointF(xMidR1, notchY), new PointF(xMidR2, notchY),
            new PointF(xBotR, H), new PointF(xBotL, H),
            new PointF(xMidL2, notchY), new PointF(xMidL1, notchY)
        };
    }

    public static void RenderAll(string rgbDir, string alpDir, string licBinPath) {
        Directory.CreateDirectory(rgbDir);
        Directory.CreateDirectory(alpDir);
        const int W = 720, H = 480, TOTAL = 76;
        const float CX = W * 0.5f, CY = H * 0.5f;

        Color pureWhite  = Color.FromArgb(255, 248, 250, 255);
        Color iceBlue    = Color.FromArgb(255, 224, 234, 252);
        Color royalBlue  = Color.FromArgb(255, 10, 48, 128);
        Color cobaltBlue = Color.FromArgb(255, 20, 92, 206);
        Color indoRed    = Color.FromArgb(255, 220, 28, 46);

        using (Bitmap crest = ExtractSuperLeagueCrest(licBinPath))
        for (int f = 0; f < TOTAL; f++) {
            using (Bitmap rgba = new Bitmap(W, H, PixelFormat.Format32bppArgb))
            using (Graphics g = Graphics.FromImage(rgba)) {
                g.Clear(Color.Transparent);
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.PixelOffsetMode = PixelOffsetMode.HighQuality;

                if (f >= 1 && f <= 73) {
                    const float dxSlant = 275f, notchY = H * 0.44f, notchShift = -34f;
                    float drift = (f - 1f) * 1.55f;

                    float pIn = EaseInOutQuad((f - 1f) / 20.0f);
                    float rightFrontX = (f >= 21) ? 1200f : (-295f + pIn * 1030f);

                    float pOut = EaseInOutQuad((f - 50f) / 23.0f);
                    float leftBackX = (f <= 49) ? -500f : (-245f + pOut * 1035f);

                    // Leading BRI Royal Blue + Indonesian Crimson double-blade during WIPE-IN
                    if (f <= 22) {
                        float leadW = 62f * (1f - 0.18f * pIn);
                        using (var brB = new SolidBrush(royalBlue))
                            g.FillPolygon(brB, SteppedRibbon(rightFrontX - 8f, leadW, H, dxSlant, notchY, notchShift));
                        using (var brR = new SolidBrush(indoRed))
                            g.FillPolygon(brR, SteppedRibbon(rightFrontX + leadW - 14f, 16f, H, dxSlant, notchY, notchShift));
                    }

                    // Trailing Royal Blue + Indonesian Crimson double-blade during WIPE-OUT
                    if (f >= 50) {
                        float trailW = 60f * (1f - 0.18f * pOut);
                        using (var brB = new SolidBrush(royalBlue))
                            g.FillPolygon(brB, SteppedRibbon(leftBackX - trailW + 8f, trailW, H, dxSlant, notchY, notchShift));
                        using (var brR = new SolidBrush(indoRed))
                            g.FillPolygon(brR, SteppedRibbon(leftBackX - trailW - 6f, 14f, H, dxSlant, notchY, notchShift));
                    }

                    // Clipped stepped window
                    using (var wipePath = new GraphicsPath()) {
                        if (f >= 21 && f <= 49) {
                            wipePath.AddRectangle(new RectangleF(0, 0, W, H));
                        } else {
                            float tN = notchY / H;
                            float rMid = rightFrontX + dxSlant * tN, rBot = rightFrontX + dxSlant + notchShift;
                            float lMid = leftBackX + dxSlant * tN, lBot = leftBackX + dxSlant + notchShift;
                            wipePath.AddPolygon(new PointF[] {
                                new PointF(leftBackX, 0f), new PointF(rightFrontX, 0f),
                                new PointF(rMid, notchY), new PointF(rMid + notchShift, notchY),
                                new PointF(rBot, H), new PointF(lBot, H),
                                new PointF(lMid + notchShift, notchY), new PointF(lMid, notchY)
                            });
                        }

                        GraphicsState st = g.Save();
                        g.SetClip(wipePath);

                        using (var brW = new SolidBrush(pureWhite)) g.FillRectangle(brW, 0, 0, W, H);

                        // Dynamic ice-blue stepped kinetic stripes
                        float period = 216f, ribW = 96f;
                        float baseOffset = (drift % period) - period * 2f;
                        for (int k = -2; k <= 7; k++) {
                            float rx = baseOffset + k * period;
                            float ny = ((k & 1) == 0) ? (H * 0.34f) : (H * 0.58f);
                            using (var brM = new SolidBrush(iceBlue))
                                g.FillPolygon(brM, SteppedRibbon(rx, ribW, H, dxSlant, ny, -32f));
                        }

                        // Accent Cobalt Blue & Indonesian Crimson kinetic racing ribbons
                        float ax1 = 485f + (f - 21f) * 2.5f;
                        using (var brC = new SolidBrush(Color.FromArgb(220, cobaltBlue)))
                            g.FillPolygon(brC, SteppedRibbon(ax1, 18f, H, dxSlant, H * 0.52f, -32f));
                        float ax2 = -75f + (f - 21f) * 2.5f;
                        using (var brR = new SolidBrush(Color.FromArgb(215, indoRed)))
                            g.FillPolygon(brR, SteppedRibbon(ax2, 12f, H, dxSlant, H * 0.34f, -32f));

                        // Hero Centerpiece: Genuine BRI Super League Emblem with smooth broadcast punch-in & hold!
                        if (f >= 14 && f <= 68) {
                            float scale = 1.0f, alpha = 1.0f, cxShift = 0f;
                            if (f < 29) {
                                float tIn = Clamp01((f - 14f) / 15f);
                                scale = 0.62f + 0.38f * EaseOutBack(tIn);
                                alpha = Smooth((f - 14f) / 6f);
                            } else if (f <= 52) {
                                scale = 1.00f + 0.05f * ((f - 29f) / 23f);
                            } else {
                                float tOut = EaseInQuad((f - 52f) / 16f);
                                scale = 1.05f - 0.06f * tOut;
                                cxShift = 38f * tOut;
                            }
                            float targetH = 228f * scale;
                            float dw = targetH * (crest.Width / (float)crest.Height);
                            float dh = targetH;
                            float x0 = (CX + cxShift) - dw * 0.5f;
                            float y0 = CY - dh * 0.5f;

                            // Subtle soft royal-blue broadcast aura behind emblem
                            using (var ia = new ImageAttributes()) {
                                ia.SetColorMatrix(new ColorMatrix { Matrix33 = alpha });
                                g.DrawImage(crest, new Rectangle((int)Math.Round(x0), (int)Math.Round(y0), (int)Math.Round(dw), (int)Math.Round(dh)),
                                            0, 0, crest.Width, crest.Height, GraphicsUnit.Pixel, ia);
                            }
                        }

                        g.Restore(st);
                    }
                }

                // Split RGBA -> straight RGB (@SFV with 3-pass border dilation) + grayscale Alpha (@ALP)
                BitmapData bd = rgba.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                byte[] src = new byte[W * H * 4];
                Marshal.Copy(bd.Scan0, src, 0, src.Length);
                rgba.UnlockBits(bd);

                byte[] rgbBytes = new byte[W * H * 4], alpBytes = new byte[W * H * 4];
                for (int i = 0; i < src.Length; i += 4) {
                    byte a = src[i + 3];
                    if (a > 0) { rgbBytes[i] = src[i]; rgbBytes[i+1] = src[i+1]; rgbBytes[i+2] = src[i+2]; }
                    rgbBytes[i+3] = 255;
                    alpBytes[i] = a; alpBytes[i+1] = a; alpBytes[i+2] = a; alpBytes[i+3] = 255;
                }
                byte[] mask = new byte[W * H];
                for (int p = 0; p < W * H; p++) mask[p] = (src[p * 4 + 3] > 0) ? (byte)1 : (byte)0;
                for (int pass = 0; pass < 3; pass++) {
                    byte[] nextMask = (byte[])mask.Clone(), nextRgb = (byte[])rgbBytes.Clone();
                    for (int y = 0; y < H; y++) {
                        int yOff = y * W;
                        for (int x = 0; x < W; x++) {
                            if (mask[yOff + x] != 0) continue;
                            int sB = 0, sG = 0, sR = 0, cnt = 0;
                            for (int dy = -1; dy <= 1; dy++) {
                                int ny = y + dy; if (ny < 0 || ny >= H) continue;
                                int nyOff = ny * W;
                                for (int dx = -1; dx <= 1; dx++) {
                                    int nx = x + dx; if (nx < 0 || nx >= W) continue;
                                    if (mask[nyOff + nx] != 0) {
                                        int ni = (nyOff + nx) * 4;
                                        sB += rgbBytes[ni]; sG += rgbBytes[ni+1]; sR += rgbBytes[ni+2]; cnt++;
                                    }
                                }
                            }
                            if (cnt > 0) {
                                int ci = (yOff + x) * 4;
                                nextRgb[ci] = (byte)(sB / cnt); nextRgb[ci+1] = (byte)(sG / cnt); nextRgb[ci+2] = (byte)(sR / cnt);
                                nextMask[yOff + x] = 1;
                            }
                        }
                    }
                    mask = nextMask; rgbBytes = nextRgb;
                }

                using (Bitmap bRgb = new Bitmap(W, H, PixelFormat.Format32bppArgb))
                using (Bitmap bAlp = new Bitmap(W, H, PixelFormat.Format32bppArgb)) {
                    var d1 = bRgb.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                    Marshal.Copy(rgbBytes, 0, d1.Scan0, rgbBytes.Length); bRgb.UnlockBits(d1);
                    bRgb.Save(Path.Combine(rgbDir, string.Format("f_{0:D3}.png", f)), ImageFormat.Png);

                    var d2 = bAlp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                    Marshal.Copy(alpBytes, 0, d2.Scan0, alpBytes.Length); bAlp.UnlockBits(d2);
                    bAlp.Save(Path.Combine(alpDir, string.Format("f_{0:D3}.png", f)), ImageFormat.Png);
                }
            }
        }
    }
}
"@
[SuperLeagueWipeRenderer]::RenderAll('${rgbDir.replace(/'/g, "''")}', '${alpDir.replace(/'/g, "''")}', '${SL_LIC_BIN.replace(/'/g, "''")}')
`;
  const psPath = path.join(path.dirname(rgbDir), 'render_sl_wipe.ps1');
  fs.writeFileSync(psPath, psScript, 'utf8');
  const res = spawnSync('powershell', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', psPath], { encoding: 'utf8' });
  if (res.status !== 0) throw new Error('Super League wipe frame render failed:\n' + res.stderr + '\n' + res.stdout);
}

if (require.main === module) {
  if (!fs.existsSync(SL_LIC_BIN)) throw new Error('Missing Super League licenceTexturePes.bin: ' + SL_LIC_BIN);
  const ffmpegBin = findFfmpeg('ffmpeg');
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'pes2017_sl_wipe_'));
  const rgbDir = path.join(tmpDir, 'rgb');
  const alpDir = path.join(tmpDir, 'alp');
  const sfvPath = path.join(tmpDir, 'sfv.m1v');
  const alpPath = path.join(tmpDir, 'alp.m1v');

  try {
    console.log('Rendering 76 frames (720x480 @ 60fps) of BRI Super League Broadcast Replay Wipe...');
    renderSuperLeagueFrames(rgbDir, alpDir);

    const encArgs = (dir, outM1v, br) => [
      '-y', '-v', 'error', '-framerate', '60', '-i', path.join(dir, 'f_%03d.png'),
      '-an', '-c:v', 'mpeg1video', '-pix_fmt', 'yuv420p',
      '-g', '15', '-bf', '0', '-sc_threshold', '1000000000', '-flags', '+cgop',
      '-b:v', br, '-maxrate', '11000k', '-bufsize', '2200k', '-f', 'mpeg1video', outM1v
    ];
    const r1 = spawnSync(ffmpegBin, encArgs(rgbDir, sfvPath, '8500k'), { encoding: 'utf8' });
    if (r1.status !== 0) throw new Error('SL RGB encode failed:\n' + r1.stderr);
    const r2 = spawnSync(ffmpegBin, encArgs(alpDir, alpPath, '5500k'), { encoding: 'utf8' });
    if (r2.status !== 0) throw new Error('SL Alpha encode failed:\n' + r2.stderr);

    fs.mkdirSync(OUT_DIR, { recursive: true });
    const meta = buildDualAlphaUsm(fs.readFileSync(sfvPath), fs.readFileSync(alpPath), OUT_USM);
    verifyDualUsm(OUT_USM, ffmpegBin, 76);

    // Save clean preset metadata so PresetLibraryService auto-pairs 1:1 with indonesia_super_league!
    const presetJson = {
      Id: 'indonesia_super_league',
      Name: 'Super League Wipe',
      Category: 'Indonesia',
      AccentHex: '#1258C8'
    };
    fs.writeFileSync(path.join(OUT_DIR, 'preset.json'), JSON.stringify(presetJson, null, 2), 'utf8');

    // Also render a quick hero frame preview to scratch for verification
    const heroIdx = process.argv.indexOf('--preview');
    if (heroIdx >= 0 && process.argv[heroIdx + 1]) {
      fs.mkdirSync(path.dirname(process.argv[heroIdx + 1]), { recursive: true });
      spawnSync(ffmpegBin, ['-y', '-v', 'error', '-ss', '0.55', '-i', OUT_USM, '-frames:v', '1', '-vf', 'scale=1280:720:flags=lanczos', process.argv[heroIdx + 1]]);
    }

    console.log(`OK! BRI Super League WEPESwipe_hd.usm built & verified (${(meta.totalFileSize / 1024).toFixed(1)} KB, 76 frames @ 60fps @SFV+@ALP)!`);
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
}
