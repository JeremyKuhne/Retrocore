// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines;

/// <summary>
///  Shows a machine's plain picture as a PAL color monitor or television does, which averages each line's color with the
///  color of the line above, so that two colors on alternate lines make a third.
/// </summary>
/// <remarks>
///  <para>
///   PAL turns V over on every other line, so that an error in the color's phase is the opposite on the next. A set
///   holds each line's color back for a line, 283.5 cycles of the subcarrier, and averages the two, which evens the error
///   out. A line's brightness is its own, so colors on alternate lines blend smoothly where they are equally
///   bright and as stripes of one color where they aren't.
///  </para>
///  <para>
///   The composite monitor leaves the brightness, and so text, as sharp as the machine makes it. The television also
///   takes the brightness near the subcarrier for color. On a machine whose line is a whole number of cycles
///   and a half, as the 64's 283.5, such false color is the opposite in phase on the next line. Averaged, its U
///   goes, and its V, turned over as well, stays. A frame is a whole number of cycles and has an even number of lines, so
///   it stands still.
///  </para>
/// </remarks>
public sealed class PalMonitor
{
    /// <summary>
    ///  The PAL color subcarrier's frequency in hertz.
    /// </summary>
    public const double SubcarrierHertz = 4_433_618.75;

    // Where the video path is down 3 dB: PAL B and G's 5 MHz.
    private const double VideoHertz = 5_000_000;

    // Where the color band is down to half: what a television of the time decodes, as CompositeDecoder's NTSC one, and for
    // the composite monitor, chosen by eye, half as much again.
    private const double TelevisionChromaHertz = 600_000;
    private const double MonitorChromaHertz = 900_000;

    private readonly CompositeDecoder _decoder;
    private float[] _luminance = [];
    private float[] _u = [];
    private float[] _v = [];

    // No brightness, for the monitor, which takes none of it for color, and the color of the line before.
    private float[] _dark = [];
    private float[] _lastU = [];
    private float[] _lastV = [];

    /// <summary>
    ///  Constructs a monitor for one machine's signal.
    /// </summary>
    /// <param name="dotHertz">The dot clock in hertz: more than the subcarrier's frequency.</param>
    /// <param name="television">
    ///  Whether it is a television, which takes fine detail for color, rather than a monitor that keeps it sharp. The
    ///  machine's line must be a whole number of cycles of the subcarrier and a half.
    /// </param>
    public PalMonitor(double dotHertz, bool television)
    {
        IsTelevision = television;

        // The burst is taken to be of the standard size, and the subcarrier to be at its peak at a line's first dot: no
        // document found says where it is.
        _decoder = new(
            dotHertz,
            phase: 0,
            gain: 1,
            SubcarrierHertz,
            VideoHertz,
            television ? TelevisionChromaHertz : MonitorChromaHertz);
    }

    /// <summary>
    ///  Gets whether it is a television, which takes fine detail for color.
    /// </summary>
    public bool IsTelevision { get; }

    /// <summary>
    ///  Turns a plain picture into what the monitor shows.
    /// </summary>
    /// <param name="rgba">The pixels, a row to a scan line, changed in place.</param>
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
            _dark = new float[padded];
            _lastU = new float[width];
            _lastV = new float[width];
        }

        uint last = 0;
        (float y, float u, float v) = CompositeDecoder.Components(last);
        bool odd = false;
        for (int row = 0; row < rgba.Length; row += width * 4)
        {
            Span<byte> line = rgba.Slice(row, width * 4);
            ReadOnlySpan<uint> dots = MemoryMarshal.Cast<byte, uint>(line);

            // On every other line the false U is the opposite, so there the dots' own U is given the other way round and
            // the decoded U turned back. The false V, turned over twice, is the same on all.
            float turn = odd ? -1 : 1;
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
                _u[index] = u * turn;
                _v[index] = v;
            }

            _decoder.Decode(
                IsTelevision ? _luminance : _dark,
                _u,
                _v,
                width,
                out ReadOnlySpan<float> decodedY,
                out ReadOnlySpan<float> decodedU,
                out ReadOnlySpan<float> decodedV);

            for (int x = 0; x < width; x++)
            {
                float hereU = decodedU[x] * turn;
                float hereV = decodedV[x];

                // What is above the first line isn't known, so its color is taken to be this line's.
                float aboveU = row == 0 ? hereU : _lastU[x];
                float aboveV = row == 0 ? hereV : _lastV[x];
                _lastU[x] = hereU;
                _lastV[x] = hereV;
                CompositeDecoder.Show(
                    line,
                    x,
                    IsTelevision ? decodedY[x] : _luminance[x + margin],
                    (hereU + aboveU) / 2,
                    (hereV + aboveV) / 2,
                    _u[x + margin],
                    _v[x + margin]);
            }

            odd = !odd;
        }
    }
}
