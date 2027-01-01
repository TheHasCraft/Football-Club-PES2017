using System.Buffers.Binary;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using FootballClubStudio.Core.Binary;

namespace FootballClubStudio.Core.Services;

/// <summary>
/// Real Fox Engine (PES 2017) 3D <c>ball.model</c> software rasterizer.
/// Parses the authentic WESYS-compressed <c>MODEL</c> vertex positions, normals, UV0 coordinates,
/// and uint16 triangle indices, then renders a 2x-supersampled studio-lit 256x256 PNG thumbnail
/// with exact 1:1 in-game UV wrapping (matching Konami's official ball thumbnails).
/// </summary>
public static class BallMeshRenderer
{
    public sealed class BallMesh
    {
        public required float[] Pos { get; init; }      // 3 * V
        public required float[] Norm { get; init; }     // 3 * V
        public required float[] Uv0 { get; init; }      // 2 * V
        public required ushort[] Indices { get; init; } // 3 * T
        public required float Radius { get; init; }
    }

    public static BallMesh? LoadBallModel(string modelPath)
    {
        if (string.IsNullOrWhiteSpace(modelPath) || !File.Exists(modelPath)) return null;
        try
        {
            byte[] raw = File.ReadAllBytes(modelPath);
            if (WesysCodec.IsWesys(raw))
                raw = WesysCodec.Decompress(raw).Data;

            const int baseOff = 0x70;
            if (raw.Length < 0x1A4) return null;

            // Verify Fox Engine MODEL stream descriptor table (base 0x70, descriptors at 0x108..0x19C)
            int posRel = ReadStreamOffset(raw, 0x108, expectedType: 2, out int vCount);
            int nrmRel = ReadStreamOffset(raw, 0x11C, expectedType: 3, out int nCount);
            int uv0Rel = ReadStreamOffset(raw, 0x158, expectedType: 7, out int uCount);
            int idxRel = ReadStreamOffset(raw, 0x18C, expectedType: 1, out int iCount);

            if (posRel < 0 || uv0Rel < 0 || idxRel < 0 || vCount <= 0 || vCount != uCount || iCount < 3)
                return null;

            int posAbs = baseOff + posRel;
            int nrmAbs = nrmRel >= 0 && nCount == vCount ? baseOff + nrmRel : -1;
            int uv0Abs = baseOff + uv0Rel;
            int idxAbs = baseOff + idxRel;

            if (posAbs + vCount * 12 > raw.Length ||
                uv0Abs + vCount * 8 > raw.Length ||
                idxAbs + iCount * 2 > raw.Length)
                return null;

            float[] pos = new float[vCount * 3];
            float[] nrm = new float[vCount * 3];
            float[] uv0 = new float[vCount * 2];
            ushort[] idx = new ushort[iCount];

            float maxR = 0.0001f;
            for (int i = 0; i < vCount; i++)
            {
                float x = BinaryPrimitives.ReadSingleLittleEndian(raw.AsSpan(posAbs + i * 12, 4));
                float y = BinaryPrimitives.ReadSingleLittleEndian(raw.AsSpan(posAbs + i * 12 + 4, 4));
                float z = BinaryPrimitives.ReadSingleLittleEndian(raw.AsSpan(posAbs + i * 12 + 8, 4));
                pos[i * 3] = x;
                pos[i * 3 + 1] = y;
                pos[i * 3 + 2] = z;

                float r = MathF.Sqrt(x * x + y * y + z * z);
                if (r > maxR) maxR = r;

                if (nrmAbs >= 0 && nrmAbs + (i + 1) * 12 <= raw.Length)
                {
                    nrm[i * 3] = BinaryPrimitives.ReadSingleLittleEndian(raw.AsSpan(nrmAbs + i * 12, 4));
                    nrm[i * 3 + 1] = BinaryPrimitives.ReadSingleLittleEndian(raw.AsSpan(nrmAbs + i * 12 + 4, 4));
                    nrm[i * 3 + 2] = BinaryPrimitives.ReadSingleLittleEndian(raw.AsSpan(nrmAbs + i * 12 + 8, 4));
                }
                else
                {
                    float inv = r > 1e-6f ? 1f / r : 1f;
                    nrm[i * 3] = x * inv;
                    nrm[i * 3 + 1] = y * inv;
                    nrm[i * 3 + 2] = z * inv;
                }

                uv0[i * 2] = BinaryPrimitives.ReadSingleLittleEndian(raw.AsSpan(uv0Abs + i * 8, 4));
                uv0[i * 2 + 1] = BinaryPrimitives.ReadSingleLittleEndian(raw.AsSpan(uv0Abs + i * 8 + 4, 4));
            }

            for (int i = 0; i < iCount; i++)
                idx[i] = BinaryPrimitives.ReadUInt16LittleEndian(raw.AsSpan(idxAbs + i * 2, 2));

            return new BallMesh
            {
                Pos = pos,
                Norm = nrm,
                Uv0 = uv0,
                Indices = idx,
                Radius = maxR
            };
        }
        catch
        {
            return null;
        }
    }

