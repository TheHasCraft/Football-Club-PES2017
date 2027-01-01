/**
 * PES 2017 - Authentic Broadcast Stepped Diagonal Ribbon Wipe (.usm) Generator (60 FPS)
 * Renders 76 frames (720x480 @ 60fps = 1.27s) of dual-stream RGB (@SFV) + Alpha Matte (@ALP)
 * with silky 3-act choreography:
 *   Act 1 (f=02..21): Vivid Football Club Green leading stepped ribbon + White/Mint diagonal WIPE-IN
 *   Act 2 (f=22..49): 100% solid full-screen cover (hides live->replay cut) + Hero Black Triangle punch-in & hold
 *   Act 3 (f=50..72): Trailing Football Club Green stepped ribbon peels White/Mint cleanly off right edge (smooth WIPE-OUT!)
 *
 * Usage:
 *   node pipeline/build_wipe_usm.js
 */
const fs = require('fs');
const path = require('path');
const os = require('os');
const { spawnSync } = require('child_process');
const { parseUtf } = require('./cpk_tool');
const { splitMpeg1Frames } = require('./build_intro_usm');

const TYPE_SIZE = { 0:1, 1:1, 2:2, 3:2, 4:4, 5:4, 6:8, 7:8, 8:4, 9:8, 10:4, 11:8 };

function writeUtfVal(buf, pos, type, val) {
  switch (type) {
    case 0: buf.writeUInt8(val, pos); return 1;
    case 2: buf.writeUInt16BE(val, pos); return 2;
    case 3: buf.writeInt16BE(val, pos); return 2;
    case 4: buf.writeUInt32BE(val >>> 0, pos); return 4;
    case 5: buf.writeInt32BE(val, pos); return 4;
    case 6: buf.writeBigUInt64BE(BigInt(val), pos); return 8;
    case 10: buf.writeUInt32BE(val >>> 0, pos); return 4;
    default: throw new Error('Unsupported @UTF type: ' + type);
  }
}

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

  const colMeta = columns.map(c => ({ ...c, storage: 0x50, nameOff: addStr(c.name) }));
  const preparedRows = rows.map(r => {
    const pr = {};
    for (const c of colMeta) pr[c.name] = (c.type === 10) ? addStr(r[c.name]) : r[c.name];
    return pr;
  });

  let schemaSize = 0, rowLength = 0;
  for (const c of colMeta) { schemaSize += 5; rowLength += TYPE_SIZE[c.type]; }

  const rowsOffsetAbs = 32 + schemaSize;
  const stringsOffsetAbs = rowsOffsetAbs + rowLength * rows.length;
  const stringsBuf = Buffer.concat(strChunks);
  const paddedTotal = (stringsOffsetAbs + stringsBuf.length + 7) & ~7;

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
    for (const c of colMeta) rpos += writeUtfVal(buf, rpos, c.type, preparedRows[i][c.name]);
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
  const out = Buffer.alloc(totalSize, 0);
  out.write(stmid, 0, 4, 'ascii');
  out.writeUInt32BE(totalSize - 8, 4);
  out.writeUInt16BE(24, 8);
  out.writeUInt16BE(padSize, 10);
  out[12] = 0; out[13] = 0; out[14] = 0;
  out[15] = dataType;
  out.writeUInt32BE(frameTime >>> 0, 16);
  out.writeUInt32BE(frameRate >>> 0, 20);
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
  throw new Error(binName + ' tidak ditemukan');
}

function loadWipeThemeColors(modRoot) {
  let accentHex = '11e86a';
  try {
    const cfg = JSON.parse(fs.readFileSync(path.join(modRoot, 'assets', 'theme_config.json'), 'utf8'));
    const pName = process.env.PES2017_THEME_PRESET || cfg.preset;
    const cols = { ...cfg.colors, ...(pName && cfg.presets && cfg.presets[pName] ? cfg.presets[pName] : {}) };
    if (cols.accentPrimary) {
      const cleaned = cols.accentPrimary.replace('#', '').trim();
      if (/^[0-9a-fA-F]{6}$/.test(cleaned)) accentHex = cleaned;
    }
  } catch {}
  const r = parseInt(accentHex.slice(0, 2), 16);
  const g = parseInt(accentHex.slice(2, 4), 16);
  const b = parseInt(accentHex.slice(4, 6), 16);
  // Subtle light pastel tint of the active accent for the kinetic stepped white/tint stripes
  const tr = Math.min(255, Math.round(255 * 0.90 + r * 0.10));
  const tg = Math.min(255, Math.round(255 * 0.90 + g * 0.10));
  const tb = Math.min(255, Math.round(255 * 0.90 + b * 0.10));
  return { r, g, b, tr, tg, tb };
}

