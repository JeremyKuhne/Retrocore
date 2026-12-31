// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  The shaders <see cref="PictureDrawing"/> draws with, in Skia's shading language.
/// </summary>
/// <remarks>
///  <para>
///   Each comes in two: for a picture enlarged, where a pixel shares two dots each way at most, and for one made
///   smaller, where it takes from several.
///  </para>
///  <para>
///   Scan lines are the same picture, dot edges and all, darkened between its lines and nowhere spread, so text is as
///   crisp as without them. A line is brightened by what the dark takes, so the picture is as bright as without, but for
///   bright colors, which have less room above them, and white, which has none. It is less dark between bright lines, as
///   a tube's spot grows with its current. No document gives the spot's size on these machines' monitors, so how dark it
///   gets is chosen by eye.
///  </para>
///  <para>
///   A tube's mask is drawn last, over the scan lines, as it is what the beam lands on. Each pixel shows more of one or two of
///   red, green and blue and less of the rest, in turn across a triad (<see cref="PictureMaskShape"/>), so that a
///   triad's light is the picture's, in color and brightness. A bright color has no room for more, so there the mask is
///   fainter, and white is a little dimmer. How strong it is is by eye too.
///  </para>
/// </remarks>
internal static class PictureShaders
{
    /// <summary>
    ///  The most dots to a pixel, each way, that a picture made smaller can have.
    /// </summary>
    internal const int MostReduction = 4;

    // The most dots a pixel takes from each way: those it holds, and one more where it starts inside one.
    private const int MostDots = MostReduction + 1;

    // sRGB's transfer function and its inverse (IEC 61966-2-1).
    private const string Light = """
        uniform shader frame;
        uniform float2 dotsPerPixel;
        uniform float edge;
        uniform float tie;

        half3 light(half3 v) { return mix(v / 12.92, pow((v + 0.055) / 1.055, half3(2.4)), step(0.04045, v)); }
        half3 value(half3 l) { return mix(l * 12.92, 1.055 * pow(l, half3(1.0 / 2.4)) - 0.055, step(0.0031308, l)); }
        half3 dotAt(float2 dot) { return light(frame.eval(dot + 0.5).rgb); }

        """;

    // The light of a row of the frame under a pixel, mixed across.
    private static string AcrossEnlarged => """
        // The middle of a pixel can be just where two dots meet, which a hard edge must not mix: the tie gives it to the
        // next.
        float2 nextDot(float2 from, float2 first) {
            return 1 - clamp(((first + 1 - from) / dotsPerPixel - 0.5 - tie) * edge + 0.5, 0, 1);
        }

        half3 across(float x, float row) {
            float from = (x - 0.5) * dotsPerPixel.x;
            float first = floor(from + 0.0005);
            half next = half(nextDot(float2(from), float2(first)).x);
            return mix(dotAt(float2(first, row)), dotAt(float2(first + 1, row)), next);
        }

        """;

    private static string AcrossReduced => $$"""
        half3 across(float x, float row) {
            float from = (x - 0.5) * dotsPerPixel.x;
            float to = from + dotsPerPixel.x;
            float first = floor(from + 0.0005);
            float3 sum = float3(0);
            float whole = 0;
            for (int i = 0; i < {{MostDots}}; i++) {
                float dot = first + float(i);
                float share = max(min(to, dot + 1) - max(from, dot), 0);
                sum += float3(dotAt(float2(dot, row))) * share;
                whole += share;
            }

            return half3(sum / whole);
        }

        """;

    // The light of the picture under a pixel.
    private static string PictureEnlarged => Light + AcrossEnlarged + """
        half3 picture(float2 at) {
            float2 from = (at - 0.5) * dotsPerPixel;
            float2 first = floor(from + 0.0005);
            half next = half(nextDot(from, first).y);
            return mix(across(at.x, first.y), across(at.x, first.y + 1), next);
        }

        """;

    private static string PictureReduced => Light + AcrossReduced + $$"""
        half3 picture(float2 at) {
            float from = (at.y - 0.5) * dotsPerPixel.y;
            float to = from + dotsPerPixel.y;
            float first = floor(from + 0.0005);
            float3 sum = float3(0);
            float whole = 0;
            for (int i = 0; i < {{MostDots}}; i++) {
                float row = first + float(i);
                float share = max(min(to, row + 1) - max(from, row), 0);
                sum += float3(across(at.x, row)) * share;
                whole += share;
            }

            return half3(sum / whole);
        }

        """;

