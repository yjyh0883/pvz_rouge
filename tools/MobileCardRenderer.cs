using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;

/// <summary>按 scripts/ui/pvz2_card_backdrop.gd + mobile_hud_style_helper.gd 的移动端横版卡槽几何与配色，
/// 在 82x62 逻辑尺寸上按 scale 倍渲染“Pvz2CardBackdrop 空卡面”，并可叠加植物立绘（KEEP_ASPECT_CENTERED）。</summary>
public static class MobileCardRenderer
{
    private static Color C(double r, double g, double b, double a = 1.0)
    {
        return Color.FromArgb((int)Math.Round(a * 255), (int)Math.Round(r * 255), (int)Math.Round(g * 255), (int)Math.Round(b * 255));
    }

    private static GraphicsPath RRect(float x, float y, float w, float h, float r)
    {
        var gp = new GraphicsPath();
        float d = r * 2f;
        if (d > w) d = w;
        if (d > h) d = h;
        gp.AddArc(x, y, d, d, 180, 90);
        gp.AddArc(x + w - d, y, d, d, 270, 90);
        gp.AddArc(x + w - d, y + h - d, d, d, 0, 90);
        gp.AddArc(x, y + h - d, d, d, 90, 90);
        gp.CloseFigure();
        return gp;
    }

    private static void FillRR(Graphics g, float x, float y, float w, float h, float r, Color c)
    {
        using (var gp = RRect(x, y, w, h, r))
        using (var br = new SolidBrush(c))
            g.FillPath(br, gp);
    }

    public static void Render(string dstPath, int scale, string portraitPath, float wLogical = 82f, float hLogical = 62f)
    {
        int W = (int)Math.Round(wLogical * scale), H = (int)Math.Round(hLogical * scale);
        using (var bmp = new Bitmap(W, H, PixelFormat.Format32bppArgb))
        using (var g = Graphics.FromImage(bmp))
        {
            g.Clear(Color.Transparent);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.ScaleTransform(scale, scale);

            float w = wLogical, h = hLogical;
            var ink = C(0.17, 0.22, 0.13, 0.98);
            var frameMid = C(0.89, 0.91, 0.85);
            var frameHi = C(0.98, 0.99, 0.96, 0.96);
            var frameLo = C(0.62, 0.67, 0.57);
            var innerLip = C(0.34, 0.42, 0.28, 0.92);

            float ox = 0f, oy = 1f, ow = w, oh = h - 1f;
            FillRR(g, ox, oy, ow, oh, 7f, ink);
            FillRR(g, ox + 1.2f, oy + 1.2f, ow - 2.4f, oh - 2.4f, 6f, frameLo);
            FillRR(g, 1.4f, 2.2f, w - 3.6f, h - 4.2f, 5.5f, frameMid);
            using (var p = new Pen(frameHi, 1.4f)) g.DrawLine(p, 6f, 2.6f, w - 7f, 2.6f);
            using (var p = new Pen(Color.FromArgb((int)Math.Round(0.96 * 255), 255, 253, 245), 1.2f)) g.DrawLine(p, 2f, 7f, 2f, h - 7f);

            float ix = 4.6f, iy = 5.4f, iw = w - 9.2f, ih = h - 10.2f;
            FillRR(g, ix - 1f, iy - 1f, iw + 2f, ih + 2f, 3.8f, innerLip);

            var skyTop = C(0.69, 0.95, 0.94);
            var skyBot = C(0.89, 1.00, 0.96);
            using (var br = new SolidBrush(skyTop)) g.FillRectangle(br, ix, iy, iw, ih * 0.56f);
            using (var br = new SolidBrush(skyBot)) g.FillRectangle(br, ix, iy + ih * 0.56f, iw, ih * 0.44f);

            var ray = C(1.0, 0.98, 0.66, 0.40);
            float bx = ix + iw * 0.08f, by = iy + ih - 2f;
            using (var br = new SolidBrush(ray))
            {
                g.FillPolygon(br, new[] { new PointF(bx, by), new PointF(ix + iw * 0.16f, iy), new PointF(ix + iw * 0.34f, iy), new PointF(bx + 10f, by) });
                g.FillPolygon(br, new[] { new PointF(bx + 6f, by), new PointF(ix + iw * 0.50f, iy), new PointF(ix + iw * 0.72f, iy), new PointF(bx + 18f, by) });
                g.FillPolygon(br, new[] { new PointF(bx + 14f, by), new PointF(ix + iw * 0.84f, iy), new PointF(ix + iw, iy + ih * 0.28f), new PointF(bx + 26f, by) });
            }

            var bushBack = C(0.66, 0.82, 0.50);
            var bushFront = C(0.53, 0.74, 0.37);
            using (var br = new SolidBrush(bushBack))
            {
                g.FillPolygon(br, new[] {
                    new PointF(ix, iy + ih), new PointF(ix, iy + ih * 0.66f),
                    new PointF(ix + iw * 0.18f, iy + ih * 0.58f), new PointF(ix + iw * 0.36f, iy + ih * 0.64f),
                    new PointF(ix + iw * 0.56f, iy + ih * 0.54f), new PointF(ix + iw * 0.76f, iy + ih * 0.62f),
                    new PointF(ix + iw * 0.90f, iy + ih * 0.56f), new PointF(ix + iw, iy + ih * 0.64f),
                    new PointF(ix + iw, iy + ih) });
            }
            using (var br = new SolidBrush(bushFront))
            {
                g.FillPolygon(br, new[] {
                    new PointF(ix, iy + ih), new PointF(ix, iy + ih * 0.76f),
                    new PointF(ix + iw * 0.22f, iy + ih * 0.70f), new PointF(ix + iw * 0.44f, iy + ih * 0.78f),
                    new PointF(ix + iw * 0.68f, iy + ih * 0.69f), new PointF(ix + iw * 0.86f, iy + ih * 0.75f),
                    new PointF(ix + iw, iy + ih * 0.72f), new PointF(ix + iw, iy + ih) });
            }

            // 植物立绘（与 mobile_hud_style_helper.apply_landscape_card 的 MobilePortrait 区域一致）
            if (!string.IsNullOrEmpty(portraitPath) && File.Exists(portraitPath))
            {
                float px = 2f, py = -2f, pw = Math.Max(38f, w * 0.62f), ph = h;
                using (var img = new Bitmap(portraitPath))
                {
                    float s = Math.Min(pw / img.Width, ph / img.Height);
                    float dw = img.Width * s, dh = img.Height * s;
                    float dx = px + (pw - dw) / 2f, dy = py + (ph - dh) / 2f;
                    g.DrawImage(img, new RectangleF(dx, dy, dw, dh), new RectangleF(0, 0, img.Width, img.Height), GraphicsUnit.Pixel);
                }
            }
            bmp.Save(dstPath, ImageFormat.Png);
        }
    }
}