<#
  PES 2017 - Football Club In-Game, Scoreboard, Master League, Game Plan, Competition Chrome & SaveIcon Composer
  Generates Football Club cohesive PNG assets into assets\ingame_ui\,
  distinct dmmTile_transferUpdate.png master in tiles_source_raw\, and 34 SaveIcons into workspace\staging\common\menu\saveicon\:
    1. modeMainMenuFl_fc.png     (510x225, ARGB8888 -> Master League & BAL Hub Obsidian Icons)
    2. cmnIcon_fc.png            (492x231, ARGB8888 -> eng & use cmnIcon.bin with PS5 Volt-Silver gamepad icon)
    3. matchMenu_fc.png          (1014x561, ARGB8888 -> Pre-Match Menu avatar Obsidian-Emerald + modern pitch)
    4. pauseMenu_fc.png          (945x429, ARGB8888 -> In-Match Pause Menu Volt-Green indicator + modern pitch)
    5. gamePlan_fc.png           (1020x880, DXT5 0x1122101A -> Game Plan Obsidian-Volt shields + modern pitch)
    6. topModeSelectDMM_tex_fc.png (224x128, DXT5 0x1122101A -> Main Menu corner ribbons & badges Football Club style)
    7. cmnTextureUcl/Uel/Acl/Ccl/Usc_fc.png (255x105 x 5 -> Competition chrome harmonized to Obsidian base)
    8. 34 SaveIcons (pes + we -> Football Club Obsidian + FOOTBALL CLUB emblem preserving each mode icon)
    9. tiles_source_raw\dmmTile_transferUpdate.png (1344x756 -> bespoke Football Club Live Transfer visual, zero ML duplicate)
#>
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\pes2017_tex_lib.ps1')

