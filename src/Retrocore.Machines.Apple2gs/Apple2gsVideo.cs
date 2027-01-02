// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The Apple IIgs's video on its RGB monitor or, from the composite output, on a color television: the IIe's modes as
///  the Mega II scans them from the slow RAM, and the Video Graphics Controller's Super Hi-Res, colored text and border.
/// </summary>
/// <remarks>
///  <para>
///   Designed from [1 ch. 4], by the numbers of <c>docs/AppleIIgsHardware.md</c>. Each byte is fetched at the start of
///   its Mega II cycle, before the processor's access in the same cycle, from the address the IIe's video fetches. The
///   16 colors are those of [4 IIgs #63, Table 1]. A lit hi-res dot between dark ones is colored and lit neighbors are
///   white [1 ch. 4, Table 4-15]. The book has every dark dot black, on an NTSC monitor, and says nothing of the RGB
///   one; this model fills a dark dot between two colored ones, as <see cref="Apple2Monitor.ColorRgb"/> does.
///  </para>
///  <para>
///   The frame is this model's choice, as the documents don't give the border's size: 704 pixels by 240 lines, room for
///   Super Hi-Res's 640 by 200 with 32 pixels and 20 lines of border around it. The IIe's 560 dots take as long as the
///   640 pixels; they are shown one to a pixel in the middle, with a wider border, rather than resampled. Their 192
///   lines start where the 200 do.
///  </para>
///  <para>
///   A Super Hi-Res line's control byte is read as its 65 cycles start, at the right border of the line above, and
///   its interrupt set then [1 ch. 4, Figure 4-2]. The palette and the line's mode, Super Hi-Res or the IIe's, are
///   taken as its pixels start; the documents give neither's moment. Its pixels are fetched four bytes in a cycle.
///   Color Fill on a line that starts with color 0, which [1 ch. 4] has undetermined, starts with the palette's color
///   0.
///  </para>
///  <para>
///   Not modeled: the other map of the Super Hi-Res buffer that [1 ch. 4, Table 4-17] gives the RAM while bits 7 and 6
///   of the New-Video register are both clear. Here the buffer is always linear.
///  </para>
/// </remarks>
public sealed partial class Apple2gsVideo : IVideoSource
{
    /// <summary>
    ///  The frame's width in pixels.
    /// </summary>
    public const int Width = 704;

    /// <summary>
    ///  The frame's height in lines.
    /// </summary>
    public const int Height = 240;

    /// <summary>
    ///  The IIe modes' left edge in the frame.
    /// </summary>
    public const int DisplayLeft = (Width - Apple2Video.Width) / 2;

    /// <summary>
    ///  The display's first line in the frame.
    /// </summary>
    public const int DisplayTop = 20;

    /// <summary>
    ///  The size of the Mega II's character generator: 256 characters of eight lines for each of eight languages.
    /// </summary>
    public const int CharacterRomSize = LanguageSize * Languages;

    private const int Languages = 8;
    private const int LanguageSize = 256 * 8;
    private const int Columns = 40;
    private const int Rows = Apple2Video.Height;
    private const int FirstColumnCycle = 25;

    // Super Hi-Res's 640 pixels take the 40 displayed cycles.
    private const int PixelsPerCycle = 16;
    private const int ActiveLeft = (Width - (Columns * PixelsPerCycle)) / 2;
    private const byte SuperHiRes = 0x80;
    private const int SuperHiResRows = 200;
    private const int SuperHiResPixels = 0x1_2000;
    private const int SuperHiResControls = 0x1_9D00;
    private const int SuperHiResPalettes = 0x1_9E00;
    private const int BytesPerCycle = 4;
    private const int BytesPerRow = Columns * BytesPerCycle;
    private const int BytesPerPalette = 32;
    private const byte Narrow = 0x80;
    private const byte InterruptOnLine = 0x40;
    private const byte ColorFill = 0x20;
    private const byte MonochromeDoubleHiRes = 0x20;

    // The characters flash about every 16 frames, as the IIe's do.
    private const int FlashShift = 4;
    private readonly MegaII _megaII;
    private readonly Apple2gsClock _clock;
    private readonly Apple2LineRenderer[] _lines = new Apple2LineRenderer[Languages];
    private readonly byte[] _main = new byte[Columns * Rows];
    private readonly byte[] _auxiliary = new byte[Columns * Rows];
    private readonly Apple2Switches[] _switches = new Apple2Switches[Columns * Rows];
    private readonly bool[] _flash = new bool[Columns * Rows];
    private readonly byte[] _textColors = new byte[Columns * Rows];
    private readonly byte[] _newVideo = new byte[Columns * Rows];
    private readonly int[] _languages = new int[Rows];
    private readonly byte[] _superHiRes = new byte[SuperHiResRows * BytesPerRow];
    private readonly byte[] _palettes = new byte[SuperHiResRows * BytesPerPalette];
    private readonly byte[] _controls = new byte[SuperHiResRows];
    private readonly bool[] _isSuperHiRes = new bool[SuperHiResRows];
    private readonly byte[] _borders = new byte[Apple2gsClock.CyclesPerLine * Apple2gsClock.LinesPerFrame];

