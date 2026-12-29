using System.Buffers.Binary;
using System.Text;
using System.Text.RegularExpressions;
using FootballClubStudio.Core.Models;

namespace FootballClubStudio.Core.Binary;

/// <summary>
/// 100% Native C# PES 2017 `all.str` Parser, Bit-Exact Serializer & Rebrander.
/// Patches both UK (`eng/string/all.str`) & US (`use/string/all.str`) language packs with bit-exact vanilla round-trip verification.
/// </summary>
public static partial class AllStrPatcher
{
    private static readonly HashSet<string> TitleMacros = ["ri", "rg", "re", "rh"];

    private sealed class StrRecord
    {
        public uint Id { get; set; }
        public byte[] RawBytes { get; set; } = [];
    }

    private sealed class SubFile
    {
        public string Name { get; set; } = string.Empty;
        public uint NameOff { get; set; }
        public uint Tid { get; set; }
        public List<StrRecord> Records { get; set; } = [];
    }

    private sealed class AllStrContainer
    {
        public uint Count { get; set; }
        public uint TableOff { get; set; }
        public uint FirstOff { get; set; }
        public uint NameRegionStart { get; set; }
        public byte[] NameRegion { get; set; } = [];
        public List<SubFile> Subs { get; set; } = [];
    }

    [GeneratedRegex(@"\bbasics of PES gameplay\b", RegexOptions.CultureInvariant)]
    private static partial Regex BasicsOfPesRegex();

    private static (uint Tid, List<StrRecord> Records) ParseSubFile(ReadOnlySpan<byte> sub)
    {
        uint n = BinaryPrimitives.ReadUInt32LittleEndian(sub.Slice(0, 4));
        uint tid = BinaryPrimitives.ReadUInt32LittleEndian(sub.Slice(4, 4));
        var list = new List<StrRecord>((int)n);
        for (int i = 0; i < n; i++)
        {
            int k = 8 + i * 12;
            uint id = BinaryPrimitives.ReadUInt32LittleEndian(sub.Slice(k, 4));
            ushort bl = BinaryPrimitives.ReadUInt16LittleEndian(sub.Slice(k + 4, 2));
            uint so = BinaryPrimitives.ReadUInt32LittleEndian(sub.Slice(k + 8, 4));
            int len = Math.Max(0, bl - 1);
            list.Add(new StrRecord { Id = id, RawBytes = sub.Slice((int)so, len).ToArray() });
        }
        return (tid, list);
    }

    private static byte[] PackSubFile(SubFile sub)
    {
        int n = sub.Records.Count;
        int headerSize = 8 + n * 12;
        int totalSize = headerSize;
        foreach (var r in sub.Records) totalSize += r.RawBytes.Length + 1;

        byte[] outBuf = new byte[totalSize];
        BinaryPrimitives.WriteUInt32LittleEndian(outBuf.AsSpan(0, 4), (uint)n);
        BinaryPrimitives.WriteUInt32LittleEndian(outBuf.AsSpan(4, 4), sub.Tid);
        int cur = headerSize;

        for (int i = 0; i < n; i++)
        {
            var r = sub.Records[i];
            ushort bl = (ushort)(r.RawBytes.Length + 1);
            string utf8Txt = Encoding.UTF8.GetString(r.RawBytes);
            int codePoints = 0;
            foreach (var _ in utf8Txt.EnumerateRunes()) codePoints++;

            int k = 8 + i * 12;
            BinaryPrimitives.WriteUInt32LittleEndian(outBuf.AsSpan(k, 4), r.Id);
            BinaryPrimitives.WriteUInt16LittleEndian(outBuf.AsSpan(k + 4, 2), bl);
            BinaryPrimitives.WriteUInt16LittleEndian(outBuf.AsSpan(k + 6, 2), (ushort)codePoints);
            BinaryPrimitives.WriteUInt32LittleEndian(outBuf.AsSpan(k + 8, 4), (uint)cur);

            Buffer.BlockCopy(r.RawBytes, 0, outBuf, cur, r.RawBytes.Length);
            outBuf[cur + r.RawBytes.Length] = 0;
            cur += bl;
        }
        return outBuf;
    }

