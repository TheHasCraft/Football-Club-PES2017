using System.Buffers.Binary;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using FootballClubStudio.Core.Binary;

namespace FootballClubStudio.Core.Services;

/// <summary>
/// 100% Native C# In-Game Preview Renderer for Matchday & Presets:
///  1) Renders photorealistic 16:9 PES 2017 broadcast pitch backdrop with stadium lighting & subtle radar HUD
///  2) Renders pixel-exact Football Club Stacked Scoreboard (matching patch_fc_stacked_scoreboard.js 1:1)
///     + all 10 Live TV Broadcast Watermarks (pixel-identical to compose_fc_broadcast_pkgA.ps1!)
///  3) Decodes real TXP2 Texture 0 (LZSS0 + ARGB8888) directly from any imported league `game2dPes.bin`
///     (Premier League, LaLiga, UCL, Serie A, Bundesliga, Ligue 1, BRI Super League, Piala Indonesia/Presiden)
///     and composites its REAL scoreboard graphic + built-in TV logo onto the 16:9 stadium stage!
///  4) Extracts real hero mid-frames directly from `WEPESwipe_hd.usm` via FFmpeg for all Transition presets!
/// </summary>
public static class InGamePreviewRenderer
{
    public sealed record TvBugOption(string Id, string Title, string Subtitle, string BadgeColorHex);

    public static readonly TvBugOption[] AllTvBugOptions =
    [
        new("PESN",      "LIVE | PESN",         "Signature sports broadcast",      "#E5192D"),
        new("FC",        "LIVE | Football Club", "Official brand lockup",           "#11E86A"),
        new("beIN",      "beIN SPORTS",          "Purple broadcast pill + Live",    "#5C2D91"),
        new("ESPN",      "ESPN LIVE",            "Red italic sports network",       "#D61822"),
        new("SkySports", "Sky Sports LIVE",      "Classic blue & crimson bar",      "#1242A8"),
        new("TNTSports", "TNT SPORTS LIVE",      "Modern dark high-contrast",       "#DC1C34"),
        new("Indosiar",  "INDOSIAR LIVE",        "Indonesian broadcast network",    "#16A34A"),
        new("DAZN",      "DAZN LIVE",            "Minimalist monochrome box",       "#FAFAFA"),
        new("Custom",    "Custom PNG",           "Upload your own channel PNG",     "#A1A1AA"),
        new("None",      "Clean (Off)",          "No top-right watermark",          "#52525B"),
    ];

    public static byte[] RenderFootballClubStagePngBytes(
        string modRoot,
        string accentHex,
        string deepHex,
        string tvBugMode,
        string activeTransitionName)
    {
        using var bmp = CreateStadiumPitchBackdrop(1280, 720, accentHex);
        using (var g = CreateHqGraphics(bmp))
        {
            DrawFootballClubStackedScoreboard(g, modRoot, accentHex, deepHex);
            DrawLiveTvWatermark(g, modRoot, tvBugMode);
            DrawBottomPitchHudContext(g, accentHex);
        }
        using var ms = new MemoryStream();
        bmp.Save(ms, ImageFormat.Png);
        return ms.ToArray();
    }

    public static string EnsureExternalScoreboardPreview(string modRoot, string presetFolder, string presetName, string accentHex, string activeTransitionName)
    {
        // Use v3 cache filename so all cached previews pick up exact right-anchored u0>u1 digit pivots
        string outPng = Path.Combine(presetFolder, "preview_ingame_v3.png");
        string binPath = Path.Combine(presetFolder, "licence", "game2dPes.bin");
        string layPath = Path.Combine(presetFolder, "licence", "game2dPesLayout.bin");
        if (!File.Exists(binPath)) return string.Empty;

        // Re-render only if missing or bin is newer than cached preview
        if (File.Exists(outPng) && File.GetLastWriteTimeUtc(outPng) >= File.GetLastWriteTimeUtc(binPath))
            return outPng;

        using var stage = CreateStadiumPitchBackdrop(1280, 720, accentHex);
        using (var g = CreateHqGraphics(stage))
        {
            using var overlay = RenderRealGame2dPesOverlay1080p(binPath, File.Exists(layPath) ? layPath : null);
            if (overlay is not null)
            {
                g.DrawImage(overlay, new RectangleF(0f, 0f, 1280f, 720f), new RectangleF(0f, 0f, 1920f, 1080f), GraphicsUnit.Pixel);
            }
            DrawBottomPitchHudContext(g, accentHex);
        }
        stage.Save(outPng, ImageFormat.Png);
        return outPng;
    }

    public static string EnsureTransitionWipePreview(string transitionFolder, string usmPath, string ffmpegPath)
    {
        string outPng = Path.Combine(transitionFolder, "preview_wipe.png");
        if (!File.Exists(usmPath)) return string.Empty;
        if (File.Exists(outPng) && File.GetLastWriteTimeUtc(outPng) >= File.GetLastWriteTimeUtc(usmPath))
            return outPng;
        if (string.IsNullOrWhiteSpace(ffmpegPath) || !File.Exists(ffmpegPath))
            return string.Empty;

        try
        {
            // Extract hero mid-frame (~0.48s where replay wipe logo/ribbon fills screen) directly from CRID .usm
            string tmpRaw = Path.Combine(Path.GetTempPath(), $"fc_wipe_prev_{Guid.NewGuid():N}.png");
            var psi = new ProcessStartInfo
            {
                FileName = ffmpegPath,
                Arguments = $"-y -v error -ss 0.48 -i \"{usmPath}\" -frames:v 1 -vf scale=1280:720:flags=lanczos \"{tmpRaw}\"",
                UseShellExecute = false,
                CreateNoWindow = true
            };
            using (var p = Process.Start(psi))
            {
                p?.WaitForExit(8000);
            }
            if (!File.Exists(tmpRaw))
            {
                // Fallback to 0.25s if wipe is shorter
                psi.Arguments = $"-y -v error -ss 0.25 -i \"{usmPath}\" -frames:v 1 -vf scale=1280:720:flags=lanczos \"{tmpRaw}\"";
                using var p2 = Process.Start(psi);
                p2?.WaitForExit(8000);
            }
            if (File.Exists(tmpRaw))
            {
                File.Move(tmpRaw, outPng, overwrite: true);
                return outPng;
            }
        }
        catch { }

        return string.Empty;
    }

    public static string EnsureVideoPosterFrame(string videoPath, string ffmpegPath)
    {
        if (string.IsNullOrWhiteSpace(videoPath) || !File.Exists(videoPath)) return string.Empty;
        if (string.IsNullOrWhiteSpace(ffmpegPath) || !File.Exists(ffmpegPath)) return string.Empty;

        try
        {
            string cacheDir = Path.Combine(Path.GetTempPath(), "FootballClubStudio_VideoPosters");
            Directory.CreateDirectory(cacheDir);
            var fi = new FileInfo(videoPath);
            string safeKey = $"{Path.GetFileNameWithoutExtension(videoPath)}_{fi.Length}_{fi.LastWriteTimeUtc.Ticks}.png";
            string outPng = Path.Combine(cacheDir, safeKey);
            if (File.Exists(outPng)) return outPng;

            // Try 1.5s first (avoids initial black fade-in on intro videos), fall back to 0.4s for short splash clips
            foreach (string ss in new[] { "1.5", "0.4", "0.0" })
            {
                string tmp = Path.Combine(cacheDir, $"tmp_{Guid.NewGuid():N}.png");
                var psi = new ProcessStartInfo
                {
                    FileName = ffmpegPath,
                    Arguments = $"-y -v error -ss {ss} -i \"{videoPath}\" -frames:v 1 -vf \"scale=1280:720:force_original_aspect_ratio=decrease,pad=1280:720:(ow-iw)/2:(oh-ih)/2:color=#05070A\" \"{tmp}\"",
                    UseShellExecute = false,
                    CreateNoWindow = true
                };
                using (var p = Process.Start(psi))
                    p?.WaitForExit(8000);
                if (File.Exists(tmp) && new FileInfo(tmp).Length > 1024)
                {
                    File.Move(tmp, outPng, overwrite: true);
                    return outPng;
                }
                if (File.Exists(tmp)) File.Delete(tmp);
            }
        }
        catch { }
        return string.Empty;
    }

