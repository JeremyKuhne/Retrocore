// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Atari;

/// <summary>
///  An NTSC Atari's picture through its composite video and a color television, with the false colors of its
///  high-resolution modes (ANTIC modes 2, 3 and F).
/// </summary>
/// <remarks>
///  <para>
///   High-resolution pixels are half a color clock wide, so every other one lit is brightness at the subcarrier's own
///   frequency, and shows as color: one for the even columns and its opposite for the odd. Which two depends on the model,
///   as its video circuits delay the brightness and the color by different amounts. The Altirra Hardware Reference Manual
///   gives the delays as hues past the burst's, measured on an 800, an 800XL and a 130XE (table 118), and the burst's size
///   (6.4). The 400 is taken as the 800, the 1200XL and 600XL as the 800XL, and the 65XE as the 130XE.
///  </para>
///  <para>
///   The color registers' colors are the ones a plain color screen shows, <see cref="AtariPalette"/>'s, as if the set's
///   color and tint were turned to match, and the false colors as strong as that setting makes them, up to
///   <see cref="CompositeDecoder.MostChroma"/>. The manual's own strengths (table 117), before such a setting,
///   are 35.0% of white on an 800, 30.6% on a 400, 23.9% on an 800XL and 23.3% on a 130XE, where the palette has 22%.
///  </para>
///  <para>
///   Table 118 doesn't say which column its hue is for. COMPUTE! does, for a machine of 1983 (July 1983, page 221: even
///   green, odd blue) and for a 130XE (August 1987, page 8: even red, odd blue), and both fit the odd columns.
///  </para>
///  <para>
///   A CTIA's false colors are not a GTIA's (De Re Atari, appendix E). They are taken as swapped, half a color clock on,
///   as owners reported; no document found gives a measurement.
///  </para>
/// </remarks>
public sealed class AtariCompositeVideo
{
    // The angle of the burst in the U-V plane, which the delays count back from.
    private const double BurstDegrees = 180;

    private readonly CompositeDecoder _decoder;
    private readonly float[] _luminance = new float[256];
    private readonly float[] _blue = new float[256];
    private readonly float[] _red = new float[256];
    private readonly float[] _y;
    private readonly float[] _u;
    private readonly float[] _v;

    // The color value of each of the palette's colors.
    private readonly Dictionary<uint, byte> _values = [];

    /// <summary>
    ///  Constructs the video of a model.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="chip">GTIA, or the CTIA of the first 400s and 800s.</param>
    public AtariCompositeVideo(AtariModel model, AtariGraphicsChip chip = AtariGraphicsChip.Gtia)
    {
        // The false color of the odd columns, as degrees of hue past the burst, and half the burst's peak to peak in
        // luminance steps, of which there are 15.
        (double delay, double burst) = model switch
        {
            AtariModel.Atari800 or AtariModel.Atari400 => (170.0, 2.0),
            AtariModel.Atari65XE or AtariModel.Atari130XE => (238.0, 7.0),
            _ => (323.0, 4.0)
        };

        // Dot 0 of the frame is the first half of a color clock, an even column.
        double even = BurstDegrees - delay + (chip == AtariGraphicsChip.Ctia ? 0 : 180);
        _decoder = new(2 * CompositeDecoder.SubcarrierHertz, even, AtariPalette.Saturation / (burst / 15));
        _y = new float[Gtia.FrameWidth + (2 * _decoder.Margin)];
        _u = new float[_y.Length];
        _v = new float[_y.Length];

        for (int color = 0; color < 256; color++)
        {
            (double y, double u, double v) = AtariPalette.Signal((byte)color, AtariVideoStandard.Ntsc);
            _luminance[color] = (float)y;
            _blue[color] = (float)u;
            _red[color] = (float)v;
        }

        uint[] palette = AtariPalette.Create(AtariVideoStandard.Ntsc);
        for (int color = 0; color < palette.Length; color++) { _values.TryAdd(palette[color], (byte)color); }
    }

    /// <summary>
    ///  Turns a frame in the palette's colors into what the television shows.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The frame's pixels are looked up in the palette, so that a machine on a plain color screen does nothing for this.
    ///  </para>
    /// </remarks>
    /// <param name="rgba">The frame's pixels, four bytes each, changed in place.</param>
    /// <param name="adaptive">
    ///  Whether only sustained patterns become color, which leaves text sharp, rather than all fine detail, as on a
    ///  television of the time.
    /// </param>
    public void Show(Span<byte> rgba, bool adaptive)
    {
        int margin = _decoder.Margin;
        uint last = 0xFF000000;
        byte color = _values.GetValueOrDefault(last);
        for (int line = 0; line < Gtia.FrameHeight; line++)
        {
            // The border goes on past the ends of the frame.
            Span<byte> pixels = rgba.Slice(line * Gtia.FrameWidth * 4, Gtia.FrameWidth * 4);
            ReadOnlySpan<uint> row = MemoryMarshal.Cast<byte, uint>(pixels);
            for (int index = 0; index < _y.Length; index++)
            {
                uint pixel = row[Math.Clamp(index - margin, 0, Gtia.FrameWidth - 1)];
                if (pixel != last)
                {
                    // What the chip hasn't drawn yet is black.
                    last = pixel;
                    color = _values.GetValueOrDefault(pixel);
                }

                _y[index] = _luminance[color];
                _u[index] = _blue[color];
                _v[index] = _red[color];
            }

            if (adaptive)
            {
                Range frame = margin..^margin;
                _decoder.DecodeAdaptive(_y.AsSpan(frame), _u.AsSpan(frame), _v.AsSpan(frame), pixels);
            }
            else
            {
                _decoder.Decode(_y, _u, _v, pixels);
            }
        }
    }
}
