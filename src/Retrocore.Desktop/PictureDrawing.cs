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
///  Draws a frame on the GPU as <see cref="PictureScaler"/> scales it: every dot the same size, a pixel that dots share
///  mixing their light by how much of it each covers.
/// </summary>
/// <remarks>
///  <para>
///   Scaling on the GPU sends it the machine's small frame rather than a picture as large as the window, which costs
///   display frames. Where Avalonia does not draw with Skia, or Skia does not take the shader,
///   <see cref="Available"/> turns false and the screen draws what <see cref="PictureScaler"/> scales, without scan
///   lines.
///  </para>
/// </remarks>
internal sealed class PictureDrawing : ICustomDrawOperation
{
    private static volatile bool s_unavailable;
    private static readonly Lazy<SKRuntimeEffect?> s_enlarge = new(() => Compile(PictureShaders.Enlarged));
    private static readonly Lazy<SKRuntimeEffect?> s_reduce = new(() => Compile(PictureShaders.Reduced));
    private static readonly Lazy<SKRuntimeEffect?> s_enlargedLines = new(() => Compile(PictureShaders.ScanLines(enlarged: true)));
    private static readonly Lazy<SKRuntimeEffect?> s_reducedLines = new(() => Compile(PictureShaders.ScanLines(enlarged: false)));

    private readonly PictureFrame _frame;
    private readonly PixelSize _size;
    private readonly int _lines;
    private readonly Action _failed;

    /// <summary>
    ///  Creates the drawing of a frame.
    /// </summary>
    /// <param name="frame">The frame, which the drawing holds until it is disposed.</param>
    /// <param name="bounds">Where the picture goes, on whole screen pixels.</param>
    /// <param name="size">The picture's size in screen pixels.</param>
    /// <param name="lines">The scan lines to show, or 0 to show none; a frame shown with them has its glow.</param>
    /// <param name="failed">Called on the render thread when the picture can't be drawn this way.</param>
    internal PictureDrawing(PictureFrame frame, Rect bounds, PixelSize size, int lines, Action failed)
    {
        _frame = frame.Hold();
        _size = size;
        _lines = lines;
        _failed = failed;
        Bounds = bounds;
    }

    /// <summary>
    ///  Gets whether pictures can be drawn this way, as far as is known.
    /// </summary>
    internal static bool Available => !s_unavailable;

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
        bool drawn = Draw(canvas, _frame.Image, _size, lease.CurrentOpacity, _frame.Glow, _lines);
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
    /// <param name="glow">The frame's glow, for its scan lines.</param>
    /// <param name="lines">The scan lines to show, or 0 to show none.</param>
    /// <returns>False when Skia does not take the shader.</returns>
    internal static bool Draw(SKCanvas canvas, SKImage image, PixelSize size, double opacity, SKImage? glow = null, int lines = 0)
    {
        // Lines less than two pixels apart can't be told from each other.
        bool scanned = glow is not null && lines > 0 && size.Height >= 2 * lines;
        bool wide = size.Width >= image.Width;
        Lazy<SKRuntimeEffect?> compiled = scanned
            ? (wide ? s_enlargedLines : s_reducedLines)
            : (wide && size.Height >= image.Height ? s_enlarge : s_reduce);

        if (compiled.Value is not { } effect) { return false; }
        float[] dotsPerPixel = [(float)image.Width / size.Width, (float)image.Height / size.Height];
        using SKShader pixels = image.ToShader(SKShaderTileMode.Clamp, SKShaderTileMode.Clamp, new SKSamplingOptions(SKFilterMode.Nearest));
        using SKShader? around = scanned
            ? glow?.ToShader(SKShaderTileMode.Clamp, SKShaderTileMode.Clamp, new SKSamplingOptions(SKCubicResampler.Mitchell))
            : null;

        using SKRuntimeEffectUniforms uniforms = new(effect);
        using SKRuntimeEffectChildren children = new(effect);
        uniforms["dotsPerPixel"] = dotsPerPixel;
        children["frame"] = pixels;
        if (scanned)
        {
            float[] glowPerPixel = [(float)PictureGlow.Width / size.Width, (float)PictureGlow.Height / size.Height];
            float linesPerPixel = (float)lines / size.Height;
            children["glow"] = around;
            uniforms["glowPerPixel"] = glowPerPixel;
            uniforms["lines"] = (float)lines;
            uniforms["linesPerPixel"] = linesPerPixel;
            uniforms["rowsPerLine"] = (float)image.Height / lines;

            // With two pixels to a line the beam is over the first, as between them both would be alike.
            uniforms["center"] = linesPerPixel > 0.4f ? 0.25f : 0.5f;
        }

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
        other is PictureDrawing drawing && drawing._frame == _frame && drawing._size == _size && drawing._lines == _lines && drawing.Bounds == Bounds;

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