    // =========================================================================
    // 1) REAL PHOTOREALISTIC 16:9 PES 2017 STADIUM BROADCAST BACKDROP
    // =========================================================================
    private static Bitmap CreateStadiumPitchBackdrop(int W, int H, string accentHex)
    {
        var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb);
        using var g = CreateHqGraphics(bmp);

        // Deep stadium night crowd header (top 14% of broadcast camera view)
        using (var brCrowd = new LinearGradientBrush(new Rectangle(0, 0, W, 118),
            Color.FromArgb(255, 10, 14, 22), Color.FromArgb(255, 18, 28, 34), 90f))
        {
            g.FillRectangle(brCrowd, 0, 0, W, 118);
        }

        // Subtle bokeh stadium floodlights & adboard strip separating stands from pitch
        for (int i = 0; i < 12; i++)
        {
            float lx = 60 + i * 108;
            using var gp = new GraphicsPath();
            gp.AddEllipse(lx - 55, -24, 110, 82);
            using var pgb = new PathGradientBrush(gp)
            {
                CenterColor = Color.FromArgb(38, 230, 245, 255),
                SurroundColors = [Color.FromArgb(0, 0, 0, 0)]
            };
            g.FillPath(pgb, gp);
        }

        // LED perimeter adboard bar at y=104..122
        Color acc = ParseHex(accentHex, Color.FromArgb(255, 17, 232, 106));
        using (var brLed = new SolidBrush(Color.FromArgb(255, 13, 16, 20)))
            g.FillRectangle(brLed, 0, 102, W, 20);
        for (int i = 0; i < 8; i++)
        {
            using var brSeg = new SolidBrush(i % 2 == 0 ? Color.FromArgb(140, acc) : Color.FromArgb(45, 255, 255, 255));
            g.FillRectangle(brSeg, i * 160 + 8, 107, 144, 10);
        }

        // Perspective mowed stadium grass pitch (y=122..720)
        using (var brGrassBase = new LinearGradientBrush(new Rectangle(0, 122, W, H - 122),
            Color.FromArgb(255, 24, 78, 38), Color.FromArgb(255, 32, 106, 49), 90f))
        {
            g.FillRectangle(brGrassBase, 0, 122, W, H - 122);
        }

        // Alternating perspective mowed turf stripes
        int stripeCount = 12;
        for (int i = 0; i < stripeCount; i += 2)
        {
            float t0 = (float)i / stripeCount;
            float t1 = (float)(i + 1) / stripeCount;
            float topX0 = W * 0.5f + (t0 - 0.5f) * (W * 0.84f);
            float topX1 = W * 0.5f + (t1 - 0.5f) * (W * 0.84f);
            float botX0 = W * 0.5f + (t0 - 0.5f) * (W * 1.42f);
            float botX1 = W * 0.5f + (t1 - 0.5f) * (W * 1.42f);
            using var brStripe = new SolidBrush(Color.FromArgb(28, 170, 255, 160));
            g.FillPolygon(brStripe, [new PointF(topX0, 122), new PointF(topX1, 122), new PointF(botX1, H), new PointF(botX0, H)]);
        }

        // Crisp white stadium pitch lines (far touchline, halfway line, perspective center circle)
        using (var penLine = new Pen(Color.FromArgb(145, 238, 248, 240), 2.2f))
        using (var penSoft = new Pen(Color.FromArgb(95, 238, 248, 240), 1.8f))
        {
            g.DrawLine(penLine, 0, 146, W, 146);
            g.DrawLine(penLine, W * 0.5f, 146, W * 0.5f, H);
            g.DrawEllipse(penSoft, W * 0.5f - 175, 310, 350, 145);
            using var brSpot = new SolidBrush(Color.FromArgb(165, 255, 255, 255));
            g.FillEllipse(brSpot, W * 0.5f - 4, 378, 8, 8);
        }

        // Subtle broadcast camera vignette for scoreboard contrast
        using (var brTopVig = new LinearGradientBrush(new Rectangle(0, 0, W, 160),
            Color.FromArgb(110, 0, 0, 0), Color.FromArgb(0, 0, 0, 0), 90f))
        {
            g.FillRectangle(brTopVig, 0, 0, W, 160);
        }
        using (var brBotVig = new LinearGradientBrush(new Rectangle(0, H - 150, W, 150),
            Color.FromArgb(0, 0, 0, 0), Color.FromArgb(155, 0, 0, 0), 90f))
        {
            g.FillRectangle(brBotVig, 0, H - 150, W, 150);
        }