// Render 76 RGB + Alpha PNG frame pairs (720x480) via Windows PowerShell + GDI+ C#
function renderWipeFrames(rgbDir, alpDir) {
  const modRoot = path.resolve(__dirname, '..');
  const brandDir = path.join(modRoot, 'assets', 'brand_flat');
  if (!fs.existsSync(path.join(brandDir, 'icon_green.png'))) {
    const gen = spawnSync('powershell', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', path.join(__dirname, 'fc_brand_logo.ps1')], { encoding: 'utf8' });
    if (gen.status !== 0) throw new Error('fc_brand_logo.ps1 failed:\n' + gen.stderr + '\n' + gen.stdout);
  }
  const tc = loadWipeThemeColors(modRoot);
  const psScript = `
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.IO;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class FcWipeRenderer {
    static float Clamp01(float v) { return v < 0f ? 0f : (v > 1f ? 1f : v); }
    static float Smooth(float t) { t = Clamp01(t); return t * t * (3f - 2f * t); }
    static float EaseInOutQuad(float t) {
        t = Clamp01(t);
        return t < 0.5f ? 2f * t * t : 1f - (float)Math.Pow(-2f * t + 2f, 2) * 0.5f;
    }
    static float EaseInQuad(float t) { t = Clamp01(t); return t * t; }
    static float EaseOutBack(float t) {
        t = Clamp01(t);
        float c1 = 1.25f, c3 = c1 + 1f;
        float u = t - 1f;
        return 1f + c3 * u * u * u + c1 * u * u;
    }

    // Builds an authentic Premier League-style diagonal ribbon with signature sharp horizontal lightning-step notch!
    static PointF[] SteppedRibbon(float xTop, float width, float H, float dxSlant, float notchY, float notchShift) {
        float t = notchY / H;
        float xMidL1 = xTop + dxSlant * t;
        float xMidR1 = xMidL1 + width;
        float xMidL2 = xMidL1 + notchShift;
        float xMidR2 = xMidR1 + notchShift;
        float xBotL = xTop + dxSlant + notchShift;
        float xBotR = xBotL + width;
        return new PointF[] {
            new PointF(xTop, 0f),
            new PointF(xTop + width, 0f),
            new PointF(xMidR1, notchY),
            new PointF(xMidR2, notchY),
            new PointF(xBotR, H),
            new PointF(xBotL, H),
            new PointF(xMidL2, notchY),
            new PointF(xMidL1, notchY)
        };
    }

    static void DrawIconWithWhiteHalo(Graphics g, Bitmap iconBlack, Bitmap iconWhite, Bitmap iconGreen, float cx, float cy, float targetH, float opacity, float greenEdgeBoost) {
        if (opacity <= 0.01f || targetH <= 2f) return;
        float aspect = iconBlack.Width / (float)iconBlack.Height;
        float dw = targetH * aspect, dh = targetH;
        float x0 = cx - dw * 0.5f, y0 = cy - dh * 0.5f;

        // 1) Crisp protective Pure White broadcast halo around the dark icon (matching PL Lion white outline on stripes!)
        float haloR = Math.Max(3.5f, targetH * 0.036f);
        var cmW = new ColorMatrix { Matrix33 = opacity };
        using (var iaW = new ImageAttributes()) {
            iaW.SetColorMatrix(cmW, ColorMatrixFlag.Default, ColorAdjustType.Bitmap);
            for (int a = 0; a < 12; a++) {
                double rad = a * Math.PI * 2.0 / 12.0;
                float ox = (float)(Math.Cos(rad) * haloR);
                float oy = (float)(Math.Sin(rad) * haloR);
                g.DrawImage(iconWhite,
                    new Rectangle((int)Math.Round(x0 + ox), (int)Math.Round(y0 + oy), (int)Math.Round(dw), (int)Math.Round(dh)),
                    0, 0, iconWhite.Width, iconWhite.Height, GraphicsUnit.Pixel, iaW);
            }
        }

        // 2) Brief Football Club Green kinetic echo flash during punch-in
        if (greenEdgeBoost > 0.01f) {
            var cmG = new ColorMatrix { Matrix33 = Clamp01(opacity * greenEdgeBoost) };
            using (var iaG = new ImageAttributes()) {
                iaG.SetColorMatrix(cmG, ColorMatrixFlag.Default, ColorAdjustType.Bitmap);
                float gOff = Math.Max(3f, targetH * 0.032f);
                g.DrawImage(iconGreen,
                    new Rectangle((int)Math.Round(x0 + gOff), (int)Math.Round(y0 + gOff * 0.5f), (int)Math.Round(dw), (int)Math.Round(dh)),
                    0, 0, iconGreen.Width, iconGreen.Height, GraphicsUnit.Pixel, iaG);
            }
        }

        // 3) Hero crisp Deep Matte Black iconic hollow triangle emblem
        var cmK = new ColorMatrix { Matrix33 = opacity };
        using (var iaK = new ImageAttributes()) {
            iaK.SetColorMatrix(cmK, ColorMatrixFlag.Default, ColorAdjustType.Bitmap);
            g.DrawImage(iconBlack,
                new Rectangle((int)Math.Round(x0), (int)Math.Round(y0), (int)Math.Round(dw), (int)Math.Round(dh)),
                0, 0, iconBlack.Width, iconBlack.Height, GraphicsUnit.Pixel, iaK);
        }
    }

    public static void RenderAll(string rgbDir, string alpDir, string brandDir) {
        Directory.CreateDirectory(rgbDir);
        Directory.CreateDirectory(alpDir);
        const int W = 720, H = 480, TOTAL = 76;
        const float CX = W * 0.5f, CY = H * 0.5f;

        Color pureWhite = Color.FromArgb(255, 255, 255, 255);
        Color softMint  = Color.FromArgb(255, ${tc.tr}, ${tc.tg}, ${tc.tb});
        Color eaGreen   = Color.FromArgb(255, ${tc.r}, ${tc.g}, ${tc.b});

        using (Bitmap iconBlack = new Bitmap(Path.Combine(brandDir, "icon_black.png")))
        using (Bitmap iconWhite = new Bitmap(Path.Combine(brandDir, "icon_white.png")))
        using (Bitmap iconGreen = new Bitmap(Path.Combine(brandDir, "icon_green.png")))
        for (int f = 0; f < TOTAL; f++) {
            using (Bitmap rgba = new Bitmap(W, H, PixelFormat.Format32bppArgb))
            using (Graphics g = Graphics.FromImage(rgba)) {
                g.Clear(Color.Transparent);
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.PixelOffsetMode = PixelOffsetMode.HighQuality;

                if (f >= 1 && f <= 73) {
                    const float dxSlant    = 275f;
                    const float notchY     = H * 0.44f;
                    const float notchShift = -34f;
                    float drift = (f - 1f) * 1.45f; // Silky continuous 60fps diagonal ribbon glide

                    // ACT 1 (f=1..21): Leading front sweeps cleanly across screen (-295 -> +735, zero dead offscreen frames!)
                    float pIn = EaseInOutQuad((f - 1f) / 20.0f);
                    float rightFrontX = (f >= 21) ? 1200f : (-295f + pIn * 1030f);

                    // ACT 3 (f=50..73): Trailing edge sweeps cleanly across screen (-245 -> +790) peeling Wipe-Out smoothly!
                    float pOut = EaseInOutQuad((f - 50f) / 23.0f);
                    float leftBackX = (f <= 49) ? -500f : (-245f + pOut * 1035f);

                    // 1) Vivid Football Club Green leading stepped blade during WIPE-IN (f=1..22)
                    if (f <= 22) {
                        float leadW = 60f * (1f - 0.18f * pIn);
                        PointF[] leadGreen = SteppedRibbon(rightFrontX - 8f, leadW, H, dxSlant, notchY, notchShift);
                        using (var brG = new SolidBrush(eaGreen)) g.FillPolygon(brG, leadGreen);
                    }

                    // 2) Vivid Football Club Green trailing stepped blade during WIPE-OUT (f=50..73)
                    if (f >= 50) {
                        float trailW = 58f * (1f - 0.18f * pOut);
                        PointF[] trailGreen = SteppedRibbon(leftBackX - trailW + 8f, trailW, H, dxSlant, notchY, notchShift);
                        using (var brG = new SolidBrush(eaGreen)) g.FillPolygon(brG, trailGreen);
                    }

                    // 3) Clipped stepped-ribbon window between leftBackX (trailing edge) and rightFrontX (leading edge)
                    using (var wipePath = new GraphicsPath()) {
                        if (f >= 21 && f <= 49) {
                            // 100.00% solid full-screen opaque cover across entire camera-cut window!
                            wipePath.AddRectangle(new RectangleF(0, 0, W, H));
                        } else {
                            float tN = notchY / H;
                            float rMid = rightFrontX + dxSlant * tN;
                            float rBot = rightFrontX + dxSlant + notchShift;
                            float lMid = leftBackX + dxSlant * tN;
                            float lBot = leftBackX + dxSlant + notchShift;
                            wipePath.AddPolygon(new PointF[] {
                                new PointF(leftBackX, 0f),
                                new PointF(rightFrontX, 0f),
                                new PointF(rMid, notchY),
                                new PointF(rMid + notchShift, notchY),
                                new PointF(rBot, H),
                                new PointF(lBot, H),
                                new PointF(lMid + notchShift, notchY),
                                new PointF(lMid, notchY)
                            });
                        }

                        GraphicsState clipSt = g.Save();
                        g.SetClip(wipePath);

                        // Pure crisp White backdrop inside active ribbon window
                        using (var brW = new SolidBrush(pureWhite)) g.FillRectangle(brW, 0, 0, W, H);

                        // Repeating stepped diagonal Soft Mint ribbons (exact Premier League kinetic rhythm!)
                        float period = 216f;
                        float ribW   = 96f;
                        float baseOffset = (drift % period) - period * 2f;
                        for (int k = -2; k <= 7; k++) {
                            float rx = baseOffset + k * period;
                            float ny = ((k & 1) == 0) ? (H * 0.34f) : (H * 0.58f);
                            PointF[] rib = SteppedRibbon(rx, ribW, H, dxSlant, ny, -32f);
                            using (var brM = new SolidBrush(softMint)) g.FillPolygon(brM, rib);
                        }

                        // Two sleek thin Football Club theme kinetic accent hairlines gliding cleanly with the ribbons
                        float accentX1 = 485f + (f - 21f) * 2.4f;
                        PointF[] greenAcc1 = SteppedRibbon(accentX1, 15f, H, dxSlant, H * 0.52f, -32f);
                        using (var brGA1 = new SolidBrush(Color.FromArgb(235, ${tc.r}, ${tc.g}, ${tc.b}))) g.FillPolygon(brGA1, greenAcc1);

                        float accentX2 = -80f + (f - 21f) * 2.4f;
                        PointF[] greenAcc2 = SteppedRibbon(accentX2, 10f, H, dxSlant, H * 0.34f, -32f);
                        using (var brGA2 = new SolidBrush(Color.FromArgb(195, ${tc.r}, ${tc.g}, ${tc.b}))) g.FillPolygon(brGA2, greenAcc2);

                        // 4) Hero Centerpiece Iconic Black Triangle Emblem (clipped INSIDE wipePath so trailing green blade cleanly slices it away!)
                        if (f >= 14 && f <= 68) {
                            float scale = 1.0f;
                            float logoAlpha = 1.0f;
                            float cxShift = 0f;
                            if (f < 29) {
                                // Smooth elastic broadcast punch-in
                                float tIn = Clamp01((f - 14f) / 15f);
                                scale = 0.62f + 0.38f * EaseOutBack(tIn);
                                logoAlpha = Smooth((f - 14f) / 6f);
                            } else if (f <= 52) {
                                // Gentle confident hover breathe during hold
                                float tHold = (f - 29f) / 23f;
                                scale = 1.00f + 0.05f * tHold;
                            } else {
                                // Stay 100% crisp solid black (NO muddy grey fade!) with subtle rightward glide as trailing stepped blade slices it cleanly off!
                                float tOut = EaseInQuad((f - 52f) / 16f);
                                scale = 1.05f - 0.06f * tOut;
                                cxShift = 38f * tOut;
                                logoAlpha = 1.0f;
                            }
                            float greenFlash = (f >= 16 && f <= 28) ? (1f - Math.Abs(f - 21f) / 6f) * 0.70f : 0f;
                            DrawIconWithWhiteHalo(g, iconBlack, iconWhite, iconGreen, CX + cxShift, CY + 6f, 176f * scale, logoAlpha, Math.Max(0f, greenFlash));
                        }

                        g.Restore(clipSt);
                    }
                }

                // Split RGBA into separate RGB (@SFV on black) and Grayscale Alpha (@ALP) PNGs
                BitmapData bd = rgba.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                byte[] src = new byte[W * H * 4];
                Marshal.Copy(bd.Scan0, src, 0, src.Length);
                rgba.UnlockBits(bd);

                byte[] rgbBytes = new byte[W * H * 4];
                byte[] alpBytes = new byte[W * H * 4];
                // CRI Sofdec2 @ALP (alpha_type=1) expects STRAIGHT (unpremultiplied) RGB in @SFV!
                // Premultiplying over black causes double-alpha darkening (alpha^2) & dark fringes on translucent rays.
                // Preserve straight RGB where a > 0, and bleed neighboring RGB 4px outward into a == 0 for clean YUV420 MPEG-1 edges.
                for (int i = 0; i < src.Length; i += 4) {
                    byte a = src[i + 3];
                    if (a > 0) {
                        rgbBytes[i]     = src[i];
                        rgbBytes[i + 1] = src[i + 1];
                        rgbBytes[i + 2] = src[i + 2];
                    } else {
                        rgbBytes[i] = 0; rgbBytes[i + 1] = 0; rgbBytes[i + 2] = 0;
                    }
                    rgbBytes[i + 3] = 255;

                    alpBytes[i]     = a;
                    alpBytes[i + 1] = a;
                    alpBytes[i + 2] = a;
                    alpBytes[i + 3] = 255;
                }
                // Dilate straight RGB 3 passes into alpha==0 border pixels so 4:2:0 chroma subsampling never pulls black into translucent edges
                byte[] mask = new byte[W * H];
                for (int p = 0; p < W * H; p++) mask[p] = (src[p * 4 + 3] > 0) ? (byte)1 : (byte)0;
                for (int pass = 0; pass < 3; pass++) {
                    byte[] nextMask = (byte[])mask.Clone();
                    byte[] nextRgb  = (byte[])rgbBytes.Clone();
                    for (int y = 0; y < H; y++) {
                        int yOff = y * W;
                        for (int x = 0; x < W; x++) {
                            if (mask[yOff + x] != 0) continue;
                            int sumB = 0, sumG = 0, sumR = 0, cnt = 0;
                            for (int dy = -1; dy <= 1; dy++) {
                                int ny = y + dy; if (ny < 0 || ny >= H) continue;
                                int nyOff = ny * W;
                                for (int dx = -1; dx <= 1; dx++) {
                                    int nx = x + dx; if (nx < 0 || nx >= W) continue;
                                    if (mask[nyOff + nx] != 0) {
                                        int ni = (nyOff + nx) * 4;
                                        sumB += rgbBytes[ni]; sumG += rgbBytes[ni + 1]; sumR += rgbBytes[ni + 2]; cnt++;
                                    }
                                }
                            }
                            if (cnt > 0) {
                                int ci = (yOff + x) * 4;
                                nextRgb[ci]     = (byte)(sumB / cnt);
                                nextRgb[ci + 1] = (byte)(sumG / cnt);
                                nextRgb[ci + 2] = (byte)(sumR / cnt);
                                nextMask[yOff + x] = 1;
                            }
                        }
                    }
                    mask = nextMask;
                    rgbBytes = nextRgb;
                }

                using (Bitmap bRgb = new Bitmap(W, H, PixelFormat.Format32bppArgb))
                using (Bitmap bAlp = new Bitmap(W, H, PixelFormat.Format32bppArgb)) {
                    BitmapData d1 = bRgb.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                    Marshal.Copy(rgbBytes, 0, d1.Scan0, rgbBytes.Length);
                    bRgb.UnlockBits(d1);
                    bRgb.Save(Path.Combine(rgbDir, string.Format("f_{0:D3}.png", f)), ImageFormat.Png);

                    BitmapData d2 = bAlp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                    Marshal.Copy(alpBytes, 0, d2.Scan0, alpBytes.Length);
                    bAlp.UnlockBits(d2);
                    bAlp.Save(Path.Combine(alpDir, string.Format("f_{0:D3}.png", f)), ImageFormat.Png);
                }
            }
        }
    }
}
"@
[FcWipeRenderer]::RenderAll('${rgbDir.replace(/'/g, "''")}', '${alpDir.replace(/'/g, "''")}', '${path.resolve(__dirname, '..', 'assets', 'brand_flat').replace(/'/g, "''")}')
`;
  const psPath = path.join(path.dirname(rgbDir), 'render_wipe.ps1');
  fs.writeFileSync(psPath, psScript, 'utf8');
  const res = spawnSync('powershell', ['-ExecutionPolicy', 'Bypass', '-File', psPath], { encoding: 'utf8' });
  if (res.status !== 0) throw new Error('Wipe frame render failed:\n' + res.stderr + '\n' + res.stdout);
}

function buildDualAlphaUsm(sfvBuf, alpBuf, outUsmPath) {
  const width = 720, height = 480, framerateN = 60000, framerateD = 1000, chunkFrameRate = 6000;
  const sfvFrames = splitMpeg1Frames(sfvBuf);
  const alpFrames = splitMpeg1Frames(alpBuf);
  if (sfvFrames.length !== alpFrames.length) {
    throw new Error(`Frame count mismatch: @SFV=${sfvFrames.length} vs @ALP=${alpFrames.length}`);
  }
  const totalFrames = sfvFrames.length;
  const totalSfvBytes = sfvFrames.reduce((s, f) => s + f.data.length, 0);
  const totalAlpBytes = alpFrames.reduce((s, f) => s + f.data.length, 0);
  const maxSfvPay = sfvFrames.reduce((m, f) => Math.max(m, f.data.length), 0);
  const maxAlpPay = alpFrames.reduce((m, f) => Math.max(m, f.data.length), 0);
  const maxSfvChunk = align32(32 + maxSfvPay);
  const maxAlpChunk = align32(32 + maxAlpPay);
  const sfvKeyCount = sfvFrames.filter(f => f.isKey).length;
  const alpKeyCount = alpFrames.filter(f => f.isKey).length;

  const cridCols = [
    { name: 'fmtver', type: 4 }, { name: 'filename', type: 10 }, { name: 'filesize', type: 4 },
    { name: 'datasize', type: 4 }, { name: 'stmid', type: 4 }, { name: 'chno', type: 2 },
    { name: 'minchk', type: 2 }, { name: 'minbuf', type: 4 }, { name: 'avbps', type: 4 }
  ];
  const vidHdrCols = [
    { name: 'width', type: 4 }, { name: 'height', type: 4 }, { name: 'mat_width', type: 4 },
    { name: 'mat_height', type: 4 }, { name: 'disp_width', type: 4 }, { name: 'disp_height', type: 4 },
    { name: 'scrn_width', type: 4 }, { name: 'mpeg_dcprec', type: 0 }, { name: 'mpeg_codec', type: 0 },
    { name: 'alpha_type', type: 4 }, { name: 'total_frames', type: 4 }, { name: 'framerate_n', type: 4 },
    { name: 'framerate_d', type: 4 }, { name: 'metadata_count', type: 4 }, { name: 'metadata_size', type: 4 },
    { name: 'ixsize', type: 4 }, { name: 'pre_padding', type: 4 }, { name: 'max_picture_size', type: 4 },
    { name: 'color_space', type: 4 }, { name: 'picture_type', type: 4 }
  ];
  const seekCols = [
    { name: 'ofs_byte', type: 6 }, { name: 'ofs_frmid', type: 5 },
    { name: 'num_skip', type: 3 }, { name: 'resv', type: 3 }
  ];

  const dummySfvSeek = makeUsmChunk('@SFV', 3, 0, 30, buildUsmUtf('VIDEO_SEEKINFO', seekCols, Array.from({ length: sfvKeyCount }, () => ({ ofs_byte: 0, ofs_frmid: 0, num_skip: 0, resv: 0 }))));
  const dummyAlpSeek = makeUsmChunk('@ALP', 3, 0, 30, buildUsmUtf('VIDEO_SEEKINFO', seekCols, Array.from({ length: alpKeyCount }, () => ({ ofs_byte: 0, ofs_frmid: 0, num_skip: 0, resv: 0 }))));

  const sfvHdr = makeUsmChunk('@SFV', 1, 0, 30, buildUsmUtf('VIDEO_HDRINFO', vidHdrCols, [{
    width, height, mat_width: width, mat_height: height, disp_width: width, disp_height: height,
    scrn_width: 0, mpeg_dcprec: 11, mpeg_codec: 1, alpha_type: 0,
    total_frames: totalFrames, framerate_n: framerateN, framerate_d: framerateD,
    metadata_count: 1, metadata_size: dummySfvSeek.length, ixsize: maxSfvChunk,
    pre_padding: 0, max_picture_size: 0, color_space: 0, picture_type: 0
  }]));
  const alpHdr = makeUsmChunk('@ALP', 1, 0, 30, buildUsmUtf('VIDEO_HDRINFO', vidHdrCols, [{
    width, height, mat_width: width, mat_height: height, disp_width: width, disp_height: height,
    scrn_width: 0, mpeg_dcprec: 11, mpeg_codec: 1, alpha_type: 1,
    total_frames: totalFrames, framerate_n: framerateN, framerate_d: framerateD,
    metadata_count: 1, metadata_size: dummyAlpSeek.length, ixsize: maxAlpChunk,
    pre_padding: 0, max_picture_size: 0, color_space: 0, picture_type: 0
  }]));

  const sfvHdrEnd  = makeUsmChunk('@SFV', 2, 0, 30, END_HEADER);
  const alpHdrEnd  = makeUsmChunk('@ALP', 2, 0, 30, END_HEADER);
  const sfvMetaEnd = makeUsmChunk('@SFV', 2, 0, 30, END_METADATA);
  const alpMetaEnd = makeUsmChunk('@ALP', 2, 0, 30, END_METADATA);

  const cridTotalSize = 2048;
  let curOff = cridTotalSize + sfvHdr.length + alpHdr.length + sfvHdrEnd.length + alpHdrEnd.length
    + dummySfvSeek.length + dummyAlpSeek.length + sfvMetaEnd.length + alpMetaEnd.length;

  const streamChunks = [];
  const sfvSeekRows = [];
  const alpSeekRows = [];

  for (let i = 0; i < totalFrames; i++) {
    const ft = i * 100;
    if (sfvFrames[i].isKey) sfvSeekRows.push({ ofs_byte: curOff, ofs_frmid: i, num_skip: 0, resv: 0 });
    const vc = makeUsmChunk('@SFV', 0, ft, chunkFrameRate, sfvFrames[i].data);
    streamChunks.push(vc);
    curOff += vc.length;

    if (i === totalFrames - 1) {
      const ve = makeUsmChunk('@SFV', 2, 0, 30, END_CONTENTS);
      streamChunks.push(ve);
      curOff += ve.length;
    }

    if (alpFrames[i].isKey) alpSeekRows.push({ ofs_byte: curOff, ofs_frmid: i, num_skip: 0, resv: 0 });
    const ac = makeUsmChunk('@ALP', 0, ft, chunkFrameRate, alpFrames[i].data);
    streamChunks.push(ac);
    curOff += ac.length;

    if (i === totalFrames - 1) {
      const ae = makeUsmChunk('@ALP', 2, 0, 30, END_CONTENTS);
      streamChunks.push(ae);
      curOff += ae.length;
    }
  }

  const totalFileSize = curOff;
  const dur = (totalFrames * framerateD) / framerateN;
  const realSfvSeek = makeUsmChunk('@SFV', 3, 0, 30, buildUsmUtf('VIDEO_SEEKINFO', seekCols, sfvSeekRows));
  const realAlpSeek = makeUsmChunk('@ALP', 3, 0, 30, buildUsmUtf('VIDEO_SEEKINFO', seekCols, alpSeekRows));
  if (realSfvSeek.length !== dummySfvSeek.length || realAlpSeek.length !== dummyAlpSeek.length) {
    throw new Error('Seek table size mismatch');
  }

  const baseName = path.basename(outUsmPath);
  const aviName = path.basename(outUsmPath, '.usm') + '.avi';
  const cridChunk = makeUsmChunk('CRID', 1, 0, 30, buildUsmUtf('CRIUSF_DIR_STREAM', cridCols, [
    { fmtver: 0, filename: baseName, filesize: totalFileSize, datasize: 0, stmid: 0, chno: 65535, minchk: 1, minbuf: align2048(maxSfvChunk + maxAlpChunk + 98304), avbps: Math.round(totalFileSize * 8 / dur) },
    { fmtver: 0, filename: aviName,  filesize: totalSfvBytes, datasize: 0, stmid: 0x40534656, chno: 0, minchk: 3, minbuf: maxSfvPay, avbps: Math.round(totalSfvBytes * 8 / dur) },
    { fmtver: 0, filename: aviName,  filesize: totalAlpBytes, datasize: 0, stmid: 0x40414C50, chno: 0, minchk: 3, minbuf: maxAlpPay, avbps: Math.round(totalAlpBytes * 8 / dur) }
  ]), cridTotalSize);

  fs.mkdirSync(path.dirname(outUsmPath), { recursive: true });
  const fd = fs.openSync(outUsmPath, 'w');
  try {
    for (const blk of [cridChunk, sfvHdr, alpHdr, sfvHdrEnd, alpHdrEnd, realSfvSeek, realAlpSeek, sfvMetaEnd, alpMetaEnd, ...streamChunks]) {
      fs.writeSync(fd, blk);
    }
  } finally {
    fs.closeSync(fd);
  }
  return { totalFileSize, totalFrames, sfvKeyCount, alpKeyCount };
}

function verifyDualUsm(usmPath, ffmpegBin, expectedFrames = 76) {
  const b = fs.readFileSync(usmPath);
  let off = 0, sfv = 0, alp = 0;
  const sfvOff = new Map(), alpOff = new Map();
  let sfvSeek = [], alpSeek = [];
  while (off + 32 <= b.length) {
    const id = b.subarray(off, off + 4).toString('ascii');
    const sz = b.readUInt32BE(off + 4), dOff = b.readUInt16BE(off + 8), pad = b.readUInt16BE(off + 10), t = b[off + 15];
    const pay = b.subarray(off + 8 + dOff, off + 8 + sz - pad);
    if (off % 32 !== 0) throw new Error('Misaligned chunk at ' + off);
    if (t === 3) {
      if (id === '@SFV') sfvSeek = parseUtf(pay);
      else if (id === '@ALP') alpSeek = parseUtf(pay);
    } else if (t === 0) {
      if (id === '@SFV') { sfvOff.set(off, { i: sfv, key: pay[0]===0 && pay[1]===0 && pay[2]===1 && pay[3]===0xb3 }); sfv++; }
      else if (id === '@ALP') { alpOff.set(off, { i: alp, key: pay[0]===0 && pay[1]===0 && pay[2]===1 && pay[3]===0xb3 }); alp++; }
    }
    off += 8 + sz;
  }
  if (off !== b.length || sfv !== alp || (expectedFrames > 0 && sfv !== expectedFrames)) {
    throw new Error(`Count mismatch: sfv=${sfv}, alp=${alp}, expected=${expectedFrames}`);
  }
  for (const s of sfvSeek) { const hit = sfvOff.get(s.ofs_byte); if (!hit || hit.i !== s.ofs_frmid || !hit.key) throw new Error('Bad @SFV seek'); }
  for (const s of alpSeek) { const hit = alpOff.get(s.ofs_byte); if (!hit || hit.i !== s.ofs_frmid || !hit.key) throw new Error('Bad @ALP seek'); }

  const dec = spawnSync(ffmpegBin, ['-v', 'error', '-i', usmPath, '-f', 'null', '-'], { encoding: 'utf8' });
  if (dec.status !== 0 || (dec.stderr && dec.stderr.trim())) throw new Error('FFmpeg decode error:\n' + dec.stderr);
}

// Convert any user MP4/MOV/MKV video clip (auto-clamped to max 2.5s @ 60fps 720x480) into valid dual-stream @SFV+@ALP WEPESwipe_hd.usm
function encodeCustomVideoToWipeUsm(inputVideoPath, outUsmPath, ffmpegBin) {
  if (!fs.existsSync(inputVideoPath)) throw new Error('Input video not found: ' + inputVideoPath);
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'pes2017_custom_wipe_'));
  const sfvPath = path.join(tmpDir, 'sfv.m1v');
  const alpPath = path.join(tmpDir, 'alp.m1v');
  try {
    // 1) Encode RGB stream (@SFV): scale+crop to 720x480 @ 60fps, max 2.0s (120 frames), MPEG-1 no B-frames
    const r1 = spawnSync(ffmpegBin, [
      '-y', '-v', 'error', '-i', inputVideoPath,
      '-t', '2.0', '-an',
      '-vf', 'fps=60,scale=720:480:force_original_aspect_ratio=increase,crop=720:480',
      '-c:v', 'mpeg1video', '-pix_fmt', 'yuv420p',
      '-g', '15', '-bf', '0', '-sc_threshold', '1000000000', '-flags', '+cgop',
      '-b:v', '8500k', '-maxrate', '11000k', '-bufsize', '2200k',
      '-f', 'mpeg1video', sfvPath
    ], { encoding: 'utf8' });
    if (r1.status !== 0) throw new Error('Custom wipe RGB encode failed:\n' + r1.stderr);

    const sfvBuf = fs.readFileSync(sfvPath);
    const sfvFrames = splitMpeg1Frames(sfvBuf);
    const nFrames = sfvFrames.length;
    if (nFrames < 10) throw new Error('Custom wipe video too short (< 10 frames @ 60fps)');
    const fadeFrames = Math.min(12, Math.floor(nFrames / 4));
    const fadeOutStart = Math.max(fadeFrames, nFrames - fadeFrames);

    // 2) Synthesize silky matching @ALP alpha matte (smooth fade-in -> 100% solid cover -> smooth fade-out) with EXACT same frame count!
    const r2 = spawnSync(ffmpegBin, [
      '-y', '-v', 'error',
      '-f', 'lavfi', '-i', `color=c=white:s=720x480:r=60:d=${(nFrames / 60).toFixed(4)}`,
      '-frames:v', String(nFrames),
      '-vf', `fade=t=in:st=0:n=${fadeFrames}:color=black,fade=t=out:s=${fadeOutStart}:n=${fadeFrames}:color=black`,
      '-c:v', 'mpeg1video', '-pix_fmt', 'yuv420p',
      '-g', '15', '-bf', '0', '-sc_threshold', '1000000000', '-flags', '+cgop',
      '-b:v', '4500k', '-maxrate', '8000k', '-bufsize', '1800k',
      '-f', 'mpeg1video', alpPath
    ], { encoding: 'utf8' });
    if (r2.status !== 0) throw new Error('Custom wipe Alpha encode failed:\n' + r2.stderr);

    const meta = buildDualAlphaUsm(sfvBuf, fs.readFileSync(alpPath), outUsmPath);
    verifyDualUsm(outUsmPath, ffmpegBin, nFrames);
    return meta;
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
}

