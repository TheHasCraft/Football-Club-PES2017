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

        File.WriteAllBytes(dpPath, outBuf);

        if (syncBarisGeneratorXml)
        {
            TrySyncBarisSettingsXml(gameInstallDir, entries);
        }

        return ComputeHealth(entries, true, dlcCode);
    }

    private static void TrySyncBarisSettingsXml(string gameInstallDir, IReadOnlyList<DpFileListEntry> entries)
    {
        try
        {
            string xmlPath = Path.Combine(gameInstallDir, "DpFileList", "DpFileListGeneratorData", "Settings.xml");
            if (!File.Exists(xmlPath)) return;

            var doc = XDocument.Load(xmlPath);
            var root = doc.Root;
            if (root is null) return;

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