        return bmp;
    }

    // =========================================================================
    // 2) PIXEL-EXACT FOOTBALL CLUB STACKED SCOREBOARD (1:1 WITH IN-GAME)
    // =========================================================================
    private static void DrawFootballClubStackedScoreboard(Graphics g, string modRoot, string accentHex, string deepHex)
    {
        Color acc = ParseHex(accentHex, Color.FromArgb(255, 17, 232, 106));
        Color hdrBlack = Color.FromArgb(255, 12, 14, 18);
        Color scoreBlack = Color.FromArgb(255, 17, 19, 23);
        Color white = Color.White;
        Color navy = Color.FromArgb(255, 9, 18, 30);

        // Exact proportional scaling of PES 2017 1920x1080 virtual canvas -> 1280x720 (x 0.78 for clean Studio preview)
        float ox = 52f, oy = 38f;
        float clkW = 104f, teamW = 102f, scoreW = 48f;
        float hdrH = 26f, rowH = 34f, gap = 2.5f;

        // Subtle drop shadow behind entire stacked block
        using (var brSh = new SolidBrush(Color.FromArgb(95, 0, 0, 0)))
            g.FillRectangle(brSh, ox + 3, oy + 4, clkW + teamW + scoreW, hdrH + rowH * 2 + gap);

        // Top Matte Black Header: [FC] FOOTBALL CLUB (spans Clock + Team cols = clkW + teamW, exact match to patch_fc_stacked_scoreboard.js!)
        float hdrW = clkW + teamW;
        using (var brHdr = new SolidBrush(hdrBlack))
            g.FillRectangle(brHdr, ox, oy, hdrW, hdrH);

        string lockupPath = Path.Combine(modRoot, "assets", "brand_flat", "lockup_green_white.png");
        if (File.Exists(lockupPath))
        {
            DrawImageFit(g, lockupPath, ox + 10f, oy + 3f, hdrW - 20f, hdrH - 6f);
        }
        else
        {
            using var fHdr = new Font("Bahnschrift", 13.5f, FontStyle.Bold, GraphicsUnit.Pixel);
            using var brW = new SolidBrush(white);
            using var sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center };
            g.DrawString("FOOTBALL CLUB", fHdr, brW, new RectangleF(ox, oy, hdrW, hdrH), sf);
        }

        float row1Y = oy + hdrH;
        float row2Y = row1Y + rowH + gap;

        // Col 1 Row 1: Solid Accent Clock Box ("74:18" dark navy bold)
        using (var brClk = new SolidBrush(acc))
            g.FillRectangle(brClk, ox, row1Y, clkW, rowH);
        using (var fClk = new Font("Bahnschrift", 21f, FontStyle.Bold, GraphicsUnit.Pixel))
        using (var brNav = new SolidBrush(navy))
        using (var sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
        {
            g.DrawString("74:18", fClk, brNav, new RectangleF(ox, row1Y + 1, clkW, rowH), sfC);
        }

        // Col 1 Row 2: Matte Black Stoppage Box ("+2" with left accent rail)
        using (var brSt = new SolidBrush(scoreBlack))
            g.FillRectangle(brSt, ox, row2Y, clkW, rowH);
        using (var brRail = new SolidBrush(acc))
            g.FillRectangle(brRail, ox, row2Y, 4f, rowH);
        using (var fSt = new Font("Bahnschrift", 17f, FontStyle.Bold, GraphicsUnit.Pixel))
        using (var brAccTxt = new SolidBrush(acc))
        using (var sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
        {
            g.DrawString("+2'", fSt, brAccTxt, new RectangleF(ox + 4, row2Y + 1, clkW - 4, rowH), sfC);
        }

        // Col 2 Row 1 & Row 2: Pure White Team Boxes with 2.5px gap + Team Kit Strips + Bold Black RMA / MCI
        float col2X = ox + clkW;
        using (var brWh = new SolidBrush(white))
        {
            g.FillRectangle(brWh, col2X, row1Y, teamW, rowH);
            g.FillRectangle(brWh, col2X, row2Y, teamW, rowH);
        }
        using (var brHomeKit = new SolidBrush(Color.FromArgb(255, 224, 198, 92)))
            g.FillRectangle(brHomeKit, col2X, row1Y, 5f, rowH);
        using (var brAwayKit = new SolidBrush(Color.FromArgb(255, 92, 178, 240)))
            g.FillRectangle(brAwayKit, col2X, row2Y, 5f, rowH);

        using (var fTeam = new Font("Bahnschrift", 19f, FontStyle.Bold, GraphicsUnit.Pixel))
        using (var brBlk = new SolidBrush(Color.FromArgb(255, 12, 15, 20)))
        using (var sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
        {
            g.DrawString("RMA", fTeam, brBlk, new RectangleF(col2X + 5, row1Y + 1, teamW - 5, rowH), sfC);
            g.DrawString("MCI", fTeam, brBlk, new RectangleF(col2X + 5, row2Y + 1, teamW - 5, rowH), sfC);
        }

        // Col 3: Continuous Solid Matte Black Right Score Column (spanning both rows)
        float col3X = col2X + teamW;
        float col3H = rowH * 2 + gap;
        using (var brSc = new SolidBrush(scoreBlack))
            g.FillRectangle(brSc, col3X, row1Y, scoreW, col3H);
        using (var brDiv = new SolidBrush(Color.FromArgb(35, 255, 255, 255)))
            g.FillRectangle(brDiv, col3X + 6, row1Y + rowH + 0.8f, scoreW - 12, 1f);

        using (var fScore = new Font("Bahnschrift", 22f, FontStyle.Bold, GraphicsUnit.Pixel))
        using (var brW = new SolidBrush(white))
        using (var sfC = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
        {
            g.DrawString("2", fScore, brW, new RectangleF(col3X, row1Y + 1, scoreW, rowH), sfC);
            g.DrawString("1", fScore, brW, new RectangleF(col3X, row2Y + 1, scoreW, rowH), sfC);
        }
    }

    // =========================================================================
    // 3) 10 PIXEL-EXACT LIVE TV WATERMARKS (1:1 WITH compose_fc_broadcast_pkgA.ps1)
    // =========================================================================
    private static void DrawLiveTvWatermark(Graphics g, string modRoot, string tvBugMode)
    {
        string mode = (tvBugMode ?? "PESN").Trim().ToUpperInvariant();
        if (mode == "NONE") return;

        Color white = Color.White;
        Color liveRed = Color.FromArgb(255, 229, 25, 45);
        string brandDir = Path.Combine(modRoot, "assets", "brand_flat");

        // Render into exact 256x54 broadcast bug buffer, then draw crisp at top-right of 1280x720 stage
        using var bug = new Bitmap(260, 56, PixelFormat.Format32bppArgb);
        using (var bg = CreateHqGraphics(bug))
        {
            bg.Clear(Color.Transparent);

            if (mode == "PESN")
            {
                using var fLive = new Font("Segoe UI Semibold", 21f, FontStyle.Regular, GraphicsUnit.Pixel);
                using var sf = new StringFormat(StringFormatFlags.NoWrap) { LineAlignment = StringAlignment.Center };
                using var brSh = new SolidBrush(Color.FromArgb(180, 0, 0, 0));
                using var brWh = new SolidBrush(Color.FromArgb(248, 255, 255, 255));
                using var pDivSh = new Pen(Color.FromArgb(170, 0, 0, 0), 2f);
                using var pDiv = new Pen(Color.FromArgb(215, 255, 255, 255), 1.5f);
                bg.DrawString("LIVE", fLive, brSh, 15.2f, 29.2f, sf);
                bg.DrawString("LIVE", fLive, brWh, 14.0f, 28.0f, sf);
                bg.DrawLine(pDivSh, 68.2f, 15.2f, 68.2f, 41.2f);
                bg.DrawLine(pDiv, 67.0f, 14.0f, 67.0f, 40.0f);

                using var pesnBuf = new Bitmap(340, 84, PixelFormat.Format32bppArgb);
                using (var pg = CreateHqGraphics(pesnBuf))
                {
                    pg.Clear(Color.Transparent);
                    using var gp = new GraphicsPath();
                    using var fam = new FontFamily("Arial Black");
                    using var sfP = new StringFormat(StringFormat.GenericTypographic);
                    float[] xs = [0f, 44f, 88f, 134f];
                    string[] lets = ["P", "E", "S", "N"];
                    for (int k = 0; k < 4; k++)
                        gp.AddString(lets[k], fam, (int)FontStyle.Bold, 66f, new PointF(xs[k], 0f), sfP);
                    using (var mat = new Matrix(1.36f, 0f, -0.30f, 0.94f, 0f, 0f)) gp.Transform(mat);
                    RectangleF b = gp.GetBounds();
                    using (var shift = new Matrix(1f, 0f, 0f, 1f, 12f - b.Left, (84f - b.Height) * 0.5f - b.Top)) gp.Transform(shift);
                    b = gp.GetBounds();
                    using (var brW = new SolidBrush(Color.FromArgb(250, 255, 255, 255))) pg.FillPath(brW, gp);
                    pg.CompositingMode = CompositingMode.SourceCopy;
                    using (var tr = new SolidBrush(Color.Transparent))
                        pg.FillRectangle(tr, 0f, b.Top + b.Height * 0.30f, 340f, b.Height * 0.145f);
                    pg.CompositingMode = CompositingMode.SourceOver;
                }
                bg.DrawImage(pesnBuf, new Rectangle(74, 7, 170, 42), 0, 0, 340, 84, GraphicsUnit.Pixel);
            }
            else if (mode == "FC")
            {
                using var brRed = new SolidBrush(liveRed);
                bg.FillEllipse(brRed, 10f, 23f, 9f, 9f);
                using var fLive = new Font("Bahnschrift", 18f, FontStyle.Bold, GraphicsUnit.Pixel);
                using var sf = new StringFormat(StringFormatFlags.NoWrap) { LineAlignment = StringAlignment.Center };
                using var brSh = new SolidBrush(Color.FromArgb(180, 0, 0, 0));
                using var brWh = new SolidBrush(white);
                using var pDiv = new Pen(Color.FromArgb(215, 255, 255, 255), 1.5f);
                bg.DrawString("LIVE", fLive, brSh, 25.2f, 28.8f, sf);
                bg.DrawString("LIVE", fLive, brWh, 24.0f, 27.6f, sf);
                bg.DrawLine(pDiv, 73f, 15f, 73f, 40f);
                string whiteLockup = Path.Combine(brandDir, "lockup_white.png");
                if (File.Exists(whiteLockup))
                    DrawImageFit(bg, whiteLockup, 82f, 13f, 158f, 29f);
            }
            else if (mode == "BEIN")
            {
                using var brSh = new SolidBrush(Color.FromArgb(145, 0, 0, 0)); bg.FillRectangle(brSh, 14f, 15f, 214f, 32f);
                using var brPur = new SolidBrush(Color.FromArgb(245, 92, 45, 145)); bg.FillRectangle(brPur, 12f, 13f, 76f, 31f);
                using var brBlk = new SolidBrush(Color.FromArgb(228, 16, 16, 22)); bg.FillRectangle(brBlk, 88f, 13f, 138f, 31f);
                using var brRed = new SolidBrush(liveRed); bg.FillEllipse(brRed, 198f, 23f, 9f, 9f);
                using var fBe = new Font("Segoe UI", 20f, FontStyle.Bold, GraphicsUnit.Pixel);
                using var fSp = new Font("Bahnschrift", 17f, FontStyle.Bold, GraphicsUnit.Pixel);
                using var sf = new StringFormat(StringFormatFlags.NoWrap) { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center };
                using var brW = new SolidBrush(white);
                bg.DrawString("beIN", fBe, brW, new RectangleF(12f, 13f, 76f, 31f), sf);
                bg.DrawString("SPORTS", fSp, brW, new RectangleF(92f, 13f, 98f, 31f), sf);
            }
            else if (mode == "ESPN")
            {
                using var brSh = new SolidBrush(Color.FromArgb(155, 0, 0, 0)); bg.FillRectangle(brSh, 14f, 14f, 196f, 32f);
                using var brRed = new SolidBrush(Color.FromArgb(245, 214, 24, 34)); bg.FillRectangle(brRed, 12f, 12f, 118f, 31f);
                using var brBlk = new SolidBrush(Color.FromArgb(232, 14, 15, 19)); bg.FillRectangle(brBlk, 130f, 12f, 78f, 31f);
                using var fE = new Font("Arial Black", 21f, FontStyle.Italic | FontStyle.Bold, GraphicsUnit.Pixel);
                using var fL = new Font("Bahnschrift", 16f, FontStyle.Bold, GraphicsUnit.Pixel);
                using var sf = new StringFormat(StringFormatFlags.NoWrap) { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center };
                using var brW = new SolidBrush(white);
                bg.DrawString("ESPN", fE, brW, new RectangleF(12f, 12f, 118f, 31f), sf);
                bg.DrawString("LIVE", fL, brW, new RectangleF(130f, 12f, 78f, 31f), sf);
            }
            else if (mode == "SKYSPORTS")
            {
                using var brSh = new SolidBrush(Color.FromArgb(150, 0, 0, 0)); bg.FillRectangle(brSh, 14f, 14f, 224f, 32f);
                using var brBlu = new SolidBrush(Color.FromArgb(245, 18, 66, 168)); bg.FillRectangle(brBlu, 12f, 12f, 58f, 31f);
                using var brRed = new SolidBrush(Color.FromArgb(245, 206, 20, 32)); bg.FillRectangle(brRed, 70f, 12f, 96f, 31f);
                using var brBlk = new SolidBrush(Color.FromArgb(230, 14, 15, 19)); bg.FillRectangle(brBlk, 166f, 12f, 70f, 31f);
                using var fS = new Font("Segoe UI", 19f, FontStyle.Bold, GraphicsUnit.Pixel);
                using var fL = new Font("Bahnschrift", 15f, FontStyle.Bold, GraphicsUnit.Pixel);
                using var sf = new StringFormat(StringFormatFlags.NoWrap) { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center };
                using var brW = new SolidBrush(white);
                bg.DrawString("sky", fS, brW, new RectangleF(12f, 12f, 58f, 31f), sf);
                bg.DrawString("sports", fS, brW, new RectangleF(70f, 12f, 96f, 31f), sf);
                bg.DrawString("LIVE", fL, brW, new RectangleF(166f, 12f, 70f, 31f), sf);
            }
            else if (mode == "TNTSPORTS")
            {
                using var brSh = new SolidBrush(Color.FromArgb(150, 0, 0, 0)); bg.FillRectangle(brSh, 14f, 14f, 222f, 32f);
                using var brBlk = new SolidBrush(Color.FromArgb(242, 14, 16, 22)); bg.FillRectangle(brBlk, 12f, 12f, 152f, 31f);
                using var brRed = new SolidBrush(Color.FromArgb(245, 220, 28, 52)); bg.FillRectangle(brRed, 164f, 12f, 70f, 31f);
                using var fT = new Font("Bahnschrift", 18f, FontStyle.Bold, GraphicsUnit.Pixel);
                using var fL = new Font("Bahnschrift", 15f, FontStyle.Bold, GraphicsUnit.Pixel);
                using var sf = new StringFormat(StringFormatFlags.NoWrap) { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center };
                using var brW = new SolidBrush(white);
                bg.DrawString("TNT SPORTS", fT, brW, new RectangleF(12f, 12f, 152f, 31f), sf);
                bg.DrawString("LIVE", fL, brW, new RectangleF(164f, 12f, 70f, 31f), sf);
            }
            else if (mode == "INDOSIAR")
            {
                using var brSh = new SolidBrush(Color.FromArgb(150, 0, 0, 0)); bg.FillRectangle(brSh, 14f, 14f, 214f, 32f);
                using var brBg = new SolidBrush(Color.FromArgb(238, 245, 248, 252)); bg.FillRectangle(brBg, 12f, 12f, 146f, 31f);
                using var brR = new SolidBrush(Color.FromArgb(245, 220, 32, 42)); bg.FillRectangle(brR, 12f, 12f, 146f, 5f);
                using var brG = new SolidBrush(Color.FromArgb(245, 22, 163, 74)); bg.FillRectangle(brG, 12f, 38f, 146f, 5f);
                using var brRed = new SolidBrush(liveRed); bg.FillRectangle(brRed, 158f, 12f, 68f, 31f);
                using var fI = new Font("Arial Black", 16f, FontStyle.Bold, GraphicsUnit.Pixel);
                using var fL = new Font("Bahnschrift", 15f, FontStyle.Bold, GraphicsUnit.Pixel);
                using var sf = new StringFormat(StringFormatFlags.NoWrap) { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center };
                using var brNavy = new SolidBrush(Color.FromArgb(255, 14, 48, 128));
                using var brW = new SolidBrush(white);
                bg.DrawString("INDOSIAR", fI, brNavy, new RectangleF(12f, 14f, 146f, 27f), sf);
                bg.DrawString("LIVE", fL, brW, new RectangleF(158f, 12f, 68f, 31f), sf);
            }
            else if (mode == "DAZN")
            {
                using var brSh = new SolidBrush(Color.FromArgb(155, 0, 0, 0)); bg.FillRectangle(brSh, 14f, 14f, 180f, 32f);
                using var brW = new SolidBrush(white); bg.FillRectangle(brW, 12f, 12f, 94f, 31f);
                using var brBlk = new SolidBrush(Color.FromArgb(240, 12, 14, 18)); bg.FillRectangle(brBlk, 106f, 12f, 86f, 31f);
                using var fD = new Font("Arial Black", 18f, FontStyle.Bold, GraphicsUnit.Pixel);
                using var fL = new Font("Bahnschrift", 15f, FontStyle.Bold, GraphicsUnit.Pixel);
                using var sf = new StringFormat(StringFormatFlags.NoWrap) { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center };
                using var brD = new SolidBrush(Color.FromArgb(255, 10, 12, 16));
                using var brW2 = new SolidBrush(white);
                bg.DrawString("DAZN", fD, brD, new RectangleF(12f, 12f, 94f, 31f), sf);
                bg.DrawString("LIVE", fL, brW2, new RectangleF(106f, 12f, 86f, 31f), sf);
            }
            else if (mode == "CUSTOM")
            {
                string customLogo = Path.Combine(modRoot, "assets", "custom_tv_bug.png");
                if (File.Exists(customLogo))
                    DrawImageFit(bg, customLogo, 10f, 6f, 240f, 44f);
                else
                {
                    using var fC = new Font("Bahnschrift", 15f, FontStyle.Bold, GraphicsUnit.Pixel);
                    using var brW = new SolidBrush(Color.FromArgb(200, 255, 255, 255));
                    using var sf = new StringFormat { Alignment = StringAlignment.Far, LineAlignment = StringAlignment.Center };
                    bg.DrawString("CUSTOM TV LOGO", fC, brW, new RectangleF(0, 0, 248, 56), sf);
                }
            }
        }

        // Draw right-aligned at exact top-right broadcast margin on 1280x720 stage
        g.DrawImage(bug, new RectangleF(1280f - 285f, 34f, 236f, 51f));
    }

    // =========================================================================
    // 4) REAL PES 2017 `game2dPes.bin` SCENE-GRAPH RENDERER (AFP5 + GE2D + TXP2)
    //    Renders ANY imported PES 2017 scoreboard 1:1 onto 1920x1080 virtual canvas!
    // =========================================================================
    private sealed record TxpSpriteRect(int TexIndex, float X, float Y, float W, float H, bool RightAnchored = false);
    private sealed record AfpPlaceObj(
        int Depth, int ClipDepth, int Cid,
        float Sx, float Sy, float Tx, float Ty,
        bool HasMul, byte MulR, byte MulG, byte MulB, byte MulA,
        bool HasAdd, byte AddR, byte AddG, byte AddB, byte AddA);

    public static Bitmap? DecodeGame2dPesTexture0(string binPath)
    {
        try
        {
            byte[] raw = ReadUnpackedBin(binPath);
            int txp = raw.AsSpan().IndexOf("TXP2"u8);
            if (txp < 0 || txp + 0x78 > raw.Length) return null;
            return DecodeTxpTexture(raw, txp, 0);
        }
        catch
        {
            return null;
        }
    }

    private static byte[] ReadUnpackedBin(string binPath)
    {
        byte[] raw = File.ReadAllBytes(binPath);
        return WesysCodec.IsWesys(raw) ? WesysCodec.Decompress(raw).Data : raw;
    }

    private static Bitmap? DecodeTxpTexture(byte[] raw, int txp, int texIdx)
    {
        try
        {
            int nTex = (int)BinaryPrimitives.ReadUInt32BigEndian(raw.AsSpan(txp + 0x18, 4));
            if (texIdx < 0 || texIdx >= nTex) return null;
            int texTbl = txp + (int)BinaryPrimitives.ReadUInt32BigEndian(raw.AsSpan(txp + 0x1c, 4));
            int rec = texTbl + texIdx * 12;
            if (rec + 12 > raw.Length) return null;

            int off = (int)BinaryPrimitives.ReadUInt32BigEndian(raw.AsSpan(rec + 8, 4));
            int abs = txp + off;
            if (abs + 8 > raw.Length) return null;

            int uncomp = (int)BinaryPrimitives.ReadUInt32BigEndian(raw.AsSpan(abs, 4));
            int comp = (int)BinaryPrimitives.ReadUInt32BigEndian(raw.AsSpan(abs + 4, 4));
            if (uncomp < 64 || abs + 8 + comp > raw.Length) return null;

            byte[] txdt = DecompressLzss0(raw, abs + 8, comp, uncomp);
            if (txdt[0] != 'T' || txdt[1] != 'X' || txdt[2] != 'D' || txdt[3] != 'T') return null;

            int w = BinaryPrimitives.ReadUInt16BigEndian(txdt.AsSpan(16, 2));
            int h = BinaryPrimitives.ReadUInt16BigEndian(txdt.AsSpan(18, 2));
            uint fmt = BinaryPrimitives.ReadUInt32BigEndian(txdt.AsSpan(20, 4));
            if (fmt != 0x11221015u || uncomp < 64 + w * h * 4) return null;

            var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
            var bd = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            byte[] bgra = new byte[w * h * 4];
            int src = 64;
            for (int i = 0; i < bgra.Length; i += 4)
            {
                bgra[i]     = txdt[src + 3];
                bgra[i + 1] = txdt[src + 2];
                bgra[i + 2] = txdt[src + 1];
                bgra[i + 3] = txdt[src];
                src += 4;
            }
            Marshal.Copy(bgra, 0, bd.Scan0, bgra.Length);
            bmp.UnlockBits(bd);
            return bmp;
        }
        catch
        {
            return null;
        }
    }

    public static Bitmap? RenderRealGame2dPesOverlay1080p(string binPath, string? layoutBinPath)
    {
        try
        {
            byte[] buf = ReadUnpackedBin(binPath);
            int txp = buf.AsSpan().IndexOf("TXP2"u8);
            if (txp < 0 || txp + 0x80 > buf.Length) return null;

            using var tex0 = DecodeTxpTexture(buf, txp, 0);
            using var tex1 = DecodeTxpTexture(buf, txp, 1);
            if (tex0 is null) return null;
            Bitmap?[] textures = [tex0, tex1];

            // 1) Parse TXP2 NAMP -> sprite rect dictionary (normalized '-' -> '_')
            var sprMap = ParseTxpSpriteMap(buf, txp);

            // 2) Locate AFP[5] `game2d_score`
            ReadOnlySpan<byte> afpSpan = FindAfpClip(buf, "game2d_score\0");
            if (afpSpan.IsEmpty) return null;
            byte[] afp = afpSpan.ToArray();

            // 3) Parse AFP export table (`0x40`) -> cid -> symbol name
            var cidNames = ParseAfpExports(afp);

            // 4) Parse Layout origin `(layX, layY)` from game2dPesLayout.bin (defaults to PES 2017 standard 88, 58)
            float layX = 88f, layY = 58f;
            if (!string.IsNullOrWhiteSpace(layoutBinPath) && File.Exists(layoutBinPath))
            {
                try
                {
                    byte[] lbuf = ReadUnpackedBin(layoutBinPath);
                    ReadOnlySpan<byte> lafp = FindAfpClip(lbuf, null);
                    if (lafp.Length > 0x748 && lafp[0x72c] == 0x1f && lafp[0x72d] == 0xc0)
                    {
                        var po = ParsePlaceObject(lafp, 0x72c);
                        if (po is not null && Math.Abs(po.Tx) < 1920 && Math.Abs(po.Ty) < 1080)
                        {
                            layX = po.Tx;
                            layY = po.Ty;
                        }
                    }
                }
                catch { }
            }

            // Standard PES 2017 `ROOT -> main_1` offset is (168, 30)
            float mainX = 168f, mainY = 30f;
            var rootPo = FindLastRootMainPlacement(afp);
            if (rootPo is not null && Math.Abs(rootPo.Tx) < 1920 && Math.Abs(rootPo.Ty) < 1080)
            {
                mainX = rootPo.Tx;
                mainY = rootPo.Ty;
            }
            float originX = layX + mainX;
            float originY = layY + mainY;

            // 5) Parse DefineSprite (`0x1e40`) frame-0 placements
            var spriteBlocks = ParseAfpDefineSprites(afp);

            // 6) Build optional GE2D `shape20` (vCnt == 35) clip path for depth 2..4 mask
            using var shape20Path = BuildShape20ClipPath(buf, txp, originX, originY);

            // 7) Render complete 1920x1080 in-game scoreboard scene!
            var canvas = new Bitmap(1920, 1080, PixelFormat.Format32bppArgb);
            using var g = CreateHqGraphics(canvas);
            g.Clear(Color.Transparent);

            // Rich authentic club kit colors for Home (Liverpool/Arsenal Crimson) & Away (Man City Deep Blue)
            Color homeKitColor = Color.FromArgb(255, 198, 22, 42);
            Color awayKitColor = Color.FromArgb(255, 16, 86, 168);

            // --- LAYER 1: plateScore_team_2 (cid 0x16) ---
            if (spriteBlocks.TryGetValue(0x16, out var plateItems))
            {
                foreach (var po in plateItems.OrderBy(p => p.Depth))
                {
                    if (po.Cid == 0x14) continue; // mask shape itself
                    if (Math.Abs(po.Tx) > 5000f || Math.Abs(po.Ty) > 5000f) continue;

                    var savedClip = g.Save();
                    try
                    {
                        // PES 2017 clipDepth=4: depths 2..4 are clipped by GE2D shape20!
                        if (po.Depth >= 2 && po.Depth <= 4 && shape20Path is not null)
                            g.SetClip(shape20Path, CombineMode.Intersect);

                        if (po.Cid == 0x15)
                        {
                            // teamColor_home (d=8) / teamColor_away (d=10) -> tinted `hudTexPes_scoreParts_0`!
                            Color kit = po.Depth <= 8 ? homeKitColor : awayKitColor;
                            DrawTxpSprite(g, textures, sprMap, "hudTexPes_scoreParts_0",
                                originX + po.Tx, originY + po.Ty, po.Sx, po.Sy, kitTint: kit);
                        }
                        else if (cidNames.TryGetValue(po.Cid, out string? sym))
                        {
                            DrawTxpSprite(g, textures, sprMap, sym,
                                originX + po.Tx, originY + po.Ty, po.Sx, po.Sy);
                        }
                    }
                    finally
                    {
                        g.Restore(savedClip);
                    }
                }
            }

            // --- LAYER 2: time_texts_4 (cid 0x1b) ---
            if (spriteBlocks.TryGetValue(0x1b, out var timeItems))
            {
                // 2a) Draw `MatchPlate_texFont_hyphen` (d=1, cid=0x0c) FIRST — JDPRO/Sider scoreboards place the main full-screen overlay here!
                var hyphen = timeItems.FirstOrDefault(p => p.Cid == 0x0c);
                if (hyphen is not null && Math.Abs(hyphen.Tx) < 3000f && Math.Abs(hyphen.Ty) < 3000f)
                {
                    DrawTxpSprite(g, textures, sprMap, "MatchPlate_texFont_hyphen",
                        originX + hyphen.Tx, originY + hyphen.Ty, hyphen.Sx, hyphen.Sy);
                }

                // 2b) Draw Home Team Name & Score (`teamNameHome_5`, cid=0x19)
                if (spriteBlocks.TryGetValue(0x19, out var homeItems))
                    DrawTeamBlock(g, textures, sprMap, homeItems, originX, originY, "ARS", "MatchPlate_texFont_digit2");

                // 2c) Draw Away Team Name & Score (`teamNameAway_8`, cid=0x1a)
                if (spriteBlocks.TryGetValue(0x1a, out var awayItems))
                    DrawTeamBlock(g, textures, sprMap, awayItems, originX, originY, "MCI", "MatchPlate_texFont_digit1");

                // 2d) Draw Match Clock `74:18` (d=5, 8, 11, 14, 15 in time_texts_4 — skip d=12 hundreds digit)
                var clockSlots = new (int Depth, string SpriteName)[]
                {
                    (5,  "MatchPlate_texFont_digit7"),
                    (8,  "MatchPlate_texFont_digit4"),
                    (11, "MatchPlate_texFont_colon"),
                    (14, "MatchPlate_texFont_digit1"),
                    (15, "MatchPlate_texFont_digit8"),
                };
                // Also support vanilla/FC clock depth numbering (d=21, 24, 27, 28, 31)
                bool hasAltDepths = timeItems.Any(p => p.Depth == 21 || p.Depth == 27);
                if (hasAltDepths)
                {
                    clockSlots =
                    [
                        (21, "MatchPlate_texFont_digit7"),
                        (24, "MatchPlate_texFont_digit4"),
                        (27, "MatchPlate_texFont_colon"),
                        (28, "MatchPlate_texFont_digit1"),
                        (31, "MatchPlate_texFont_digit8"),
                    ];
                }
                foreach (var (dep, spName) in clockSlots)
                {
                    var slot = timeItems.FirstOrDefault(p => p.Depth == dep);
                    if (slot is null || Math.Abs(slot.Tx) > 3000f || Math.Abs(slot.Ty) > 3000f) continue;
                    DrawTxpSprite(g, textures, sprMap, spName,
                        originX + slot.Tx, originY + slot.Ty, slot.Sx, slot.Sy, cxPo: slot);
                }
            }

            return canvas;
        }
        catch
        {
            return null;
        }
    }

    private static void DrawTeamBlock(
        Graphics g, Bitmap?[] textures, Dictionary<string, TxpSpriteRect> sprMap,
        List<AfpPlaceObj> items, float originX, float originY, string teamCode, string scoreDigitSprite)
    {
        // Score digit (1-digit center slot: d=4, cid=0x18)
        var scorePo = items.FirstOrDefault(p => p.Depth == 4 && p.Cid == 0x18);
        if (scorePo is not null && Math.Abs(scorePo.Tx) < 3000f && Math.Abs(scorePo.Ty) < 3000f)
        {
            DrawTxpSprite(g, textures, sprMap, scoreDigitSprite,
                originX + scorePo.Tx, originY + scorePo.Ty, scorePo.Sx, scorePo.Sy, cxPo: scorePo);
        }

        // Team 3-letter code (`uirText`, d=7, cid=0x0a)
        var txtPo = items.FirstOrDefault(p => p.Depth == 7 && p.Cid == 0x0a);
        if (txtPo is not null && Math.Abs(txtPo.Tx) < 3000f && Math.Abs(txtPo.Ty) < 3000f)
        {
            Color textColor = txtPo.HasAdd
                ? Color.FromArgb(255, txtPo.AddR, txtPo.AddG, txtPo.AddB)
                : Color.FromArgb(255, 241, 241, 241);

            // PES 2017 uirText box for 3-letter team name is ~76x36px anchored at (tx, ty)
            float x = originX + txtPo.Tx;
            float y = originY + txtPo.Ty;
            using var font = new Font("Bahnschrift", 28f, FontStyle.Bold, GraphicsUnit.Pixel);
            using var sf = new StringFormat(StringFormatFlags.NoWrap)
            {
                Alignment = StringAlignment.Center,
                LineAlignment = StringAlignment.Center
            };
            using var brSh = new SolidBrush(Color.FromArgb(110, 0, 0, 0));
            using var brFg = new SolidBrush(textColor);
            var rect = new RectangleF(x, y, 78f * Math.Max(0.5f, Math.Abs(txtPo.Sx)), 36f * Math.Max(0.5f, Math.Abs(txtPo.Sy)));
            g.DrawString(teamCode, font, brSh, new RectangleF(rect.X + 1.2f, rect.Y + 1.5f, rect.Width, rect.Height), sf);
            g.DrawString(teamCode, font, brFg, rect, sf);
        }
    }

    private static void DrawTxpSprite(
        Graphics g, Bitmap?[] textures, Dictionary<string, TxpSpriteRect> sprMap, string spriteName,
        float x, float y, float sx, float sy, Color? kitTint = null, AfpPlaceObj? cxPo = null)
    {
        if (!sprMap.TryGetValue(spriteName, out var sp)) return;
        if (sp.W < 0.5f || sp.H < 0.5f) return;
        if (sp.TexIndex < 0 || sp.TexIndex >= textures.Length) return;
        var tex = textures[sp.TexIndex];
        if (tex is null) return;

        // Clamp source rectangle cleanly inside texture bounds
        float rx = Math.Clamp(sp.X, 0f, tex.Width - 1f);
        float ry = Math.Clamp(sp.Y, 0f, tex.Height - 1f);
        float rw = Math.Min(sp.W, tex.Width - rx);
        float rh = Math.Min(sp.H, tex.Height - ry);
        if (rw < 0.5f || rh < 0.5f) return;

        var state = g.Save();
        try
        {
            g.TranslateTransform(sp.RightAnchored ? (x - rw * sx) : x, y);
            if (Math.Abs(sx - 1f) > 0.001f || Math.Abs(sy - 1f) > 0.001f)
                g.ScaleTransform(sx, sy);

            ImageAttributes? attrs = null;
            if (kitTint.HasValue)
            {
                Color c = kitTint.Value;
                var cm = new ColorMatrix(new float[][]
                {
                    [c.R / 255f, 0, 0, 0, 0],
                    [0, c.G / 255f, 0, 0, 0],
                    [0, 0, c.B / 255f, 0, 0],
                    [0, 0, 0, 1, 0],
                    [0, 0, 0, 0, 1],
                });
                attrs = new ImageAttributes();
                attrs.SetColorMatrix(cm);
            }
            else if (cxPo is not null && (cxPo.HasMul || cxPo.HasAdd))
            {
                float mr = cxPo.HasMul ? cxPo.MulR / 255f : 1f;
                float mg = cxPo.HasMul ? cxPo.MulG / 255f : 1f;
                float mb = cxPo.HasMul ? cxPo.MulB / 255f : 1f;
                float ma = cxPo.HasMul ? cxPo.MulA / 255f : 1f;
                float ar = cxPo.HasAdd ? cxPo.AddR / 255f : 0f;
                float ag = cxPo.HasAdd ? cxPo.AddG / 255f : 0f;
                float ab = cxPo.HasAdd ? cxPo.AddB / 255f : 0f;
                var cm = new ColorMatrix(new float[][]
                {
                    [mr, 0, 0, 0, 0],
                    [0, mg, 0, 0, 0],
                    [0, 0, mb, 0, 0],
                    [0, 0, 0, ma, 0],
                    [ar, ag, ab, 0, 1],
                });
                attrs = new ImageAttributes();
                attrs.SetColorMatrix(cm);
            }

            if (attrs is not null)
            {
                using (attrs)
                {
                    var destPts = new PointF[]
                    {
                        new(0f, 0f),
                        new(rw, 0f),
                        new(0f, rh),
                    };
                    g.DrawImage(tex, destPts, new RectangleF(rx, ry, rw, rh), GraphicsUnit.Pixel, attrs);
                }
            }
            else
            {
                g.DrawImage(tex, new RectangleF(0f, 0f, rw, rh), new RectangleF(rx, ry, rw, rh), GraphicsUnit.Pixel);
            }
        }
        finally
        {
            g.Restore(state);
        }
    }

    private static Dictionary<string, TxpSpriteRect> ParseTxpSpriteMap(byte[] buf, int txp)
    {
        var map = new Dictionary<string, TxpSpriteRect>(StringComparer.OrdinalIgnoreCase);
        int nSpr = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(txp + 0x24, 4));
        int sprTbl = txp + (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(txp + 0x28, 4));
        int namp = txp + (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(txp + 0x2c, 4));
        if (namp + 0x1c > buf.Length) return map;
        if (buf[namp] != 'N' || buf[namp + 1] != 'A' || buf[namp + 2] != 'M' || buf[namp + 3] != 'P') return map;

        int cnt = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(namp + 0x10, 4));
        int ent = txp + (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(namp + 0x18, 4));
        for (int i = 0; i < cnt; i++)
        {
            int r = ent + i * 12;
            if (r + 12 > buf.Length) break;
            int sIdx = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(r + 4, 4));
            int nOff = txp + (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(r + 8, 4));
            if (sIdx < 0 || sIdx >= nSpr || nOff < 0 || nOff >= buf.Length) continue;

            int z = Array.IndexOf(buf, (byte)0, nOff);
            if (z <= nOff) continue;
            string nm = System.Text.Encoding.ASCII.GetString(buf, nOff, z - nOff).Replace('-', '_');

            int sr = sprTbl + sIdx * 10;
            if (sr + 10 > buf.Length) continue;
            int ti = BinaryPrimitives.ReadUInt16BigEndian(buf.AsSpan(sr, 2));
            int u0 = BinaryPrimitives.ReadUInt16BigEndian(buf.AsSpan(sr + 2, 2));
            int v0 = BinaryPrimitives.ReadUInt16BigEndian(buf.AsSpan(sr + 4, 2));
            int u1 = BinaryPrimitives.ReadUInt16BigEndian(buf.AsSpan(sr + 6, 2));
            int v1 = BinaryPrimitives.ReadUInt16BigEndian(buf.AsSpan(sr + 8, 2));

            float x = Math.Min(u0, u1) * 0.5f;
            float y = Math.Min(v0, v1) * 0.5f;
            float w = Math.Abs(u1 - u0) * 0.5f;
            float h = Math.Abs(v1 - v0) * 0.5f;
            map[nm] = new TxpSpriteRect(ti, x, y, w, h, RightAnchored: u0 > u1);
        }
        return map;
    }

    private static ReadOnlySpan<byte> FindAfpClip(byte[] buf, string? requiredSymbol)
    {
        ReadOnlySpan<byte> magic = [0xc1, 0xd0, 0xb2, 0x0b];
        int pos = 0;
        while (pos < buf.Length - 0x40)
        {
            int hit = buf.AsSpan(pos).IndexOf(magic);
            if (hit < 0) break;
            pos += hit;
            int sz = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(pos + 4, 4));
            if (sz < 0x40 || pos + sz > buf.Length) { pos += 4; continue; }

            if (string.IsNullOrEmpty(requiredSymbol))
                return buf.AsSpan(pos, sz);

            int s2o = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(pos + 0x30, 4));
            int s2l = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(pos + 0x34, 4));
            if (s2o + s2l <= sz && s2l > 0)
            {
                int lim = Math.Min(96, s2l);
                byte[] dec = new byte[lim];
                for (int i = 0; i < lim; i++) dec[i] = (byte)((buf[pos + s2o + i] - (0x80 + i)) & 0xff);
                if (System.Text.Encoding.ASCII.GetString(dec).Contains(requiredSymbol, StringComparison.Ordinal))
                    return buf.AsSpan(pos, sz);
            }
            pos += sz;
        }
        return ReadOnlySpan<byte>.Empty;
    }

    private static Dictionary<int, string> ParseAfpExports(byte[] afp)
    {
        var map = new Dictionary<int, string>();
        int s2o = (int)BinaryPrimitives.ReadUInt32BigEndian(afp.AsSpan(0x30, 4));
        int s2l = (int)BinaryPrimitives.ReadUInt32BigEndian(afp.AsSpan(0x34, 4));
        if (s2o + s2l > afp.Length) return map;

        byte[] strDec = new byte[s2l];
        for (int i = 0; i < s2l; i++) strDec[i] = (byte)((afp[s2o + i] - (0x80 + i)) & 0xff);

        int expCnt = (int)BinaryPrimitives.ReadUInt32BigEndian(afp.AsSpan(0x40, 4));
        for (int i = 0; i < expCnt && 0x44 + i * 4 + 4 <= s2o; i++)
        {
            int cid = BinaryPrimitives.ReadUInt16BigEndian(afp.AsSpan(0x44 + i * 4, 2));
            int so = BinaryPrimitives.ReadUInt16BigEndian(afp.AsSpan(0x46 + i * 4, 2));
            if (so >= strDec.Length) continue;
            int z = Array.IndexOf(strDec, (byte)0, so);
            if (z <= so) continue;
            map[cid] = System.Text.Encoding.ASCII.GetString(strDec, so, z - so);
        }
        return map;
    }

    private static Dictionary<int, List<AfpPlaceObj>> ParseAfpDefineSprites(byte[] afp)
    {
        var result = new Dictionary<int, List<AfpPlaceObj>>();
        int s2o = (int)BinaryPrimitives.ReadUInt32BigEndian(afp.AsSpan(0x30, 4));
        int p = 0x31f0;
        while (p + 8 <= s2o)
        {
            ushort tag = BinaryPrimitives.ReadUInt16BigEndian(afp.AsSpan(p, 2));
            ushort len = BinaryPrimitives.ReadUInt16BigEndian(afp.AsSpan(p + 2, 2));
            if (tag == 0x1e40 && len >= 24 && p + 4 + len <= s2o)
            {
                int cid = BinaryPrimitives.ReadUInt16BigEndian(afp.AsSpan(p + 6, 2));
                var items = new List<AfpPlaceObj>();
                var seenDepths = new HashSet<int>();
                int start = p + 4, end = p + 4 + len;
                int ip = start + 24;
                while (ip + 12 <= end)
                {
                    if (afp[ip] == 0x1f && afp[ip + 1] == 0xc0)
                    {
                        int il = BinaryPrimitives.ReadUInt16BigEndian(afp.AsSpan(ip + 2, 2));
                        if (il >= 8 && il <= 96 && ip + 4 + il <= end)
                        {
                            var po = ParsePlaceObject(afp, ip);
                            if (po is not null && po.Cid >= 0 && seenDepths.Add(po.Depth))
                                items.Add(po);
                            ip += 4 + il;
                            continue;
                        }
                    }
                    ip += 2;
                }
                result[cid] = items;
                p += 4 + len;
                continue;
            }
            p += 2;
        }
        return result;
    }

    private static AfpPlaceObj? FindLastRootMainPlacement(byte[] afp)
    {
        int s2o = (int)BinaryPrimitives.ReadUInt32BigEndian(afp.AsSpan(0x30, 4));
        int start = Math.Max(0x5500, s2o - 0x400);
        for (int p = start; p + 16 <= s2o; p += 2)
        {
            if (afp[p] == 0x1f && afp[p + 1] == 0xc0)
            {
                var po = ParsePlaceObject(afp, p);
                if (po is not null && po.Cid == 0x28) return po;
            }
        }
        return null;
    }

    private static AfpPlaceObj? ParsePlaceObject(ReadOnlySpan<byte> buf, int off)
    {
        if (off + 12 > buf.Length || buf[off] != 0x1f || buf[off + 1] != 0xc0) return null;
        int len = BinaryPrimitives.ReadUInt16BigEndian(buf.Slice(off + 2, 2));
        if (len < 8 || off + 4 + len > buf.Length) return null;
        uint fl = BinaryPrimitives.ReadUInt32BigEndian(buf.Slice(off + 4, 4));
        int dep = BinaryPrimitives.ReadUInt16BigEndian(buf.Slice(off + 8, 2));
        int clip = BinaryPrimitives.ReadUInt16BigEndian(buf.Slice(off + 10, 2));

        int c = off + 12;
        int end = off + 4 + len;
        int cid = -1;
        float sx = 1f, sy = 1f, tx = 0f, ty = 0f;
        bool hasMul = false, hasAdd = false;
        byte mr = 255, mg = 255, mb = 255, ma = 255;
        byte ar = 0, ag = 0, ab = 0, aa = 0;

        if ((fl & 0x0002u) != 0 && c + 4 <= end) { cid = BinaryPrimitives.ReadUInt16BigEndian(buf.Slice(c, 2)); c += 4; }
        if ((fl & 0x0100u) != 0 && c + 8 <= end) { sx = BinaryPrimitives.ReadInt32BigEndian(buf.Slice(c, 4)) / 1024f; sy = BinaryPrimitives.ReadInt32BigEndian(buf.Slice(c + 4, 4)) / 1024f; c += 8; }
        if ((fl & 0x0200u) != 0 && c + 8 <= end) { c += 8; }
        if ((fl & 0x0400u) != 0 && c + 8 <= end) { tx = BinaryPrimitives.ReadInt32BigEndian(buf.Slice(c, 4)) / 20f; ty = BinaryPrimitives.ReadInt32BigEndian(buf.Slice(c + 4, 4)) / 20f; c += 8; }
        if ((fl & 0x2000u) != 0 && c + 4 <= end) { hasMul = true; mr = buf[c]; mg = buf[c + 1]; mb = buf[c + 2]; ma = buf[c + 3]; c += 4; }
        if ((fl & 0x4000u) != 0 && c + 4 <= end) { hasAdd = true; ar = buf[c]; ag = buf[c + 1]; ab = buf[c + 2]; aa = buf[c + 3]; }

        return new AfpPlaceObj(dep, clip, cid, sx, sy, tx, ty, hasMul, mr, mg, mb, ma, hasAdd, ar, ag, ab, aa);
    }

    private static GraphicsPath? BuildShape20ClipPath(byte[] buf, int txp, float originX, float originY)
    {
        try
        {
            int shpCnt = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(txp + 0x58, 4));
            int shpTbl = txp + (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(txp + 0x5c, 4));
            for (int i = 0; i < shpCnt; i++)
            {
                int rec = shpTbl + i * 12;
                int ssz = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(rec + 4, 4));
                int s = txp + (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(rec + 8, 4));
                if (s + 52 > buf.Length) continue;
                if (buf[s] != 'G' || buf[s + 1] != 'E' || buf[s + 2] != '2' || buf[s + 3] != 'D') continue;
                int vCnt = BinaryPrimitives.ReadUInt16BigEndian(buf.AsSpan(s + 20, 2));
                if (vCnt != 35) continue;

                int vOff = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(s + 32, 4));
                int cmdOff = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(s + 48, 4));
                int idxOff = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(s + cmdOff + 12, 4));

                var pts = new PointF[vCnt];
                for (int v = 0; v < vCnt; v++)
                {
                    float fx = BinaryPrimitives.ReadSingleBigEndian(buf.AsSpan(s + vOff + v * 8, 4));
                    float fy = BinaryPrimitives.ReadSingleBigEndian(buf.AsSpan(s + vOff + v * 8 + 4, 4));
                    pts[v] = new PointF(originX + fx, originY + fy);
                }

                var gp = new GraphicsPath(FillMode.Winding);
                int nIdx = (ssz - idxOff) / 2;
                for (int t = 0; t + 2 < nIdx; t += 3)
                {
                    int a = BinaryPrimitives.ReadUInt16BigEndian(buf.AsSpan(s + idxOff + t * 2, 2));
                    int b = BinaryPrimitives.ReadUInt16BigEndian(buf.AsSpan(s + idxOff + (t + 1) * 2, 2));
                    int c = BinaryPrimitives.ReadUInt16BigEndian(buf.AsSpan(s + idxOff + (t + 2) * 2, 2));
                    if (a < vCnt && b < vCnt && c < vCnt)
                        gp.AddPolygon([pts[a], pts[b], pts[c]]);
                }
                return gp;
            }
        }
        catch { }
        return null;
    }

    private static void DrawBottomPitchHudContext(Graphics g, string accentHex)
    {
        Color acc = ParseHex(accentHex, Color.FromArgb(255, 17, 232, 106));

        // Authentic PES 2017 bottom-center translucent tactical radar
        float radW = 196f, radH = 104f;
        float radX = (1280f - radW) * 0.5f, radY = 720f - radH - 20f;
        using (var brRad = new SolidBrush(Color.FromArgb(88, 9, 14, 12)))
            g.FillRectangle(brRad, radX, radY, radW, radH);
        using (var pRad = new Pen(Color.FromArgb(80, 255, 255, 255), 1.2f))
        {
            g.DrawRectangle(pRad, radX, radY, radW, radH);
            g.DrawLine(pRad, radX + radW * 0.5f, radY, radX + radW * 0.5f, radY + radH);
            g.DrawEllipse(pRad, radX + radW * 0.5f - 18, radY + radH * 0.5f - 18, 36, 36);
        }

        // Player name + stamina/power pill (bottom-left like real in-game HUD)
        float hudX = 48f, hudY = 720f - 58f;
        using (var brHud = new SolidBrush(Color.FromArgb(185, 12, 14, 18)))
            g.FillRectangle(brHud, hudX, hudY, 210f, 34f);
        using (var brStam = new SolidBrush(acc))
            g.FillRectangle(brStam, hudX + 10f, hudY + 24f, 152f, 4f);
        using (var fPl = new Font("Bahnschrift", 13.5f, FontStyle.Bold, GraphicsUnit.Pixel))
        using (var brW = new SolidBrush(Color.White))
            g.DrawString("K. MBAPPÉ", fPl, brW, hudX + 10f, hudY + 5f);
    }

    private static byte[] DecompressLzss0(byte[] src, int srcOff, int srcLen, int expectedSize)
    {
        byte[] output = new byte[expectedSize];
        byte[] ring = new byte[4096];
        int r = 0xFEE, ip = srcOff, ipEnd = srcOff + srcLen, op = 0, flags = 0, bits = 0;
        while (op < expectedSize && ip < ipEnd)
        {
            if (bits == 0) { flags = src[ip++]; bits = 8; }
            if ((flags & 1) != 0)
            {
                byte b = src[ip++];
                output[op++] = b;
                ring[r] = b; r = (r + 1) & 0xFFF;
            }
            else
            {
                if (ip + 1 >= ipEnd) break;
                int b1 = src[ip++];
                int b2 = src[ip++];
                int pos = b1 | ((b2 & 0xF0) << 4);
                int len = (b2 & 0x0F) + 3;
                for (int k = 0; k < len && op < expectedSize; k++)
                {
                    byte b = ring[(pos + k) & 0xFFF];
                    output[op++] = b;
                    ring[r] = b; r = (r + 1) & 0xFFF;
                }
            }
            flags >>= 1;
            bits--;
        }
        return output;
    }

    private static Graphics CreateHqGraphics(Bitmap bmp)
    {
        var g = Graphics.FromImage(bmp);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
        return g;
    }

    private static void DrawImageFit(Graphics g, string path, float x, float y, float w, float h)
    {
        try
        {
            byte[] bytes = File.ReadAllBytes(path);
            using var ms = new MemoryStream(bytes);
            using var img = Image.FromStream(ms);
            float scale = Math.Min(w / img.Width, h / img.Height);
            float dw = img.Width * scale, dh = img.Height * scale;
            g.DrawImage(img, x + (w - dw) * 0.5f, y + (h - dh) * 0.5f, dw, dh);
        }
        catch { }
    }

    private static Color ParseHex(string? hex, Color fallback)
    {
        try
        {
            if (string.IsNullOrWhiteSpace(hex)) return fallback;
            string s = hex.Trim().TrimStart('#');
            if (s.Length == 6)
                return Color.FromArgb(255, Convert.ToInt32(s[..2], 16), Convert.ToInt32(s[2..4], 16), Convert.ToInt32(s[4..6], 16));
        }
        catch { }
        return fallback;
    }
}