    private static int ReadStreamOffset(byte[] raw, int descOff, int expectedType, out int count)
    {
        count = 0;
        if (descOff + 20 > raw.Length) return -1;
        int rel = (int)BinaryPrimitives.ReadUInt32LittleEndian(raw.AsSpan(descOff, 4));
        int typ = (int)BinaryPrimitives.ReadUInt32LittleEndian(raw.AsSpan(descOff + 4, 4));
        int cnt = (int)BinaryPrimitives.ReadUInt32LittleEndian(raw.AsSpan(descOff + 12, 4));
        if (typ != expectedType || cnt <= 0 || cnt > 100_000) return -1;
        count = cnt;
        return rel;
    }

    /// <summary>
    /// Renders a studio-lit 256x256 PNG thumbnail by rasterizing the real PES 2017 <c>ball.model</c>
    /// 3D mesh with exact UV0 coordinates and 2x supersampled anti-aliasing.
    /// </summary>
    public static byte[]? RenderBallThumbnailPngBytes(string texturePngPath, string? ballModelPath, string? ballId = null, int outputSize = 256)
    {
        if (string.IsNullOrWhiteSpace(texturePngPath) || !File.Exists(texturePngPath)) return null;
        BallMesh? mesh = !string.IsNullOrWhiteSpace(ballModelPath) ? LoadBallModel(ballModelPath) : null;
        if (mesh is null) return null;

        try
        {
            byte[] texFile = File.ReadAllBytes(texturePngPath);
            using var msIn = new MemoryStream(texFile);
            using var srcRaw = new Bitmap(msIn);
            using var src = new Bitmap(srcRaw.Width, srcRaw.Height, PixelFormat.Format32bppArgb);
            using (var gs = Graphics.FromImage(src))
                gs.DrawImage(srcRaw, 0, 0, src.Width, src.Height);

            int tw = src.Width, th = src.Height;
            var sbd = src.LockBits(new Rectangle(0, 0, tw, th), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            byte[] tPx = new byte[tw * th * 4];
            Marshal.Copy(sbd.Scan0, tPx, 0, tPx.Length);
            src.UnlockBits(sbd);

            // Calibrated hero framing angles (degrees) matching Konami's official vanilla thumbnails:
            // - ball000: pentagon at (0,0,+1) dead center
            // - ball016: central shield at (0,-0.15,+0.986) pitched up +9 deg to center
            // - ball018: central gold FC triangle at (0,-0.05,+0.998) pitched +3 deg to center
            float pitchDeg = 0f, yawDeg = 0f;
            if (string.Equals(ballId, "ball016", StringComparison.OrdinalIgnoreCase)) pitchDeg = 9f;
            else if (string.Equals(ballId, "ball018", StringComparison.OrdinalIgnoreCase)) pitchDeg = 3.5f;

            float pitch = pitchDeg * (MathF.PI / 180f);
            float yaw = yawDeg * (MathF.PI / 180f);
            float cosY = MathF.Cos(yaw), sinY = MathF.Sin(yaw);
            float cosP = MathF.Cos(pitch), sinP = MathF.Sin(pitch);

            // 2x SSAA offscreen render buffer
            int ss = outputSize * 2;
            byte[] ssBuf = new byte[ss * ss * 4];
            float[] zBuf = new float[ss * ss];
            Array.Fill(zBuf, float.NegativeInfinity);

            int vCount = mesh.Pos.Length / 3;
            float invR = 1f / mesh.Radius;

            // Telephoto studio camera (distance = 6.0 radii -> crisp natural foreshortening, filling ~88% of frame)
            const float camDist = 6.0f;
            float half = ss * 0.5f;
            // Apparent projected radius of unit sphere from camDist: sin(asin(1/d)) / cos = 1 / sqrt(d^2 - 1)
            float projScale = (ss * 0.442f) * MathF.Sqrt(camDist * camDist - 1f);

            float[] vx = new float[vCount];
            float[] vy = new float[vCount];
            float[] vz = new float[vCount];
            float[] invW = new float[vCount];
            float[] rnx = new float[vCount];
            float[] rny = new float[vCount];
            float[] rnz = new float[vCount];

            for (int i = 0; i < vCount; i++)
            {
                float px = mesh.Pos[i * 3] * invR;
                float py = mesh.Pos[i * 3 + 1] * invR;
                float pz = mesh.Pos[i * 3 + 2] * invR;

                // Yaw around Y, then Pitch around X
                float x1 = px * cosY + pz * sinY;
                float z1 = -px * sinY + pz * cosY;
                float y2 = py * cosP - z1 * sinP;
                float z2 = py * sinP + z1 * cosP;

                float depth = camDist - z2;
                float iw = 1f / depth;
                vx[i] = half + x1 * iw * projScale;
                vy[i] = half - y2 * iw * projScale;
                vz[i] = z2;
                invW[i] = iw;

                float nx = mesh.Norm[i * 3];
                float ny = mesh.Norm[i * 3 + 1];
                float nz = mesh.Norm[i * 3 + 2];
                float nx1 = nx * cosY + nz * sinY;
                float nz1 = -nx * sinY + nz * cosY;
                float ny2 = ny * cosP - nz1 * sinP;
                float nz2 = ny * sinP + nz1 * cosP;
                float nl = MathF.Sqrt(nx1 * nx1 + ny2 * ny2 + nz2 * nz2);
                if (nl > 1e-6f) { nx1 /= nl; ny2 /= nl; nz2 /= nl; }
                rnx[i] = nx1;
                rny[i] = ny2;
                rnz[i] = nz2;
            }

            // Studio 3-point key light (top-left-front, +Y is UP in view space)
            float lx = -0.36f, ly = 0.44f, lz = 0.82f;
            float ll = MathF.Sqrt(lx * lx + ly * ly + lz * lz);
            lx /= ll; ly /= ll; lz /= ll;
            float hx = lx, hy = ly, hz = lz + 1f;
            float hl = MathF.Sqrt(hx * hx + hy * hy + hz * hz);
            hx /= hl; hy /= hl; hz /= hl;

            static float Edge(float ax, float ay, float bx, float by, float px, float py)
                => (px - ax) * (by - ay) - (py - ay) * (bx - ax);

            static byte ClampB(float v) => (byte)Math.Clamp((int)MathF.Round(v), 0, 255);

            ushort[] idx = mesh.Indices;
            float[] uv0 = mesh.Uv0;

            for (int t = 0; t + 2 < idx.Length; t += 3)
            {
                int i0 = idx[t], i1 = idx[t + 1], i2 = idx[t + 2];
                if (i0 >= vCount || i1 >= vCount || i2 >= vCount) continue;

                // Quick back-hemisphere cull (allow slight wrap past equator for smooth silhouette)
                if (vz[i0] < -0.25f && vz[i1] < -0.25f && vz[i2] < -0.25f) continue;

                float x0 = vx[i0], y0 = vy[i0];
                float x1 = vx[i1], y1 = vy[i1];
                float x2 = vx[i2], y2 = vy[i2];

                float area = Edge(x0, y0, x1, y1, x2, y2);
                if (MathF.Abs(area) < 1e-4f) continue;

                // Ensure consistent positive winding for inside test regardless of CW/CCW mesh export
                if (area < 0f)
                {
                    (i1, i2) = (i2, i1);
                    (x1, x2) = (x2, x1);
                    (y1, y2) = (y2, y1);
                    area = -area;
                }

                // Geometric face normal check in view space: reject back-facing triangles cleanly
                float avgNz = rnz[i0] + rnz[i1] + rnz[i2];
                if (avgNz < -0.35f) continue;

                int minX = Math.Max(0, (int)MathF.Floor(MathF.Min(x0, MathF.Min(x1, x2))));
                int maxX = Math.Min(ss - 1, (int)MathF.Ceiling(MathF.Max(x0, MathF.Max(x1, x2))));
                int minY = Math.Max(0, (int)MathF.Floor(MathF.Min(y0, MathF.Min(y1, y2))));
                int maxY = Math.Min(ss - 1, (int)MathF.Ceiling(MathF.Max(y0, MathF.Max(y1, y2))));

                float invArea = 1f / area;
                float iw0 = invW[i0], iw1 = invW[i1], iw2 = invW[i2];
                float u0p = uv0[i0 * 2] * iw0, v0p = uv0[i0 * 2 + 1] * iw0;
                float u1p = uv0[i1 * 2] * iw1, v1p = uv0[i1 * 2 + 1] * iw1;
                float u2p = uv0[i2 * 2] * iw2, v2p = uv0[i2 * 2 + 1] * iw2;

                float nx0 = rnx[i0], ny0 = rny[i0], nz0 = rnz[i0];
                float nx1 = rnx[i1], ny1 = rny[i1], nz1 = rnz[i1];
                float nx2 = rnx[i2], ny2 = rny[i2], nz2 = rnz[i2];
                float z0 = vz[i0], z1 = vz[i1], z2 = vz[i2];

                for (int py = minY; py <= maxY; py++)
                {
                    float fy = py + 0.5f;
                    int rowOff = py * ss;
                    for (int px = minX; px <= maxX; px++)
                    {
                        float fx = px + 0.5f;
                        float w0 = Edge(x1, y1, x2, y2, fx, fy);
                        if (w0 < -0.001f) continue;
                        float w1 = Edge(x2, y2, x0, y0, fx, fy);
                        if (w1 < -0.001f) continue;
                        float w2 = Edge(x0, y0, x1, y1, fx, fy);
                        if (w2 < -0.001f) continue;

                        w0 *= invArea; w1 *= invArea; w2 *= invArea;
                        float pz = w0 * z0 + w1 * z1 + w2 * z2;
                        int zIdx = rowOff + px;
                        if (pz <= zBuf[zIdx]) continue;
                        zBuf[zIdx] = pz;

                        // Perspective-correct UV0 interpolation
                        float denom = w0 * iw0 + w1 * iw1 + w2 * iw2;
                        float invD = denom > 1e-8f ? 1f / denom : 1f;
                        float u = (w0 * u0p + w1 * u1p + w2 * u2p) * invD;
                        float v = (w0 * v0p + w1 * v1p + w2 * v2p) * invD;
                        u = Math.Clamp(u, 0f, 0.9999f);
                        v = Math.Clamp(v, 0f, 0.9999f);

                        // Bilinear sample from flat ball texture
                        float tx = u * (tw - 1);
                        float ty = v * (th - 1);
                        int tx0 = (int)tx, ty0 = (int)ty;
                        int tx1 = Math.Min(tw - 1, tx0 + 1), ty1 = Math.Min(th - 1, ty0 + 1);
                        float wx = tx - tx0, wy = ty - ty0;
                        int s00 = (ty0 * tw + tx0) * 4, s10 = (ty0 * tw + tx1) * 4;
                        int s01 = (ty1 * tw + tx0) * 4, s11 = (ty1 * tw + tx1) * 4;

                        float sb = (tPx[s00] * (1f - wx) + tPx[s10] * wx) * (1f - wy)
                                 + (tPx[s01] * (1f - wx) + tPx[s11] * wx) * wy;
                        float sg = (tPx[s00 + 1] * (1f - wx) + tPx[s10 + 1] * wx) * (1f - wy)
                                 + (tPx[s01 + 1] * (1f - wx) + tPx[s11 + 1] * wx) * wy;
                        float sr = (tPx[s00 + 2] * (1f - wx) + tPx[s10 + 2] * wx) * (1f - wy)
                                 + (tPx[s01 + 2] * (1f - wx) + tPx[s11 + 2] * wx) * wy;

                        // Smooth normal + realistic studio leather shading
                        float nx = w0 * nx0 + w1 * nx1 + w2 * nx2;
                        float ny = w0 * ny0 + w1 * ny1 + w2 * ny2;
                        float nz = w0 * nz0 + w1 * nz1 + w2 * nz2;
                        float nl = MathF.Sqrt(nx * nx + ny * ny + nz * nz);
                        if (nl > 1e-6f) { nx /= nl; ny /= nl; nz /= nl; }

                        float ndl = MathF.Max(0f, nx * lx + ny * ly + nz * lz);
                        float hemi = 0.44f + 0.10f * ny; // gentle studio overhead fill
                        float diff = hemi + 0.58f * ndl;
                        float ndh = MathF.Max(0f, nx * hx + ny * hy + nz * hz);
                        float spec = MathF.Pow(ndh, 34f) * 44f;
                        float rim = MathF.Pow(1f - Math.Clamp(nz, 0f, 1f), 3.2f) * 16f;

                        int di = zIdx * 4;
                        ssBuf[di] = ClampB(sb * diff + spec + rim);
                        ssBuf[di + 1] = ClampB(sg * diff + spec + rim);
                        ssBuf[di + 2] = ClampB(sr * diff + spec + rim);
                        ssBuf[di + 3] = 255;
                    }
                }
            }

            // 2x2 premultiplied box-filter downsample (512x512 -> crisp AA 256x256!)
            byte[] outPx = new byte[outputSize * outputSize * 4];
            for (int y = 0; y < outputSize; y++)
            {
                for (int x = 0; x < outputSize; x++)
                {
                    int aSum = 0, bSum = 0, gSum = 0, rSum = 0;
                    for (int dy = 0; dy < 2; dy++)
                    {
                        int sRow = (y * 2 + dy) * ss;
                        for (int dx = 0; dx < 2; dx++)
                        {
                            int si = (sRow + x * 2 + dx) * 4;
                            int a = ssBuf[si + 3];
                            if (a > 0)
                            {
                                bSum += ssBuf[si];
                                gSum += ssBuf[si + 1];
                                rSum += ssBuf[si + 2];
                                aSum += a;
                            }
                        }
                    }

                    int oi = (y * outputSize + x) * 4;
                    if (aSum > 0)
                    {
                        int covCount = aSum / 255;
                        outPx[oi] = (byte)(bSum / covCount);
                        outPx[oi + 1] = (byte)(gSum / covCount);
                        outPx[oi + 2] = (byte)(rSum / covCount);
                        outPx[oi + 3] = (byte)(aSum / 4);
                    }
                }
            }

            using var outBmp = new Bitmap(outputSize, outputSize, PixelFormat.Format32bppArgb);
            var obd = outBmp.LockBits(new Rectangle(0, 0, outputSize, outputSize), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            Marshal.Copy(outPx, 0, obd.Scan0, outPx.Length);
            outBmp.UnlockBits(obd);
            using var msOut = new MemoryStream();
            outBmp.Save(msOut, ImageFormat.Png);
            return msOut.ToArray();
        }
        catch
        {
            return null;
        }
    }
}
