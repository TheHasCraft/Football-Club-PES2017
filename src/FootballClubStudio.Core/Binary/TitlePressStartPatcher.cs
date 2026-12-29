using System.Buffers.Binary;
using System.Text;

namespace FootballClubStudio.Core.Binary;

/// <summary>
/// 100% Native C# AFP Patcher for `common/menu/general/titlePressStart.bin`.
/// Cleanly hides or restores the bottom-right `dp_value` ("Version 1.04.01" / Data Pack) field while keeping `copyRight` intact.
/// </summary>
public static class TitlePressStartPatcher
{
    private static readonly byte[] AfpMagic = [0xc1, 0xd0, 0xb2, 0x0b];

    public static void PatchTitleVersionVisibility(string titleBinPath, bool hideVersion, Action<string>? log = null)
    {
        if (!File.Exists(titleBinPath))
            throw new FileNotFoundException($"Missing titlePressStart.bin: {titleBinPath}");

        byte[] origPacked = File.ReadAllBytes(titleBinPath);
        var (isWesys, prefix, rawData) = WesysCodec.Decompress(origPacked);
        if (!isWesys)
            throw new InvalidDataException("titlePressStart.bin is not WESYS compressed.");

        byte[] buf = rawData.ToArray();
        int afpStart = -1, afpSize = 0;

        int pos = 0;
        while (pos >= 0 && pos + 0x40 <= buf.Length)
        {
            int idx = buf.AsSpan(pos).IndexOf(AfpMagic);
            if (idx < 0) break;
            pos += idx;

            uint sz = BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(pos + 4, 4));
            if (sz < 0x40 || pos + sz > buf.Length) { pos += 4; continue; }

            uint s2o = BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(pos + 0x30, 4));
            uint s2l = BinaryPrimitives.ReadUInt32BigEndian(buf.AsSpan(pos + 0x34, 4));
            if (s2o + s2l <= sz)
            {
                int probeLen = (int)Math.Min(64, s2l);
                byte[] dec = new byte[probeLen];
                for (int i = 0; i < probeLen; i++)
                    dec[i] = unchecked((byte)(buf[pos + s2o + i] - (0x80 + i)));
                if (Encoding.ASCII.GetString(dec).Contains("titlePressStart\0", StringComparison.Ordinal))
                {
                    afpStart = pos;
                    afpSize = (int)sz;
                    break;
                }
            }
            pos += (int)sz;
        }

        if (afpStart < 0)
            throw new InvalidDataException("AFP block 'titlePressStart' not found in titlePressStart.bin.");

        Span<byte> afp = buf.AsSpan(afpStart, afpSize);
        int strOff = (int)BinaryPrimitives.ReadUInt32BigEndian(afp.Slice(0x30, 4));
        int strLen = (int)BinaryPrimitives.ReadUInt32BigEndian(afp.Slice(0x34, 4));
        byte[] decStr = new byte[strLen];
        for (int i = 0; i < strLen; i++)
            decStr[i] = unchecked((byte)(afp[strOff + i] - (0x80 + i)));

        string GetAfpString(int o)
        {
            if (o <= 0 || o >= decStr.Length) return string.Empty;
            int e = o;
            while (e < decStr.Length && decStr[e] != 0) e++;
            return Encoding.ASCII.GetString(decStr, o, e - o);
        }

        int t0 = (int)BinaryPrimitives.ReadUInt32BigEndian(afp.Slice(0x24, 4));
        int dpOff = -1;
        for (int k = t0; k + 32 <= strOff; k += 2)
        {
            if (afp[k] == 0x1f && afp[k + 1] == 0xc0)
            {
                ushort len = BinaryPrimitives.ReadUInt16BigEndian(afp.Slice(k + 2, 2));
                if (len == 28 && k + 4 + len <= strOff)
                {
                    uint fl = BinaryPrimitives.ReadUInt32BigEndian(afp.Slice(k + 4, 4));
                    ushort d = BinaryPrimitives.ReadUInt16BigEndian(afp.Slice(k + 8, 2));
                    if ((fl & 0x522) == 0x522 && d == 5 && GetAfpString(BinaryPrimitives.ReadUInt16BigEndian(afp.Slice(k + 14, 2))) == "dp_value")
                    {
                        dpOff = k;
                        break;
                    }
                }
            }
        }

        if (dpOff < 0)
            throw new InvalidDataException("dp_value PlaceObject (d=5) not found in titlePressStart.bin.");

        if (hideVersion)
        {
            BinaryPrimitives.WriteInt32BigEndian(afp.Slice(dpOff + 16, 4), (int)Math.Round(0.01 * 1024));
            BinaryPrimitives.WriteInt32BigEndian(afp.Slice(dpOff + 20, 4), (int)Math.Round(0.01 * 1024));
            BinaryPrimitives.WriteInt32BigEndian(afp.Slice(dpOff + 24, 4), (int)Math.Round(-2000.0 * 20));
            BinaryPrimitives.WriteInt32BigEndian(afp.Slice(dpOff + 28, 4), (int)Math.Round(-2000.0 * 20));
        }
        else
        {
            BinaryPrimitives.WriteInt32BigEndian(afp.Slice(dpOff + 16, 4), (int)Math.Round(2.07 * 1024));
            BinaryPrimitives.WriteInt32BigEndian(afp.Slice(dpOff + 20, 4), (int)Math.Round(1.00 * 1024));
            BinaryPrimitives.WriteInt32BigEndian(afp.Slice(dpOff + 24, 4), (int)Math.Round(607.0 * 20));
            BinaryPrimitives.WriteInt32BigEndian(afp.Slice(dpOff + 28, 4), (int)Math.Round(435.0 * 20));
        }

        byte[] outPacked = WesysCodec.Compress(buf, prefix);
        File.WriteAllBytes(titleBinPath, outPacked);
        log?.Invoke($"[C# Native AFP] titlePressStart.bin @0x{dpOff:x}: dp_value -> {(hideVersion ? "HIDDEN" : "VISIBLE")} ({outPacked.Length:N0}B WESYS)");
    }
}