    private static AllStrContainer ParseContainer(byte[] buf)
    {
        uint cnt = BinaryPrimitives.ReadUInt32LittleEndian(buf.AsSpan(0, 4));
        uint tblOff = BinaryPrimitives.ReadUInt32LittleEndian(buf.AsSpan(4, 4));
        uint firstOff = BinaryPrimitives.ReadUInt32LittleEndian(buf.AsSpan((int)tblOff, 4));
        uint nameRegionStart = tblOff + cnt * 12;
        byte[] nameRegion = buf.AsSpan((int)nameRegionStart, (int)(firstOff - nameRegionStart)).ToArray();

        var subs = new List<SubFile>((int)cnt);
        for (int i = 0; i < cnt; i++)
        {
            int o = (int)tblOff + i * 12;
            uint off = BinaryPrimitives.ReadUInt32LittleEndian(buf.AsSpan(o, 4));
            uint sz = BinaryPrimitives.ReadUInt32LittleEndian(buf.AsSpan(o + 4, 4));
            uint nameOff = BinaryPrimitives.ReadUInt32LittleEndian(buf.AsSpan(o + 8, 4));
            int e = (int)nameOff;
            while (e < buf.Length && buf[e] != 0) e++;
            string name = Encoding.ASCII.GetString(buf, (int)nameOff, e - (int)nameOff);
            var (tid, recs) = ParseSubFile(buf.AsSpan((int)off, (int)sz));
            subs.Add(new SubFile { Name = name, NameOff = nameOff, Tid = tid, Records = recs });
        }

        return new AllStrContainer
        {
            Count = cnt,
            TableOff = tblOff,
            FirstOff = firstOff,
            NameRegionStart = nameRegionStart,
            NameRegion = nameRegion,
            Subs = subs
        };
    }

    private static byte[] PackContainer(AllStrContainer c)
    {
        static uint Align16(uint v) => (v + 15u) & ~15u;
        var subBufs = new byte[c.Subs.Count][];
        var offs = new uint[c.Subs.Count];
        uint cur = c.FirstOff;

        for (int i = 0; i < c.Subs.Count; i++)
        {
            subBufs[i] = PackSubFile(c.Subs[i]);
            offs[i] = cur;
            cur = Align16(cur + (uint)subBufs[i].Length);
        }

        byte[] outBuf = new byte[cur];
        BinaryPrimitives.WriteUInt32LittleEndian(outBuf.AsSpan(0, 4), c.Count);
        BinaryPrimitives.WriteUInt32LittleEndian(outBuf.AsSpan(4, 4), c.TableOff);
        Buffer.BlockCopy(c.NameRegion, 0, outBuf, (int)c.NameRegionStart, c.NameRegion.Length);

        for (int i = 0; i < c.Subs.Count; i++)
        {
            int o = (int)c.TableOff + i * 12;
            BinaryPrimitives.WriteUInt32LittleEndian(outBuf.AsSpan(o, 4), offs[i]);
            BinaryPrimitives.WriteUInt32LittleEndian(outBuf.AsSpan(o + 4, 4), (uint)subBufs[i].Length);
            BinaryPrimitives.WriteUInt32LittleEndian(outBuf.AsSpan(o + 8, 4), c.Subs[i].NameOff);
            Buffer.BlockCopy(subBufs[i], 0, outBuf, (int)offs[i], subBufs[i].Length);
        }
        return outBuf;
    }

    private static (byte[] Result, int Hits) ReplaceTitleMacros(byte[] src, byte[] replacementUtf8)
    {
        using var ms = new MemoryStream(src.Length + 32);
        int start = 0, hits = 0;
        for (int i = 0; i < src.Length; i++)
        {
            if (src[i] == 0x11 && i + 2 < src.Length)
            {
                string code = new([(char)src[i + 1], (char)src[i + 2]]);
                if (TitleMacros.Contains(code))
                {
                    if (i > start) ms.Write(src, start, i - start);
                    ms.Write(replacementUtf8, 0, replacementUtf8.Length);
                    i += 2;
                    start = i + 1;
                    hits++;
                }
                else
                {
                    i += 2;
                }
            }
        }
        if (hits == 0) return (src, 0);
        if (start < src.Length) ms.Write(src, start, src.Length - start);
        return (ms.ToArray(), hits);
    }

