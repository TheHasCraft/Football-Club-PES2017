using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;

namespace FootballClubStudio.Core.Binary;

/// <summary>
/// 100% Native C# PES 2017 WESYS (zlib) container codec.
/// Header layout (16 bytes): [3B prefix] + "WESYS" + uint32LE compressedSize + uint32LE uncompressedSize.
/// </summary>
public static class WesysCodec
{
    public static bool IsWesys(ReadOnlySpan<byte> data)
    {
        return data.Length >= 16
            && data[3] == (byte)'W'
            && data[4] == (byte)'E'
            && data[5] == (byte)'S'
            && data[6] == (byte)'Y'
            && data[7] == (byte)'S';
    }

    public static (bool IsWesys, byte[] Prefix, byte[] Data) Decompress(byte[] input)
    {
        if (!IsWesys(input))
            return (false, [0xff, 0x10, 0x51], input);

        byte[] prefix = [input[0], input[1], input[2]];
        using var src = new MemoryStream(input, 16, input.Length - 16, writable: false);
        using var zs = new ZLibStream(src, CompressionMode.Decompress);
        using var dst = new MemoryStream();
        zs.CopyTo(dst);
        return (true, prefix, dst.ToArray());
    }

    public static byte[] Compress(byte[] rawData, ReadOnlySpan<byte> prefix = default)
    {
        byte p0 = prefix.Length >= 3 ? prefix[0] : (byte)0xff;
        byte p1 = prefix.Length >= 3 ? prefix[1] : (byte)0x10;
        byte p2 = prefix.Length >= 3 ? prefix[2] : (byte)0x51;

        byte[] compressed;
        using (var ms = new MemoryStream())
        {
            using (var zs = new ZLibStream(ms, CompressionLevel.SmallestSize, leaveOpen: true))
            {
                zs.Write(rawData, 0, rawData.Length);
            }
            compressed = ms.ToArray();
        }

        byte[] output = new byte[16 + compressed.Length];
        output[0] = p0;
        output[1] = p1;
        output[2] = p2;
        Encoding.ASCII.GetBytes("WESYS").CopyTo(output, 3);
        BinaryPrimitives.WriteUInt32LittleEndian(output.AsSpan(8, 4), (uint)compressed.Length);
        BinaryPrimitives.WriteUInt32LittleEndian(output.AsSpan(12, 4), (uint)rawData.Length);
        Buffer.BlockCopy(compressed, 0, output, 16, compressed.Length);

        // Self-verify round-trip integrity
        var (_, _, check) = Decompress(output);
        if (!check.AsSpan().SequenceEqual(rawData))
            throw new InvalidDataException("WESYS compression round-trip verification failed.");

        return output;
    }
}
