// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Desktop;

/// <summary>
///  A machine's picture as its liquid crystal shows it: dots that take a moment to darken and to clear, in the panel's
///  colors and at the contrast chosen.
/// </summary>
/// <remarks>
///  <para>
///   The panel's times are taken as those from a tenth to nine tenths of the way, and the change as exponential. The
///   contrast is a setting, as the machines' own dials make it, from 3, the typical ratio of Hitachi's gray modules
///   (<see cref="CrystalPanel"/> has the book), up; its middle is chosen by eye, as is how far the drive darkens a clear
///   dot against the ground, which no document gives.
///  </para>
/// </remarks>
internal sealed class LiquidCrystal
{
    /// <summary>
    ///  The contrast setting unless another is chosen.
    /// </summary>
    internal const int DefaultContrast = 50;

    // How many times as bright a clear dot is as a dark one, at the least and the most contrast.
    private const double LeastRatio = 3;
    private const double MostRatio = 24;

    // A clear dot's share of the ground's light.
    private const double ClearShare = 0.9;

    // How near dark or clear counts as there, less than a shade.
    private const float Settled = 1f / 1024;

    // From clear to dark, evenly in light.
    private readonly uint[] _shades = new uint[256];
    private float[] _darkness = [];
    private bool[] _dark = [];
    private uint[] _pixels = [];
    private CrystalPanel _panel = CrystalPanel.Model100;
    private int _contrast = DefaultContrast;

    // Whether every dot is as it was driven, and whether every one is to be colored again.
    private bool _settled;
    private bool _recolor;

    /// <summary>
    ///  Creates the Model 100's panel, with no dots yet.
    /// </summary>
    internal LiquidCrystal() => Mix();

    /// <summary>
    ///  Gets or sets the panel.
    /// </summary>
    internal CrystalPanel Panel
    {
        get => _panel;
        set
        {
            if (ReferenceEquals(value, _panel)) { return; }
            _panel = value;
            Mix();
        }
    }

    /// <summary>
    ///  Gets or sets the contrast, from 0 to 100, each step of which darkens the dark dots by the same ratio.
    /// </summary>
    internal int Contrast
    {
        get => _contrast;
        set
        {
            int contrast = Math.Clamp(value, 0, 100);
            if (contrast == _contrast) { return; }
            _contrast = contrast;
            Mix();
        }
    }

    /// <summary>
    ///  Gets the color of the ground between dots, an RGBA pixel with red in the low byte.
    /// </summary>
    internal uint Ground { get; private set; }

    /// <summary>
    ///  Gets the panel as it looks now, an RGBA pixel to a dot.
    /// </summary>
    internal ReadOnlySpan<byte> Pixels => MemoryMarshal.AsBytes<uint>(_pixels);

    /// <summary>
    ///  Drives the panel with a frame, which its dots go to as <see cref="Step"/> passes time. The first frame, or one of
    ///  another size, shows at once.
    /// </summary>
    /// <param name="frame">The machine's frame, four bytes a dot, in which a dark dot's green is under half.</param>
    internal void Drive(ReadOnlySpan<byte> frame)
    {
        ReadOnlySpan<uint> dots = MemoryMarshal.Cast<byte, uint>(frame);
        bool first = _dark.Length != dots.Length;
        if (first)
        {
            _dark = new bool[dots.Length];
            _darkness = new float[dots.Length];
            _pixels = new uint[dots.Length];
            _recolor = true;
            _settled = false;
        }

        for (int at = 0; at < dots.Length; at++)
        {
            bool dark = ((dots[at] >> 8) & 0xFF) < 0x80;
            if (dark == _dark[at]) { continue; }
            _dark[at] = dark;
            _settled = false;
            if (first) { _darkness[at] = 1; }
        }
    }

    /// <summary>
    ///  Forgets the panel's dots, so the next frame shows at once.
    /// </summary>
    internal void Forget() => _dark = [];

    /// <summary>
    ///  Passes time.
    /// </summary>
    /// <param name="elapsed">The time since the last step.</param>
    /// <returns>Whether <see cref="Pixels"/> may have changed.</returns>
    internal bool Step(TimeSpan elapsed)
    {
        if (_settled || _dark.Length == 0) { return false; }
        float darkening = Left(elapsed / _panel.Darkening);
        float clearing = Left(elapsed / _panel.Clearing);
        bool settled = true;
        for (int at = 0; at < _dark.Length; at++)
        {
            float to = _dark[at] ? 1 : 0;
            float away = _darkness[at] - to;

            // Most dots are at rest.
            if (away == 0 && !_recolor) { continue; }
            away *= _dark[at] ? darkening : clearing;
            if (Math.Abs(away) < Settled) { away = 0; }
            else { settled = false; }

            _darkness[at] = to + away;
            _pixels[at] = _shades[(int)((_darkness[at] * 255) + 0.5f)];
        }

        _recolor = false;
        _settled = settled;
        return true;
    }

    // The share of a change still to come. An exponential takes ln 9 of its time constants from a tenth to nine tenths.
    private static float Left(double times) => (float)Math.Exp(-Math.Max(0, times) * Math.Log(9));

    // Mixes the panel's colors, which dots at rest take too at the next step.
    private void Mix()
    {
        (double Red, double Green, double Blue) clear = Light(_panel.Clear);
        (double Red, double Green, double Blue) dark = Light(_panel.Dark);
        double ratio = LeastRatio * Math.Pow(MostRatio / LeastRatio, _contrast / 100.0);
        double times = Luminance(clear) / ratio / Luminance(dark);
        for (int shade = 0; shade < _shades.Length; shade++)
        {
            double part = shade / 255.0;
            _shades[shade] = Pixel(
                clear.Red + (((dark.Red * times) - clear.Red) * part),
                clear.Green + (((dark.Green * times) - clear.Green) * part),
                clear.Blue + (((dark.Blue * times) - clear.Blue) * part));
        }

        Ground = Pixel(clear.Red / ClearShare, clear.Green / ClearShare, clear.Blue / ClearShare);
        _recolor = true;
        _settled = false;
    }

    // Light's luminance, by sRGB's primaries (IEC 61966-2-1), as are its transfer function and its inverse here.
    private static double Luminance((double Red, double Green, double Blue) light) =>
        (0.2126 * light.Red) + (0.7152 * light.Green) + (0.0722 * light.Blue);

    private static (double Red, double Green, double Blue) Light((byte Red, byte Green, byte Blue) color) =>
        (Light(color.Red), Light(color.Green), Light(color.Blue));

    private static double Light(byte part)
    {
        double value = part / 255.0;
        return value <= 0.04045 ? value / 12.92 : Math.Pow((value + 0.055) / 1.055, 2.4);
    }

    private static uint Pixel(double red, double green, double blue) =>
        0xFF00_0000 | Value(red) | (Value(green) << 8) | (Value(blue) << 16);

    private static uint Value(double light)
    {
        light = Math.Clamp(light, 0, 1);
        return (uint)Math.Round((light <= 0.0031308 ? light * 12.92 : (1.055 * Math.Pow(light, 1 / 2.4)) - 0.055) * 255);
    }
}
