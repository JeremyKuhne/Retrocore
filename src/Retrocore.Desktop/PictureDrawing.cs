// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Media;
using Avalonia.Rendering.SceneGraph;
using Avalonia.Skia;
using SkiaSharp;

namespace Retrocore.Desktop;

/// <summary>
///  Draws a frame on the GPU, with or without its scan lines and a tube's mask, or its panel's dots: as <see cref="PictureScaler"/> scales it for Authentic, or
///  with each pixel the one dot its middle is on for Sharp and Fit.
/// </summary>
/// <remarks>
///  <para>
///   Scaling on the GPU sends it the machine's small frame rather than a picture as large as the window, which costs
///   display frames. Where Avalonia does not draw with Skia, or Skia does not take the shader,
///   <see cref="Available"/> turns false and the screen draws what <see cref="PictureScaler"/> scales, without scan
///   lines or a mask.
///  </para>
/// </remarks>
internal sealed class PictureDrawing : ICustomDrawOperation
{
    // So steep that the edge between two dots is never inside a pixel.
    private const float HardEdge = 10_000;

    // How far before the edge between two dots a pixel's middle can be, in pixels, and still count as on the second.
    private const float HardTie = 0.002f;

    private static volatile bool s_unavailable;

    // The shaders, each compiled when first drawn with, by what they draw: 1 enlarged, 2 with scan lines, 4 with a mask.
    private static readonly Lazy<SKRuntimeEffect?>[] s_effects =
    [
        .. Enumerable.Range(0, 8).Select(kind => new Lazy<SKRuntimeEffect?>(
            () => Compile(PictureShaders.Of(enlarged: (kind & 1) != 0, lines: (kind & 2) != 0, mask: (kind & 4) != 0))))
    ];

    private static readonly Lazy<SKRuntimeEffect?> s_panel = new(() => Compile(PictureShaders.Panel));

    private readonly PictureFrame _frame;
    private readonly PixelSize _size;
    private readonly int _lines;
    private readonly PictureMask _mask;
    private readonly bool _hard;
    private readonly float _gap;
    private readonly uint _ground;
    private readonly Action _failed;

    /// <summary>
    ///  Creates the drawing of a frame.
    /// </summary>
    /// <param name="frame">The frame, which the drawing holds until it is disposed.</param>
    /// <param name="bounds">Where the picture goes, on whole screen pixels.</param>
    /// <param name="size">The picture's size in screen pixels.</param>
    /// <param name="lines">The scan lines to show, or 0 to show none.</param>
    /// <param name="mask">The tube's mask to show, where the picture has room for it.</param>
    /// <param name="hard">Whether each pixel shows one dot, as in Sharp and Fit.</param>
    /// <param name="failed">Called on the render thread when the picture can't be drawn this way.</param>
    /// <param name="panel">The liquid crystal whose dots' gaps to show, in place of lines and mask, or null.</param>
    internal PictureDrawing(PictureFrame frame, Rect bounds, PixelSize size, int lines, PictureMask mask, bool hard, Action failed, LiquidCrystal? panel = null)
    {
        _frame = frame.Hold();
        _size = size;
        _lines = lines;
        _mask = mask;
        _hard = hard;
        _gap = panel?.Panel.Gap ?? 0;
        _ground = panel?.Ground ?? 0;
        _failed = failed;
        Bounds = bounds;
    }

    /// <summary>
    ///  Gets whether pictures can be drawn this way, as far as is known.
    /// </summary>
    internal static bool Available => !s_unavailable;

    /// <summary>
    ///  Gets whether a frame can be drawn at a size: not one with more dots to a pixel than the shaders take.
    /// </summary>
    /// <param name="frame">The frame's size.</param>
    /// <param name="size">The picture's size.</param>
    /// <param name="hard">Whether each pixel shows one dot, which the shader finds among two.</param>
    /// <returns>True when it can.</returns>
    internal static bool Takes(PixelSize frame, PixelSize size, bool hard)
    {
        int most = hard ? 2 : PictureShaders.MostReduction;
        return frame.Width <= (long)size.Width * most && frame.Height <= (long)size.Height * most;
    }

