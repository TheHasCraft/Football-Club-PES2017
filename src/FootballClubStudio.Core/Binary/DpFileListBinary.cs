using System.Buffers.Binary;
using System.Text;
using System.Xml.Linq;
using FootballClubStudio.Core.Models;

namespace FootballClubStudio.Core.Binary;

/// <summary>
/// 100% Native C# PES 2017 `DpFileList.bin` Reader, Writer & Patch Conflict Guard.
/// Format: N x 48-byte records -> [u32le dlcCode][u32le countdown N..1][8 zeros][32B ASCII null-padded filename].
/// Bottom entry (countdown = 1) has HIGHEST override priority in PES 2017.
/// </summary>
public static class DpFileListBinary
{
    public static (uint DlcCode, List<DpFileListEntry> Entries, DpFileListHealth Health) ReadFromDownloadFolder(string downloadDir)
    {
        string dpPath = Path.Combine(downloadDir, "DpFileList.bin");
        var enabledOrder = new List<string>();
        uint dlcCode = 0;
        bool hasDp = File.Exists(dpPath);

        if (hasDp)
        {
            byte[] data = File.ReadAllBytes(dpPath);
            for (int off = 0; off + 48 <= data.Length; off += 48)
            {
                if (off == 0) dlcCode = BinaryPrimitives.ReadUInt32LittleEndian(data.AsSpan(off, 4));
                string name = Encoding.Latin1.GetString(data, off + 16, 32).Split('\0')[0].Trim();
                if (!string.IsNullOrEmpty(name))
                    enabledOrder.Add(name);
            }
        }

        // Discover all .cpk files on disk inside download\
        var diskMap = new Dictionary<string, long>(StringComparer.OrdinalIgnoreCase);
        if (Directory.Exists(downloadDir))
        {
            foreach (string file in Directory.GetFiles(downloadDir, "*.cpk", SearchOption.TopDirectoryOnly))
            {
                var fi = new FileInfo(file);
                diskMap[fi.Name] = fi.Length;
            }
        }

        var entries = new List<DpFileListEntry>();
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        foreach (string name in enabledOrder)
        {
            if (!seen.Add(name)) continue;
            bool exists = diskMap.TryGetValue(name, out long sz);
            entries.Add(new DpFileListEntry
            {
                FileName = name,
                IsEnabled = true,
                ExistsOnDisk = exists,
                FileSizeBytes = exists ? sz : 0
            });
        }

        foreach (var kvp in diskMap.OrderBy(k => k.Key, StringComparer.OrdinalIgnoreCase))
        {
            if (!seen.Add(kvp.Key)) continue;
            entries.Add(new DpFileListEntry
            {
                FileName = kvp.Key,
                IsEnabled = false,
                ExistsOnDisk = true,
                FileSizeBytes = kvp.Value
            });
        }

        var health = ComputeHealth(entries, hasDp, dlcCode);
        return (dlcCode, entries, health);
    }

    public static DpFileListHealth ComputeHealth(IReadOnlyList<DpFileListEntry> entries, bool hasDp, uint dlcCode)
    {
        var active = entries.Where(e => e.IsEnabled).ToList();
        int ourIdx = active.FindIndex(e => e.IsOurMod);
        return new DpFileListHealth
        {
            HasDpFileList = hasDp,
            TotalActiveCpks = active.Count,
            IsOurModRegistered = ourIdx >= 0,
            OurModPosition = ourIdx >= 0 ? ourIdx + 1 : 0,
            IsOurModAtBottom = ourIdx >= 0 && ourIdx == active.Count - 1,
            DetectedT99Patch = entries.Any(e => e.IsT99Patch),
            DlcCode = dlcCode
        };
    }

    public static DpFileListHealth WriteToDownloadFolder(
        string gameInstallDir,
        IReadOnlyList<DpFileListEntry> entries,
        uint dlcCode = 0,
        bool syncBarisGeneratorXml = true)
    {
        string downloadDir = Path.Combine(gameInstallDir, "download");
        Directory.CreateDirectory(downloadDir);
        string dpPath = Path.Combine(downloadDir, "DpFileList.bin");

        var active = entries.Where(e => e.IsEnabled).ToList();
        byte[] outBuf = new byte[active.Count * 48];
        for (int i = 0; i < active.Count; i++)
        {
            int off = i * 48;
            BinaryPrimitives.WriteUInt32LittleEndian(outBuf.AsSpan(off, 4), dlcCode);
            BinaryPrimitives.WriteUInt32LittleEndian(outBuf.AsSpan(off + 4, 4), (uint)(active.Count - i));
            byte[] nameBytes = Encoding.Latin1.GetBytes(active[i].FileName);
            int copyLen = Math.Min(31, nameBytes.Length);
            Buffer.BlockCopy(nameBytes, 0, outBuf, off + 16, copyLen);
        }

        // Keep an automatic backup before overwriting existing DpFileList.bin
        string bkpPath = dpPath + ".Backup";
        if (File.Exists(dpPath) && !File.Exists(bkpPath))
        {
            try { File.Copy(dpPath, bkpPath, overwrite: false); } catch { }
        }

        File.WriteAllBytes(dpPath, outBuf);

        if (syncBarisGeneratorXml)
        {
            TrySyncBarisSettingsXml(gameInstallDir, entries, dlcCode);
        }

        return ComputeHealth(entries, true, dlcCode);
    }