    /// <summary>
    ///  Creates the video.
    /// </summary>
    /// <param name="megaII">The slow RAM, the switches and the registers.</param>
    /// <param name="clock">The clock whose cycles and lines the scan follows.</param>
    /// <param name="characters">
    ///  The Mega II's character generator, <see cref="CharacterRomSize"/> bytes, or empty for text with no characters.
    /// </param>
    /// <exception cref="ArgumentException"><paramref name="characters"/> is the wrong size.</exception>
    internal Apple2gsVideo(MegaII megaII, Apple2gsClock clock, ReadOnlySpan<byte> characters)
    {
        if (characters.Length is not (0 or CharacterRomSize))
        {
            throw new ArgumentException(
                $"The character generator is {CharacterRomSize} bytes, not {characters.Length}.",
                nameof(characters));
        }

        _megaII = megaII;
        _clock = clock;
        byte[] glyphs = new byte[LanguageSize];
        for (int language = 0; language < Languages; language++)
        {
            // The Mega II lights a dot whose bit is set, the IIe's character ROMs one whose bit is clear.
            glyphs.AsSpan().Fill(0xFF);
            for (int i = 0; i < glyphs.Length && !characters.IsEmpty; i++)
            {
                glyphs[i] = (byte)~characters[(language * LanguageSize) + i];
            }

            _lines[language] = new(glyphs, Palette) { Monitor = Apple2Monitor.ColorRgb };
        }
    }

    /// <summary>
    ///  Gets or sets the monitor the video is shown on.
    /// </summary>
    public Apple2gsMonitor Monitor { get; set; }

    /// <summary>
    ///  Gets or sets whether hi-res has the brighter colors of a IIe on a composite monitor rather than the IIgs's own.
    /// </summary>
    public bool HasIIeHiresColors
    {
        get => _lines[0].HasCompositeHiresColors;
        set
        {
            foreach (Apple2LineRenderer lines in _lines) { lines.HasCompositeHiresColors = value; }
        }
    }

    /// <summary>
    ///  Gets whether the Super Hi-Res screen is shown with 640 dots across, as its middle line's control byte says,
    ///  whose pointer moves by a dot of the frame rather than by two.
    /// </summary>
    public bool ShowsNarrowDots =>
        (_megaII.NewVideo & SuperHiRes) != 0 && (_megaII.Ram[SuperHiResControls + (SuperHiResRows / 2)] & Narrow) != 0;

    /// <summary>
    ///  Gets the byte the video fetched from main memory in this Mega II cycle, which a read of a switch with no
    ///  state to give sees.
    /// </summary>
    internal byte FloatingBus { get; private set; }

    /// <inheritdoc/>
    int IVideoSource.Width => Width;

    /// <inheritdoc/>
    int IVideoSource.Height => Height;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The fast cycles that fit in a frame. A program takes fewer, as its slow cycles are longer.
    ///  </para>
    /// </remarks>
    int IVideoSource.CyclesPerFrame => Apple2gsClock.PeriodsPerFrame / Apple2gsClock.FastCyclePeriods;