module.exports = { findFfmpeg, buildDualAlphaUsm, verifyDualUsm, encodeCustomVideoToWipeUsm };

if (require.main === module) {
  const fromVidIdx = process.argv.indexOf('--from-video');
  const outIdx = process.argv.indexOf('--out');
  if (fromVidIdx >= 0 && process.argv[fromVidIdx + 1]) {
    const inVid = process.argv[fromVidIdx + 1];
    const outUsm = (outIdx >= 0 && process.argv[outIdx + 1])
      ? process.argv[outIdx + 1]
      : path.join(path.resolve(__dirname, '..'), 'workspace/staging/common/menu/fade/WEPESwipe_hd.usm');
    const ffmpegBin = findFfmpeg('ffmpeg');
    console.log(`Converting custom video -> 60fps PES 2017 Replay Wipe: ${path.basename(inVid)}...`);
    const meta = encodeCustomVideoToWipeUsm(inVid, outUsm, ffmpegBin);
    console.log(`OK! Custom wipe encoded & verified -> ${outUsm} (${(meta.totalFileSize / 1024).toFixed(1)} KB, ${meta.totalFrames} frames @ 60fps)`);
    process.exit(0);
  }
  const MOD_ROOT = path.resolve(__dirname, '..');
  const outPath = path.join(MOD_ROOT, 'workspace/staging', 'common', 'menu', 'fade', 'WEPESwipe_hd.usm');
  const ffmpegBin = findFfmpeg('ffmpeg');
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'pes2017_wipe_'));
  const rgbDir = path.join(tmpDir, 'rgb');
  const alpDir = path.join(tmpDir, 'alp');
  const sfvPath = path.join(tmpDir, 'sfv.m1v');
  const alpPath = path.join(tmpDir, 'alp.m1v');

  try {
    console.log('Rendering 76 frames (720x480 @ 60fps) of silky Broadcast Stepped Diagonal Wipe (Wipe-In + Hold + Wipe-Out)...');
    renderWipeFrames(rgbDir, alpDir);

    // Optional preview strip saved to scratch if requested via --preview <dir>
    const pIdx = process.argv.indexOf('--preview');
    if (pIdx >= 0 && process.argv[pIdx + 1]) {
      const pDir = process.argv[pIdx + 1];
      fs.mkdirSync(pDir, { recursive: true });
      const pr1 = spawnSync(ffmpegBin, ['-y', '-v', 'error', '-framerate', '60', '-i', path.join(rgbDir, 'f_%03d.png'), '-vf', "select='not(mod(n,8))',scale=180:120,tile=5x2", '-frames:v', '1', path.join(pDir, 'fc_wipe_rgb_strip.png')], { encoding: 'utf8' });
      if (pr1.status !== 0) throw new Error('Wipe RGB preview strip failed:\n' + pr1.stderr);
      const pr2 = spawnSync(ffmpegBin, ['-y', '-v', 'error', '-framerate', '60', '-i', path.join(alpDir, 'f_%03d.png'), '-vf', "select='not(mod(n,8))',scale=180:120,tile=5x2", '-frames:v', '1', path.join(pDir, 'fc_wipe_alp_strip.png')], { encoding: 'utf8' });
      if (pr2.status !== 0) throw new Error('Wipe Alpha preview strip failed:\n' + pr2.stderr);
    }

    console.log('Encoding 60fps @SFV (RGB) and @ALP (Alpha Matte) MPEG-1 streams (zero B-frame stutter)...');
    const encArgs = (dir, outM1v, br) => [
      '-y', '-v', 'error', '-framerate', '60', '-i', path.join(dir, 'f_%03d.png'),
      '-an', '-c:v', 'mpeg1video', '-pix_fmt', 'yuv420p',
      '-g', '15', '-bf', '0', '-sc_threshold', '1000000000', '-flags', '+cgop',
      '-b:v', br, '-maxrate', '11000k', '-bufsize', '2200k', '-f', 'mpeg1video', outM1v
    ];
    const r1 = spawnSync(ffmpegBin, encArgs(rgbDir, sfvPath, '8500k'), { encoding: 'utf8' });
    if (r1.status !== 0) throw new Error('RGB encode failed:\n' + r1.stderr);
    const r2 = spawnSync(ffmpegBin, encArgs(alpDir, alpPath, '5500k'), { encoding: 'utf8' });
    if (r2.status !== 0) throw new Error('Alpha encode failed:\n' + r2.stderr);

    console.log('Muxing dual-stream CRI Sofdec2 WEPESwipe_hd.usm...');
    const meta = buildDualAlphaUsm(fs.readFileSync(sfvPath), fs.readFileSync(alpPath), outPath);
    console.log('Verifying @SFV + @ALP seek tables & FFmpeg decode...');
    verifyDualUsm(outPath, ffmpegBin);

    // Sync official Football Club 60fps wipe into presets cache so Studio switches stay fresh
    const fcPresetWipe = path.join(MOD_ROOT, 'assets', 'presets', 'transitions', 'fc_ribbon', 'WEPESwipe_hd.usm');
    fs.mkdirSync(path.dirname(fcPresetWipe), { recursive: true });
    fs.copyFileSync(outPath, fcPresetWipe);

    console.log(`\nSelesai! WEPESwipe_hd.usm (${(meta.totalFileSize / 1024).toFixed(1)} KB) berhasil dibuat & 100% terverifikasi (${meta.totalFrames} frames @ 60fps, @SFV + @ALP)!`);
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
}