    public static bool IsValidCpkHeader(string filePath)
    {
        try
        {
            using var fs = File.OpenRead(filePath);
            Span<byte> hdr = stackalloc byte[4];
            return fs.Read(hdr) == 4 && hdr[0] == 'C' && hdr[1] == 'P' && hdr[2] == 'K' && hdr[3] == ' ';
        }
        catch { return false; }
    }

    public static async Task<string> ImportCpkAsync(
        string sourceCpkPath,
        string downloadDir,
        bool moveInsteadOfCopy,
        IProgress<int>? progress = null,
        CancellationToken ct = default)
    {
        if (!File.Exists(sourceCpkPath))
            throw new FileNotFoundException($"CPK file not found: {sourceCpkPath}");
        if (!IsValidCpkHeader(sourceCpkPath))
            throw new InvalidDataException($"'{Path.GetFileName(sourceCpkPath)}' is not a valid CRI CPK archive (missing 'CPK ' header).");

        Directory.CreateDirectory(downloadDir);
        string fileName = Path.GetFileName(sourceCpkPath);
        if (Encoding.Latin1.GetByteCount(fileName) > 31)
        {
            // PES 2017 DpFileList.bin fixed 32-byte field (max 31 ASCII chars + null terminator!)
            string stem = Path.GetFileNameWithoutExtension(fileName);
            if (stem.Length > 27) stem = stem[..27].TrimEnd();
            fileName = stem + ".cpk";
        }
        string destPath = Path.Combine(downloadDir, fileName);

        if (Path.GetFullPath(sourceCpkPath).Equals(Path.GetFullPath(destPath), StringComparison.OrdinalIgnoreCase))
        {
            progress?.Report(100);
            return fileName;
        }

        bool sameRoot = string.Equals(Path.GetPathRoot(sourceCpkPath), Path.GetPathRoot(destPath), StringComparison.OrdinalIgnoreCase);
        if (moveInsteadOfCopy && sameRoot)
        {
            File.Move(sourceCpkPath, destPath, overwrite: true);
            progress?.Report(100);
            return fileName;
        }

        const int bufSize = 4 * 1024 * 1024; // 4 MB async buffer for fast 3-6 GB stadium/kit CPK transfers!
        long total = new FileInfo(sourceCpkPath).Length;
        long copied = 0;
        byte[] buffer = new byte[bufSize];

        await using (var src = new FileStream(sourceCpkPath, FileMode.Open, FileAccess.Read, FileShare.Read, bufSize, useAsync: true))
        await using (var dst = new FileStream(destPath, FileMode.Create, FileAccess.Write, FileShare.None, bufSize, useAsync: true))
        {
            int read;
            int lastPct = -1;
            while ((read = await src.ReadAsync(buffer.AsMemory(0, buffer.Length), ct)) > 0)
            {
                await dst.WriteAsync(buffer.AsMemory(0, read), ct);
                copied += read;
                int pct = total > 0 ? (int)Math.Clamp(copied * 100L / total, 0, 100) : 100;
                if (pct != lastPct) { lastPct = pct; progress?.Report(pct); }
            }
        }

        if (moveInsteadOfCopy)
        {
            try { File.Delete(sourceCpkPath); } catch { }
        }
        progress?.Report(100);
        return fileName;
    }

    public static bool DeleteCpkFromDownload(string downloadDir, string fileName)
    {
        if (string.IsNullOrWhiteSpace(fileName) || fileName.Equals("FootballClub_UI_Mod.cpk", StringComparison.OrdinalIgnoreCase))
            return false;
        string path = Path.Combine(downloadDir, fileName);
        if (!File.Exists(path)) return false;
        File.Delete(path);
        return true;
    }

    private static void TrySyncBarisSettingsXml(string gameInstallDir, IReadOnlyList<DpFileListEntry> entries, uint dlcCode)
    {
        try
        {
            string xmlPath = Path.Combine(gameInstallDir, "DpFileList", "DpFileListGeneratorData", "Settings.xml");
            if (!File.Exists(xmlPath)) return;

            var doc = XDocument.Load(xmlPath);
            var root = doc.Root;
            if (root is null) return;

            // Sync DLC code row
            var dlcNode = root.Elements("My.Settings")
                .FirstOrDefault(el => el.Element("DLC") is { Value.Length: > 0 });
            if (dlcNode?.Element("DLC") is { } dlcEl)
                dlcEl.Value = dlcCode.ToString();

            // Remove old CPK selection rows (<My.Settings> containing non-empty <Name> and <IsChecked>)
            var cpkNodes = root.Elements("My.Settings")
                .Where(el => el.Element("Name") is { Value.Length: > 0 } && el.Element("IsChecked") is not null)
                .ToList();
            foreach (var node in cpkNodes) node.Remove();

            foreach (var e in entries)
            {
                root.Add(new XElement("My.Settings",
                    new XElement("Name", e.FileName),
                    new XElement("IsChecked", e.IsEnabled ? "True" : "False")));
            }
            doc.Save(xmlPath);
        }
        catch
        {
            // Non-fatal: Baris DpFileList Generator XML sync is best-effort
        }
    }
}
