using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text;

namespace FootballClubStudio.Core.Binary;

/// <summary>
/// 100% Native C# CRI CPK Version 7 Reader, Packer & SHA-256 Verifier
/// Produces bit-compatible Konami PES 2017 CPK archives (CPK + TOC, 2048B aligned, XOR @UTF, Sorted=1).
/// </summary>
public static class CpkArchive
{
    public sealed record TocEntry(string DirName, string FileName, uint FileSize, uint ExtractSize, ulong FileOffset, uint Id)
    {
        public string RelativePath => string.IsNullOrEmpty(DirName) ? FileName : $"{DirName}/{FileName}";
    }

    public sealed record PackSummary(int FileCount, long TotalBytes, Dictionary<string, int> ExtensionCounts);

    private static byte[] XorUtf(ReadOnlySpan<byte> src)
    {
        byte[] dst = src.ToArray();
        int m = 0x655f;
        const int t = 0x4115;
        for (int i = 0; i < dst.Length; i++)
        {
            dst[i] ^= (byte)(m & 0xff);
            m = (m * t) & 0xffff;
        }
        return dst;
    }

    private static byte[] DecryptUtfIfNeeded(byte[] raw)
    {
        if (raw.Length >= 4 && raw[0] == (byte)'@' && raw[1] == (byte)'U' && raw[2] == (byte)'T' && raw[3] == (byte)'F')
            return raw;
        byte[] dec = XorUtf(raw);
        if (dec.Length < 4 || dec[0] != (byte)'@' || dec[1] != (byte)'U' || dec[2] != (byte)'T' || dec[3] != (byte)'F')
            throw new InvalidDataException("Invalid CRI @UTF table header.");
        return dec;
    }

    private static string ReadCString(byte[] buf, int offset)
    {
        int end = offset;
        while (end < buf.Length && buf[end] != 0) end++;
        return Encoding.UTF8.GetString(buf, offset, end - offset);
    }

    private static int TypeSize(int type) => type switch
    {
        0 or 1 => 1,
        2 or 3 => 2,
        4 or 5 or 8 or 10 => 4,
        6 or 7 or 9 or 11 => 8,
        _ => throw new NotSupportedException($"Unsupported @UTF column type {type}")
    };

