<#
  PES 2017 - Authentic Football Club Broadcast Overhaul (Package A - FOOTBALL CLUB Edition)
  Flat Swiss-editorial Football Club broadcast design (Pure Matte Black #0D1014 + Solid Football Club Green #11E86A + Crisp Pure White #FFFFFF, zero cheesy neon glow/gradients):
    1. licenceTexturePes_t0_fc.png (1824x724, ARGB8888) - Master broadcast fill swatch (Matte Black replacing Konami Teal), sharp 90deg Analysis/Commentary pills, sharp Exhibition/Venue & lower-third banners, flat Red/Yellow cards
    2. licenceTexturePes_t1_fc.png (1140x708, ARGB8888) - Sharp 90deg Football Club 3-column Match Card & Lineup plate (Football Club Green wings + Matte Black center + minimalist white FC crest)
    3. licenceTexturePes_t2_fc.png (1016x828, DXT5)     - Clean pure-white broadcast flash glint (eliminating cyan lens flare)
    4. game2dPes_t0_fc.png         (510x228,  ARGB8888) - Authentic flat Football Club Scoreboard (Matte Black header + Solid Green [FC] badge + Upright Bold FOOTBALL CLUB + Black Clock + Solid Green Stoppage)
    5. game2dPes_t1_fc.png         (120x108,  DXT5)     - Clean upright condensed geometric Bahnschrift scoreboard digits
    6. game2dPesEnter_t0_fc.png    (756x486,  ARGB8888) - Sharp straight white/green lineup borders + clean upright FOOTBALL CLUB wordmarks (100% kit stencils preserved)
    7. game2dPesPk_t0_fc.png       (54x54,    ARGB8888) - Flat high-contrast Football Club Penalty Shootout circles
    8. resultTimeline_t0_fc.png    (128x108,  DXT5)     - Minimalist flat Football Club Match Timeline icons
    9. resultPlayerStats_t0_fc.png (330x504,  ARGB8888) - Clean modern flat dark-pitch tactical stats map
#>
param(
    [ValidateSet('','PESN','FC','beIN','ESPN','SkySports','TNTSports','Indosiar','DAZN','Custom','None')]
    [string]$TvBug = '',
    [string]$ThemePreset = ''
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib\pes2017_tex_lib.ps1"

if (-not ([System.Management.Automation.PSTypeName]'FcBroadcastPkgA').Type) {
Add-Type -ReferencedAssemblies System.Drawing, System.IO.Compression -TypeDefinition @"
using System;
using System.IO;
using System.IO.Compression;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Runtime.InteropServices;

public static class FcBroadcastPkgA {
    static Color Hex(int a, string hex) {
        hex = hex.Trim().TrimStart('#');
        return Color.FromArgb(a,
            Convert.ToInt32(hex.Substring(0, 2), 16),
            Convert.ToInt32(hex.Substring(2, 2), 16),
            Convert.ToInt32(hex.Substring(4, 2), 16));
    }
    static uint U32BE(byte[] b, int o) { return ((uint)b[o]<<24)|((uint)b[o+1]<<16)|((uint)b[o+2]<<8)|b[o+3]; }
    static ushort U16BE(byte[] b, int o) { return (ushort)((b[o]<<8)|b[o+1]); }
    static uint U32LE(byte[] b, int o) { return (uint)b[o]|((uint)b[o+1]<<8)|((uint)b[o+2]<<16)|((uint)b[o+3]<<24); }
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

    public static Bitmap DecodeBinTex(string binPath, int texIdx) {
        byte[] pk = File.ReadAllBytes(binPath), raw;
        int csz = (int)U32LE(pk, 8);
        using (var ms = new MemoryStream(pk, 18, csz - 2))
        using (var ds = new DeflateStream(ms, CompressionMode.Decompress))
        using (var o = new MemoryStream()) { ds.CopyTo(o); raw = o.ToArray(); }
        int txp = -1;
        for (int i = 0; i < Math.Min(512, raw.Length - 4); i++)
            if (raw[i]=='T' && raw[i+1]=='X' && raw[i+2]=='P' && raw[i+3]=='2') { txp = i; break; }
        int dOff = (int)U32BE(raw, txp + 0x74 + texIdx * 12);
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
        } else {
            int bxC = (W + 3) / 4, byC = (H + 3) / 4, pos = 64;
            bool is5 = (fmt == 0x1122101Au);
            int[] aPal = new int[8]; int[,] cPal = new int[4, 3];
            for (int by = 0; by < byC; by++) for (int bx = 0; bx < bxC; bx++) {
                byte[] blk = new byte[is5 ? 16 : 8];
                for (int w = 0; w < blk.Length; w += 2) { blk[w] = tx[pos+w+1]; blk[w+1] = tx[pos+w]; }
                pos += blk.Length;
                int cOff = is5 ? 8 : 0;
                ulong aBits = 0;
                if (is5) {
                    aPal[0] = blk[0]; aPal[1] = blk[1];
                    if (aPal[0] > aPal[1]) { for (int k = 1; k <= 6; k++) aPal[k+1] = ((7-k)*aPal[0] + k*aPal[1]) / 7; }
                    else { for (int k = 1; k <= 4; k++) aPal[k+1] = ((5-k)*aPal[0] + k*aPal[1]) / 5; aPal[6] = 0; aPal[7] = 255; }
                    aBits = (ulong)blk[2] | ((ulong)blk[3]<<8) | ((ulong)blk[4]<<16) | ((ulong)blk[5]<<24) | ((ulong)blk[6]<<32) | ((ulong)blk[7]<<40);
                }
                ushort c0 = (ushort)(blk[cOff] | (blk[cOff+1]<<8)), c1 = (ushort)(blk[cOff+2] | (blk[cOff+3]<<8));
                uint cBits = (uint)(blk[cOff+4] | (blk[cOff+5]<<8) | (blk[cOff+6]<<16) | (blk[cOff+7]<<24));
                cPal[0,0] = ((c0>>11)&31)*255/31; cPal[0,1] = ((c0>>5)&63)*255/63; cPal[0,2] = (c0&31)*255/31;
                cPal[1,0] = ((c1>>11)&31)*255/31; cPal[1,1] = ((c1>>5)&63)*255/63; cPal[1,2] = (c1&31)*255/31;
                for (int ch = 0; ch < 3; ch++) { cPal[2,ch] = (2*cPal[0,ch]+cPal[1,ch])/3; cPal[3,ch] = (cPal[0,ch]+2*cPal[1,ch])/3; }
                for (int py = 0; py < 4; py++) {
                    int y = by*4+py; if (y >= H) continue;
                    for (int px = 0; px < 4; px++) {
                        int x = bx*4+px; if (x >= W) continue;
                        int pi = py*4+px, ci = (int)((cBits>>(2*pi))&3);
                        int a = is5 ? aPal[(int)((aBits>>(3*pi))&7)] : 255;
                        int dst = (y*W+x)*4;
                        bgra[dst]=(byte)cPal[ci,2]; bgra[dst+1]=(byte)cPal[ci,1]; bgra[dst+2]=(byte)cPal[ci,0]; bgra[dst+3]=(byte)a;
                    }
                }
            }
        }
        Bitmap bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
        BitmapData bd = bmp.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        Marshal.Copy(bgra, 0, bd.Scan0, bgra.Length);
        bmp.UnlockBits(bd);
        return bmp;
    }

    static Graphics HQ(Bitmap bmp) {
        Graphics g = Graphics.FromImage(bmp);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
        return g;
    }

    // Load & draw crisp flat White / Football Club Green / Matte Black brand PNGs (extracted from logo_football_club_transparent.png - ZERO silver!)
    static void DrawBrandFit(Graphics g, string brandPngPath, float x, float y, float w, float h, float opacity) {
        using (var img = new Bitmap(brandPngPath)) {
            float sc = Math.Min(w / img.Width, h / img.Height);
            float dw = img.Width * sc, dh = img.Height * sc;
            float dx = x + (w - dw) * 0.5f, dy = y + (h - dh) * 0.5f;
            if (opacity >= 0.999f) {
                g.DrawImage(img, dx, dy, dw, dh);
            } else {
                var cm = new ColorMatrix { Matrix33 = opacity };
                using (var ia = new ImageAttributes()) {
                    ia.SetColorMatrix(cm, ColorMatrixFlag.Default, ColorAdjustType.Bitmap);
                    g.DrawImage(img, new Rectangle((int)Math.Round(dx), (int)Math.Round(dy), (int)Math.Round(dw), (int)Math.Round(dh)),
                                0, 0, img.Width, img.Height, GraphicsUnit.Pixel, ia);
                }
            }
        }
    }

    static void DrawBrandIconCentered(Graphics g, string iconPngPath, float cx, float cy, float targetH, float opacity) {
        using (var img = new Bitmap(iconPngPath)) {
            float sc = targetH / img.Height;
            float dw = img.Width * sc, dh = targetH;
            float dx = cx - dw * 0.5f, dy = cy - dh * 0.5f;
            if (opacity >= 0.999f) {
                g.DrawImage(img, dx, dy, dw, dh);
            } else {
                var cm = new ColorMatrix { Matrix33 = opacity };
                using (var ia = new ImageAttributes()) {
                    ia.SetColorMatrix(cm, ColorMatrixFlag.Default, ColorAdjustType.Bitmap);
                    g.DrawImage(img, new Rectangle((int)Math.Round(dx), (int)Math.Round(dy), (int)Math.Round(dw), (int)Math.Round(dh)),
                                0, 0, img.Width, img.Height, GraphicsUnit.Pixel, ia);
                }
            }
        }
    }

    // Subtle dark architectural triangle lattice (inspired directly by Reference Image 6 stadium & broadcast background!)
    static void DrawSubtleTriangleLattice(Graphics g, Rectangle area, int cellW, int cellH, Color lineColor) {
        using (var p = new Pen(lineColor, 1f)) {
            g.SetClip(area);
            for (int y = area.Top; y <= area.Bottom + cellH; y += cellH) {
                g.DrawLine(p, area.Left, y, area.Right, y);
            }
            for (int x = area.Left - area.Height; x <= area.Right + area.Height; x += cellW) {
                g.DrawLine(p, x, area.Top, x + (area.Height * cellW / (float)cellH) * 0.5f, area.Bottom);
                g.DrawLine(p, x, area.Bottom, x + (area.Height * cellW / (float)cellH) * 0.5f, area.Top);
            }
            g.ResetClip();
        }
    }

    // =========================================================================
    // 1) licenceTexturePes.bin t0 (1824x724 ARGB) - MASTER BROADCAST PLATES
    // =========================================================================
    public static void BuildLicenceTexT0(string outPng, string accentHex) {
        const int W = 1824, H = 724;
        Color black   = Color.FromArgb(245, 13, 16, 20);
        Color black90 = Color.FromArgb(230, 13, 16, 20);
        Color eaGreen = Hex(255, accentHex);
        Color white   = Color.FromArgb(255, 255, 255, 255);

        using (var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);

            // A) Top-Left Glass Sheen Area (x=0..1140, y=0..465): Keep completely clean (no glossy 2017 curved sheen!)

            // B) Top-Right Upper Plate (x=1142..1609, y=4..93) -> Analysis JIM BEGLIN / Commentary PETER DRURY & compact lower-third!
            // Authentic Football Club Flat Black 90deg rectangle with solid Football Club Green 10px left bar + crisp 2px top white edge
            Rectangle rComm = new Rectangle(1144, 5, 464, 86);
            using (var br = new SolidBrush(Color.FromArgb(238, 13, 16, 20))) g.FillRectangle(br, rComm);
            using (var brG = new SolidBrush(eaGreen)) g.FillRectangle(brG, rComm.Left, rComm.Top, 10, rComm.Height);
            using (var brW = new SolidBrush(Color.FromArgb(220, 255, 255, 255))) g.FillRectangle(brW, rComm.Left + 10, rComm.Top, rComm.Width - 10, 2);

            // C) Top-Right Slim Plate (x=1142..1603, y=99..142) -> Secondary compact header bar (Solid Football Club Green top accent + Matte Black!)
            Rectangle rSlim = new Rectangle(1144, 100, 458, 41);
            using (var br = new SolidBrush(Color.FromArgb(245, 13, 16, 20))) g.FillRectangle(br, rSlim);
            using (var brG = new SolidBrush(eaGreen)) g.FillRectangle(brG, rSlim.Left, rSlim.Top, rSlim.Width, 4);

            // D) CRITICAL: Master Plate Background Fill Swatch (x=1622..1732, y=2..62) & side vertical bars (x=1616..1621, 1735..1754)
            // Vanilla was Konami Teal (#0F3840) — replacing with Pure Deep Matte Football Club Black eliminates ALL teal glass globally!
            using (var brSw = new SolidBrush(black90)) g.FillRectangle(brSw, 1622, 2, 110, 60);
            using (var brV1 = new SolidBrush(black))   g.FillRectangle(brV1, 1616, 0, 5, 176);
            using (var brV2 = new SolidBrush(eaGreen)) g.FillRectangle(brV2, 1735, 0, 12, 98);
            using (var brV3 = new SolidBrush(black))   g.FillRectangle(brV3, 1747, 0, 8, 86);

            // E) Broadcast Red Card (x=1762..1782, y=4..32) & Yellow Card (x=1797..1817, y=4..32) - Crisp Flat Football Club Cards
            using (var brR = new SolidBrush(Color.FromArgb(255, 238, 43, 59)))  g.FillRectangle(brR, 1762, 4, 20, 28);
            using (var brY = new SolidBrush(Color.FromArgb(255, 255, 224, 27))) g.FillRectangle(brY, 1797, 4, 20, 28);

            // F) Bottom-Left Upper Huge Bar (x=10..1130, y=514..614) -> Goal / Substitution / Stats / Scoreboard Lower-Third!
            // Razor-sharp 90deg Matte Black rectangle + solid Football Club Green 12px left accent & 4px top bar (zero rounded edges!)
            Rectangle rBar1 = new Rectangle(12, 515, 1116, 98);
            using (var br = new SolidBrush(Color.FromArgb(242, 13, 16, 20))) g.FillRectangle(br, rBar1);
            using (var brG = new SolidBrush(eaGreen)) {
                g.FillRectangle(brG, rBar1.Left, rBar1.Top, 12, rBar1.Height);
                g.FillRectangle(brG, rBar1.Left, rBar1.Top, rBar1.Width, 4);
            }
            using (var brW = new SolidBrush(Color.FromArgb(40, 255, 255, 255))) g.FillRectangle(brW, rBar1.Left + 12, rBar1.Bottom - 2, rBar1.Width - 12, 2);

            // G) Bottom-Left Lower Huge Bar (x=10..1130, y=624..720) -> "Exhibition / Metropole Arena" & Team Lineup Header Bar!
            // Clean architectural finish: NO thick left green bar clashing behind club crests on Lineup screens!
            // Upper 61px (y=625..686) = Pure Solid Matte Black + crisp 4px top Football Club Green bar + sleek 8px right green end-cap
            // Lower 32px (y=686..718) = Sleek Off-White Platinum #F0F3F6 subtitle bar (crisp with or without stadium text)
            Rectangle rBar2Top = new Rectangle(12, 625, 1116, 61);
            Rectangle rBar2Bot = new Rectangle(12, 686, 1116, 32);
            using (var brB = new SolidBrush(Color.FromArgb(248, 13, 16, 20)))    g.FillRectangle(brB, rBar2Top);
            using (var brW = new SolidBrush(Color.FromArgb(255, 240, 243, 246))) g.FillRectangle(brW, rBar2Bot);
            using (var brSep = new SolidBrush(Color.FromArgb(220, 22, 26, 32)))  g.FillRectangle(brSep, 12, 685, 1116, 2);
            using (var brG = new SolidBrush(eaGreen)) {
                g.FillRectangle(brG, 12, 625, 1116, 4);      // Crisp top Football Club Green accent bar
                g.FillRectangle(brG, 1120, 625, 8, 93);      // Clean right Football Club Green end-cap (never clashes with left club crest!)
                g.FillRectangle(brG, 12, 716, 1116, 2);      // Subtle 2px bottom Football Club Green hairline
            }

            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // =========================================================================
    // 2) licenceTexturePes.bin t1 (1140x708 ARGB) - UNIFIED CLEAN Football Club BROADCAST CARD
    //    (Shared across Exhibition Match Card, Starting Lineup/Subs, Pitch Formation, & Full-Time Stats:
    //     Unified Deep Matte Charcoal + Subtle Triangle Lattice across full width -> ZERO vertical color split cutting across player names!)
    // =========================================================================
    public static void BuildLicenceTexT1(string brandDir, string outPng, string accentHex) {
        const int W = 1140, H = 708;
        Color cardBlack   = Color.FromArgb(234, 12, 15, 19);  // Unified Deep Matte Football Club Black (clean high contrast for white text & pitch lines!)
        Color eaGreenPure = Hex(255, accentHex);

        using (var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);

            // Sharp 90deg full rectangle matching the straightened GE2D mask (x=6..1134, y=6..702)
            Rectangle fullR = new Rectangle(6, 6, 1128, 696);

            // Unified Matte Black broadcast card across ENTIRE interior (zero vertical split cutting across text or formation!)
            using (var brBg = new SolidBrush(cardBlack)) g.FillRectangle(brBg, fullR);

            // Subtle architectural dark triangle wireframe lattice across full interior (authentic Football Club editorial texture)
            DrawSubtleTriangleLattice(g, fullR, 56, 48, Color.FromArgb(14, 255, 255, 255));

            // Authentic hollow triangle watermark from logo_football_club_transparent.png (subtle Pure Football Club Green alpha=0.14 - ZERO silver!)
            DrawBrandIconCentered(g, Path.Combine(brandDir, "icon_green.png"), W * 0.5f, H * 0.47f, 146f, 0.14f);

            // Iconic Football Club Green framing strictly on OUTER architectural borders (well clear of all text & pitch margins!)
            using (var brG = new SolidBrush(eaGreenPure)) {
                g.FillRectangle(brG, fullR.Left, fullR.Top, 10, fullR.Height);              // Left 10px Football Club Green architectural pillar
                g.FillRectangle(brG, fullR.Right - 10, fullR.Top, 10, fullR.Height);        // Right 10px Football Club Green architectural pillar
                g.FillRectangle(brG, fullR.Left, fullR.Bottom - 6, fullR.Width, 6);         // Bottom 6px Football Club Green bar
            }
            // Crisp Pure White top broadcast hairline
            using (var brTop = new SolidBrush(Color.FromArgb(245, 255, 255, 255)))
                g.FillRectangle(brTop, fullR.Left, fullR.Top, fullR.Width, 4);

            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // =========================================================================
    // 3) licenceTexturePes.bin t2 (1016x828 DXT5) - Clean Neutral White Glint (Zero Cyan Flare!)
    // =========================================================================
    public static void BuildLicenceTexT2(string origBinPath, string outPng) {
        using (var orig = DecodeBinTex(origBinPath, 2)) {
            int W = orig.Width, H = orig.Height;
            var bd = orig.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            byte[] px = new byte[W * H * 4];
            Marshal.Copy(bd.Scan0, px, 0, px.Length);
            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    int i = (y * W + x) * 4;
                    if (x >= 820 && y <= 130) {
                        // Top-right cyan glint -> neutral crisp pure white/subtle Football Club green glint
                        float lum = 0.299f * px[i+2] + 0.587f * px[i+1] + 0.114f * px[i];
                        px[i+2] = Clamp(lum * 0.96f);
                        px[i+1] = Clamp(lum * 1.04f);
                        px[i]   = Clamp(lum * 0.98f);
                    }
                }
            }
            Marshal.Copy(px, 0, bd.Scan0, px.Length);
            orig.UnlockBits(bd);
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            orig.Save(outPng, ImageFormat.Png);
        }
    }

    // =========================================================================
    // 4) game2dPes.bin t0 (510x228 ARGB) - EXACT VERTICAL STACKED Football Club SCOREBOARD + TV LIVE BUG + CLEAN REPLAY PLATE
    //    Paired with pipeline\patch_fc_stacked_scoreboard.js & pipeline\patch_broadcast_layouts.js:
    //      - [0] score_0       (0..335, 0..59)     : EXCLUSIVE to Replay (`game2d_demoTitle_plate`) -> Solid Matte Black 328x50 + Football Club Green accent!
    //      - [1] score_logo_2  (0..329, 60..113)   : Unused (transparent; intro overlay disabled to prevent kickoff overlap!)
    //      - [2] score_logo_1  (0..329, 114..167)  : TOP-RIGHT TV BROADCAST BUG ("● LIVE | [FC] FOOTBALL CLUB", 232x38) at (+1336, -30)!
    //      - [3] score_logo_0  (0..329, 168..221)  : STACKED SCOREBOARD TOP BLACK HEADER (222x26 "[FC] FOOTBALL CLUB") at (-168, -30)!
    //      - [4] score_3       (336..473, 0..50)   : Stoppage Time "+1" Dark Matte Black box (118x39) tucked under Green Clock
    //      - [5] score_2       (336..473, 51..110) : Running Stoppage Clock box (118x39) Deep Emerald over Green Clock
    //      - [6] score_1       (330..467, 111..170): Main Clock Box (118x39) SOLID FLAT Football Club GREEN #11E86A
    //      - [8] scoreGrad_0   (474..479, 0..50)   : Pure Solid White #FFFFFF swatch (vector-clipped by shape20 into Row 1 & Row 2 White Team Boxes!)
    //      - [10] scoreParts_1 (486..506, 0..44)   : Pure Solid Matte Black #111317 swatch (scaled to 56x80 Continuous Right Score Column!)
    // =========================================================================
    public static void BuildGame2dPesT0(string brandDir, string outPng, string accentHex, string deepAccentHex, string tvBugMode) {
        const int W = 510, H = 228;
        Color hdrBlack   = Color.FromArgb(255, 12, 14, 18);   // Top Header & Replay Black #0C0E12
        Color scoreBlack = Color.FromArgb(255, 17, 19, 23);   // Continuous Right Score Column Matte Black #111317
        Color eaGreen    = Hex(255, accentHex);
        Color eaGrnDeep  = Hex(255, deepAccentHex);
        Color liveRed    = Color.FromArgb(255, 229, 25, 45);  // Authentic TV Broadcast LIVE Crimson #E5192D
        Color white      = Color.FromArgb(255, 255, 255, 255);

        using (var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);

            // [0] hudTexPes-score-0 (UV 0.5..335.5 x 0.5..59.5) -> EXCLUSIVE TO REPLAY (`game2d_demoTitle_plate`, pos=-168,-30)!
            Rectangle rRep = new Rectangle(4, 5, 328, 50);
            using (var brR = new SolidBrush(hdrBlack)) g.FillRectangle(brR, rRep);
            using (var brG = new SolidBrush(eaGreen)) {
                g.FillRectangle(brG, rRep.Left, rRep.Top, 8, rRep.Height);
                g.FillRectangle(brG, rRep.Left, rRep.Top, rRep.Width, 3);
            }
            using (var brW = new SolidBrush(Color.FromArgb(65, 255, 255, 255)))
                g.FillRectangle(brW, rRep.Left + 8, rRep.Bottom - 1, rRep.Width - 8, 1);

            // [1] hudTexPes-score-logo-2 (UV y=60.5..113.5): Kept transparent (intro kickoff overlay disabled!)

            // [2] hudTexPes-score-logo-1 (UV 0.5..329.5 x 114.5..167.5) -> TOP-RIGHT TV WATERMARK PRESET (PESN | FC | None)!
            string mode = (tvBugMode ?? "PESN").Trim().ToUpperInvariant();
            if (mode == "PESN") {
                using (var fLive = new Font("Segoe UI Semibold", 21f, FontStyle.Regular, GraphicsUnit.Pixel))
                using (var sf = new StringFormat(StringFormatFlags.NoWrap))
                using (var brShFar = new SolidBrush(Color.FromArgb(135, 0, 0, 0)))
                using (var brShNear = new SolidBrush(Color.FromArgb(195, 0, 0, 0)))
                using (var brWh = new SolidBrush(Color.FromArgb(248, 255, 255, 255)))
                using (var pDivShFar  = new Pen(Color.FromArgb(125, 0, 0, 0), 2.4f))
                using (var pDivShNear = new Pen(Color.FromArgb(185, 0, 0, 0), 1.8f))
                using (var pDiv       = new Pen(Color.FromArgb(215, 255, 255, 255), 1.5f)) {
                    sf.LineAlignment = StringAlignment.Center;
                    g.DrawString("LIVE", fLive, brShFar,  16.2f, 135.8f, sf);
                    g.DrawString("LIVE", fLive, brShNear, 15.1f, 134.7f, sf);
                    g.DrawString("LIVE", fLive, brWh,     14.0f, 133.6f, sf);
                    g.DrawLine(pDivShFar,  69.2f, 122.2f, 69.2f, 147.2f);
                    g.DrawLine(pDivShNear, 68.1f, 121.1f, 68.1f, 146.1f);
                    g.DrawLine(pDiv,       67.0f, 120.0f, 67.0f, 145.0f);
                }
                using (var pesnBuf = new Bitmap(340, 84, PixelFormat.Format32bppArgb))
                using (var pg = HQ(pesnBuf)) {
                    pg.Clear(Color.Transparent);
                    using (var gp = new GraphicsPath())
                    using (var fam = new FontFamily("Arial Black"))
                    using (var sfP = new StringFormat(StringFormat.GenericTypographic)) {
                        float[] xs = new float[] { 0f, 44f, 88f, 134f };
                        string[] lets = new string[] { "P", "E", "S", "N" };
                        for (int k = 0; k < 4; k++) {
                            gp.AddString(lets[k], fam, (int)FontStyle.Bold, 66f, new PointF(xs[k], 0f), sfP);
                        }
                        using (var mat = new Matrix(1.36f, 0f, -0.30f, 0.94f, 0f, 0f)) gp.Transform(mat);
                        RectangleF b = gp.GetBounds();
                        using (var shift = new Matrix(1f, 0f, 0f, 1f, 12f - b.Left, (84f - b.Height) * 0.5f - b.Top)) gp.Transform(shift);
                        b = gp.GetBounds();
                        using (var brW = new SolidBrush(Color.FromArgb(250, 255, 255, 255))) pg.FillPath(brW, gp);
                        pg.CompositingMode = CompositingMode.SourceCopy;
                        using (var tr = new SolidBrush(Color.Transparent)) {
                            pg.FillRectangle(tr, 0f, b.Top + b.Height * 0.30f, 340f, b.Height * 0.145f);
                        }
                        pg.CompositingMode = CompositingMode.SourceOver;
                    }
                    // Crisp dual-pass broadcast drop-shadow (readable over both sunny daylight & night pitches!)
                    foreach (var shPass in new Tuple<int, int, float>[] {
                        Tuple.Create(77, 116, 0.48f),
                        Tuple.Create(75, 114, 0.72f)
                    }) {
                        using (var iaSh = new ImageAttributes()) {
                            var cmSh = new ColorMatrix(new float[][] {
                                new float[] {0, 0, 0, 0, 0}, new float[] {0, 0, 0, 0, 0},
                                new float[] {0, 0, 0, 0, 0}, new float[] {0, 0, 0, shPass.Item3, 0},
                                new float[] {0, 0, 0, 0, 1}
                            });
                            iaSh.SetColorMatrix(cmSh);
                            g.DrawImage(pesnBuf, new Rectangle(shPass.Item1, shPass.Item2, 170, 42), 0, 0, 340, 84, GraphicsUnit.Pixel, iaSh);
                        }
                    }
                    g.DrawImage(pesnBuf, new Rectangle(74, 113, 170, 42), 0, 0, 340, 84, GraphicsUnit.Pixel);
                }
            } else if (mode == "FC") {
                // Sleek translucent Football Club broadcast watermark: [crimson dot] LIVE | [FC] FOOTBALL CLUB with crisp broadcast shadow
                using (var brShDot = new SolidBrush(Color.FromArgb(165, 0, 0, 0))) g.FillEllipse(brShDot, 11.4f, 130.4f, 9f, 9f);
                using (var brRed = new SolidBrush(liveRed)) g.FillEllipse(brRed, 10f, 129f, 9f, 9f);
                using (var fLive = new Font("Bahnschrift", 18f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var sf = new StringFormat(StringFormatFlags.NoWrap))
                using (var brShFar  = new SolidBrush(Color.FromArgb(135, 0, 0, 0)))
                using (var brShNear = new SolidBrush(Color.FromArgb(195, 0, 0, 0)))
                using (var brWh     = new SolidBrush(Color.FromArgb(248, 255, 255, 255)))
                using (var pDivSh   = new Pen(Color.FromArgb(170, 0, 0, 0), 1.8f))
                using (var pDiv     = new Pen(Color.FromArgb(215, 255, 255, 255), 1.5f)) {
                    sf.LineAlignment = StringAlignment.Center;
                    g.DrawString("LIVE", fLive, brShFar,  26.2f, 135.8f, sf);
                    g.DrawString("LIVE", fLive, brShNear, 25.1f, 134.7f, sf);
                    g.DrawString("LIVE", fLive, brWh,     24.0f, 133.6f, sf);
                    g.DrawLine(pDivSh, 74.2f, 122.2f, 74.2f, 147.2f);
                    g.DrawLine(pDiv,   73.0f, 121.0f, 73.0f, 146.0f);
                }
                DrawBrandFit(g, Path.Combine(brandDir, "lockup_white.png"), 82f, 119f, 158f, 29f, 0.96f);
            } else if (mode == "BEIN") {
                // Authentic beIN SPORTS broadcast bug: Live dot + Purple Pill "beIN" + Bold White "SPORTS"
                using (var brSh = new SolidBrush(Color.FromArgb(145, 0, 0, 0))) g.FillRectangle(brSh, 14f, 121f, 214f, 32f);
                using (var brPur = new SolidBrush(Color.FromArgb(245, 92, 45, 145))) g.FillRectangle(brPur, 12f, 119f, 76f, 31f);
                using (var brBg  = new SolidBrush(Color.FromArgb(228, 16, 16, 22)))  g.FillRectangle(brBg, 88f, 119f, 138f, 31f);
                using (var brRed = new SolidBrush(liveRed)) g.FillEllipse(brRed, 198f, 129f, 9f, 9f);
                using (var fBe = new Font("Segoe UI", 20f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var fSp = new Font("Bahnschrift", 17f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var sf = new StringFormat(StringFormatFlags.NoWrap) { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
                using (var brW = new SolidBrush(white)) {
                    g.DrawString("beIN", fBe, brW, new RectangleF(12f, 119f, 76f, 31f), sf);
                    g.DrawString("SPORTS", fSp, brW, new RectangleF(92f, 119f, 98f, 31f), sf);
                }
            } else if (mode == "ESPN") {
                // Authentic ESPN LIVE italic sports broadcast bug
                using (var brSh = new SolidBrush(Color.FromArgb(155, 0, 0, 0))) g.FillRectangle(brSh, 14f, 120f, 196f, 32f);
                using (var brRed = new SolidBrush(Color.FromArgb(245, 214, 24, 34))) g.FillRectangle(brRed, 12f, 118f, 118f, 31f);
                using (var brBlk = new SolidBrush(Color.FromArgb(232, 14, 15, 19))) g.FillRectangle(brBlk, 130f, 118f, 78f, 31f);
                using (var fE = new Font("Arial Black", 21f, FontStyle.Italic | FontStyle.Bold, GraphicsUnit.Pixel))
                using (var fL = new Font("Bahnschrift", 16f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var sf = new StringFormat(StringFormatFlags.NoWrap) { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
                using (var brW = new SolidBrush(white)) {
                    g.DrawString("ESPN", fE, brW, new RectangleF(12f, 118f, 118f, 31f), sf);
                    g.DrawString("LIVE", fL, brW, new RectangleF(130f, 118f, 78f, 31f), sf);
                }
            } else if (mode == "SKYSPORTS") {
                // Classic Sky Sports blue/red split broadcast bar + LIVE
                using (var brSh = new SolidBrush(Color.FromArgb(150, 0, 0, 0))) g.FillRectangle(brSh, 14f, 120f, 224f, 32f);
                using (var brBlu = new SolidBrush(Color.FromArgb(245, 18, 66, 168))) g.FillRectangle(brBlu, 12f, 118f, 58f, 31f);
                using (var brRed = new SolidBrush(Color.FromArgb(245, 206, 20, 32))) g.FillRectangle(brRed, 70f, 118f, 96f, 31f);
                using (var brBlk = new SolidBrush(Color.FromArgb(230, 14, 15, 19))) g.FillRectangle(brBlk, 166f, 118f, 70f, 31f);
                using (var fS = new Font("Segoe UI", 19f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var fL = new Font("Bahnschrift", 15f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var sf = new StringFormat(StringFormatFlags.NoWrap) { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
                using (var brW = new SolidBrush(white)) {
                    g.DrawString("sky", fS, brW, new RectangleF(12f, 118f, 58f, 31f), sf);
                    g.DrawString("sports", fS, brW, new RectangleF(70f, 118f, 96f, 31f), sf);
                    g.DrawString("LIVE", fL, brW, new RectangleF(166f, 118f, 70f, 31f), sf);
                }
            } else if (mode == "TNTSPORTS") {
                // Modern high-contrast TNT SPORTS broadcast watermark
                using (var brSh = new SolidBrush(Color.FromArgb(150, 0, 0, 0))) g.FillRectangle(brSh, 14f, 120f, 222f, 32f);
                using (var brBlk = new SolidBrush(Color.FromArgb(242, 14, 16, 22))) g.FillRectangle(brBlk, 12f, 118f, 152f, 31f);
                using (var brRed = new SolidBrush(Color.FromArgb(245, 220, 28, 52))) g.FillRectangle(brRed, 164f, 118f, 70f, 31f);
                using (var fT = new Font("Bahnschrift", 18f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var fL = new Font("Bahnschrift", 15f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var sf = new StringFormat(StringFormatFlags.NoWrap) { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
                using (var brW = new SolidBrush(white)) {
                    g.DrawString("TNT SPORTS", fT, brW, new RectangleF(12f, 118f, 152f, 31f), sf);
                    g.DrawString("LIVE", fL, brW, new RectangleF(164f, 118f, 70f, 31f), sf);
                }
            } else if (mode == "INDOSIAR") {
                // Indonesian Broadcast INDOSIAR tri-stripe emblem + LIVE
                using (var brSh = new SolidBrush(Color.FromArgb(150, 0, 0, 0))) g.FillRectangle(brSh, 14f, 120f, 214f, 32f);
                using (var brBg = new SolidBrush(Color.FromArgb(238, 245, 248, 252))) g.FillRectangle(brBg, 12f, 118f, 146f, 31f);
                using (var brR = new SolidBrush(Color.FromArgb(245, 220, 32, 42))) g.FillRectangle(brR, 12f, 118f, 146f, 5f);
                using (var brG = new SolidBrush(Color.FromArgb(245, 22, 163, 74))) g.FillRectangle(brG, 12f, 144f, 146f, 5f);
                using (var brRed = new SolidBrush(liveRed)) g.FillRectangle(brRed, 158f, 118f, 68f, 31f);
                using (var fI = new Font("Arial Black", 16f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var fL = new Font("Bahnschrift", 15f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var sf = new StringFormat(StringFormatFlags.NoWrap) { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
                using (var brNavy = new SolidBrush(Color.FromArgb(255, 14, 48, 128)))
                using (var brW = new SolidBrush(white)) {
                    g.DrawString("INDOSIAR", fI, brNavy, new RectangleF(12f, 120f, 146f, 27f), sf);
                    g.DrawString("LIVE", fL, brW, new RectangleF(158f, 118f, 68f, 31f), sf);
                }
            } else if (mode == "DAZN") {
                // Minimalist monochrome DAZN broadcast box + LIVE
                using (var brSh = new SolidBrush(Color.FromArgb(155, 0, 0, 0))) g.FillRectangle(brSh, 14f, 120f, 180f, 32f);
                using (var brW = new SolidBrush(white)) g.FillRectangle(brW, 12f, 118f, 94f, 31f);
                using (var brBlk = new SolidBrush(Color.FromArgb(240, 12, 14, 18))) g.FillRectangle(brBlk, 106f, 118f, 86f, 31f);
                using (var fD = new Font("Arial Black", 18f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var fL = new Font("Bahnschrift", 15f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var sf = new StringFormat(StringFormatFlags.NoWrap) { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
                using (var brD = new SolidBrush(Color.FromArgb(255, 10, 12, 16)))
                using (var brW2 = new SolidBrush(white)) {
                    g.DrawString("DAZN", fD, brD, new RectangleF(12f, 118f, 94f, 31f), sf);
                    g.DrawString("LIVE", fL, brW2, new RectangleF(106f, 118f, 86f, 31f), sf);
                }
            } else if (mode == "CUSTOM") {
                // Custom user-supplied TV channel logo PNG (assets\custom_tv_bug.png) fitted cleanly with broadcast shadow
                string customLogo = Path.Combine(Path.GetDirectoryName(brandDir), "custom_tv_bug.png");
                if (File.Exists(customLogo)) {
                    DrawBrandFit(g, customLogo, 10f, 115f, 238f, 44f, 0.98f);
                } else {
                    DrawBrandFit(g, Path.Combine(brandDir, "lockup_white.png"), 18f, 119f, 180f, 30f, 0.96f);
                }
            }

            // [3] hudTexPes-score-logo-0 (UV 0.5..329.5 x 168.5..221.5) -> STACKED SCOREBOARD TOP BLACK HEADER (221x26.5)!
            // Placed at (-168, -30) -> x=1..222 aligns flush to 0.0px with Green Clock left edge AND White Box right edge!
            using (var brHdr = new SolidBrush(hdrBlack)) g.FillRectangle(brHdr, 1, 168, 221, 27);
            DrawBrandFit(g, Path.Combine(brandDir, "lockup_green_white.png"), 12f, 171.0f, 198f, 20.5f, 1.0f);

            // [4] hudTexPes-score-3 (UV 336.5..473.5 x 0.5..50.5) -> Stoppage Time "+1" Box
            // Placed at (-178, +31) -> local (10..128, 6..45) lands pixel-flush at x=[-168..-50], y=[+37.5..+76] under Green Clock!
            using (var brSt = new SolidBrush(scoreBlack)) g.FillRectangle(brSt, 346, 7, 118, 38);
            using (var brG  = new SolidBrush(eaGreen))    g.FillRectangle(brG, 346, 7, 4, 38);

            // [5] hudTexPes-score-2 (UV 336.5..473.5 x 51.5..110.5) -> Running Stoppage Clock "45:23" Box (white digits!)
            // Placed at (-178, -14) -> local (10..128, 10..49) lands pixel-flush at x=[-168..-50], y=[-3.5..+35] over Green Clock!
            using (var brRun = new SolidBrush(eaGrnDeep)) g.FillRectangle(brRun, 346, 62, 118, 38);
            using (var brTop = new SolidBrush(eaGreen))   g.FillRectangle(brTop, 346, 62, 118, 3);

            // [6] hudTexPes-score-1 (UV 330.5..467.5 x 111.5..170.5) -> MAIN LEFT CLOCK BOX (118x38.5) SOLID FLAT Football Club GREEN #11E86A!
            // Placed at (-168, -4) -> x=330..448, y=112..150 lands flush at x=[-168..-50.0], y=[-3.5..+35.0] (ZERO overlap on Header or Row 1 White!)
            using (var brClk = new SolidBrush(eaGreen)) g.FillRectangle(brClk, 330, 112, 118, 38);

            // [7] hudTexPes-score-4 (UV 330.5..425.5 x 171.5..227.5): Hidden offscreen (keep transparent)

            // [8] hudTexPes-scoreGradation-0 (UV 474.5..479.5 x 0.5..50.5) -> PURE SOLID WHITE #FFFFFF SWATCH
            // Vector-clipped by game2d_score_shape20 into Row 1 & Row 2 Pure White Team Boxes (with exact 2px gap)!
            using (var brWh = new SolidBrush(white)) g.FillRectangle(brWh, 474, 0, 7, 51);

            // [10] hudTexPes-scoreParts-1 (UV 486.5..506.5 x 0.5..44.5) -> PURE SOLID MATTE BLACK #111317 SWATCH
            // Scaled 2.80x x 1.818x at (+54, -4) -> Continuous 56x80 Solid Matte Black Score Column!
            // Pad 1px bottom into y=45 (scoreParts-0 is hidden offscreen) so bilinear scaling has zero transparent edge!
            using (var brSc = new SolidBrush(scoreBlack)) g.FillRectangle(brSc, 486, 0, 22, 46);

            // [12..13] Flat Clean Sub Arrows (game2d_memberChange)
            using (var brDn = new SolidBrush(Color.FromArgb(255, 238, 43, 59)))
                g.FillPolygon(brDn, new PointF[] { new PointF(481f, 101f), new PointF(501f, 101f), new PointF(491f, 116f) });
            using (var brUp = new SolidBrush(eaGreen))
                g.FillPolygon(brUp, new PointF[] { new PointF(486f, 136f), new PointF(476f, 151f), new PointF(496f, 151f) });

            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 5) game2dPes.bin t1 (120x108 DXT5) - Bold Athletic Football Club Scoreboard Digits (100% locked pixel baseline!)
    public static void BuildGame2dPesT1(string outPng) {
        const int W = 120, H = 108;
        string[,] grid = new string[3, 5] {
            { "(", ":", "+", "-", "9" },
            { "8", "7", "6", "5", "4" },
            { "3", "2", "1", "0", ""  }
        };
        using (var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);
            g.TextRenderingHint = TextRenderingHint.AntiAlias;
            using (var font = new Font("Bahnschrift", 31f, FontStyle.Bold, GraphicsUnit.Pixel))
            using (var sf = new StringFormat(StringFormat.GenericTypographic))
            using (var br = new SolidBrush(Color.FromArgb(255, 255, 255, 255))) {
                sf.Alignment = StringAlignment.Center;
                sf.LineAlignment = StringAlignment.Near;
                sf.FormatFlags |= StringFormatFlags.NoClip;
                for (int r = 0; r < 3; r++) {
                    for (int c = 0; c < 5; c++) {
                        string ch = grid[r, c];
                        if (string.IsNullOrEmpty(ch)) continue;
                        // Render all digits on one exact locked typographic baseline (zero per-glyph vertical jitter!)
                        float yPos = r * 36f + ((ch == ":") ? 2.5f : ((ch == "+" || ch == "-") ? 3.5f : 3.5f));
                        float xCenter = c * 24f + 12.0f;
                        // Slightly condense horizontally (0.86x) for authentic tall athletic Football Club scoreboard numerals!
                        var state = g.Save();
                        g.TranslateTransform(xCenter, yPos);
                        g.ScaleTransform(0.86f, 1.0f);
                        g.DrawString(ch, font, br, 0f, 0f, sf);
                        g.Restore(state);
                    }
                }
            }
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 6) game2dPesEnter.bin t0 (756x486 ARGB) - Clean Straight-Edge White Pitch/Lineup Lines & Authentic Flat FOOTBALL CLUB Lockups
    public static void BuildGame2dPesEnterT0(string origBinPath, string brandDir, string outPng) {
        Color white = Color.FromArgb(255, 255, 255, 255);

        using (var orig = DecodeBinTex(origBinPath, 0))
        using (var bmp = new Bitmap(orig.Width, orig.Height, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            // Preserve 100% of vanilla kit pattern stencils (top-right & bottom)!
            g.DrawImage(orig, 0, 0, orig.Width, orig.Height);

            g.CompositingMode = CompositingMode.SourceCopy;
            using (var tr = new SolidBrush(Color.Transparent)) {
                g.FillRectangle(tr, 0, 0, 535, 165);       // Top curved pitch/lineup boxes
                g.FillRectangle(tr, 0, 175, 426, 48);      // "Winning Eleven 2017"
                g.FillRectangle(tr, 428, 166, 54, 54);     // Kit circle ring
                g.FillRectangle(tr, 0, 245, 512, 54);      // Two "PES 2017"
                g.FillRectangle(tr, 0, 305, 236, 70);      // Bottom curve arc (above kit icons)
            }
            g.CompositingMode = CompositingMode.SourceOver;

            // Razor-sharp straight 90deg white pitch lines matching Reference Image 3 bottom-left (Arsenal Lineup)!
            using (var pW = new Pen(Color.FromArgb(230, 255, 255, 255), 2.2f)) {
                g.DrawLines(pW, new PointF[] { new PointF(6f, 158f), new PointF(6f, 8f), new PointF(524f, 8f), new PointF(524f, 158f) });
                g.DrawLines(pW, new PointF[] { new PointF(136f, 158f), new PointF(136f, 92f), new PointF(394f, 92f), new PointF(394f, 158f) });
                g.DrawArc(pW, 20f, 305f, 196f, 96f, 18f, 144f); // Clean crisp center circle arc for lineup pitch
            }

            // Crisp minimalist white ring for player kit circle (matches Ref Image 5 lineup circles)
            using (var pRing = new Pen(white, 2.2f)) g.DrawEllipse(pRing, 434, 172, 42, 42);

            // Authentic logo_football_club_transparent.png flat lockups (Football Club Green Triangle + Pure White FOOTBALL CLUB — ZERO silver!)
            string lockupGW = Path.Combine(brandDir, "lockup_green_white.png");
            string lockupW  = Path.Combine(brandDir, "lockup_white.png");
            DrawBrandFit(g, lockupW,  16f,  178f, 392f, 40f, 1.0f);
            DrawBrandFit(g, lockupGW, 10f,  250f, 234f, 42f, 1.0f);
            DrawBrandFit(g, lockupGW, 262f, 250f, 234f, 42f, 1.0f);

            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 7) game2dPesPk.bin t0 (54x54 ARGB) - Clean Flat Football Club Penalty Shootout Circles
    public static void BuildGame2dPesPkT0(string outPng, string accentHex) {
        using (var bmp = new Bitmap(54, 54, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);
            using (var brM = new SolidBrush(Color.FromArgb(255, 238, 43, 59))) g.FillEllipse(brM, 3, 3, 21, 21);
            using (var px = new Pen(Color.White, 2.4f)) { g.DrawLine(px, 9.5f, 9.5f, 17.5f, 17.5f); g.DrawLine(px, 17.5f, 9.5f, 9.5f, 17.5f); }

            using (var brG = new SolidBrush(Hex(255, accentHex))) g.FillEllipse(brG, 30, 3, 21, 21);
            using (var pc = new Pen(Color.FromArgb(255, 12, 15, 19), 2.5f))
                g.DrawLines(pc, new PointF[] { new PointF(35.5f, 13.8f), new PointF(39.2f, 17.3f), new PointF(45.8f, 10.2f) });

            using (var brW = new SolidBrush(Color.FromArgb(235, 18, 22, 28))) g.FillEllipse(brW, 3, 30, 21, 21);
            using (var pW = new Pen(Color.FromArgb(225, 255, 255, 255), 1.8f)) g.DrawEllipse(pW, 3, 30, 21, 21);

            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 8) resultTimeline.bin t0 (128x108 DXT5) - Minimalist Flat Football Club Event Icons
    public static void BuildResultTimelineT0(string outPng, string accentHex) {
        Color black   = Color.FromArgb(245, 14, 18, 23);
        Color eaGreen = Hex(255, accentHex);
        Color white   = Color.FromArgb(255, 255, 255, 255);
        using (var bmp = new Bitmap(128, 108, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            g.Clear(Color.Transparent);
            Action<int, int> drawBox = (bx, by) => {
                using (var br = new SolidBrush(black)) g.FillRectangle(br, bx, by, 28, 28);
            };
            drawBox(4, 3);  using (var br = new SolidBrush(Color.FromArgb(255, 238, 43, 59)))  g.FillRectangle(br, 11, 6, 14, 22);
            drawBox(40, 3); using (var br = new SolidBrush(Color.FromArgb(255, 255, 224, 27))) g.FillRectangle(br, 47, 6, 14, 22);
            drawBox(76, 3);
            using (var brW = new SolidBrush(white)) g.FillEllipse(brW, 80, 7, 20, 20);
            using (var brD = new SolidBrush(black)) g.FillPolygon(brD, new PointF[] { new PointF(90,11), new PointF(95,14), new PointF(93,20), new PointF(87,20), new PointF(85,14) });

            using (var brW = new SolidBrush(white)) g.FillRectangle(brW, 108, 6, 8, 8);
            using (var brD = new SolidBrush(black)) g.FillRectangle(brD, 116, 5, 8, 10);
            using (var brG = new SolidBrush(eaGreen)) { g.FillRectangle(brG, 116, 3, 8, 2); g.FillRectangle(brG, 116, 15, 8, 2); }

            drawBox(4, 39);
            using (var brU = new SolidBrush(eaGreen)) g.FillPolygon(brU, new PointF[] { new PointF(18, 42), new PointF(11, 51), new PointF(25, 51) });
            using (var brD = new SolidBrush(Color.FromArgb(255, 238, 43, 59))) g.FillPolygon(brD, new PointF[] { new PointF(11, 55), new PointF(25, 55), new PointF(18, 64) });

            using (var brW = new SolidBrush(white)) g.FillEllipse(brW, 41, 40, 26, 26);
            using (var brD = new SolidBrush(black)) g.FillPolygon(brD, new PointF[] { new PointF(54,46), new PointF(61,51), new PointF(58,59), new PointF(50,59), new PointF(47,51) });

            // Clean Football Club Green triangle replacing Konami blue triangle
            using (var brG = new SolidBrush(eaGreen)) g.FillPolygon(brG, new PointF[] { new PointF(90, 42), new PointF(77, 64), new PointF(103, 64) });

            using (var pW = new Pen(white, 1.8f)) g.DrawPolygon(pW, new PointF[] { new PointF(117, 27), new PointF(112, 36), new PointF(122, 36) });
            using (var brW = new SolidBrush(white)) g.FillPolygon(brW, new PointF[] { new PointF(117, 43), new PointF(111, 52), new PointF(123, 52) });
            using (var brT = new SolidBrush(Color.FromArgb(220, 220, 226, 232))) g.FillRectangle(brT, 111, 61, 3, 7);

            using (var brDn = new SolidBrush(Color.FromArgb(255, 238, 43, 59))) g.FillPolygon(brDn, new PointF[] { new PointF(4, 77), new PointF(31, 77), new PointF(17.5f, 102) });
            using (var brUp = new SolidBrush(eaGreen)) g.FillPolygon(brUp, new PointF[] { new PointF(53.5f, 77), new PointF(40, 102), new PointF(67, 102) });

            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }

    // 9) resultPlayerStats.bin t0 (330x504 ARGB) - Minimalist Football Club Dark Matte Pitch Diagram (matches Ref Image 3 & 5 Lineup Pitch!)
    public static void BuildResultPlayerStatsT0(string outPng) {
        const int W = 330, H = 504;
        using (var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (var g = HQ(bmp)) {
            int stripes = 10;
            float sh = (float)H / stripes;
            for (int i = 0; i < stripes; i++) {
                Color c = (i % 2 == 0) ? Color.FromArgb(255, 16, 20, 24) : Color.FromArgb(255, 22, 27, 32);
                using (var br = new SolidBrush(c)) g.FillRectangle(br, 0, i * sh, W, sh + 1);
            }
            using (var pen = new Pen(Color.FromArgb(215, 255, 255, 255), 2f)) {
                g.DrawRectangle(pen, 2f, 2f, W - 4f, H - 4f);
                g.DrawLine(pen, 2f, H / 2f, W - 2f, H / 2f);
                g.DrawEllipse(pen, W / 2f - 44f, H / 2f - 44f, 88f, 88f);
                using (var brDot = new SolidBrush(Color.White)) g.FillEllipse(brDot, W / 2f - 3f, H / 2f - 3f, 6f, 6f);
                g.DrawRectangle(pen, 70f, 2f, 190f, 75f);
                g.DrawRectangle(pen, 121f, 2f, 88f, 26f);
                g.DrawArc(pen, W / 2f - 34f, 45f, 68f, 54f, 20f, 140f);
                g.DrawRectangle(pen, 70f, H - 77f, 190f, 75f);
                g.DrawRectangle(pen, 121f, H - 28f, 88f, 26f);
                g.DrawArc(pen, W / 2f - 34f, H - 99f, 68f, 54f, 200f, 140f);
            }
            Directory.CreateDirectory(Path.GetDirectoryName(outPng));
            bmp.Save(outPng, ImageFormat.Png);
        }
    }
}
"@
}

$modRoot  = Split-Path -Parent $PSScriptRoot
$theme    = Get-ModThemeConfig -ModRoot $modRoot -PresetOverride $ThemePreset
$accHex   = $theme.colors.accentPrimary
$deepHex  = $theme.colors.accentEmerald
$useTvBug = if ($TvBug) { $TvBug } else { $theme.brand.tvBugDefault }

$bRoot    = Join-Path $modRoot 'workspace\vanilla_backup\matchday_overhaul'
$outDir   = Join-Path $modRoot 'assets\matchday_pkgA'
$brandDir = Join-Path $modRoot 'assets\brand_flat'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$prevBrandEnv = $env:PES2017_THEME_PRESET
if ($ThemePreset) { $env:PES2017_THEME_PRESET = $ThemePreset }
try {
    powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'fc_brand_logo.ps1')
    if ($LASTEXITCODE -ne 0) { throw "fc_brand_logo.ps1 failed" }
} finally {
    if ($null -eq $prevBrandEnv) { Remove-Item Env:PES2017_THEME_PRESET -ErrorAction SilentlyContinue }
    else { $env:PES2017_THEME_PRESET = $prevBrandEnv }
}

Write-Host "Generating Authentic Football Club Package A (Theme=$($theme.preset) $accHex, TvBug=$useTvBug)..." -ForegroundColor Cyan

[FcBroadcastPkgA]::BuildLicenceTexT0((Join-Path $outDir 'licenceTexturePes_t0_fc.png'), $accHex)
Write-Host "  [1/9] licenceTexturePes_t0_fc.png (1824x724)" -ForegroundColor Green

[FcBroadcastPkgA]::BuildLicenceTexT1($brandDir, (Join-Path $outDir 'licenceTexturePes_t1_fc.png'), $accHex)
Write-Host "  [2/9] licenceTexturePes_t1_fc.png (1140x708)" -ForegroundColor Green

[FcBroadcastPkgA]::BuildLicenceTexT2((Join-Path $bRoot 'common\menu\licence\licenceTexturePes.bin'), (Join-Path $outDir 'licenceTexturePes_t2_fc.png'))
Write-Host "  [3/9] licenceTexturePes_t2_fc.png (1016x828)" -ForegroundColor Green

$f4 = Join-Path $outDir 'game2dPes_t0_fc.png'
[FcBroadcastPkgA]::BuildGame2dPesT0($brandDir, $f4, $accHex, $deepHex, $useTvBug)
Write-Host "  [4/9] game2dPes_t0_fc.png (510x228, TvBug=$useTvBug)" -ForegroundColor Green

[FcBroadcastPkgA]::BuildGame2dPesT1((Join-Path $outDir 'game2dPes_t1_fc.png'))
Write-Host "  [5/9] game2dPes_t1_fc.png (120x108)" -ForegroundColor Green

[FcBroadcastPkgA]::BuildGame2dPesEnterT0((Join-Path $bRoot 'common\menu\licence\game2dPesEnter.bin'), $brandDir, (Join-Path $outDir 'game2dPesEnter_t0_fc.png'))
Write-Host "  [6/9] game2dPesEnter_t0_fc.png (756x486)" -ForegroundColor Green

[FcBroadcastPkgA]::BuildGame2dPesPkT0((Join-Path $outDir 'game2dPesPk_t0_fc.png'), $accHex)
Write-Host "  [7/9] game2dPesPk_t0_fc.png (54x54)" -ForegroundColor Green

[FcBroadcastPkgA]::BuildResultTimelineT0((Join-Path $outDir 'resultTimeline_t0_fc.png'), $accHex)
Write-Host "  [8/9] resultTimeline_t0_fc.png (128x108)" -ForegroundColor Green

[FcBroadcastPkgA]::BuildResultPlayerStatsT0((Join-Path $outDir 'resultPlayerStats_t0_fc.png'))
Write-Host "  [9/9] resultPlayerStats_t0_fc.png (330x504)" -ForegroundColor Green

Write-Host "Authentic Football Club Package A generation complete!" -ForegroundColor Green