    /// <summary>
    ///  Gets the shader for a picture.
    /// </summary>
    /// <param name="enlarged">Whether each dot is a pixel or more, both ways.</param>
    /// <param name="lines">Whether it shows its scan lines.</param>
    /// <param name="mask">Whether it shows a tube's mask.</param>
    /// <returns>The shader.</returns>
    internal static string Of(bool enlarged, bool lines, bool mask) =>
        (enlarged ? PictureEnlarged : PictureReduced) + (lines ? ScanLines : "") + (mask ? Mask : "") + $$"""
        half4 main(float2 at) {
            float3 color = float3(picture(at));
            {{(lines ? "color = scanned(color, at);" : "")}}
            {{(mask ? "color = masked(color, at);" : "")}}
            return half4(value(half3(color)), 1);
        }
        """;

    /// <summary>
    ///  Gets the shader for a liquid crystal panel's picture, two pixels or more to a dot: each pixel shows the one dot its
    ///  middle is on, mixed with the ground where the gap before the next dot covers it.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The gap is counted back from the last pixel of a dot, so it is alike at every dot, and in one pixel wherever it is
    ///   no wider than that.
    ///  </para>
    /// </remarks>
    /// <returns>The shader.</returns>
    internal static string Panel => Light + """
        uniform float2 gap;
        uniform float3 ground;

        half4 main(float2 at) {
            float2 dot = floor((at + tie) * dotsPerPixel);
            float2 end = ceil((dot + 1) / dotsPerPixel - 0.5 - tie);
            float2 covered = clamp(gap - (end - 1 - floor(at)), 0, 1);
            half bare = half(1 - (1 - covered.x) * (1 - covered.y));
            return half4(value(mix(dotAt(dot), light(half3(ground)), bare)), 1);
        }
        """;

    // The light of a picture with its scan lines.
    private const string ScanLines = """
        uniform float linesPerPixel;

        const float DarkDepth = 0.8;
        const float BrightDepth = 0.3;

        float3 scanned(float3 color, float2 at) {
            float brightest = max(color.r, max(color.g, color.b));
            float depth = mix(DarkDepth, BrightDepth, sqrt(brightest));

            // The dark between lines is ((1 + cos(turn)) / 2) squared, or 3/8 + cos(turn) / 2 + cos(2 turn) / 8, taken over
            // the pixel's height. It is darkest in the middle of a line's last pixel, so that one pixel in two or three
            // is dark rather than two that are half so.
            float turn = 6.2831853 * (at.y + 0.5) * linesPerPixel;
            float reach = 3.1415927 * linesPerPixel;
            float dark = 0.375 + 0.5 * cos(turn) * sin(reach) / reach + 0.125 * cos(2 * turn) * sin(2 * reach) / (2 * reach);

            // The dark's mean is 3/8. The gain that makes up for it goes to none at white, smoothly, so no color is cut off
            // and bright ones stay apart.
            float whole = 1 / (1 - 0.375 * depth);
            float gain = mix(whole, 1, pow(brightest, 4));
            return min(color * gain * (1 - depth * dark), 1);
        }

        """;

    // The light of a picture through a tube's mask.
    private const string Mask = """
        // The pixels to a triad, the pixels to a row of phosphors, and how far along every other row is.
        uniform float3 mask;

        // The pixels of the mask that are before the picture.
        uniform float2 start;

        // How far the wave below goes under and over its mean on whole pixels.
        uniform float2 reach;

        const float DarkMask = 0.7;
        const float BrightMask = 0.15;

        float3 masked(float3 color, float2 at) {
            float2 pixel = floor(at) + start;
            float along = pixel.x + mod(floor(pixel.y / mask.y), 2) * mask.z;

            // Over a triad's pixels each phosphor's wave adds up to nothing, so what it takes from one it gives another.
            float3 wave = cos(6.2831853 * (along / mask.x - float3(-1, 0, 1) / 3));
            float brightest = max(color.r, max(color.g, color.b));
            float over = reach.y / reach.x;
            float depth = mix(DarkMask, BrightMask / over, brightest);

            // Dimmed only as far as the phosphor that is given most would go over full, so the brighter of two of one hue is never dimmer.
            float room = min(1, 1 / max(brightest * (1 + depth * over), 0.0001));
            return clamp(color * room * (1 + wave * depth / reach.x), 0, 1);
        }

        """;
}