    /// <summary>
    ///  Fetches a Mega II cycle's bytes, at its start.
    /// </summary>
    internal void Scan()
    {
        int frameCycle = (_clock.Line * Apple2gsClock.CyclesPerLine) + _clock.LineCycle;
        _borders[frameCycle] = _megaII.Vgc.BorderColor;
        ushort address = Apple2Video.FetchAddressAt(frameCycle, _megaII.Switches, out int cell);
        ReadOnlySpan<byte> ram = _megaII.Ram;
        byte main = ram[address];
        FloatingBus = main;
        if (_clock.LineCycle == FirstColumnCycle) { _isGray[_clock.Line] = IsGray; }
        if (_clock.Line < SuperHiResRows) { ScanSuperHiRes(_clock.Line, _clock.LineCycle, ram); }
        if (cell < 0) { return; }
        _main[cell] = main;
        _auxiliary[cell] = ram[0x1_0000 | address];
        _switches[cell] = _megaII.Switches;
        _flash[cell] = FlashPhase;
        _textColors[cell] = _megaII.Vgc.TextColor;
        _newVideo[cell] = _megaII.NewVideo;
        _languages[cell / Columns] = _megaII.Vgc.CharacterLanguage;
    }

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        Span<byte> textColors = stackalloc byte[Columns];
        Span<byte> newVideo = stackalloc byte[Columns];
        Span<Apple2Switches> switches = stackalloc Apple2Switches[Columns];
        Span<bool> flash = stackalloc bool[Columns];
        textColors.Fill(_megaII.Vgc.TextColor);
        newVideo.Fill(_megaII.NewVideo);
        switches.Fill(_megaII.Switches);
        flash.Fill(FlashPhase);
        for (int line = 0; line < Height; line++)
        {
            Span<byte> output = pixels.Slice(line * Width * 4, Width * 4);
            RenderBorder(output, line, scanned);
            int row = line - DisplayTop;
            if (row is >= 0 and < SuperHiResRows
                && (scanned ? _isSuperHiRes[row] : (_megaII.NewVideo & SuperHiRes) != 0))
            {
                output = output.Slice(ActiveLeft * 4, Columns * PixelsPerCycle * 4);
                RenderSuperHiRes(output, row, scanned);
                continue;
            }

            if (row is < 0 or >= Rows) { continue; }
            output = output.Slice(DisplayLeft * 4, Apple2Video.Width * 4);
            if (scanned)
            {
                int first = row * Columns;
                RenderRow(
                    output,
                    row,
                    _languages[row],
                    _main.AsSpan(first, Columns),
                    _auxiliary.AsSpan(first, Columns),
                    _switches.AsSpan(first, Columns),
                    _flash.AsSpan(first, Columns),
                    _textColors.AsSpan(first, Columns),
                    _newVideo.AsSpan(first, Columns));

                continue;
            }

            int frameCycle = (row * Apple2gsClock.CyclesPerLine) + FirstColumnCycle;
            int address = Apple2Video.FetchAddressAt(frameCycle, _megaII.Switches, out _);
            ReadOnlySpan<byte> ram = _megaII.Ram;
            RenderRow(
                output,
                row,
                _megaII.Vgc.CharacterLanguage,
                ram.Slice(address, Columns),
                ram.Slice(0x1_0000 | address, Columns),
                switches,
                flash,
                textColors,
                newVideo);
        }

