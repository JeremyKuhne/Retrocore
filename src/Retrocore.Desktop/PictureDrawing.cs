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
///   <see cref="Available"/> turns false and the screen draws what <see cref="PictureScaler"/> scales.
///  </para>
/// </remarks>
internal sealed class PictureDrawing : ICustomDrawOperation
{
    // The most dots a pixel of a picture made smaller takes from each way.
    private const int MostDots = 5;

    private static volatile bool s_unavailable;
    private static readonly Lazy<SKRuntimeEffect?> s_enlarge = new(() => Compile(EnlargeShader));
    private static readonly Lazy<SKRuntimeEffect?> s_reduce = new(() => Compile(ReduceShader));

    private readonly PictureFrame _frame;
    private readonly PixelSize _size;
    private readonly Action _failed;

    /// <summary>
    ///  Creates the drawing of a frame.
    /// </summary>
    /// <param name="frame">The frame, which the drawing holds until it is disposed.</param>
    /// <param name="bounds">Where the picture goes, on whole screen pixels.</param>
    /// <param name="size">The picture's size in screen pixels.</param>
    /// <param name="failed">Called on the render thread when the picture can't be drawn this way.</param>
    internal PictureDrawing(PictureFrame frame, Rect bounds, PixelSize size, Action failed)
    {
        _frame = frame.Hold();
        _size = size;
        _failed = failed;
        Bounds = bounds;
    }

    /// <summary>
    ///  Gets whether pictures can be drawn this way, as far as is known.
    /// </summary>
    internal static bool Available => !s_unavailable;

    /// <inheritdoc/>
    public Rect Bounds { get; }

    // sRGB's transfer function and its inverse (IEC 61966-2-1).
    private const string Light = """
        half3 light(half3 v) { return mix(v / 12.92, pow((v + 0.055) / 1.055, half3(2.4)), step(0.04045, v)); }
        half3 value(half3 l) { return mix(l * 12.92, 1.055 * pow(l, half3(1.0 / 2.4)) - 0.055, step(0.0031308, l)); }

        """;

    // A pixel of an enlarged picture shares two dots each way at most, the edge between them narrowed.
    private static string EnlargeShader => $$"""
        uniform shader frame;
        uniform float2 dotsPerPixel;
        {{Light}}
        half3 dotAt(float2 dot) { return light(frame.eval(dot + 0.5).rgb); }

        half4 main(float2 at) {
            float2 from = (at - 0.5) * dotsPerPixel;
            float2 first = floor(from + 0.0005);
            float2 share = (first + 1 - from) / dotsPerPixel;
            half2 next = half2(1 - clamp((share - 0.5) * {{PictureScalerAxis.EdgeSharpness}}.0 + 0.5, 0, 1));
            half3 upper = mix(dotAt(first), dotAt(first + float2(1, 0)), next.x);
            half3 lower = mix(dotAt(first + float2(0, 1)), dotAt(first + float2(1, 1)), next.x);
            return half4(value(mix(upper, lower, next.y)), 1);
        }
        """;

    private static string ReduceShader => $$"""
        uniform shader frame;
        uniform float2 dotsPerPixel;
        {{Light}}
        half4 main(float2 at) {
            float2 from = (at - 0.5) * dotsPerPixel;
            float2 to = from + dotsPerPixel;
            float2 first = floor(from + 0.0005);
            float3 sum = float3(0);
            float whole = 0;
            for (int y = 0; y < {{MostDots}}; y++) {
                for (int x = 0; x < {{MostDots}}; x++) {
                    float2 dot = first + float2(float(x), float(y));
                    float2 covered = max(min(to, dot + 1) - max(from, dot), 0);
                    float share = covered.x * covered.y;
                    sum += float3(light(frame.eval(dot + 0.5).rgb)) * share;
                    whole += share;
                }
            }

            return half4(value(half3(sum / whole)), 1);
        }
        """;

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
        bool drawn = Draw(canvas, _frame.Image, _size, lease.CurrentOpacity);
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
    /// <returns>False when Skia does not take the shader.</returns>
    internal static bool Draw(SKCanvas canvas, SKImage image, PixelSize size, double opacity)
    {
        bool enlarged = size.Width >= image.Width && size.Height >= image.Height;
        if ((enlarged ? s_enlarge : s_reduce).Value is not { } effect) { return false; }
        float[] dotsPerPixel = [(float)image.Width / size.Width, (float)image.Height / size.Height];
        using SKShader pixels = image.ToShader(SKShaderTileMode.Clamp, SKShaderTileMode.Clamp, new SKSamplingOptions(SKFilterMode.Nearest));
        using SKRuntimeEffectUniforms uniforms = new(effect);
        uniforms["dotsPerPixel"] = dotsPerPixel;
        using SKRuntimeEffectChildren children = new(effect);
        children["frame"] = pixels;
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
        other is PictureDrawing drawing && drawing._frame == _frame && drawing._size == _size && drawing.Bounds == Bounds;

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
