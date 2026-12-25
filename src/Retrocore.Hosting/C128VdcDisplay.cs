// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Hosting;

/// <summary>
///  The 128's second display: the VDC's 80-column RGBI picture, as a 1902 monitor shows it switched to 80 columns.
/// </summary>
/// <remarks>
///  <para>
///   The VDC drives four TTL lines, red, green, blue and intensity (the Programmer's Reference Guide's RGBI port), so
///   each dot is one of 16 colours. A colour gun is lit to two-thirds by its line and the intensity line adds the last
///   third to all three, as digital RGBI monitors light them. That makes red and green without intensity dark yellow,
///   as the System Guide's 80-column colour table names it, not the brown some monitors made of it.
///  </para>
/// </remarks>
/// <param name="vdc">The VDC.</param>
internal sealed class C128VdcDisplay(C128Vdc vdc) : IDisplay
{
    // A gun lit by its colour line, and the part the intensity line adds.
    private const byte Gun = 0xAA;
    private const byte Intensity = 0x55;

    private byte[] _indices = [];
    private byte[] _pixels = [];
    private string _monitor = DebugScreens.Color;

    /// <inheritdoc/>
    public string Id => "vdc";

    /// <inheritdoc/>
    public string Name => "80 columns";

    /// <inheritdoc/>
    public DisplayKind Kind => DisplayKind.Raster;

    // The picture's size until the kernal or CP/M's BIOS programs the VDC, whose registers power up as 0: blank, the
    // size of its 80 columns of 8 dots by 25 rows of 8 lines. Its text has no rows until then.
    private const int BlankWidth = 640;
    private const int BlankHeight = 200;

    /// <inheritdoc/>
    public (int Width, int Height) Size => Programmed ? (vdc.Width, vdc.Height) : (BlankWidth, BlankHeight);

    // Whether the VDC's registers give a picture with dots in it yet.
    private bool Programmed => vdc.Width > 0 && vdc.Height > 0;

    /// <inheritdoc/>
    public JsonObject State() => new()
    {
        ["columns"] = Programmed ? vdc.Columns : BlankWidth / 8,
        ["rows"] = vdc.ReadTextScreen().ToJsonArray(),
        ["video"] = Video(),
        ["screen"] = _monitor,
        ["screens"] = Monitors.ToJsonArray()
    };

    /// <inheritdoc/>
    public ReadOnlySpan<byte> Render()
    {
        (int width, int height) = Size;
        int dots = width * height;
        if (_indices.Length != dots)
        {
            _indices = new byte[dots];
            _pixels = new byte[dots * 4];
        }

        if (Programmed)
        {
            vdc.Render(_indices);
        }
        else
        {
            _indices.AsSpan().Clear();
        }

        for (int dot = 0; dot < dots; dot++)
        {
            int colour = _indices[dot];
            byte bright = (colour & 1) != 0 ? Intensity : (byte)0;
            int pixel = dot * 4;
            _pixels[pixel] = (byte)(((colour & 8) != 0 ? Gun : 0) + bright);
            _pixels[pixel + 1] = (byte)(((colour & 4) != 0 ? Gun : 0) + bright);
            _pixels[pixel + 2] = (byte)(((colour & 2) != 0 ? Gun : 0) + bright);
            _pixels[pixel + 3] = 0xFF;
        }

        DebugScreens.Show(_pixels, _monitor);
        return _pixels;
    }

    /// <inheritdoc/>
    public JsonObject? Video() => new()
    {
        ["width"] = Size.Width,
        ["height"] = Size.Height,
        ["pixelFormat"] = "rgba"
    };

    /// <inheritdoc/>
    public IReadOnlyList<string> Monitors => DebugScreens.WithColor;

    /// <inheritdoc/>
    public string Monitor
    {
        get => _monitor;
        set => _monitor = DebugScreens.Require(value, Monitors);
    }

    /// <summary>
    ///  Reads the VDC's <c>visibleText</c>: its rows as the characters their glyphs draw, so BASIC's screen codes and
    ///  CP/M's ASCII both read as text.
    /// </summary>
    /// <param name="surface">The requested text surface.</param>
    /// <returns>The VDC's text, or null for any other surface.</returns>
    public DebugTextSurface? ReadTextSurface(string surface)
    {
        if (surface != "visibleText") { return null; }
        string[] rows = vdc.ReadTextScreen();
        return new(DebugMachines.C128, Model: null, "text", Programmed ? vdc.Columns : BlankWidth / 8, rows.Length, FirstRow: 0, rows, "displayRows");
    }

    /// <inheritdoc/>
    public int ScanLines => 0;

    /// <inheritdoc/>
    public bool HasBeam => false;

    /// <inheritdoc/>
    public int BeamLines => 0;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The VDC's rate is whatever its registers make it, which is not worked out here.
    ///  </para>
    /// </remarks>
    public double FramesPerSecond => 0;
}