    public static void PatchBothEnglishPacks(
        string modRoot,
        string gameDataDir,
        BrandConfig brand,
        Action<string>? log = null)
    {
        string gameName = string.IsNullOrWhiteSpace(brand.GameName) ? "Football Club" : brand.GameName.Trim();
        string gameNameUpper = string.IsNullOrWhiteSpace(brand.GameNameUpper) ? gameName.ToUpperInvariant() : brand.GameNameUpper.Trim();
        string copyright = string.IsNullOrWhiteSpace(brand.TitleCopyright) ? "© TheHasCraft" : brand.TitleCopyright.Trim();
        if (copyright.Contains('%'))
            throw new ArgumentException("Title copyright text must not contain '%' format specifiers.");

        byte[] gameNameBytes = Encoding.UTF8.GetBytes(gameName);
        var literalOverrides = new Dictionary<string, string>(StringComparer.Ordinal)
        {
            ["Title1C#1"]    = copyright,
            ["Lcx1C#239"]    = $"{gameNameUpper} OPEN",
            ["Lcx1C#240"]    = "FC NATIONAL OPEN",
            ["Lcx1C#241"]    = $"{gameNameUpper} CHAMPIONSHIP",
            ["TermpesC#181"] = gameNameUpper
        };

        (string Lang, string CpkName)[] targets =
        [
            ("eng", "dt20_eng_win.cpk"),
            ("use", "dt20_use_win.cpk")
        ];

        int patchedLangs = 0;
        foreach (var (lang, cpkName) in targets)
        {
            string inner = $"{lang}/string/all.str";
            string bkpPath = Path.Combine(modRoot, "workspace", "vanilla_backup", lang, "string", "all.str");
            string outPath = Path.Combine(modRoot, "workspace", "staging", lang, "string", "all.str");

            if (!File.Exists(bkpPath))
            {
                string cpkPath = Path.Combine(gameDataDir, cpkName);
                if (!File.Exists(cpkPath))
                {
                    log?.Invoke($"[C# Native STR] Skipped {inner} ({cpkName} not present on this installation).");
                    continue;
                }
                byte[] extracted = CpkArchive.ExtractFile(cpkPath, inner);
                Directory.CreateDirectory(Path.GetDirectoryName(bkpPath)!);
                File.WriteAllBytes(bkpPath, extracted);
            }

            byte[] vanPacked = File.ReadAllBytes(bkpPath);
            var (isWesys, prefix, vanRaw) = WesysCodec.Decompress(vanPacked);
            if (!isWesys) throw new InvalidDataException($"{inner} is not WESYS compressed.");

            // Step A: Bit-exact vanilla round-trip self-test BEFORE patching
            var container = ParseContainer(vanRaw);
            byte[] rt = PackContainer(container);
            if (!rt.AsSpan().SequenceEqual(vanRaw))
                throw new InvalidDataException($"Vanilla all.str round-trip mismatch for {inner}!");

            // Step B: Patch macros & literals
            int macroHits = 0, literalHits = 0;
            bool patchedCopyright = false;

            foreach (var sub in container.Subs)
            {
                foreach (var rec in sub.Records)
                {
                    string key = $"{sub.Name}#{rec.Id}";
                    if (literalOverrides.TryGetValue(key, out string? replacement))
                    {
                        rec.RawBytes = Encoding.UTF8.GetBytes(replacement);
                        literalHits++;
                        if (key == "Title1C#1") patchedCopyright = true;
                        continue;
                    }
                    if (key == "Helpbody1C#117")
                    {
                        string cur = Encoding.UTF8.GetString(rec.RawBytes);
                        string next = BasicsOfPesRegex().Replace(cur, $"basics of {gameName} gameplay");
                        if (!string.Equals(cur, next, StringComparison.Ordinal))
                        {
                            rec.RawBytes = Encoding.UTF8.GetBytes(next);
                            literalHits++;
                        }
                    }
                    var (nextBytes, hits) = ReplaceTitleMacros(rec.RawBytes, gameNameBytes);
                    if (hits > 0)
                    {
                        rec.RawBytes = nextBytes;
                        macroHits += hits;
                    }
                }
            }

            if (!patchedCopyright)
                throw new InvalidDataException($"Title1C#1 not found in {inner}.");
            if (macroHits < 40)
                throw new InvalidDataException($"Expected >= 40 title macros in {inner}, patched {macroHits}.");

            byte[] modRaw = PackContainer(container);
            byte[] outPacked = WesysCodec.Compress(modRaw, prefix);
            Directory.CreateDirectory(Path.GetDirectoryName(outPath)!);
            File.WriteAllBytes(outPath, outPacked);

            log?.Invoke($"[C# Native STR] {inner}: {macroHits} macros -> \"{gameName}\", {literalHits} literals incl. Title1C#1 -> \"{copyright}\" ({outPacked.Length:N0}B WESYS)");
            patchedLangs++;
        }

        if (patchedLangs == 0)
            throw new FileNotFoundException($"No supported English PES 2017 language CPK (dt20_eng_win.cpk or dt20_use_win.cpk) found in: {gameDataDir}");
    }
}