    /// <summary>
    ///  Gets whether scan lines can be shown at a size: ones less than two pixels apart can't be told from each other.
    /// </summary>
    /// <param name="lines">The scan lines.</param>
    /// <param name="size">The picture's size.</param>
    /// <returns>True when they can.</returns>
    internal static bool ShowsLines(int lines, PixelSize size) => lines > 0 && size.Height >= 2 * lines;

    /// <summary>
    ///  Gets whether the gaps between a panel's dots can be shown at a size, which takes two pixels to a dot.
    /// </summary>
    /// <param name="frame">The frame's size.</param>
    /// <param name="size">The picture's size.</param>
    /// <returns>True when they can.</returns>
    internal static bool ShowsGaps(PixelSize frame, PixelSize size) =>
        size.Width >= 2 * frame.Width && size.Height >= 2 * frame.Height;

    /// <inheritdoc/>
    public Rect Bounds { get; }

    /// <inheritdoc/>
    public void Render(ImmediateDrawingContext context)
    {
        if (context.TryGetFeature<ISkiaSharpApiLeaseFeature>() is not { } feature)
        {
            Fail();
            return;
        }

        using ISkiaSharpApiLease lease = feature.Lease();
        SKCanvas canvas = lease.SkCanvas;
        int saved = canvas.Save();
        canvas.Translate((float)Bounds.X, (float)Bounds.Y);
        canvas.Scale((float)(Bounds.Width / _size.Width), (float)(Bounds.Height / _size.Height));
        double opacity = lease.CurrentOpacity;
        bool drawn = _gap != 0
            ? DrawPanel(canvas, _frame.Image, _size, opacity, _gap, _ground)
            : Draw(canvas, _frame.Image, _size, opacity, _lines, _hard, _mask);

        canvas.RestoreToCount(saved);
        if (!drawn) { Fail(); }
    }

    /// <summary>
    ///  Draws a frame scaled, from the canvas's origin.
    /// </summary>
    /// <param name="canvas">The canvas, whose units are the picture's pixels.</param>
    /// <param name="image">The frame.</param>
    /// <param name="size">The picture's size.</param>
    /// <param name="opacity">How opaque the picture is, from 0 to 1.</param>
    /// <param name="lines">The scan lines to show, or 0 to show none.</param>
    /// <param name="hard">Whether each pixel shows one dot, as in Sharp and Fit.</param>
    /// <param name="mask">The tube's mask to show, where the picture has room for it.</param>
    /// <returns>False when Skia does not take the shader.</returns>
    internal static bool Draw(SKCanvas canvas, SKImage image, PixelSize size, double opacity, int lines = 0, bool hard = false, PictureMask mask = PictureMask.None)
    {
        bool scanned = ShowsLines(lines, size);
        bool enlarged = hard || (size.Width >= image.Width && size.Height >= image.Height);
        PictureMaskShape shape = PictureMaskShape.On(mask, image.Width, size);
        bool masked = shape.Pitch != 0;
        int kind = (enlarged ? 1 : 0) + (scanned ? 2 : 0) + (masked ? 4 : 0);
        if (s_effects[kind].Value is not { } effect) { return false; }
        float[] dotsPerPixel = [(float)image.Width / size.Width, (float)image.Height / size.Height];
        using SKShader pixels = image.ToShader(SKShaderTileMode.Clamp, SKShaderTileMode.Clamp, new SKSamplingOptions(SKFilterMode.Nearest));
        using SKRuntimeEffectUniforms uniforms = new(effect);
        using SKRuntimeEffectChildren children = new(effect);
        uniforms["dotsPerPixel"] = dotsPerPixel;
        children["frame"] = pixels;
        if (enlarged)
        {
            uniforms["edge"] = hard ? HardEdge : PictureScalerAxis.EdgeSharpness;
            uniforms["tie"] = hard ? HardTie : 0f;
        }

        if (scanned) { uniforms["linesPerPixel"] = (float)lines / size.Height; }
        if (masked)
        {
            // Stripes are one row, taller than any picture.
            float[] triad = [shape.Pitch, shape.Row == 0 ? 1_000_000 : shape.Row, shape.Pitch / 2f];
            (float below, float above) = shape.Reach();
            float[] reach = [below, above];
            uniforms["mask"] = triad;
            uniforms["reach"] = reach;
        }

        return Fill(canvas, effect, uniforms, children, size, opacity);
    }

