<#
  PES 2017 - Football Club Priority 1, 3 & 4 Cohesive Polish Composer
  Generates clean Football Club Obsidian-Emerald + Volt Green textures into assets\ingame_ui\ for:
    [P1] ML / BAL / Cup / League Banners & Mode Headers:
         - mainMenu_compe_pes_fc.png (1296x729 ARGB8888)
         - staffReport_t1_fc.png     (1062x222 ARGB8888, tex#1)
         - modeMainMenu_fc.png       (564x768 ARGB8888, preserves official UCL/UEL bottom strips)
         - sched_bg_05/07/09/13/15_fc.png (1424x312 DXT1 x 5 generic ML/BAL advance banners)
    [P3] In-Match HUD, Replay Bar & Global Stat Icons:
         - game2d_t0_fc.png          (252x165 ARGB8888 -> Dark Obsidian radar + Emerald chevron/bar)
         - game2d_t1_fc.png          (172x96 DXT5 -> Obsidian + Volt Green play/FF badges)
         - game2dReplay_t0_fc.png    (256x96 DXT5 -> Deep Obsidian replay bar swatches)
         - 8 global cmnIcon stat/status PNGs (NumGoal, NumAssist, NumMatches, AverageRating, MOM, MyTeamPlayer, Registered, TacticalConcept)
    [P4] Edit Mode Blue Frames:
         - editImgAdj_t0_fc.png (888x828 DXT5) & editImgAdj_t1_fc.png (872x408 DXT5)
         - editPaint_t0_fc.png  (1020x568 DXT5)
#>
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\pes2017_tex_lib.ps1"

if (-not ([System.Management.Automation.PSTypeName]'FcPolishComposer').Type) {
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.IO.Compression;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class FcPolishComposer {
    static uint U32BE(byte[] b, int o) { return ((uint)b[o]<<24)|((uint)b[o+1]<<16)|((uint)b[o+2]<<8)|b[o+3]; }
    static ushort U16BE(byte[] b, int o) { return (ushort)((b[o]<<8)|b[o+1]); }
    static byte Clamp(float v) { return (byte)Math.Max(0, Math.Min(255, (int)Math.Round(v))); }

    static byte[] DecLzss0(byte[] src, int off, int len, int exp) {
        byte[] o = new byte[exp], ring = new byte[4096];
        int r = 0xFEE, ip = off, ipEnd = off + len, op = 0, flags = 0, bits = 0;
        while (op < exp && ip < ipEnd) {
            if (bits == 0) { flags = src[ip++]; bits = 8; }
            if ((flags & 1) != 0) { byte b = src[ip++]; o[op++] = b; ring[r] = b; r = (r + 1) & 0xFFF; }
            else {
                if (ip + 1 >= ipEnd) break;
                int b1 = src[ip++], b2 = src[ip++], p = b1 | ((b2 & 0xF0) << 4), l = (b2 & 0x0F) + 3;
                for (int k = 0; k < l && op < exp; k++) { byte b = ring[(p + k) & 0xFFF]; o[op++] = b; ring[r] = b; r = (r + 1) & 0xFFF; }
            }
            flags >>= 1; bits--;
        }
        return o;
    }

    static Bitmap DecodeBinTex(string binPath, int texIdx) {
        byte[] pk = File.ReadAllBytes(binPath), raw;
        using (var ms = new MemoryStream(pk, 18, pk.Length - 18))
        using (var ds = new DeflateStream(ms, CompressionMode.Decompress))
        using (var o = new MemoryStream()) { ds.CopyTo(o); raw = o.ToArray(); }
        int txp = -1;
        for (int i = 0; i < Math.Min(512, raw.Length - 4); i++)
            if (raw[i]=='T' && raw[i+1]=='X' && raw[i+2]=='P' && raw[i+3]=='2') { txp = i; break; }
        int dOff = (int)U32BE(raw, txp + 0x74 + texIdx * 12);
        int un = (int)U32BE(raw, txp + dOff), cp = (int)U32BE(raw, txp + dOff + 4);
        byte[] tx = DecLzss0(raw, txp + dOff + 8, cp, un);
        int W = U16BE(tx, 16), H = U16BE(tx, 18); uint fmt = U32BE(tx, 20);
        byte[] bgra = new byte[W * H * 4];
        if (fmt == 0x11221015u) {
            int s = 64;
            for (int i = 0; i < bgra.Length; i += 4) { bgra[i+3]=tx[s]; bgra[i+2]=tx[s+1]; bgra[i+1]=tx[s+2]; bgra[i]=tx[s+3]; s+=4; }
        } else if (fmt == 0x11221016u) {
            int bxC = W/4, byC = H/4, pos = 64; int[,] cPal = new int[4,3];
            for (int by=0; by<byC; by++) for (int bx=0; bx<bxC; bx++) {
                ushort c0 = (ushort)((tx[pos]<<8)|tx[pos+1]), c1 = (ushort)((tx[pos+2]<<8)|tx[pos+3]);
                uint bits = (uint)((tx[pos+4]<<8)|tx[pos+5]|(tx[pos+6]<<24)|(tx[pos+7]<<16)); pos += 8;
                cPal[0,0]=((c0>>11)&31)*255/31; cPal[0,1]=((c0>>5)&63)*255/63; cPal[0,2]=(c0&31)*255/31;
                cPal[1,0]=((c1>>11)&31)*255/31; cPal[1,1]=((c1>>5)&63)*255/63; cPal[1,2]=(c1&31)*255/31;
                if (c0 > c1) { for (int ch=0; ch<3; ch++) { cPal[2,ch]=(2*cPal[0,ch]+cPal[1,ch])/3; cPal[3,ch]=(cPal[0,ch]+2*cPal[1,ch])/3; } }
                else { for (int ch=0; ch<3; ch++) { cPal[2,ch]=(cPal[0,ch]+cPal[1,ch])/2; cPal[3,ch]=0; } }
                for (int py=0; py<4; py++) { int row=((by*4+py)*W+bx*4)*4; for (int px=0; px<4; px++) { int ci=(int)((bits>>(2*(py*4+px)))&3); bgra[row+px*4]=(byte)cPal[ci,2]; bgra[row+px*4+1]=(byte)cPal[ci,1]; bgra[row+px*4+2]=(byte)cPal[ci,0]; bgra[row+px*4+3]=255; } }
            }
        } else if (fmt == 0x1122101Au) {
            int bxC = W/4, byC = H/4, pos = 64; int[] aPal = new int[8]; int[,] cPal = new int[4,3];
            for (int by=0; by<byC; by++) for (int bx=0; bx<bxC; bx++) {
                byte[] blk = new byte[16]; for (int w=0; w<16; w+=2) { blk[w]=tx[pos+w+1]; blk[w+1]=tx[pos+w]; } pos+=16;
                aPal[0]=blk[0]; aPal[1]=blk[1];
                if (aPal[0]>aPal[1]) { for (int k=1;k<=6;k++) aPal[k+1]=((7-k)*aPal[0]+k*aPal[1])/7; }
                else { for (int k=1;k<=4;k++) aPal[k+1]=((5-k)*aPal[0]+k*aPal[1])/5; aPal[6]=0; aPal[7]=255; }
                ulong ab = (ulong)blk[2]|((ulong)blk[3]<<8)|((ulong)blk[4]<<16)|((ulong)blk[5]<<24)|((ulong)blk[6]<<32)|((ulong)blk[7]<<40);
                ushort c0=(ushort)(blk[8]|(blk[9]<<8)), c1=(ushort)(blk[10]|(blk[11]<<8));
                uint cb=(uint)(blk[12]|(blk[13]<<8)|(blk[14]<<16)|(blk[15]<<24));
                cPal[0,0]=((c0>>11)&31)*255/31; cPal[0,1]=((c0>>5)&63)*255/63; cPal[0,2]=(c0&31)*255/31;
                cPal[1,0]=((c1>>11)&31)*255/31; cPal[1,1]=((c1>>5)&63)*255/63; cPal[1,2]=(c1&31)*255/31;
                for (int ch=0;ch<3;ch++) { cPal[2,ch]=(2*cPal[0,ch]+cPal[1,ch])/3; cPal[3,ch]=(cPal[0,ch]+2*cPal[1,ch])/3; }
                for (int py=0;py<4;py++) { int row=((by*4+py)*W+bx*4)*4; for (int px=0;px<4;px++) { int pi=py*4+px, ai=(int)((ab>>(3*pi))&7), ci=(int)((cb>>(2*pi))&3); bgra[row+px*4]=(byte)cPal[ci,2]; bgra[row+px*4+1]=(byte)cPal[ci,1]; bgra[row+px*4+2]=(byte)cPal[ci,0]; bgra[row+px*4+3]=(byte)aPal[ai]; } }
            }
        } else throw new Exception("Unsupported fmt 0x" + fmt.ToString("X8"));
        Bitmap b = new Bitmap(W, H, PixelFormat.Format32bppArgb);
        BitmapData bd = b.LockBits(new Rectangle(0,0,W,H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        Marshal.Copy(bgra, 0, bd.Scan0, bgra.Length); b.UnlockBits(bd);
        return b;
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

    static void HsvToRgb(float h, float s, float v, out byte r, out byte g, out byte b) {
        float c = v * s;
        float x = c * (1f - Math.Abs(((h / 60f) % 2f) - 1f));
        float m = v - c;
        float rf=0, gf=0, bf=0;
        if (h < 60f)      { rf=c; gf=x; bf=0; }
        else if (h < 120f){ rf=x; gf=c; bf=0; }
        else if (h < 180f){ rf=0; gf=c; bf=x; }
        else if (h < 240f){ rf=0; gf=x; bf=c; }
        else if (h < 300f){ rf=x; gf=0; bf=c; }
        else              { rf=c; gf=0; bf=x; }
        r = Clamp((rf + m) * 255f); g = Clamp((gf + m) * 255f); b = Clamp((bf + m) * 255f);
    }

    static Color ParseHex(string hex) {
        hex = (hex ?? "#11E86A").Trim().TrimStart('#');
        if (hex.Length == 8) hex = hex.Substring(2, 6);
        if (hex.Length != 6) return Color.FromArgb(255, 17, 232, 106);
        return Color.FromArgb(255,
            Convert.ToInt32(hex.Substring(0, 2), 16),
            Convert.ToInt32(hex.Substring(2, 2), 16),
            Convert.ToInt32(hex.Substring(4, 2), 16));
    }

    static float WrapHue(float h) { h %= 360f; return h < 0f ? h + 360f : h; }

    // Smooth atmospheric shift: Konami blue/cyan (h=175..265) -> Active Football Club theme hue preserving white highlights & brightness!
    static void ShiftBlueBannerToFcTheme(string binPath, int texIdx, string outPng, float satScale, float valScale, float targetHue) {
        using (Bitmap bmp = DecodeBinTex(binPath, texIdx)) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int i = 0; i < px.Length; i += 4) {
                if (px[i + 3] == 0) continue;
                byte b = px[i], g = px[i+1], r = px[i+2];
                float h, s, v; RgbToHsv(r, g, b, out h, out s, out v);
                if (h >= 172f && h <= 270f && s >= 0.06f) {
                    float keepWhite = Math.Max(0f, Math.Min(1f, (v - 0.86f) / 0.14f)) * Math.Max(0f, 1f - s * 2.2f);
                    float newH = WrapHue(targetHue + (h - 215f) * 0.14f);
                    float newS = Math.Min(0.92f, s * satScale);
                    float newV = Math.Min(1.0f, v * (valScale + (1f - valScale) * keepWhite));
                    byte nr, ng, nb; HsvToRgb(newH, newS, newV, out nr, out ng, out nb);
                    px[i] = nb; px[i+1] = ng; px[i+2] = nr;
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // P1: modeMainMenu.bin (564x768) -> Neutralize light-blue/cyan row borders & blue swoosh (y < 662), keep UCL & UEL strips (y >= 662) untouched!
    static void BuildModeMainMenu(string bkpDir, string outDir, float targetHue) {
        using (Bitmap bmp = DecodeBinTex(Path.Combine(bkpDir, @"common\menu\general\modeMainMenu.bin"), 0)) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int y = 0; y < Math.Min(662, H); y++) {
                for (int x = 0; x < W; x++) {
                    int i = (y * W + x) * 4;
                    if (px[i + 3] == 0) continue;
                    byte b = px[i], g = px[i+1], r = px[i+2];
                    float h, s, v; RgbToHsv(r, g, b, out h, out s, out v);
                    if (h >= 175f && h <= 265f && s >= 0.06f) {
                        if (y < 540 && v > 0.72f) {
                            if (s >= 0.35f) {
                                byte nr, ng, nb; HsvToRgb(targetHue, Math.Min(0.85f, s * 0.95f), v * 0.92f, out nr, out ng, out nb);
                                px[i] = nb; px[i+1] = ng; px[i+2] = nr;
                            } else {
                                float lum = 0.28f*r + 0.56f*g + 0.16f*b;
                                px[i] = Clamp(lum); px[i+1] = Clamp(lum * 1.01f); px[i+2] = Clamp(lum * 0.99f);
                            }
                        } else {
                            byte nr, ng, nb; HsvToRgb(targetHue, Math.Min(0.88f, s * 0.82f), v * 0.78f, out nr, out ng, out nb);
                            px[i] = nb; px[i+1] = ng; px[i+2] = nr;
                        }
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);
            bmp.Save(Path.Combine(outDir, "modeMainMenu_fc.png"), ImageFormat.Png);
        }
    }

    // P3: game2d.bin (t0 252x165 ARGB8888 + t1 172x96 DXT5)
    static void BuildGame2dHud(string bkpDir, string outDir, float targetHue, Color voltCol, Color midCol) {
        string binPath = Path.Combine(bkpDir, @"common\menu\general\game2d.bin");
        using (Bitmap bmp = DecodeBinTex(binPath, 0)) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    int i = (y * W + x) * 4;
                    if (px[i + 3] == 0) continue;
                    byte b = px[i], g = px[i+1], r = px[i+2];
                    if (x < 142 && y < 88) {
                        float lum = 0.299f*r + 0.587f*g + 0.114f*b;
                        if (lum > 20f) {
                            float boost = Math.Min(1f, lum / 110f);
                            px[i]     = Clamp(238f * boost + 14f * (1f - boost));
                            px[i + 1] = Clamp(248f * boost + 20f * (1f - boost));
                            px[i + 2] = Clamp(242f * boost + 12f * (1f - boost));
                            px[i + 3] = Clamp(Math.Min(215f, px[i + 3] + 55f * boost));
                        } else {
                            px[i]     = 18;
                            px[i + 1] = 22;
                            px[i + 2] = 12;
                            px[i + 3] = Clamp(Math.Min(140f, px[i + 3] + 28f));
                        }
                    } else {
                        float h, s, v; RgbToHsv(r, g, b, out h, out s, out v);
                        if (h >= 195f && h <= 255f && s >= 0.35f) {
                            byte nr, ng, nb; HsvToRgb(targetHue, Math.Min(0.92f, s), Math.Min(1f, v * 1.15f), out nr, out ng, out nb);
                            px[i] = nb; px[i+1] = ng; px[i+2] = nr;
                        }
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);
            bmp.Save(Path.Combine(outDir, "game2d_t0_fc.png"), ImageFormat.Png);
        }

        // t1: Modern Obsidian + Theme Accent play & fast-forward circles (keep red ban icon on right intact!)
        using (Bitmap bmp = DecodeBinTex(binPath, 1)) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int y = 0; y < H; y++) {
                for (int x = 0; x < 72 && x < W; x++) {
                    int i = (y * W + x) * 4;
                    if (px[i + 3] == 0) continue;
                    byte b = px[i], g = px[i+1], r = px[i+2];
                    float h, s, v; RgbToHsv(r, g, b, out h, out s, out v);
                    if (h >= 85f && h <= 160f && s >= 0.30f) {
                        px[i] = (byte)(midCol.B * 0.72f); px[i+1] = (byte)(midCol.G * 0.72f); px[i+2] = (byte)(midCol.R * 0.72f);
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);
            using (Graphics g = Graphics.FromImage(bmp)) {
                g.SmoothingMode = SmoothingMode.AntiAlias;
                using (Pen vp = new Pen(Color.FromArgb(245, voltCol.R, voltCol.G, voltCol.B), 2.0f)) {
                    g.DrawEllipse(vp, 6.5f, 6.5f, 35.5f, 35.5f);
                    g.DrawEllipse(vp, 6.5f, 54.5f, 35.5f, 35.5f);
                }
            }
            bmp.Save(Path.Combine(outDir, "game2d_t1_fc.png"), ImageFormat.Png);
        }
    }

    // P3: game2dReplay.bin t0 (256x96 DXT5) -> Deepen slate-gray replay bar swatches to Carbon Obsidian
    static void BuildGame2dReplay(string bkpDir, string outDir) {
        using (Bitmap bmp = DecodeBinTex(Path.Combine(bkpDir, @"common\menu\general\game2dReplay.bin"), 0)) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int i = 0; i < px.Length; i += 4) {
                if (px[i + 3] == 0) continue;
                byte b = px[i], g = px[i+1], r = px[i+2];
                float lum = 0.28f*r + 0.56f*g + 0.16f*b;
                if (lum < 120f) {
                    px[i]     = Clamp(lum * 0.45f + 6f);
                    px[i + 1] = Clamp(lum * 0.42f + 5f);
                    px[i + 2] = Clamp(lum * 0.38f + 4f);
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);
            bmp.Save(Path.Combine(outDir, "game2dReplay_t0_fc.png"), ImageFormat.Png);
        }
    }

    // P3: Global Konami-Blue Stat/Status Icons -> Active Theme Accent
    static void BuildBlueCmnIcon(string bkpDir, string outDir, string name, float targetHue) {
        using (Bitmap bmp = DecodeBinTex(Path.Combine(bkpDir, @"common\menu\parts\" + name + ".bin"), 0)) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int i = 0; i < px.Length; i += 4) {
                if (px[i + 3] == 0) continue;
                byte b = px[i], g = px[i+1], r = px[i+2];
                float h, s, v; RgbToHsv(r, g, b, out h, out s, out v);
                if (h >= 190f && h <= 255f && s >= 0.18f) {
                    float newV = v > 0.70f ? 0.78f : Math.Min(0.62f, v * 1.05f);
                    byte nr, ng, nb; HsvToRgb(targetHue, Math.Min(0.90f, s), newV, out nr, out ng, out nb);
                    px[i] = nb; px[i+1] = ng; px[i+2] = nr;
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);
            bmp.Save(Path.Combine(outDir, name + "_fc.png"), ImageFormat.Png);
        }
    }

    // P4: Edit Mode Blue Frames (editImageAdjustment t0/t1, editPaint t0) -> Active Theme Borders
    static void BuildEditModeScreen(string bkpPath, int texIdx, string outPng, float targetHue) {
        using (Bitmap bmp = DecodeBinTex(bkpPath, texIdx)) {
            int W = bmp.Width, H = bmp.Height;
            BitmapData bd = bmp.LockBits(new Rectangle(0,0,W,H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int i = 0; i < px.Length; i += 4) {
                if (px[i + 3] == 0) continue;
                byte b = px[i], g = px[i+1], r = px[i+2];
                float h, s, v; RgbToHsv(r, g, b, out h, out s, out v);
                if (h >= 195f && h <= 250f && s >= 0.20f) {
                    byte nr, ng, nb; HsvToRgb(targetHue, Math.Min(0.84f, s * 1.15f), Math.Min(0.56f, v * 1.02f), out nr, out ng, out nb);
                    px[i] = nb; px[i+1] = ng; px[i+2] = nr;
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            bmp.UnlockBits(bd);
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    public static void RunAll(string bkpDir, string outDir, string primaryHex, string voltHex, string midHex) {
        Directory.CreateDirectory(outDir);
        Color priCol  = ParseHex(primaryHex);
        Color voltCol = ParseHex(voltHex);
        Color midCol  = ParseHex(midHex);
        float targetHue, ps, pv;
        RgbToHsv(priCol.R, priCol.G, priCol.B, out targetHue, out ps, out pv);

        // [P1] ML / BAL / Cup / League Banners & Headers
        ShiftBlueBannerToFcTheme(Path.Combine(bkpDir, @"common\menu\general\modeMainMenuFl_tex\mainMenu_compe_pes.bin"), 0, Path.Combine(outDir, "mainMenu_compe_pes_fc.png"), 0.85f, 0.72f, targetHue);
        ShiftBlueBannerToFcTheme(Path.Combine(bkpDir, @"common\menu\general\staffReport.bin"), 1, Path.Combine(outDir, "staffReport_t1_fc.png"), 0.85f, 0.72f, targetHue);
        BuildModeMainMenu(bkpDir, outDir, targetHue);
        foreach (string id in new string[] { "05", "07", "09", "13", "15" }) {
            ShiftBlueBannerToFcTheme(
                Path.Combine(bkpDir, @"common\menu\general\scheduleProceed_tex\scheduleProceed_bg_" + id + ".bin"),
                0,
                Path.Combine(outDir, "sched_bg_" + id + "_fc.png"),
                0.82f, 0.76f, targetHue
            );
        }

        // [P3] In-Match HUD, Replay Bar & Global Blue Stat Icons
        BuildGame2dHud(bkpDir, outDir, targetHue, voltCol, midCol);
        BuildGame2dReplay(bkpDir, outDir);
        foreach (string ic in new string[] {
            "cmnIconNumGoal", "cmnIconNumAssist", "cmnIconNumMatches", "cmnIconAverageRating",
            "cmnIconMOM", "cmnIconMyTeamPlayer", "cmnIconRegistered", "cmnIconTacticalConcept"
        }) {
            BuildBlueCmnIcon(bkpDir, outDir, ic, targetHue);
        }

        // [P4] Edit Mode Blue Frames
        BuildEditModeScreen(Path.Combine(bkpDir, @"common\menu\mode\editImageAdjustment.bin"), 0, Path.Combine(outDir, "editImgAdj_t0_fc.png"), targetHue);
        BuildEditModeScreen(Path.Combine(bkpDir, @"common\menu\mode\editImageAdjustment.bin"), 1, Path.Combine(outDir, "editImgAdj_t1_fc.png"), targetHue);
        BuildEditModeScreen(Path.Combine(bkpDir, @"common\menu\mode\editPaint.bin"), 0, Path.Combine(outDir, "editPaint_t0_fc.png"), targetHue);
    }
}
"@
}

$modRoot = Split-Path -Parent $PSScriptRoot
$theme   = Get-ModThemeConfig -ModRoot $modRoot
[FcPolishComposer]::RunAll((Join-Path $modRoot 'workspace\vanilla_backup'), (Join-Path $modRoot 'assets\ingame_ui'), $theme.colors.accentPrimary, $theme.colors.accentVolt, $theme.colors.accentEmerald)
Write-Output "Generated all 22 P1/P3/P4 Football Club polish PNGs (theme=$($theme.preset): $($theme.colors.accentPrimary))!"