        switch (Monitor)
        {
            case Apple2gsMonitor.Blended:
                Blend(pixels, scanned);
                break;
            case Apple2gsMonitor.Television:
                ShowOnTelevision(pixels, scanned);
                break;
        }
    }

    // A cycle of one of the 200 lines, whose control byte, palette and pixels are at $E1/9D00, $E1/9E00 and $E1/2000
    // [1 ch. 4, Figure 4-18].
    private void ScanSuperHiRes(int row, int lineCycle, ReadOnlySpan<byte> ram)
    {
        bool isOn = (_megaII.NewVideo & SuperHiRes) != 0;
        if (lineCycle == 0)
        {
            _controls[row] = ram[SuperHiResControls + row];
            if (isOn && (_controls[row] & InterruptOnLine) != 0) { _megaII.Vgc.StartInterruptingLine(); }
        }

        int column = lineCycle - FirstColumnCycle;
        if (column < 0) { return; }
        if (column == 0)
        {
            _isSuperHiRes[row] = isOn;
            ram.Slice(PaletteAddress(_controls[row]), BytesPerPalette)
                .CopyTo(_palettes.AsSpan(row * BytesPerPalette));
        }

        if (!_isSuperHiRes[row]) { return; }
        int start = (row * BytesPerRow) + (column * BytesPerCycle);
        ram.Slice(SuperHiResPixels + start, BytesPerCycle).CopyTo(_superHiRes.AsSpan(start));
    }

    private static int PaletteAddress(byte control) => SuperHiResPalettes + ((control & 0x0F) * BytesPerPalette);

    private void RenderSuperHiRes(Span<byte> pixels, int row, bool scanned)
    {
        ReadOnlySpan<byte> ram = _megaII.Ram;
        byte control = scanned ? _controls[row] : ram[SuperHiResControls + row];
        int start = row * BytesPerRow;
        ReadOnlySpan<byte> data = scanned
            ? _superHiRes.AsSpan(start, BytesPerRow)
            : ram.Slice(SuperHiResPixels + start, BytesPerRow);

        ReadOnlySpan<byte> palette = scanned
            ? _palettes.AsSpan(row * BytesPerPalette, BytesPerPalette)
            : ram.Slice(PaletteAddress(control), BytesPerPalette);

        // A color is $0RGB, low byte first [1 ch. 4, Figure 4-20].
        Span<byte> colors = stackalloc byte[16 * 4];
        for (int i = 0; i < 16; i++)
        {
            byte greenBlue = palette[i * 2];
            colors[i * 4] = (byte)((palette[(i * 2) + 1] & 0x0F) * 0x11);
            colors[(i * 4) + 1] = (byte)((greenBlue >> 4) * 0x11);
            colors[(i * 4) + 2] = (byte)((greenBlue & 0x0F) * 0x11);
            colors[(i * 4) + 3] = 0xFF;
        }

        if ((control & Narrow) != 0)
        {
            // Each of a byte's four pixels has its own four colors of the palette [1 ch. 4, Table 4-21].
            ReadOnlySpan<byte> groups = [8, 12, 0, 4];
            for (int x = 0; x < BytesPerRow * 4; x++)
            {
                int value = (data[x >> 2] >> (6 - ((x & 3) * 2))) & 3;
                colors.Slice((groups[x & 3] + value) * 4, 4).CopyTo(pixels[(x * 4)..]);
            }

            return;
        }

        int color = 0;
        for (int x = 0; x < BytesPerRow * 2; x++)
        {
            int value = (x & 1) == 0 ? data[x >> 1] >> 4 : data[x >> 1] & 0x0F;
            if (value != 0 || (control & ColorFill) == 0) { color = value; }
            colors.Slice(color * 4, 4).CopyTo(pixels[(x * 8)..]);
            colors.Slice(color * 4, 4).CopyTo(pixels[((x * 8) + 4)..]);
        }
    }

    private bool FlashPhase => ((_clock.Blankings >> FlashShift) & 1) != 0;

    private void RenderRow(
        Span<byte> pixels,
        int row,
        int language,
        ReadOnlySpan<byte> main,
        ReadOnlySpan<byte> auxiliary,
        ReadOnlySpan<Apple2Switches> switches,
        ReadOnlySpan<bool> flash,
        ReadOnlySpan<byte> textColors,
        ReadOnlySpan<byte> newVideo)
    {
        _lines[language].Render(pixels, row, main, auxiliary, switches, flash, textColors);
        const Apple2Switches DoubleHiRes = Apple2Switches.HiRes | Apple2Switches.Column80 | Apple2Switches.DoubleHiRes;
        for (int column = 0; column < Columns; column++)
        {
            Span<byte> cell = pixels.Slice(column * 14 * 4, 14 * 4);
            bool monochrome = (newVideo[column] & MonochromeDoubleHiRes) != 0
                && (switches[column] & DoubleHiRes) == DoubleHiRes
                && !Apple2LineRenderer.IsText(switches[column], row);

            if (!monochrome) { continue; }
            for (int dot = 0; dot < 14; dot++)
            {
                int source = dot < 7 ? auxiliary[column] : main[column];
                SetPixel(cell, dot, ((source >> (dot % 7)) & 1) != 0 ? 15 : 0);
            }
        }
    }

    // The border of a line of the frame, whose top lines are the end of the scan's blanking, and the display's place on
    // it. The border right of the display is scanned at the start of the next line's 65 cycles.
    private void RenderBorder(Span<byte> pixels, int line, bool scanned)
    {
        int start = (ScanLine(line) * Apple2gsClock.CyclesPerLine) + FirstColumnCycle - (ActiveLeft / PixelsPerCycle);
        for (int x = 0; x < Width; x++)
        {
            int cycle = start + (x / PixelsPerCycle);
            SetPixel(pixels, x, scanned ? _borders[cycle % _borders.Length] : _megaII.Vgc.BorderColor);
        }
    }

    // The scan's line that a line of the frame shows.
    private static int ScanLine(int line) =>
        line < DisplayTop ? line - DisplayTop + Apple2gsClock.LinesPerFrame : line - DisplayTop;

    private static void SetPixel(Span<byte> pixels, int position, int color) =>
        Palette.Slice(color * 4, 4).CopyTo(pixels.Slice(position * 4, 4));

    // [4 IIgs #63, Table 1]: black, deep red, dark blue, purple, dark green, dark gray, medium blue, light blue, brown,
    // orange, light gray, pink, light green, yellow, aquamarine and white, four bits of each of red, green and blue.
    private static ReadOnlySpan<byte> Palette =>
    [
        0x00, 0x00, 0x00, 0xFF, 0xDD, 0x00, 0x33, 0xFF, 0x00, 0x00, 0x99, 0xFF, 0xDD, 0x22, 0xDD, 0xFF,
        0x00, 0x77, 0x22, 0xFF, 0x55, 0x55, 0x55, 0xFF, 0x22, 0x22, 0xFF, 0xFF, 0x66, 0xAA, 0xFF, 0xFF,
        0x88, 0x55, 0x00, 0xFF, 0xFF, 0x66, 0x00, 0xFF, 0xAA, 0xAA, 0xAA, 0xFF, 0xFF, 0x99, 0x88, 0xFF,
        0x11, 0xDD, 0x00, 0xFF, 0xFF, 0xFF, 0x00, 0xFF, 0x44, 0xFF, 0x99, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF
    ];
}