    private static (object? Value, int Size) ReadValue(byte[] buf, int pos, int type, int strOff, int dataOff)
    {
        return type switch
        {
            0 => (buf[pos], 1),
            1 => ((sbyte)buf[pos], 1),
            2 => (BinaryPrimitives.ReadUInt16BigEndian(buf.AsSpan(pos, 2)), 2),
            3 => (BinaryPrimitives.ReadInt16BigEndian(buf.AsSpan(pos, 2)), 2),
            4 => (BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(pos, 4)), 4),
            5 => (BinaryPrimitives.ReadInt32BigEndian(buf.AsSpan(pos, 4)), 4),
            6 => (BinaryPrimitives.ReadUInt64BigEndian(buf.AsSpan(pos, 8)), 8),
            7 => (BinaryPrimitives.ReadInt64BigEndian(buf.AsSpan(pos, 8)), 8),
            8 => (BinaryPrimitives.ReadSingleBigEndian(buf.AsSpan(pos, 4)), 4),
            9 => (BinaryPrimitives.ReadDoubleBigEndian(buf.AsSpan(pos, 8)), 8),
            10 => (ReadCString(buf, strOff + (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(pos, 4))), 4),
            11 => (buf.AsSpan(dataOff + (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(pos, 4)),
                              (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(pos + 4, 4))).ToArray(), 8),
            _ => throw new NotSupportedException($"Unsupported @UTF type {type}")
        };
    }

    private static List<Dictionary<string, object?>> ParseUtfTable(byte[] rawBlockBody)
    {
        byte[] buf = DecryptUtfIfNeeded(rawBlockBody);
        int rowsOffset = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(8, 4)) + 8;
        int strOffset  = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(12, 4)) + 8;
        int dataOffset = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(16, 4)) + 8;
        int numCols    = BinaryPrimitives.ReadUInt16BigEndian(buf.AsSpan(24, 2));
        int rowLength  = BinaryPrimitives.ReadUInt16BigEndian(buf.AsSpan(26, 2));
        int numRows    = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(28, 4));

        var cols = new List<(string Name, int Storage, int Type, object? Constant)>(numCols);
        int pos = 32;
        for (int i = 0; i < numCols; i++)
        {
            byte flags = buf[pos++];
            int nameOff = (int)BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(pos, 4));
            pos += 4;
            int storage = flags & 0xf0;
            int type = flags & 0x0f;
            string name = ReadCString(buf, strOffset + nameOff);
            object? constant = null;
            if (storage == 0x30)
            {
                var (val, sz) = ReadValue(buf, pos, type, strOffset, dataOffset);
                constant = val;
                pos += sz;
            }
            cols.Add((name, storage, type, constant));
        }

        var rows = new List<Dictionary<string, object?>>(numRows);
        for (int r = 0; r < numRows; r++)
        {
            int rpos = rowsOffset + r * rowLength;
            var row = new Dictionary<string, object?>(numCols);
            foreach (var col in cols)
            {
                if (col.Storage == 0x10)
                    row[col.Name] = null;
                else if (col.Storage == 0x30)
                    row[col.Name] = col.Constant;
                else if (col.Storage == 0x50)
                {
                    var (val, sz) = ReadValue(buf, rpos, col.Type, strOffset, dataOffset);
                    row[col.Name] = val;
                    rpos += sz;
                }
            }
            rows.Add(row);
        }
        return rows;
    }

    private static List<Dictionary<string, object?>> ReadCriTable(FileStream fs, long offset)
    {
        fs.Seek(offset, SeekOrigin.Begin);
        Span<byte> hdr = stackalloc byte[16];
        fs.ReadExactly(hdr);
        uint size = BinaryPrimitives.ReadUInt32LittleEndian(hdr.Slice(8, 4));
        byte[] body = new byte[size];
        fs.ReadExactly(body);
        return ParseUtfTable(body);
    }

    public static (ulong BaseOffset, List<TocEntry> Entries) ReadToc(string cpkPath)
    {
        using var fs = new FileStream(cpkPath, FileMode.Open, FileAccess.Read, FileShare.Read);
        var info = ReadCriTable(fs, 0)[0];
        ulong tocOffset = Convert.ToUInt64(info["TocOffset"]!);
        ulong contentOffset = Convert.ToUInt64(info["ContentOffset"]!);
        ulong baseOffset = Math.Min(tocOffset, contentOffset);
        var tocRows = ReadCriTable(fs, (long)tocOffset);
        var entries = new List<TocEntry>(tocRows.Count);
        foreach (var r in tocRows)
        {
            entries.Add(new TocEntry(
                Convert.ToString(r["DirName"]) ?? string.Empty,
                Convert.ToString(r["FileName"]) ?? string.Empty,
                Convert.ToUInt32(r["FileSize"]!),
                Convert.ToUInt32(r["ExtractSize"]!),
                Convert.ToUInt64(r["FileOffset"]!),
                Convert.ToUInt32(r["ID"] ?? 0u)
            ));
        }
        return (baseOffset, entries);
    }

    public static byte[] ExtractFile(string cpkPath, string relativePath)
    {
        string want = relativePath.Replace('\\', '/').TrimStart('/');
        using var fs = new FileStream(cpkPath, FileMode.Open, FileAccess.Read, FileShare.Read);
        var info = ReadCriTable(fs, 0)[0];
        ulong tocOffset = Convert.ToUInt64(info["TocOffset"]!);
        ulong contentOffset = Convert.ToUInt64(info["ContentOffset"]!);
        ulong baseOffset = Math.Min(tocOffset, contentOffset);
        var tocRows = ReadCriTable(fs, (long)tocOffset);

        foreach (var r in tocRows)
        {
            string dir = Convert.ToString(r["DirName"]) ?? string.Empty;
            string fn = Convert.ToString(r["FileName"]) ?? string.Empty;
            string rel = string.IsNullOrEmpty(dir) ? fn : $"{dir}/{fn}";
            if (rel.Equals(want, StringComparison.OrdinalIgnoreCase))
            {
                uint size = Convert.ToUInt32(r["FileSize"]!);
                ulong fileOff = Convert.ToUInt64(r["FileOffset"]!);
                byte[] buf = new byte[size];
                fs.Seek((long)(baseOffset + fileOff), SeekOrigin.Begin);
                fs.ReadExactly(buf);
                return buf;
            }
        }
        throw new FileNotFoundException($"Entry '{relativePath}' not found inside {Path.GetFileName(cpkPath)}.");
    }

    private sealed record UtfCol(string Name, byte Storage, byte Type, object? Constant = null);

    private static int WriteUtfVal(byte[] buf, int pos, byte type, object val)
    {
        switch (type)
        {
            case 0: buf[pos] = Convert.ToByte(val); return 1;
            case 1: buf[pos] = unchecked((byte)Convert.ToSByte(val)); return 1;
            case 2: BinaryPrimitives.WriteUInt16BigEndian(buf.AsSpan(pos, 2), Convert.ToUInt16(val)); return 2;
            case 3: BinaryPrimitives.WriteInt16BigEndian(buf.AsSpan(pos, 2), Convert.ToInt16(val)); return 2;
            case 4:
            case 10: BinaryPrimitives.WriteUInt32BigEndian(buf.AsSpan(pos, 4), Convert.ToUInt32(val)); return 4;
            case 5: BinaryPrimitives.WriteInt32BigEndian(buf.AsSpan(pos, 4), Convert.ToInt32(val)); return 4;
            case 6: BinaryPrimitives.WriteUInt64BigEndian(buf.AsSpan(pos, 8), Convert.ToUInt64(val)); return 8;
            case 7: BinaryPrimitives.WriteInt64BigEndian(buf.AsSpan(pos, 8), Convert.ToInt64(val)); return 8;
            default: throw new NotSupportedException($"Unsupported write @UTF type {type}");
        }
    }

    private static byte[] BuildUtfTable(string tableName, UtfCol[] columns, List<Dictionary<string, object>> rows)
    {
        var strMap = new Dictionary<string, uint>(StringComparer.Ordinal);
        using var strStream = new MemoryStream();
        uint AddStr(string s)
        {
            if (strMap.TryGetValue(s, out uint existing)) return existing;
            uint off = (uint)strStream.Length;
            byte[] b = Encoding.UTF8.GetBytes(s);
            strStream.Write(b, 0, b.Length);
            strStream.WriteByte(0);
            strMap[s] = off;
            return off;
        }

        AddStr("<NULL>");
        uint tableNameOff = AddStr(tableName);

        var colMeta = new (UtfCol Col, uint NameOff, object? ConstVal)[columns.Length];
        for (int i = 0; i < columns.Length; i++)
        {
            var c = columns[i];
            uint nameOff = AddStr(c.Name);
            object? constVal = c.Constant;
            if (c.Storage == 0x30 && c.Type == 10)
                constVal = AddStr((string)c.Constant!);
            colMeta[i] = (c, nameOff, constVal);
        }

        var preparedRows = new List<Dictionary<string, object>>(rows.Count);
        foreach (var r in rows)
        {
            var pr = new Dictionary<string, object>();
            foreach (var (c, _, _) in colMeta)
            {
                if (c.Storage == 0x50)
                {
                    pr[c.Name] = c.Type == 10 ? AddStr((string)r[c.Name]) : r[c.Name];
                }
            }
            preparedRows.Add(pr);
        }

        int schemaSize = 0;
        int rowLength = 0;
        foreach (var (c, _, _) in colMeta)
        {
            schemaSize += 5;
            if (c.Storage == 0x30) schemaSize += TypeSize(c.Type);
            if (c.Storage == 0x50) rowLength += TypeSize(c.Type);
        }

        int rowsOffsetAbs = 32 + schemaSize;
        int rowsTotalSize = rowLength * rows.Count;
        int stringsOffsetAbs = rowsOffsetAbs + rowsTotalSize;
        byte[] stringsBuf = strStream.ToArray();
        int rawTotal = stringsOffsetAbs + stringsBuf.Length;
        int paddedTotal = (rawTotal + 15) & ~15;

        byte[] buf = new byte[paddedTotal];
        Encoding.ASCII.GetBytes("@UTF").CopyTo(buf, 0);
        BinaryPrimitives.WriteUInt32BigEndian(buf.AsSpan(4, 4), (uint)(paddedTotal - 8));
        BinaryPrimitives.WriteUInt32BigEndian(buf.AsSpan(8, 4), (uint)(rowsOffsetAbs - 8));
        BinaryPrimitives.WriteUInt32BigEndian(buf.AsSpan(12, 4), (uint)(stringsOffsetAbs - 8));
        BinaryPrimitives.WriteUInt32BigEndian(buf.AsSpan(16, 4), (uint)(paddedTotal - 8));
        BinaryPrimitives.WriteUInt32BigEndian(buf.AsSpan(20, 4), tableNameOff);
        BinaryPrimitives.WriteUInt16BigEndian(buf.AsSpan(24, 2), (ushort)colMeta.Length);
        BinaryPrimitives.WriteUInt16BigEndian(buf.AsSpan(26, 2), (ushort)rowLength);
        BinaryPrimitives.WriteUInt32BigEndian(buf.AsSpan(28, 4), (uint)rows.Count);

        int pos = 32;
        foreach (var (c, nameOff, constVal) in colMeta)
        {
            buf[pos++] = (byte)((c.Storage & 0xf0) | (c.Type & 0x0f));
            BinaryPrimitives.WriteUInt32BigEndian(buf.AsSpan(pos, 4), nameOff);
            pos += 4;
            if (c.Storage == 0x30)
                pos += WriteUtfVal(buf, pos, c.Type, constVal!);
        }

        for (int i = 0; i < preparedRows.Count; i++)
        {
            int rpos = rowsOffsetAbs + i * rowLength;
            foreach (var (c, _, _) in colMeta)
            {
                if (c.Storage == 0x50)
                    rpos += WriteUtfVal(buf, rpos, c.Type, preparedRows[i][c.Name]);
            }
        }

        Buffer.BlockCopy(stringsBuf, 0, buf, stringsOffsetAbs, stringsBuf.Length);
        return buf;
    }

    private static byte[] WrapCriBlock(string magic4, byte[] utfBuf)
    {
        byte[] enc = XorUtf(utfBuf);
        byte[] outBuf = new byte[16 + enc.Length];
        Encoding.ASCII.GetBytes(magic4).CopyTo(outBuf, 0);
        BinaryPrimitives.WriteUInt32LittleEndian(outBuf.AsSpan(8, 4), (uint)enc.Length);
        Buffer.BlockCopy(enc, 0, outBuf, 16, enc.Length);
        return outBuf;
    }

    private static long Align2048(long v) => (v + 2047L) & ~2047L;

    public static PackSummary PackAndVerify(string sourceDir, string outputCpkPath, Action<string>? log = null)
    {
        if (!Directory.Exists(sourceDir))
            throw new DirectoryNotFoundException($"Source staging directory not found: {sourceDir}");

        var allPaths = Directory.GetFiles(sourceDir, "*", SearchOption.AllDirectories);
        var items = new List<(string Rel, string Dir, string Name, byte[] Data, byte[] Sha256)>(allPaths.Length);
        var extCounts = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);

        foreach (string full in allPaths)
        {
            string rel = Path.GetRelativePath(sourceDir, full).Replace('\\', '/');
            int slash = rel.LastIndexOf('/');
            string dir = slash >= 0 ? rel[..slash] : string.Empty;
            string name = slash >= 0 ? rel[(slash + 1)..] : rel;
            byte[] data = File.ReadAllBytes(full);
            byte[] hash = SHA256.HashData(data);
            items.Add((rel, dir, name, data, hash));

            string ext = Path.GetExtension(name).ToLowerInvariant();
            if (string.IsNullOrEmpty(ext)) ext = "(none)";
            extCounts[ext] = extCounts.TryGetValue(ext, out int c) ? c + 1 : 1;
        }

        // Exact Konami PES 2017 CPKMC2.21.10 Sorted=1 rule: ASCII uppercase ordinal sort
        items.Sort((a, b) => string.CompareOrdinal(a.Rel.ToUpperInvariant(), b.Rel.ToUpperInvariant()));

        UtfCol[] tocCols =
        [
            new("DirName",     0x50, 10),
            new("FileName",    0x50, 10),
            new("FileSize",    0x50, 4),
            new("ExtractSize", 0x50, 4),
            new("FileOffset",  0x50, 6),
            new("ID",          0x50, 4),
            new("UserString",  0x30, 10, "<NULL>")
        ];

        var dummyRows = new List<Dictionary<string, object>>(items.Count);
        for (int i = 0; i < items.Count; i++)
        {
            dummyRows.Add(new Dictionary<string, object>
            {
                ["DirName"] = items[i].Dir,
                ["FileName"] = items[i].Name,
                ["FileSize"] = (uint)items[i].Data.Length,
                ["ExtractSize"] = (uint)items[i].Data.Length,
                ["FileOffset"] = 0UL,
                ["ID"] = (uint)i
            });
        }

        byte[] dummyTocUtf = BuildUtfTable("CpkTocInfo", tocCols, dummyRows);
        const long tocOffset = 2048;
        long tocSize = 16L + dummyTocUtf.Length;
        long contentOffset = Align2048(tocOffset + tocSize);

        long curAbs = contentOffset;
        ulong sumFileSizes = 0;
        var realRows = new List<Dictionary<string, object>>(items.Count);
        for (int i = 0; i < items.Count; i++)
        {
            ulong relTocOff = (ulong)(curAbs - tocOffset);
            realRows.Add(new Dictionary<string, object>
            {
                ["DirName"] = items[i].Dir,
                ["FileName"] = items[i].Name,
                ["FileSize"] = (uint)items[i].Data.Length,
                ["ExtractSize"] = (uint)items[i].Data.Length,
                ["FileOffset"] = relTocOff,
                ["ID"] = (uint)i
            });
            sumFileSizes += (ulong)items[i].Data.Length;
            curAbs += Align2048(items[i].Data.Length);
        }

        long contentSize = curAbs - contentOffset;
        byte[] realTocUtf = BuildUtfTable("CpkTocInfo", tocCols, realRows);
        if (realTocUtf.Length != dummyTocUtf.Length)
            throw new InvalidOperationException("TOC size changed unexpectedly during CPK layout.");

        UtfCol[] cpkCols =
        [
            new("UpdateDateTime",    0x50, 6),
            new("FileSize",          0x10, 6),
            new("ContentOffset",     0x50, 6),
            new("ContentSize",       0x50, 6),
            new("TocOffset",         0x50, 6),
            new("TocSize",           0x50, 6),
            new("TocCrc",            0x10, 4),
            new("EtocOffset",        0x10, 6),
            new("EtocSize",          0x10, 6),
            new("ItocOffset",        0x10, 6),
            new("ItocSize",          0x10, 6),
            new("ItocCrc",           0x10, 4),
            new("GtocOffset",        0x10, 6),
            new("GtocSize",          0x10, 6),
            new("GtocCrc",           0x10, 4),
            new("EnabledPackedSize", 0x50, 6),
            new("EnabledDataSize",   0x50, 6),
            new("TotalDataSize",     0x10, 6),
            new("Tocs",              0x10, 4),
            new("Files",             0x50, 4),
            new("Groups",            0x50, 4),
            new("Attrs",             0x50, 4),
            new("TotalFiles",        0x10, 4),
            new("Directories",       0x10, 4),
            new("Updates",           0x10, 4),
            new("Version",           0x50, 2),
            new("Revision",          0x50, 2),
            new("Align",             0x50, 2),
            new("Sorted",            0x50, 2),
            new("EID",               0x10, 2),
            new("CpkMode",           0x50, 4),
            new("Tvers",             0x50, 10),
            new("Comment",           0x10, 10),
            new("Codec",             0x50, 4),
            new("DpkItoc",           0x50, 4)
        ];

        var cpkRows = new List<Dictionary<string, object>>
        {
            new()
            {
                ["UpdateDateTime"] = 0UL,
                ["ContentOffset"] = (ulong)contentOffset,
                ["ContentSize"] = (ulong)contentSize,
                ["TocOffset"] = (ulong)tocOffset,
                ["TocSize"] = (ulong)tocSize,
                ["EnabledPackedSize"] = sumFileSizes * 2UL,
                ["EnabledDataSize"] = sumFileSizes * 2UL,
                ["Files"] = (uint)items.Count,
                ["Groups"] = 0u,
                ["Attrs"] = 0u,
                ["Version"] = (ushort)7,
                ["Revision"] = (ushort)0,
                ["Align"] = (ushort)2048,
                ["Sorted"] = (ushort)1,
                ["CpkMode"] = 1u,
                ["Tvers"] = "CPKMC2.21.10, DLL3.00.00",
                ["Codec"] = 0u,
                ["DpkItoc"] = 0u
            }
        };

        byte[] cpkBlock = WrapCriBlock("CPK ", BuildUtfTable("CpkHeader", cpkCols, cpkRows));
        byte[] tocBlock = WrapCriBlock("TOC ", realTocUtf);

        byte[] sector0 = new byte[2048];
        Buffer.BlockCopy(cpkBlock, 0, sector0, 0, cpkBlock.Length);
        Encoding.ASCII.GetBytes("(c)CRI").CopyTo(sector0, 0x7fa);

        byte[] tocSection = new byte[contentOffset - tocOffset];
        Buffer.BlockCopy(tocBlock, 0, tocSection, 0, tocBlock.Length);

        Directory.CreateDirectory(Path.GetDirectoryName(outputCpkPath)!);
        using (var outFs = new FileStream(outputCpkPath, FileMode.Create, FileAccess.Write, FileShare.None, 1 << 20))
        {
            outFs.Write(sector0);
            outFs.Write(tocSection);
            byte[] zeroPad = new byte[2048];
            foreach (var item in items)
            {
                outFs.Write(item.Data);
                int rem = (int)(Align2048(item.Data.Length) - item.Data.Length);
                if (rem > 0) outFs.Write(zeroPad, 0, rem);
            }
        }

        // Independent round-trip SHA-256 verification of EVERY single file inside the written CPK
        var (verifyBase, verifyToc) = ReadToc(outputCpkPath);
        if (verifyToc.Count != items.Count)
            throw new InvalidDataException($"CPK verify file count mismatch: {verifyToc.Count} != {items.Count}");

        using (var vfs = new FileStream(outputCpkPath, FileMode.Open, FileAccess.Read, FileShare.Read))
        {
            for (int i = 0; i < verifyToc.Count; i++)
            {
                var row = verifyToc[i];
                var exp = items[i];
                if (!row.RelativePath.Equals(exp.Rel, StringComparison.Ordinal))
                    throw new InvalidDataException($"CPK verify path mismatch at #{i}: {row.RelativePath} != {exp.Rel}");
                byte[] buf = new byte[row.FileSize];
                vfs.Seek((long)(verifyBase + row.FileOffset), SeekOrigin.Begin);
                vfs.ReadExactly(buf);
                byte[] actualHash = SHA256.HashData(buf);
                if (!actualHash.AsSpan().SequenceEqual(exp.Sha256))
                    throw new InvalidDataException($"CPK SHA-256 mismatch for {row.RelativePath}");
            }
        }

        log?.Invoke($"[C# Native CPK] Packed & 100% SHA-256 verified {items.Count} files -> {Path.GetFileName(outputCpkPath)} ({curAbs / 1024.0 / 1024.0:0.00} MB)");
        return new PackSummary(items.Count, curAbs, extCounts);
    }
}