if (-not ([System.Management.Automation.PSTypeName]'FcInGameUiComposer').Type) {
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.IO.Compression;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class FcInGameUiComposer {
    static uint U32BE(byte[] b, int o) { return ((uint)b[o]<<24)|((uint)b[o+1]<<16)|((uint)b[o+2]<<8)|b[o+3]; }
    static ushort U16BE(byte[] b, int o) { return (ushort)((b[o]<<8)|b[o+1]); }
    static byte Clamp(float v) { return (byte)Math.Max(0, Math.Min(255, (int)Math.Round(v))); }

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

    static Bitmap DecodeBinTex0(string binPath) {
        byte[] pk = File.ReadAllBytes(binPath), raw;
        using (var ms = new MemoryStream(pk, 18, pk.Length - 18))
        using (var ds = new DeflateStream(ms, CompressionMode.Decompress))
        using (var o = new MemoryStream()) { ds.CopyTo(o); raw = o.ToArray(); }
        int txp = -1;
        for (int i = 0; i < Math.Min(512, raw.Length - 4); i++)
            if (raw[i]=='T' && raw[i+1]=='X' && raw[i+2]=='P' && raw[i+3]=='2') { txp = i; break; }
        int dOff = (int)U32BE(raw, txp + 0x74);
        int un = (int)U32BE(raw, txp + dOff), cp = (int)U32BE(raw, txp + dOff + 4);
        byte[] tx = DecompressLzss0(raw, txp + dOff + 8, cp, un);
        int W = U16BE(tx, 16), H = U16BE(tx, 18);
        uint fmt = U32BE(tx, 20);
        byte[] bgra = new byte[W * H * 4];
        if (fmt == 0x11221015u) {
            int s = 64;
            for (int i = 0; i < bgra.Length; i += 4) {
                bgra[i+3] = tx[s]; bgra[i+2] = tx[s+1]; bgra[i+1] = tx[s+2]; bgra[i] = tx[s+3]; s += 4;
            }
        } else if (fmt == 0x1122101Au) {
            int bxC = W / 4, byC = H / 4, pos = 64;
            int[] aPal = new int[8]; int[,] cPal = new int[4, 3];
            for (int by = 0; by < byC; by++) for (int bx = 0; bx < bxC; bx++) {
                byte[] blk = new byte[16];
                for (int w = 0; w < 16; w += 2) { blk[w] = tx[pos+w+1]; blk[w+1] = tx[pos+w]; }
                pos += 16;
                aPal[0] = blk[0]; aPal[1] = blk[1];
                if (aPal[0] > aPal[1]) { for (int k = 1; k <= 6; k++) aPal[k+1] = ((7-k)*aPal[0] + k*aPal[1]) / 7; }
                else { for (int k = 1; k <= 4; k++) aPal[k+1] = ((5-k)*aPal[0] + k*aPal[1]) / 5; aPal[6] = 0; aPal[7] = 255; }
                ulong aBits = (ulong)blk[2] | ((ulong)blk[3]<<8) | ((ulong)blk[4]<<16) | ((ulong)blk[5]<<24) | ((ulong)blk[6]<<32) | ((ulong)blk[7]<<40);
                ushort c0 = (ushort)(blk[8] | (blk[9]<<8)), c1 = (ushort)(blk[10] | (blk[11]<<8));
                uint cBits = (uint)(blk[12] | (blk[13]<<8) | (blk[14]<<16) | (blk[15]<<24));
                cPal[0,0] = ((c0>>11)&31)*255/31; cPal[0,1] = ((c0>>5)&63)*255/63; cPal[0,2] = (c0&31)*255/31;
                cPal[1,0] = ((c1>>11)&31)*255/31; cPal[1,1] = ((c1>>5)&63)*255/63; cPal[1,2] = (c1&31)*255/31;
                for (int ch = 0; ch < 3; ch++) { cPal[2,ch] = (2*cPal[0,ch]+cPal[1,ch])/3; cPal[3,ch] = (cPal[0,ch]+2*cPal[1,ch])/3; }
                for (int py = 0; py < 4; py++) {
                    int row = ((by*4+py)*W + bx*4)*4;
                    for (int px = 0; px < 4; px++) {
                        int pi = py*4+px, ai = (int)((aBits>>(3*pi))&7), ci = (int)((cBits>>(2*pi))&3);
                        bgra[row+px*4]=(byte)cPal[ci,2]; bgra[row+px*4+1]=(byte)cPal[ci,1]; bgra[row+px*4+2]=(byte)cPal[ci,0]; bgra[row+px*4+3]=(byte)aPal[ai];
                    }
                }
            }
        } else throw new Exception("Unsupported format 0x" + fmt.ToString("X8"));
        Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
        BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        Marshal.Copy(bgra, 0, bd.Scan0, bgra.Length);
        bmp.UnlockBits(bd);
        return bmp;
    }

    static void RgbToHsv(byte r, byte g, byte b, out float h, out float s, out float v) {
        float rf = r/255f, gf = g/255f, bf = b/255f;
        float max = Math.Max(rf, Math.Max(gf, bf)), min = Math.Min(rf, Math.Min(gf, bf)), d = max - min;
        v = max; s = max > 0f ? d / max : 0f;
        if (d == 0f) h = 0f;
        else if (max == rf) h = 60f * (((gf - bf) / d) % 6f);
        else if (max == gf) h = 60f * (((bf - rf) / d) + 2f);
        else h = 60f * (((rf - gf) / d) + 4f);
        if (h < 0f) h += 360f;
    }

    static void DrawCenteredLogo(Graphics g, Bitmap logo, int x, int y, int w, int h, int padX, int padY) {
        int aw = w - padX * 2, ah = h - padY * 2;
        float sc = Math.Min((float)aw / logo.Width, (float)ah / logo.Height);
        int dw = (int)Math.Round(logo.Width * sc), dh = (int)Math.Round(logo.Height * sc);
        g.DrawImage(logo, x + (w - dw) / 2, y + (h - dh) / 2, dw, dh);
    }

    // 1. Master League & Become a Legend Hub Icons (modeMainMenuFl.bin 510x225)
    static void BuildModeMainMenuFl(string bkpDir, string outDir) {
        using (Bitmap bmp = DecodeBinTex0(Path.Combine(bkpDir, @"common\menu\general\modeMainMenuFl.bin"))) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    // Keep ONLY the 4 top-left competition flags (Left col: Red/ACL/UEL x<85,y<118; Top-2nd: UCL x<168,y<40) intact!
                    if ((x < 85 && y < 118) || (x < 168 && y < 40)) continue;
                    int i = (y * W + x) * 4;
                    if (px[i + 3] == 0) continue;
                    byte b = px[i], g = px[i + 1], r = px[i + 2];
                    float h, s, v; RgbToHsv(r, g, b, out h, out s, out v);
                    if (h >= 195f && h <= 250f && s >= 0.14f) {
                        if (v < 0.55f) {
                            // Slate-blue circle background -> Deep Football Club Obsidian Slate (#141C26)
                            float lum = (0.28f*r + 0.52f*g + 0.20f*b) * 0.45f;
                            px[i] = Clamp(lum * 1.15f + 12f); px[i+1] = Clamp(lum * 1.00f + 9f); px[i+2] = Clamp(lum * 0.88f + 7f);
                        } else {
                            // Light blue-silver foreground icon -> Crisp Brushed Metallic Silver
                            float lum = Math.Min(245f, (0.28f*r + 0.52f*g + 0.20f*b) * 1.14f);
                            px[i] = Clamp(lum * 1.03f); px[i+1] = Clamp(lum * 1.00f); px[i+2] = Clamp(lum * 0.96f);
                        }
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);
            bmp.Save(Path.Combine(outDir, "modeMainMenuFl_fc.png"), ImageFormat.Png);
        }
    }

    // 3. cmnIcon.bin (492x231) -> Replace Konami blue gamepad icon (x=395..438, y=2..44) with PS5 Obsidian+Theme Accent emblem
    static void BuildCmnIcon(string bkpDir, string outDir, Color accentVolt) {
        using (Bitmap bmp = DecodeBinTex0(Path.Combine(bkpDir, @"eng\menu\system\cmnIcon.bin"))) {
            using (Graphics g = Graphics.FromImage(bmp)) {
                g.CompositingMode = CompositingMode.SourceCopy;
                using (SolidBrush clear = new SolidBrush(Color.Transparent)) {
                    g.FillRectangle(clear, 396, 1, 42, 42);
                }
                g.CompositingMode = CompositingMode.SourceOver;
                g.SmoothingMode = SmoothingMode.AntiAlias;
                // Sleek Dark Obsidian circle + Theme Volt ring + crisp white DualSense glyph
                using (SolidBrush bg = new SolidBrush(Color.FromArgb(255, 16, 22, 30)))
                using (Pen ring = new Pen(accentVolt, 2.2f)) {
                    g.FillEllipse(bg, 398, 3, 38, 38);
                    g.DrawEllipse(ring, 398, 3, 38, 38);
                }
                // Stylized crisp white PS5 DualSense silhouette inside (404..430, 12..31)
                using (GraphicsPath pad = new GraphicsPath()) {
                    PointF[] pts = new PointF[] {
                        new PointF(407, 15), new PointF(427, 15),
                        new PointF(430, 26), new PointF(426, 30),
                        new PointF(422, 25), new PointF(412, 25),
                        new PointF(408, 30), new PointF(404, 26)
                    };
                    pad.AddClosedCurve(pts, 0.3f);
                    using (SolidBrush wb = new SolidBrush(Color.FromArgb(255, 240, 246, 252))) g.FillPath(wb, pad);
                }
                // Micro D-pad & symbols cutouts on gamepad
                using (SolidBrush dark = new SolidBrush(Color.FromArgb(255, 16, 22, 30))) {
                    g.FillRectangle(dark, 408, 19.5f, 5, 1.6f);
                    g.FillRectangle(dark, 409.7f, 17.8f, 1.6f, 5);
                    g.FillEllipse(dark, 422.5f, 18.0f, 2.2f, 2.2f);
                    g.FillEllipse(dark, 422.5f, 21.6f, 2.2f, 2.2f);
                    g.FillEllipse(dark, 420.5f, 19.8f, 2.2f, 2.2f);
                    g.FillEllipse(dark, 424.5f, 19.8f, 2.2f, 2.2f);
                }
            }
            bmp.Save(Path.Combine(outDir, "cmnIcon_fc.png"), ImageFormat.Png);
        }
    }

    // 4. Pre-Match Menu (matchMenu.bin 1014x561) -> Recolor Konami bright blue avatar badge + refine pitch
    static void BuildMatchMenu(string bkpDir, string outDir, Color accentDeep) {
        using (Bitmap bmp = DecodeBinTex0(Path.Combine(bkpDir, @"common\menu\general\matchMenu.bin"))) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    int i = (y * W + x) * 4;
                    if (px[i + 3] == 0) continue;
                    byte b = px[i], g = px[i + 1], r = px[i + 2];
                    if (x >= 930 && y <= 90) {
                        float h, s, v; RgbToHsv(r, g, b, out h, out s, out v);
                        if (h >= 190f && h <= 245f && s >= 0.30f) {
                            float lum = Math.Min(1.25f, (0.28f*r + 0.52f*g + 0.20f*b) / 140f);
                            px[i] = Clamp(accentDeep.B * lum + 8f); px[i+1] = Clamp(accentDeep.G * lum + 8f); px[i+2] = Clamp(accentDeep.R * lum + 6f);
                        }
                    } else if (x < 930) {
                        px[i] = Clamp(b * 0.86f); px[i+1] = Clamp(g * 0.86f); px[i+2] = Clamp(r * 0.78f);
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);
            bmp.Save(Path.Combine(outDir, "matchMenu_fc.png"), ImageFormat.Png);
        }
    }

    // 5. Pause Menu (pauseMenu.bin 945x429) -> Konami blue indicator -> Theme Volt + modern darker tactical pitch
    static void BuildPauseMenu(string bkpDir, string outDir, Color accentVolt) {
        using (Bitmap bmp = DecodeBinTex0(Path.Combine(bkpDir, @"common\menu\general\pauseMenu.bin"))) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    int i = (y * W + x) * 4;
                    if (px[i + 3] == 0) continue;
                    byte b = px[i], g = px[i + 1], r = px[i + 2];
                    if (x >= 560) {
                        float h, s, v; RgbToHsv(r, g, b, out h, out s, out v);
                        if (h >= 195f && h <= 245f && s >= 0.40f) {
                            px[i] = accentVolt.B; px[i+1] = accentVolt.G; px[i+2] = accentVolt.R;
                        }
                    } else {
                        px[i] = Clamp(b * 0.84f); px[i+1] = Clamp(g * 0.84f); px[i+2] = Clamp(r * 0.76f);
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);
            bmp.Save(Path.Combine(outDir, "pauseMenu_fc.png"), ImageFormat.Png);
        }
    }

    // 6. Game Plan (gamePlan.bin 1020x880 DXT5) -> Tactical dark-emerald pitch + razor-sharp vector metallic Football Club Shields
    static void DrawGamePlanShield(Graphics g, float x, float y, float w, float h, Color cTop, Color cBot, Color cRim, Color cAccent) {
        float cx = x + w * 0.5f;
        PointF[] outer = new PointF[] {
            new PointF(cx, y + 1f),
            new PointF(x + w - 4f, y + 4f),
            new PointF(x + w - 1f, y + 10f),
            new PointF(x + w - 2.5f, y + h * 0.68f),
            new PointF(x + w * 0.80f, y + h * 0.86f),
            new PointF(cx, y + h - 1.5f),
            new PointF(x + w * 0.20f, y + h * 0.86f),
            new PointF(x + 2.5f, y + h * 0.68f),
            new PointF(x + 1f, y + 10f),
            new PointF(x + 4f, y + 4f)
        };
        PointF[] inner = new PointF[] {
            new PointF(cx, y + 4.5f),
            new PointF(x + w - 6.5f, y + 7f),
            new PointF(x + w - 4.5f, y + 12f),
            new PointF(x + w - 5.5f, y + h * 0.66f),
            new PointF(x + w * 0.78f, y + h * 0.82f),
            new PointF(cx, y + h - 5f),
            new PointF(x + w * 0.22f, y + h * 0.82f),
            new PointF(x + 5.5f, y + h * 0.66f),
            new PointF(x + 4.5f, y + 12f),
            new PointF(x + 6.5f, y + 7f)
        };
        using (var brRim = new LinearGradientBrush(new RectangleF(x, y, w, h), cRim, Color.FromArgb(255, 22, 28, 36), 130f))
        using (var brCore = new LinearGradientBrush(new RectangleF(x, y, w, h), cTop, cBot, 115f))
        using (var pOut = new Pen(Color.FromArgb(220, cRim), 1.2f))
        using (var pIn = new Pen(Color.FromArgb(145, 255, 255, 255), 0.9f)) {
            g.FillPolygon(brRim, outer);
            g.FillPolygon(brCore, inner);
            // Diagonal metallic sheen inside shield
            var st = g.Save();
            using (var gpIn = new GraphicsPath()) {
                gpIn.AddPolygon(inner);
                g.SetClip(gpIn);
                using (var brSh = new SolidBrush(Color.FromArgb(30, 255, 255, 255))) {
                    g.FillPolygon(brSh, new PointF[] { new PointF(x, y), new PointF(x + w, y), new PointF(x, y + h) });
                }
                using (var brBar = new SolidBrush(Color.FromArgb(230, cAccent))) {
                    g.FillRectangle(brBar, x + 6f, y + 5f, w - 12f, 3.8f);
                }
            }
            g.Restore(st);
            g.DrawPolygon(pIn, inner);
            g.DrawPolygon(pOut, outer);
        }
    }

    static void BuildGamePlan(string bkpDir, string outDir, Color accentVolt, Color accentDeep) {
        using (Bitmap bmp = DecodeBinTex0(Path.Combine(bkpDir, @"common\menu\general\gamePlan.bin"))) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    int i = (y * W + x) * 4;
                    if (px[i + 3] == 0) continue;
                    byte b = px[i], g = px[i + 1], r = px[i + 2];
                    if (x < 960 && y < 576 && g > r + 10) {
                        px[i] = Clamp(b * 0.88f); px[i+1] = Clamp(g * 0.88f); px[i+2] = Clamp(r * 0.80f);
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);

            using (Graphics g = Graphics.FromImage(bmp)) {
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                g.CompositingMode = CompositingMode.SourceCopy;
                using (var clr = new SolidBrush(Color.Transparent)) {
                    g.FillRectangle(clr, 947, 602, 60, 62);
                    g.FillRectangle(clr, 947, 670, 60, 62);
                }
                g.CompositingMode = CompositingMode.SourceOver;
                // Shield 0: Obsidian + Brushed Platinum Silver
                DrawGamePlanShield(g, 948f, 603f, 58f, 60f,
                    Color.FromArgb(255, 34, 44, 56), Color.FromArgb(255, 13, 18, 25),
                    Color.FromArgb(255, 214, 226, 240), Color.FromArgb(255, 198, 212, 228));
                // Shield 1: Obsidian + Luminous Theme Accent
                DrawGamePlanShield(g, 948f, 671f, 58f, 60f,
                    Color.FromArgb(255, Clamp(accentDeep.R * 0.85f + 8f), Clamp(accentDeep.G * 0.85f + 8f), Clamp(accentDeep.B * 0.85f + 8f)),
                    Color.FromArgb(255, Clamp(accentDeep.R * 0.30f + 7f), Clamp(accentDeep.G * 0.30f + 8f), Clamp(accentDeep.B * 0.30f + 10f)),
                    accentVolt, accentVolt);
            }
            bmp.Save(Path.Combine(outDir, "gamePlan_fc.png"), ImageFormat.Png);
        }
    }

    // 7. Main Menu DMM Badges (topModeSelectDMM.bin 224x128 DXT5) -> Football Club Obsidian-Theme corner ribbons & Volt-ringed 1/2/3 badges
    static void BuildDmmBadges(string bkpDir, string outDir, Color accentVolt, Color accentMid, Color accentDeep) {
        using (Bitmap bmp = DecodeBinTex0(Path.Combine(bkpDir, @"common\menu\general\topModeSelectDMM.bin"))) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    int i = (y * W + x) * 4;
                    if (px[i + 3] == 0) continue;
                    byte b = px[i], g = px[i + 1], r = px[i + 2];
                    float h, s, v; RgbToHsv(r, g, b, out h, out s, out v);
                    if (x < 126) {
                        if ((h <= 25f || h >= 335f) && s >= 0.08f) {
                            float t = v;
                            float emB = accentMid.B * 0.62f * t + accentDeep.B * 0.25f + 6f;
                            float emG = accentMid.G * 0.62f * t + accentDeep.G * 0.25f + 6f;
                            float emR = accentMid.R * 0.62f * t + accentDeep.R * 0.25f + 5f;
                            if (s >= 0.45f) {
                                px[i] = Clamp(emB); px[i+1] = Clamp(emG); px[i+2] = Clamp(emR);
                            } else {
                                float w = (0.45f - s) / 0.37f;
                                px[i]   = Clamp(emB * (1f - w) + 250f * w);
                                px[i+1] = Clamp(emG * (1f - w) + 250f * w);
                                px[i+2] = Clamp(emR * (1f - w) + 248f * w);
                            }
                        }
                    } else {
                        if (h >= 190f && h <= 245f && s >= 0.14f && v < 0.65f) {
                            px[i] = 36; px[i+1] = 28; px[i+2] = 20;
                        }
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);

            using (Graphics g = Graphics.FromImage(bmp)) {
                g.SmoothingMode = SmoothingMode.AntiAlias;
                using (Pen vp = new Pen(Color.FromArgb(245, accentVolt.R, accentVolt.G, accentVolt.B), 2.2f)) {
                    g.DrawLine(vp, 0, 56, 56, 0);
                    g.DrawLine(vp, 64, 56, 120, 0);
                    g.DrawLine(vp, 0, 120, 56, 64);
                    g.DrawLine(vp, 64, 120, 120, 64);
                }
                using (Pen cp = new Pen(Color.FromArgb(230, accentVolt.R, accentVolt.G, accentVolt.B), 1.8f)) {
                    g.DrawEllipse(cp, 132.5f, 4.5f, 41f, 41f);
                    g.DrawEllipse(cp, 179.5f, 4.5f, 41f, 41f);
                    g.DrawEllipse(cp, 132.5f, 51.5f, 41f, 41f);
                }
            }
            bmp.Save(Path.Combine(outDir, "topModeSelectDMM_tex_fc.png"), ImageFormat.Png);
        }
    }

    // 8. Harmonize Competition Chrome (cmnTextureUcl/Uel/Acl/Ccl/Usc.bin 255x105) dark slate bases to Obsidian while preserving official accents
    static void BuildCompetitionChrome(string bkpDir, string outDir) {
        string[] names = new string[] { "cmnTextureUcl", "cmnTextureUel", "cmnTextureAcl", "cmnTextureCcl", "cmnTextureUsc" };
        foreach (string name in names) {
            using (Bitmap bmp = DecodeBinTex0(Path.Combine(bkpDir, @"common\menu\system\" + name + ".bin"))) {
                int W = bmp.Width, H = bmp.Height;
                BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
                byte[] px = new byte[W * H * 4];
                Marshal.Copy(bd.Scan0, px, 0, px.Length);
                for (int y = 0; y < H; y++) {
                    for (int x = 0; x < W; x++) {
                        int i = (y * W + x) * 4;
                        if (px[i + 3] == 0) continue;
                        byte b = px[i], g = px[i + 1], r = px[i + 2];
                        float h, s, v; RgbToHsv(r, g, b, out h, out s, out v);
                        // Only darken muted low-saturation dark slate structural bars -> cleaner deep Obsidian (keeps official UCL/UEL/ACL vibrant colors!)
                        if (s < 0.45f && v < 0.55f) {
                            px[i] = Clamp(b * 0.58f); px[i+1] = Clamp(g * 0.58f); px[i+2] = Clamp(r * 0.55f);
                        }
                    }
                }
                Marshal.Copy(px, 0, bd.Scan0, px.Length);
                bmp.UnlockBits(bd);
                bmp.Save(Path.Combine(outDir, name + "_fc.png"), ImageFormat.Png);
            }
        }
    }

    // 9. Personal Data Select (pdSelect.bin 570x159) -> Active Theme hexagon pill & arrow, neutral slate inactive pills
    static void BuildPdSelect(string bkpDir, string outDir, Color accentPri, Color accentMid, Color accentDeep) {
        using (Bitmap bmp = DecodeBinTex0(Path.Combine(bkpDir, @"common\menu\mode\pdSelect.bin"))) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);

            int pillMinY = H, pillMaxY = 0;
            for (int y = 75; y < 135; y++) {
                for (int x = 0; x < W; x++) {
                    int i = (y * W + x) * 4;
                    if (px[i + 3] > 200 && px[i] > px[i + 2] + 60) {
                        if (y < pillMinY) pillMinY = y;
                        if (y > pillMaxY) pillMaxY = y;
                    }
                }
            }
            float pillSpan = Math.Max(1f, (float)(pillMaxY - pillMinY));

            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    int i = (y * W + x) * 4;
                    if (px[i + 3] == 0) continue;
                    byte b = px[i], g = px[i + 1], r = px[i + 2];
                    float h, s, v; RgbToHsv(r, g, b, out h, out s, out v);

                    if (y < 70) {
                        float lum = 0.28f * r + 0.56f * g + 0.16f * b;
                        px[i]     = Clamp(lum * 0.96f);
                        px[i + 1] = Clamp(lum * 0.96f);
                        px[i + 2] = Clamp(lum * 0.93f);
                    } else if (h >= 195f && h <= 245f && s >= 0.25f) {
                        if (y <= 135) {
                            float t = Math.Max(0f, Math.Min(1f, (y - pillMinY) / pillSpan));
                            bool isTopRim = (y <= pillMinY + 1);
                            bool isBotRim = (y >= pillMaxY - 1);
                            float cr = accentMid.R * (1f - t) + accentDeep.R * t;
                            float cg = accentMid.G * (1f - t) + accentDeep.G * t;
                            float cb = accentMid.B * (1f - t) + accentDeep.B * t;
                            if (isTopRim) { cr = accentPri.R; cg = accentPri.G; cb = accentPri.B; }
                            else if (isBotRim) { cr = accentMid.R * 0.78f; cg = accentMid.G * 0.78f; cb = accentMid.B * 0.78f; }
                            px[i]     = Clamp(cb);
                            px[i + 1] = Clamp(cg);
                            px[i + 2] = Clamp(cr);
                        } else {
                            float t = Math.Max(0f, Math.Min(1f, (y - 136f) / 20f));
                            px[i]     = Clamp(accentPri.B * (1f - t) + accentMid.B * t);
                            px[i + 1] = Clamp(accentPri.G * (1f - t) + accentMid.G * t);
                            px[i + 2] = Clamp(accentPri.R * (1f - t) + accentMid.R * t);
                        }
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);
            bmp.Save(Path.Combine(outDir, "pdSelect_fc.png"), ImageFormat.Png);
        }
    }

    // 10. Use Player Select (usePlayerSelect.bin 474x252) -> PS5 DualSense & Theme Accent P1 circle
    static void BuildUsePlayerSelect(string bkpDir, string desDir, string outDir, Color accentMid) {
        using (Bitmap bmp = DecodeBinTex0(Path.Combine(bkpDir, @"common\menu\general\usePlayerSelect.bin"))) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int y = 0; y <= 122 && y < H; y++) {
                for (int x = 350; x < W; x++) {
                    int i = (y * W + x) * 4;
                    if (px[i + 3] == 0) continue;
                    byte b = px[i], g = px[i + 1], r = px[i + 2];
                    float h, s, v; RgbToHsv(r, g, b, out h, out s, out v);
                    if (h >= 195f && h <= 250f && s >= 0.25f) {
                        float cr = accentMid.R * v;
                        float cg = accentMid.G * v;
                        float cb = accentMid.B * v;
                        if (s < 0.60f) {
                            float w = (0.60f - s) / 0.35f;
                            cr = cr * (1f - w) + 250f * w;
                            cg = cg * (1f - w) + 250f * w;
                            cb = cb * (1f - w) + 250f * w;
                        }
                        px[i] = Clamp(cb); px[i + 1] = Clamp(cg); px[i + 2] = Clamp(cr);
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);

            // Replace both top-left Xbox silhouette (47..128, 36..89) and top-mid Xbox One pad (219..305, 36..89) with PS5 DualSense!
            string ps5Path = Path.Combine(desDir, "ps5_dualsense_cutout.png");
            if (!File.Exists(ps5Path)) {
                throw new FileNotFoundException("Missing ps5_dualsense_cutout.png (run build_ps5_buttons.ps1 before compose_fc_ingame_ui.ps1!)", ps5Path);
            }
            using (Bitmap ps5 = new Bitmap(ps5Path)) {
                // Build clean monochrome slate silhouette of PS5 DualSense for the inactive slot
                using (Bitmap ps5Sil = new Bitmap(ps5.Width, ps5.Height, PixelFormat.Format32bppArgb)) {
                    BitmapData sbd = ps5.LockBits(new Rectangle(0, 0, ps5.Width, ps5.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                    BitmapData dbd = ps5Sil.LockBits(new Rectangle(0, 0, ps5.Width, ps5.Height), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                    byte[] spx = new byte[ps5.Width * ps5.Height * 4];
                    byte[] dpx = new byte[spx.Length];
                    Marshal.Copy(sbd.Scan0, spx, 0, spx.Length);
                    ps5.UnlockBits(sbd);
                    for (int k = 0; k < spx.Length; k += 4) {
                        byte a = spx[k + 3];
                        dpx[k] = 142; dpx[k + 1] = 136; dpx[k + 2] = 128; dpx[k + 3] = a; // Clean neutral slate #80888E
                    }
                    Marshal.Copy(dpx, 0, dbd.Scan0, dpx.Length);
                    ps5Sil.UnlockBits(dbd);

                    using (Graphics g = Graphics.FromImage(bmp)) {
                        g.CompositingMode = CompositingMode.SourceCopy;
                        using (SolidBrush clear = new SolidBrush(Color.Transparent)) {
                            g.FillRectangle(clear, 40, 28, 96, 72);
                            g.FillRectangle(clear, 212, 28, 100, 72);
                        }
                        g.CompositingMode = CompositingMode.SourceOver;
                        g.SmoothingMode = SmoothingMode.HighQuality;
                        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                        DrawCenteredLogo(g, ps5Sil, 45, 32, 86, 62, 0, 0);
                        DrawCenteredLogo(g, ps5,    216, 32, 92, 62, 0, 0);
                    }
                }
            }
            bmp.Save(Path.Combine(outDir, "usePlayerSelect_fc.png"), ImageFormat.Png);
        }
    }

    // 11. Re-theme all 34 SaveIcons (common\menu\saveicon\pes\ & we\) -> Football Club Obsidian + Theme Studio Glow + Flat Logo
    static void BuildSaveIcons(string bkpDir, string desDir, string liveDir, Color accentVolt) {
        string flatLogo = Path.Combine(desDir, @"brand_flat\lockup_green_white.png");
        if (!File.Exists(flatLogo)) flatLogo = Path.Combine(desDir, "logo_football_club_transparent.png");
        using (Bitmap logo = new Bitmap(flatLogo)) {
            foreach (string sub in new string[] { "pes", "we" }) {
                string srcFolder = Path.Combine(bkpDir, @"common\menu\saveicon\" + sub);
                if (!Directory.Exists(srcFolder)) continue;
                string dstFolder = Path.Combine(liveDir, @"common\menu\saveicon\" + sub);
                Directory.CreateDirectory(dstFolder);
                foreach (string srcFile in Directory.GetFiles(srcFolder, "*.png")) {
                    using (Bitmap orig = new Bitmap(srcFile)) {
                        int W = orig.Width, H = orig.Height;
                        using (Bitmap dst = new Bitmap(W, H, PixelFormat.Format32bppArgb)) {
                            using (Graphics g = Graphics.FromImage(dst)) {
                                g.SmoothingMode = SmoothingMode.HighQuality;
                                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                                using (LinearGradientBrush bg = new LinearGradientBrush(
                                    new Point(0, 0), new Point(W, H),
                                    Color.FromArgb(255, 8, 12, 18), Color.FromArgb(255, 14, 22, 28))) {
                                    g.FillRectangle(bg, 0, 0, W, H);
                                }
                                using (GraphicsPath gp = new GraphicsPath()) {
                                    gp.AddEllipse(W * 0.1f, -H * 0.2f, W * 0.8f, H * 0.85f);
                                    using (PathGradientBrush pgb = new PathGradientBrush(gp)) {
                                        pgb.CenterColor = Color.FromArgb(45, accentVolt.R, accentVolt.G, accentVolt.B);
                                        pgb.SurroundColors = new Color[] { Color.FromArgb(0, 8, 12, 18) };
                                        g.FillPath(pgb, gp);
                                    }
                                }
                                using (Pen lp = new Pen(Color.FromArgb(45, accentVolt.R, accentVolt.G, accentVolt.B), 1.4f)) {
                                    g.DrawLine(lp, W * 0.12f, 0, 0, H * 0.45f);
                                    g.DrawLine(lp, W, H * 0.55f, W * 0.85f, H);
                                }
                                DrawCenteredLogo(g, logo, 14, 6, W - 28, (int)(H * 0.28f), 10, 2);
                                using (Pen div = new Pen(Color.FromArgb(145, accentVolt.R, accentVolt.G, accentVolt.B), 1.2f)) {
                                    g.DrawLine(div, W * 0.18f, H * 0.368f, W * 0.82f, H * 0.368f);
                                }
                            }
                            // Extract & composite the full unclipped white lower mode emblem (ML, BL, CUP, EDIT, etc.) from y >= H * 0.382!
                            int yCut = (int)(H * 0.382f);
                            BitmapData obd = orig.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                            BitmapData dbd = dst.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
                            byte[] opx = new byte[W * H * 4], dpx = new byte[W * H * 4];
                            Marshal.Copy(obd.Scan0, opx, 0, opx.Length);
                            Marshal.Copy(dbd.Scan0, dpx, 0, dpx.Length);
                            orig.UnlockBits(obd);
                            for (int y = yCut; y < H; y++) {
                                for (int x = 0; x < W; x++) {
                                    int i = (y * W + x) * 4;
                                    float b = opx[i], g = opx[i+1], r = opx[i+2];
                                    float lum = 0.114f*b + 0.587f*g + 0.299f*r;
                                    // Preserve crisp bright white mode emblem pixels cleanly over our obsidian-emerald backdrop
                                    float sat = (Math.Max(r, Math.Max(g, b)) - Math.Min(r, Math.Min(g, b))) / Math.Max(1f, Math.Max(r, Math.Max(g, b)));
                                    if (lum > 115f && sat < 0.32f) {
                                        float m = Math.Min(1f, (lum - 115f) / 100f);
                                        dpx[i]     = Clamp(dpx[i]     * (1f - m) + 245f * m);
                                        dpx[i + 1] = Clamp(dpx[i + 1] * (1f - m) + 245f * m);
                                        dpx[i + 2] = Clamp(dpx[i + 2] * (1f - m) + 240f * m);
                                    }
                                }
                            }
                            Marshal.Copy(dpx, 0, dbd.Scan0, dpx.Length);
                            dst.UnlockBits(dbd);
                            dst.Save(Path.Combine(dstFolder, Path.GetFileName(srcFile)), ImageFormat.Png);
                        }
                    }
                }
            }
        }
    }

    // 10. Bespoke distinct 1344x756 master for dmmTile_transferUpdate (Football Club Studio Live Transfer Telemetry Dashboard!)
    static void BuildTransferUpdateMaster(string desDir, string rawDir, Color accentVolt, Color accentPri, Color accentDeep) {
        const int W = 1344, H = 756;
        using (Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (Graphics g = Graphics.FromImage(bmp)) {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;

            string bgPath = Path.Combine(desDir, "bg_common_submenu_v2.png");
            if (File.Exists(bgPath)) {
                using (Bitmap studio = new Bitmap(bgPath))
                using (ImageAttributes ia = new ImageAttributes()) {
                    ColorMatrix cm = new ColorMatrix(new float[][] {
                        new float[] { 0.45f, 0, 0, 0, 0 },
                        new float[] { 0, 0.50f, 0, 0, 0 },
                        new float[] { 0, 0, 0.52f, 0, 0 },
                        new float[] { 0, 0, 0, 1, 0 },
                        new float[] { -0.02f, -0.01f, 0.01f, 0, 1 }
                    });
                    ia.SetColorMatrix(cm);
                    g.DrawImage(studio, new Rectangle(0, 0, W, H), 0, 0, studio.Width, studio.Height, GraphicsUnit.Pixel, ia);
                }
            } else {
                using (LinearGradientBrush bg = new LinearGradientBrush(
                    new Point(0, 0), new Point(W, H),
                    Color.FromArgb(255, 7, 11, 16), Color.FromArgb(255, 13, 24, 34))) {
                    g.FillRectangle(bg, 0, 0, W, H);
                }
            }

            using (LinearGradientBrush leftDim = new LinearGradientBrush(
                new Point(0, 0), new Point(W, 0),
                Color.FromArgb(230, 6, 9, 14), Color.FromArgb(40, 6, 9, 14))) {
                g.FillRectangle(leftDim, 0, 0, W, H);
            }

            // Theme ambient studio glow behind telemetry dashboard on right
            using (GraphicsPath gp = new GraphicsPath()) {
                gp.AddEllipse(470, -30, 860, 820);
                using (PathGradientBrush pgb = new PathGradientBrush(gp)) {
                    pgb.CenterColor = Color.FromArgb(95, accentPri.R, accentPri.G, accentPri.B);
                    pgb.SurroundColors = new Color[] { Color.FromArgb(0, 8, 12, 18) };
                    g.FillPath(pgb, gp);
                }
            }

            using (Pen orbitP = new Pen(Color.FromArgb(52, accentVolt.R, accentVolt.G, accentVolt.B), 1.6f)) {
                for (int r = 130; r <= 390; r += 65) {
                    g.DrawEllipse(orbitP, 910 - r, 378 - r, r * 2, r * 2);
                }
                g.DrawEllipse(orbitP, 910 - 190, 378 - 325, 380, 650);
                g.DrawEllipse(orbitP, 910 - 325, 378 - 140, 650, 280);
            }

            RectangleF panel = new RectangleF(545, 130, 730, 496);
            using (LinearGradientBrush pb = new LinearGradientBrush(
                new PointF(panel.Left, panel.Top), new PointF(panel.Right, panel.Bottom),
                Color.FromArgb(215, 14, 21, 30), Color.FromArgb(230, 9, 14, 21)))
            using (Pen pBorder = new Pen(Color.FromArgb(95, 180, 210, 230), 1.8f)) {
                g.FillRectangle(pb, panel);
                g.DrawRectangle(pBorder, panel.X, panel.Y, panel.Width, panel.Height);
            }
            using (LinearGradientBrush topBar = new LinearGradientBrush(
                new PointF(panel.Left, panel.Top), new PointF(panel.Right, panel.Top),
                accentVolt, accentPri)) {
                g.FillRectangle(topBar, panel.X, panel.Y, panel.Width, 6);
            }

            using (SolidBrush dotGlow = new SolidBrush(Color.FromArgb(75, accentVolt.R, accentVolt.G, accentVolt.B)))
            using (SolidBrush dotCore = new SolidBrush(accentVolt)) {
                g.FillEllipse(dotGlow, 574, 158, 28, 28);
                g.FillEllipse(dotCore, 581, 165, 14, 14);
            }
            using (SolidBrush barDim = new SolidBrush(Color.FromArgb(140, 195, 215, 230)))
            using (SolidBrush barSub = new SolidBrush(Color.FromArgb(70, 195, 215, 230)))
            using (SolidBrush barHi  = new SolidBrush(Color.FromArgb(230, accentVolt.R, accentVolt.G, accentVolt.B))) {
                g.FillRectangle(barDim, 616, 166, 175, 12);
                g.FillRectangle(barSub, 804, 168, 92, 8);
                int[] bh = new int[] { 12, 20, 28, 16, 32, 24, 14 };
                for (int k = 0; k < bh.Length; k++) {
                    g.FillRectangle(k >= 4 ? barHi : barDim, 1155 + k * 13, 186 - bh[k], 8, bh[k]);
                }
            }
            using (Pen sep = new Pen(Color.FromArgb(48, 200, 225, 245), 1.2f)) {
                g.DrawLine(sep, 565, 206, 1255, 206);
            }

            float[] rowYs = new float[] { 232, 356, 480 };
            Color[] rowAcc = new Color[] {
                accentVolt,
                accentPri,
                Color.FromArgb(255, 210, 228, 244)
            };
            float[] fillPct = new float[] { 0.88f, 0.74f, 0.93f };
            for (int r = 0; r < 3; r++) {
                float ry = rowYs[r];
                using (SolidBrush rowBg = new SolidBrush(Color.FromArgb(145, 20, 30, 42)))
                using (Pen rowBd = new Pen(Color.FromArgb(55, rowAcc[r].R, rowAcc[r].G, rowAcc[r].B), 1.4f)) {
                    g.FillRectangle(rowBg, 575, ry, 670, 96);
                    g.DrawRectangle(rowBd, 575, ry, 670, 96);
                }
                PointF[] shieldL = new PointF[] {
                    new PointF(600, ry+18), new PointF(654, ry+18),
                    new PointF(654, ry+54), new PointF(627, ry+78), new PointF(600, ry+54)
                };
                using (LinearGradientBrush sbL = new LinearGradientBrush(new PointF(600, ry+18), new PointF(654, ry+78), Color.FromArgb(230, 62, 78, 96), Color.FromArgb(230, 24, 34, 46)))
                using (Pen spL = new Pen(Color.FromArgb(200, 195, 212, 228), 2.0f)) {
                    g.FillPolygon(sbL, shieldL); g.DrawPolygon(spL, shieldL);
                }
                PointF[] shieldR = new PointF[] {
                    new PointF(840, ry+18), new PointF(894, ry+18),
                    new PointF(894, ry+54), new PointF(867, ry+78), new PointF(840, ry+54)
                };
                using (LinearGradientBrush sbR = new LinearGradientBrush(new PointF(840, ry+18), new PointF(894, ry+78),
                    Color.FromArgb(230, Clamp(accentDeep.R + 12f), Clamp(accentDeep.G + 12f), Clamp(accentDeep.B + 12f)),
                    Color.FromArgb(230, 12, 20, 28)))
                using (Pen spR = new Pen(rowAcc[r], 2.4f)) {
                    g.FillPolygon(sbR, shieldR); g.DrawPolygon(spR, shieldR);
                }
                using (Pen glow = new Pen(Color.FromArgb(70, rowAcc[r].R, rowAcc[r].G, rowAcc[r].B), 9f))
                using (Pen core = new Pen(rowAcc[r], 3.4f)) {
                    glow.EndCap = core.EndCap = LineCap.ArrowAnchor;
                    g.DrawLine(glow, 682, ry + 36, 816, ry + 36);
                    g.DrawLine(core, 682, ry + 36, 816, ry + 36);
                }
                using (Pen back = new Pen(Color.FromArgb(165, 195, 215, 232), 2.4f)) {
                    back.EndCap = LineCap.ArrowAnchor;
                    g.DrawLine(back, 814, ry + 62, 684, ry + 62);
                }
                using (SolidBrush lbl = new SolidBrush(Color.FromArgb(215, 225, 236, 246)))
                using (SolidBrush trk = new SolidBrush(Color.FromArgb(90, 48, 64, 80)))
                using (SolidBrush fil = new SolidBrush(rowAcc[r]))
                using (SolidBrush subLbl = new SolidBrush(Color.FromArgb(115, 170, 195, 215))) {
                    g.FillRectangle(lbl, 924, ry + 22, 165, 11);
                    g.FillRectangle(trk, 924, ry + 48, 290, 10);
                    g.FillRectangle(fil, 924, ry + 48, 290f * fillPct[r], 10);
                    g.FillRectangle(subLbl, 924, ry + 68, 110, 7);
                }
            }
            Directory.CreateDirectory(rawDir);
            bmp.Save(Path.Combine(rawDir, "dmmTile_transferUpdate.png"), ImageFormat.Png);
        }
    }

    static Color ParseHex(string hex, Color fallback) {
        if (string.IsNullOrWhiteSpace(hex)) return fallback;
        hex = hex.Trim().TrimStart('#');
        if (hex.Length == 8) hex = hex.Substring(2, 6);
        if (hex.Length != 6) return fallback;
        return Color.FromArgb(255, Convert.ToInt32(hex.Substring(0,2),16), Convert.ToInt32(hex.Substring(2,2),16), Convert.ToInt32(hex.Substring(4,2),16));
    }

    public static void RunAll(string bkpDir, string desDir, string liveDir, string accentVoltHex, string accentPriHex, string accentMidHex, string accentDeepHex) {
        Color accentVolt = ParseHex(accentVoltHex, Color.FromArgb(255, 22, 255, 110));
        Color accentPri  = ParseHex(accentPriHex,  Color.FromArgb(255, 17, 232, 106));
        Color accentMid  = ParseHex(accentMidHex,  Color.FromArgb(255, 15, 154, 78));
        Color accentDeep = ParseHex(accentDeepHex, Color.FromArgb(255, 11, 86, 46));
        string outDir = Path.Combine(desDir, "ingame_ui");
        Directory.CreateDirectory(outDir);
        BuildModeMainMenuFl(bkpDir, outDir);
        BuildCmnIcon(bkpDir, outDir, accentVolt);
        BuildMatchMenu(bkpDir, outDir, accentDeep);
        BuildPauseMenu(bkpDir, outDir, accentVolt);
        BuildGamePlan(bkpDir, outDir, accentVolt, accentDeep);
        BuildDmmBadges(bkpDir, outDir, accentVolt, accentMid, accentDeep);
        BuildCompetitionChrome(bkpDir, outDir);
        BuildPdSelect(bkpDir, outDir, accentPri, accentMid, accentDeep);
        BuildUsePlayerSelect(bkpDir, desDir, outDir, accentMid);
        BuildSaveIcons(bkpDir, desDir, liveDir, accentVolt);
        BuildTransferUpdateMaster(desDir, Path.Combine(desDir, "tiles_source_raw"), accentVolt, accentPri, accentDeep);
    }
}
"@
}

$modRoot = Split-Path -Parent $PSScriptRoot
$theme = Get-ModThemeConfig -ModRoot $modRoot
[FcInGameUiComposer]::RunAll(
    (Join-Path $modRoot 'workspace\vanilla_backup'),
    (Join-Path $modRoot 'assets'),
    (Join-Path $modRoot 'workspace\staging'),
    $theme.colors.accentVolt, $theme.colors.accentPrimary, $theme.colors.accentEmerald, $theme.colors.accentEmeraldDeep)
Write-Output "Generated all Football Club In-Game UI, Scoreboard, ML/BAL Hub, Game Plan, Competition Chrome, 34 SaveIcons, and TransferUpdate master (theme=$($theme.preset))!"
