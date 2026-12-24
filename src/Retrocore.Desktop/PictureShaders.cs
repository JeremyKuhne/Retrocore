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
///   A scan line is drawn as a beam whose light falls off as a Gaussian, wider the brighter it is, as a tube's spot
///   grows with its current. No document gives the spot's size on these machines' monitors, so its widths, and how much
///   light goes to the glow, are chosen by eye. A line's light adds up to the same at any width, so the picture is as
///   bright as without the lines but where white would be brighter than the screen's.
///  </para>
/// </remarks>
internal static class PictureShaders
{
    // The most dots a pixel of a picture made smaller takes from each way.
    private const int MostDots = 5;

    // sRGB's transfer function and its inverse (IEC 61966-2-1).
    private const string Light = """
        uniform shader frame;
        uniform float2 dotsPerPixel;

        half3 light(half3 v) { return mix(v / 12.92, pow((v + 0.055) / 1.055, half3(2.4)), step(0.04045, v)); }
        half3 value(half3 l) { return mix(l * 12.92, 1.055 * pow(l, half3(1.0 / 2.4)) - 0.055, step(0.0031308, l)); }
        half3 dotAt(float2 dot) { return light(frame.eval(dot + 0.5).rgb); }

        """;

    // The light of a row of the frame under a pixel, mixed across.
    private static string AcrossEnlarged => $$"""
        float2 nextDot(float2 from, float2 first) {
            return 1 - clamp(((first + 1 - from) / dotsPerPixel - 0.5) * {{PictureScalerAxis.EdgeSharpness}}.0 + 0.5, 0, 1);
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

    /// <summary>
    ///  Gets the shader for a picture enlarged.
    /// </summary>
    internal static string Enlarged => Light + AcrossEnlarged + """
        half4 main(float2 at) {
            float2 from = (at - 0.5) * dotsPerPixel;
            float2 first = floor(from + 0.0005);
            half next = half(nextDot(from, first).y);
            return half4(value(mix(across(at.x, first.y), across(at.x, first.y + 1), next)), 1);
        }
        """;

    /// <summary>
    ///  Gets the shader for a picture made smaller either way.
    /// </summary>
    internal static string Reduced => Light + AcrossReduced + $$"""
        half4 main(float2 at) {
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

            return half4(value(half3(sum / whole)), 1);
        }
        """;

    /// <summary>
    ///  Gets the shader for a picture's scan lines.
    /// </summary>
    /// <param name="enlarged">Whether each dot is a pixel across or more.</param>
    /// <returns>The shader.</returns>
    internal static string ScanLines(bool enlarged) => Light + (enlarged ? AcrossEnlarged : AcrossReduced) + """
        uniform shader glow;
        uniform float2 glowPerPixel;
        uniform float lines;
        uniform float linesPerPixel;
        uniform float rowsPerLine;
        uniform float center;

        const float DarkSpot = 0.22;
        const float BrightSpot = 0.34;
        const float GlowShare = 0.05;

        half4 main(float2 at) {
            float y = at.y * linesPerPixel;
            float under = floor(y);
            float3 sum = float3(0);
            for (int i = -1; i <= 1; i++) {
                float line = under + float(i);
                float inside = step(0, line) * step(line, lines - 1);
                float row = clamp(line, 0, lines - 1) * rowsPerLine;

                // A line of two rows is their mean.
                float3 color = 0.5 * float3(across(at.x, row) + across(at.x, row + rowsPerLine - 1));

                // The beam's light over the pixel's height, the pixel widening the spot by its own.
                float3 spot = mix(float3(DarkSpot), float3(BrightSpot), sqrt(color));
                float3 variance = spot * spot + linesPerPixel * linesPerPixel / 12;
                float away = y - (line + center);
                sum += inside * color * exp(-away * away / (2 * variance)) / sqrt(6.2831853 * variance);
            }

            float3 around = float3(glow.eval(at * glowPerPixel).rgb);
            return half4(value(half3(clamp(sum * (1 - GlowShare) + around * GlowShare, 0, 1))), 1);
        }
        """;
}
