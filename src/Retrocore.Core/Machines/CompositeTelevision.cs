// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines;

/// <summary>
///  Shows a machine's plain picture as an NTSC color television of the time does, for machines that send their colors
///  themselves and don't make them from patterns of dots.
/// </summary>
/// <remarks>
///  <para>
///   A set decodes color with much less detail than brightness, so colors run into their neighbors, and what it takes for
///   color it takes out of the brightness. What fine detail turns to depends on where the dots fall in the subcarrier's
///   cycle. Where a line is a whole number of cycles and a half, and a frame an odd number of lines, the false color of
///   one frame is the opposite of the next's, and the eye evens them out: the picture is drawn without any,
///   and without the shimmer. Where a line is a whole number of cycles, the false colors stand still, and are drawn.
///  </para>
/// </remarks>
public sealed class CompositeTelevision
{
    private readonly CompositeDecoder _decoder;
    private float[] _luminance = [];
    private float[] _u = [];
    private float[] _v = [];

    // The dots of the row before, as the machine draws them.
    private uint[] _drawn = [];

    /// <summary>
    ///  Constructs a television for one machine's signal.
    /// </summary>
    /// <param name="dotHertz">The dot clock in hertz: more than the subcarrier's frequency.</param>
    /// <param name="lineDots">
    ///  The dots in a whole scan line, blanking and all, and a fraction where the line doesn't end with a dot.
    /// </param>
    /// <param name="phase">
    ///  The false color of brightness that peaks at the first dot, as <see cref="CompositeDecoder"/> takes it. Left out,
    ///  the subcarrier is at its peak there, for a machine whose dots fall anywhere in its cycle as it is powered on.
    /// </param>
    public CompositeTelevision(double dotHertz, double lineDots, double phase = 0)
    {
        double cycles = lineDots * CompositeDecoder.SubcarrierHertz / dotHertz;
        ShowsFalseColor = Math.Abs(cycles - Math.Round(cycles)) < 0.01;

        // The burst is taken to be of the standard size.
        _decoder = new(dotHertz, phase, gain: ShowsFalseColor ? 1 : 0);
    }

    /// <summary>
    ///  Gets whether fine detail's false colors stand still, and so show.
    /// </summary>
    public bool ShowsFalseColor { get; }

    /// <summary>
    ///  Turns a plain picture into what the television shows.
    /// </summary>
    /// <param name="rgba">The pixels, changed in place.</param>
    /// <param name="width">The pixels in a row, a dot each.</param>
    public void Show(Span<byte> rgba, int width)
    {
        int margin = _decoder.Margin;
        int padded = width + (2 * margin);
        if (_luminance.Length != padded)
        {
            _luminance = new float[padded];
            _u = new float[padded];
            _v = new float[padded];
            _drawn = new uint[width];
        }

        uint last = 0;
        (float y, float u, float v) = CompositeDecoder.Components(last);
        for (int row = 0; row < rgba.Length; row += width * 4)
        {
            Span<byte> line = rgba.Slice(row, width * 4);
            ReadOnlySpan<uint> dots = MemoryMarshal.Cast<byte, uint>(line);

            // Some machines' frames have two rows to a scan line.
            if (row > 0 && dots.SequenceEqual(_drawn))
            {
                rgba.Slice(row - line.Length, line.Length).CopyTo(line);
                continue;
            }

            dots.CopyTo(_drawn);
            for (int index = 0; index < padded; index++)
            {
                // The border goes on past the picture's sides.
                uint color = dots[Math.Clamp(index - margin, 0, width - 1)];
                if (color != last)
                {
                    last = color;
                    (y, u, v) = CompositeDecoder.Components(color);
                }

                _luminance[index] = y;
                _u[index] = u;
                _v[index] = v;
            }

            _decoder.Decode(_luminance, _u, _v, line);
        }
    }
}