    /// <summary>
    ///  Draws a liquid crystal's frame scaled, with the gaps between its dots, from the canvas's origin.
    /// </summary>
    /// <param name="canvas">The canvas, whose units are the picture's pixels.</param>
    /// <param name="image">The frame, as <see cref="LiquidCrystal"/> has it.</param>
    /// <param name="size">The picture's size, one <see cref="ShowsGaps"/> takes.</param>
    /// <param name="opacity">How opaque the picture is, from 0 to 1.</param>
    /// <param name="gap">How much of the way from one dot to the next is bare.</param>
    /// <param name="ground">The color between dots, with red in the low byte.</param>
    /// <returns>False when Skia does not take the shader.</returns>
    internal static bool DrawPanel(SKCanvas canvas, SKImage image, PixelSize size, double opacity, float gap, uint ground)
    {
        if (s_panel.Value is not { } effect) { return false; }
        float across = (float)image.Width / size.Width;
        float down = (float)image.Height / size.Height;
        using SKShader pixels = image.ToShader(SKShaderTileMode.Clamp, SKShaderTileMode.Clamp, new SKSamplingOptions(SKFilterMode.Nearest));
        using SKRuntimeEffectUniforms uniforms = new(effect);
        using SKRuntimeEffectChildren children = new(effect);
        uniforms["dotsPerPixel"] = (float[])[across, down];
        uniforms["tie"] = HardTie;
        uniforms["gap"] = (float[])[gap / across, gap / down];
        uniforms["ground"] = (float[])[(ground & 0xFF) / 255f, ((ground >> 8) & 0xFF) / 255f, ((ground >> 16) & 0xFF) / 255f];
        children["frame"] = pixels;
        return Fill(canvas, effect, uniforms, children, size, opacity);
    }

    private static bool Fill(SKCanvas canvas, SKRuntimeEffect effect, SKRuntimeEffectUniforms uniforms, SKRuntimeEffectChildren children, PixelSize size, double opacity)
    {
        using SKShader? shader = effect.ToShader(uniforms, children);
        if (shader is null) { return false; }
        using SKPaint paint = new();
        paint.Shader = shader;
        paint.Color = SKColors.White.WithAlpha((byte)Math.Round(opacity * 255));
        canvas.DrawRect(0, 0, size.Width, size.Height, paint);
        return true;
    }

    /// <inheritdoc/>
    public bool HitTest(Point p) => Bounds.Contains(p);

    /// <inheritdoc/>
    public bool Equals(ICustomDrawOperation? other) =>
        other is PictureDrawing drawing && drawing._frame == _frame && drawing._size == _size && drawing._lines == _lines && drawing._mask == _mask && drawing._hard == _hard && drawing._gap == _gap && drawing._ground == _ground && drawing.Bounds == Bounds;

    /// <inheritdoc/>
    public void Dispose() => _frame.Release();

    private static SKRuntimeEffect? Compile(string shader)
    {
        SKRuntimeEffect? effect = SKRuntimeEffect.CreateShader(shader, out string? errors);
        if (effect is null)
        {
            Console.Error.WriteLine($"The picture's shader did not compile, so the CPU scales it: {errors}");
        }

        return effect;
    }

    private void Fail()
    {
        if (s_unavailable) { return; }
        s_unavailable = true;
        _failed();
    }
}
