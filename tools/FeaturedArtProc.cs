using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public static class FeaturedArtProc
{
    private class Raw
    {
        public int W, H, Stride;
        public byte[] Buf; // BGRA
    }

    private static Raw Load(string path)
    {
        using (var src = new Bitmap(path))
        {
            int w = src.Width, h = src.Height;
            var data = src.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            var raw = new Raw { W = w, H = h, Stride = data.Stride, Buf = new byte[data.Stride * h] };
            Marshal.Copy(data.Scan0, raw.Buf, 0, raw.Buf.Length);
            src.UnlockBits(data);
            return raw;
        }
    }

    private static bool IsBgColor(byte[] buf, int stride, int x, int y, int mode, int tol)
    {
        int i = y * stride + x * 4;
        int b = buf[i], g = buf[i + 1], r = buf[i + 2];
        if (mode == 0)
        {
            int mn = Math.Min(r, Math.Min(g, b));
            int mx = Math.Max(r, Math.Max(g, b));
            return mn >= tol && (mx - mn) <= 26;
        }
        else
        {
            return r >= 170 && b >= 170 && g <= 130;
        }
    }

    /// <summary>Cutout background and trim. Prints hole stats when verbose.</summary>
    public static void Cutout(string srcPath, string dstPath, int mode, int tol, int minPunchArea, int maxPunchArea, bool verbose, bool rightHalfOnly = false)
    {
        var raw = Load(srcPath);
        int w = raw.W, h = raw.H;
        bool[] bg = new bool[w * h];
        var q = new Queue<int>();
        Action<int> seed = (idx) =>
        {
            int x = idx % w, y = idx / w;
            if (!bg[idx] && IsBgColor(raw.Buf, raw.Stride, x, y, mode, tol)) { bg[idx] = true; q.Enqueue(idx); }
        };
        for (int x = 0; x < w; x++) { seed(x); seed((h - 1) * w + x); }
        for (int y = 0; y < h; y++) { seed(y * w); seed(y * w + w - 1); }
        while (q.Count > 0)
        {
            int idx = q.Dequeue();
            int x = idx % w, y = idx / w;
            if (x > 0) seed(idx - 1);
            if (x < w - 1) seed(idx + 1);
            if (y > 0) seed(idx - w);
            if (y < h - 1) seed(idx + w);
        }

        // enclosed near-bg components
        bool[] seen = new bool[w * h];
        var hits = new List<KeyValuePair<int, int>>(); // rep idx, area
        if (minPunchArea > 0)
        {
            for (int y = 0; y < h; y++)
            {
                for (int x = 0; x < w; x++)
                {
                    int start = y * w + x;
                    if (seen[start] || bg[start] || !IsBgColor(raw.Buf, raw.Stride, x, y, mode, tol)) continue;
                    var comp = new List<int>();
                    var qq = new Queue<int>();
                    qq.Enqueue(start); seen[start] = true;
                    while (qq.Count > 0)
                    {
                        int idx = qq.Dequeue(); comp.Add(idx);
                        int cx = idx % w, cy = idx / w;
                        int[] nb = { idx - 1, idx + 1, idx - w, idx + w };
                        for (int k = 0; k < 4; k++)
                        {
                            int n = nb[k];
                            if (n < 0 || n >= w * h) continue;
                            if ((k == 0 && cx == 0) || (k == 1 && cx == w - 1)) continue;
                            if (seen[n] || bg[n]) continue;
                            int nx = n % w, ny = n / w;
                            if (!IsBgColor(raw.Buf, raw.Stride, nx, ny, mode, tol)) continue;
                            seen[n] = true; qq.Enqueue(n);
                        }
                    }
                    hits.Add(new KeyValuePair<int, int>(start, comp.Count));
                    if (comp.Count >= minPunchArea && (maxPunchArea <= 0 || comp.Count <= maxPunchArea))
                    {
                        bool allow = true;
                        if (rightHalfOnly)
                        {
                            double sx = 0; foreach (int idx in comp) sx += idx % w;
                            if (sx / comp.Count < w * 0.5) allow = false;
                        }
                        if (allow) { foreach (int idx in comp) bg[idx] = true; }
                    }
                }
            }
        }

        if (verbose)
        {
            hits.Sort((a, b) => b.Value.CompareTo(a.Value));
            string s = "";
            for (int i = 0; i < Math.Min(8, hits.Count); i++) s += hits[i].Value + " ";
            Console.WriteLine("  [holes] " + Path.GetFileName(srcPath) + " enclosed=" + hits.Count + " top=" + s);
        }

        // Apply alpha and trim bbox
        int minX = w, minY = h, maxX = -1, maxY = -1;
        for (int y = 0; y < h; y++)
        {
            for (int x = 0; x < w; x++)
            {
                int idx = y * w + x;
                int i = y * raw.Stride + x * 4;
                if (bg[idx]) { raw.Buf[i] = 0; raw.Buf[i + 1] = 0; raw.Buf[i + 2] = 0; raw.Buf[i + 3] = 0; }
                else
                {
                    raw.Buf[i + 3] = 255;
                    if (x < minX) minX = x; if (x > maxX) maxX = x;
                    if (y < minY) minY = y; if (y > maxY) maxY = y;
                }
            }
        }
        if (maxX < 0) { throw new Exception("empty cutout: " + srcPath); }
        int cw = maxX - minX + 1, ch = maxY - minY + 1;
        using (var outBmp = new Bitmap(cw, ch, PixelFormat.Format32bppArgb))
        {
            var data = outBmp.LockBits(new Rectangle(0, 0, cw, ch), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            byte[] obuf = new byte[data.Stride * ch];
            for (int y = 0; y < ch; y++)
            {
                Array.Copy(raw.Buf, (y + minY) * raw.Stride + minX * 4, obuf, y * data.Stride, cw * 4);
            }
            Marshal.Copy(obuf, 0, data.Scan0, obuf.Length);
            outBmp.UnlockBits(data);
            outBmp.Save(dstPath, ImageFormat.Png);
        }
    }

    private static Graphics MakeCanvas(Bitmap bmp)
    {
        var g = Graphics.FromImage(bmp);
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
        g.SmoothingMode = SmoothingMode.HighQuality;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        g.CompositingQuality = CompositingQuality.HighQuality;
        g.Clear(Color.Transparent);
        return g;
    }

    /// <summary>Scale trimmed sprite into a canvas. anchor: 0=center, 1=bottom-center, 2=top-center.</summary>
    public static void Place(string trimmedPath, string dstPath, int canvasW, int canvasH, int maxW, int maxH, int anchor)
    {
        using (var src = new Bitmap(trimmedPath))
        {
            float sw = maxW / (float)src.Width, sh = maxH / (float)src.Height;
            float s = Math.Min(sw, sh);
            if (s > 1f) s = 1f;
            int dw = Math.Max(1, (int)Math.Round(src.Width * s));
            int dh = Math.Max(1, (int)Math.Round(src.Height * s));
            int dx = (canvasW - dw) / 2;
            int dy = anchor == 1 ? (canvasH - dh) : (anchor == 2 ? 0 : (canvasH - dh) / 2);
            using (var canvas = new Bitmap(canvasW, canvasH, PixelFormat.Format32bppArgb))
            using (var g = MakeCanvas(canvas))
            {
                g.DrawImage(src, new Rectangle(dx, dy, dw, dh), 0, 0, src.Width, src.Height, GraphicsUnit.Pixel);
                canvas.Save(dstPath, ImageFormat.Png);
            }
            Console.WriteLine("  [place] " + Path.GetFileName(dstPath) + " " + canvasW + "x" + canvasH + " content=" + dw + "x" + dh + " at " + dx + "," + dy);
        }
    }

    /// <summary>Card: cut outer white, keep rounded card, resize to exact size.</summary>
    public static void Card(string srcPath, string dstPath, int outW, int outH)
    {
        string tmp = Path.Combine(Path.GetTempPath(), "featured_card_tmp.png");
        Cutout(srcPath, tmp, 0, 242, -1, -1, false);
        using (var src = new Bitmap(tmp))
        using (var canvas = new Bitmap(outW, outH, PixelFormat.Format32bppArgb))
        using (var g = MakeCanvas(canvas))
        {
            g.DrawImage(src, new Rectangle(0, 0, outW, outH), 0, 0, src.Width, src.Height, GraphicsUnit.Pixel);
            canvas.Save(dstPath, ImageFormat.Png);
        }
        try { File.Delete(tmp); } catch { }
        Console.WriteLine("  [card] " + Path.GetFileName(dstPath) + " " + outW + "x" + outH);
    }
}