// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Coco;

/// <summary>
///  The CoCo 3's video from the GIME: the CoCo 1 and 2's VDG modes through the palette, and its own text (32 to 80
///  columns, with attributes) and graphics (16 to 160 bytes a row, 2, 4 or 16 colors).
/// </summary>
/// <remarks>
///  <para>
///   A field is 263 lines of 114 time units, one more than the VDG's 262, added to the bottom border before field
///   sync. The lines-per-field bits (<c>$FF99</c> bits 6-5) end the top border after 25, 23 or 8 lines and the body
///   after 192, 200 or 225; at 10 neither ends, so a field set to it at its start is all border, and a body it is set
///   in runs on to the retrace at line 244. HS goes low for the last 8 units of each line. FS falls in line 245,
///   whatever the active area, and rises in line 249, the last of vertical retrace, each at the vertical border
///   interrupt's point in its line, as MAME's GIME has it. The horizontal border interrupt fires as each line starts,
///   when HS rises, and the vertical border interrupt 21 units into the first line of the bottom border, 13 in the
///   wide modes ($FF99 bit 2): MAME's 1986 GIME raises it 225 or 161 dots (of eight a unit; two more at high
///   resolution) after HS falls, eight units before the line starts, and the CPU sees it at the end of the unit it
///   falls in.
///  </para>
///  <para>
///   The compatible mode (INIT0 bit 7) and the video base ($FF9D-$FF9E) are latched as each field starts. Each line's
///   border, palette and $FF98's burst phase and monochrome bits are captured as it starts, the bits with its color
///   burst. A body line's picture is captured as the picture starts, 46 VDG clocks (23 units) after HS rises in the
///   GIME's narrow modes, 30 (15 units) in its wide ones and 33 (16.5 units, so at 16, as a write's cycle ends on a
///   whole unit) in the compatible mode: the GIME's graphics bit, lines per row, resolution and horizontal offset,
///   PIA 1's other VDG mode bits, the SAM's mode, the line within its character row and the bytes it shows. A write
///   through the bus whose cycle ends by then changes the line's picture, and a later one the next line's. gime.cpp
///   takes $FF98's graphics bit, $FF99's resolution and $FF9F there too, as it records the line before any later
///   change to them; in the GIME's modes it takes the lines per row as its first recording of the line's picture
///   finds them, and in the compatible mode the lines per row, the VDG's other mode bits and the SAM's mode as each
///   recording finds them, each at the line's end unless a write recorded the line sooner. Taking those at the
///   picture's start is this class's simplification, as is the compatible mode's border taking the VDG's mode the
///   picture does; gime.cpp applies the burst phase and monochrome bits to the whole frame. Writes within a line that
///   change a palette entry, the border ($FF9A) in the GIME's modes, or the color set (PIA 1's CSS bit) in the
///   compatible mode are kept with the dot the beam reached, up to 32 a line, and show from there, as gime.cpp shows
///   them; it places the border and the color set at the dot too, but a palette change at the start of the byte being
///   fetched. Changes past the 32nd take effect at the next line. Colors are the palette's 6-bit values, shown as a
///   composite or an RGB monitor would show them. The frame shows lines -4 to 244, the field before's last four and
///   this field's to the retrace; its width is 640 dots inside a 32-dot border. Wide modes (40 and 80 columns, 20,
///   40, 80 and 160 bytes a row) fill the 640 dots, and the others, like the compatible modes, the middle 512.
///  </para>
///  <para>
///   The behavior is MAME's <c>gime.cpp</c> (BSD-3-Clause, copyright holders Nathan Woods; mamedev/mame master at
///   <c>caca3844</c>), which records John Kowalski's (SockMaster's), Tepolt's and others' measurements; each method
///   says what it takes from there.
///  </para>
/// </remarks>
public sealed class Coco3Video : IVideoSource, ICharacterSet
{
    private const int MaximumBytes = 160;
    private const int BorderX = 32;
    private const int FirstRowLine = -4;
    private const int Rows = RetraceLine - FirstRowLine + 1;
    private const int RetraceLine = 244;
    private const int FieldSyncLine = 245;
    private const int FieldSyncRiseLine = 249;
    private const int HsyncLowUnit = CocoTiming.UnitsPerLine - 8;
    private const int VerticalBorderUnit = 21;
    private const int WideVerticalBorderUnit = 13;
    private const int Never = int.MaxValue;
    private const int MaximumWrites = 32;
    private const int BorderWrite = 16;
    private const int ColorSetWrite = 17;
    private const int PictureUnit = 23;
    private const int WidePictureUnit = 15;
    private const int CompatiblePictureUnit = 16;

    // The composite monitor's colors for the 64 values, 0xRRGGBB, from gime.cpp's get_composite_color.
    private static readonly uint[] s_composite =
    [
        0x000000, 0x004c00, 0x004300, 0x0a3100, 0x2f1b00, 0x550100, 0x6c0000, 0x770006,
        0x71004b, 0x5c008b, 0x3b00b8, 0x1100ca, 0x001499, 0x002c62, 0x004011, 0x004b00,
        0x2d2d2d, 0x069800, 0x288f00, 0x537d00, 0x786700, 0xa04c00, 0xb63402, 0xc3224c,
        0xbd1693, 0xa814d5, 0x881cfe, 0x5e2cff, 0x105ee9, 0x0076b2, 0x008b60, 0x009618,
        0x747474, 0x41d714, 0x62cf00, 0x8ebd00, 0xb4a700, 0xdd8c01, 0xf5733a, 0xfe6085,
        0xfd53ce, 0xe950ff, 0xc958ff, 0x9e67ff, 0x4e9aff, 0x36b3f7, 0x26c9a3, 0x2bd558,
        0xfdfdfe, 0x88e85a, 0xa1e03f, 0xbed238, 0xd8c342, 0xf1b161, 0xfea08d, 0xfe95bf,
        0xfd8ef1, 0xef8eff, 0xd895ff, 0xb9a1ff, 0x86c4ff, 0x78d4f2, 0x71e2b6, 0xffffff
    ];

    // The same with the color burst's phase inverted ($FF98 bit 5), from get_composite_color's composite_palette_180.
    private static readonly uint[] s_compositeInverted =
    [
        0x000000, 0x5a0e5a, 0x4f0c4f, 0x360f40, 0x0d213c, 0x003334, 0x004141, 0x004943,
        0x005409, 0x005600, 0x114c00, 0x263700, 0x392500, 0x491d00, 0x4f0f3e, 0x590e59,
        0x2d2d2d, 0xb11fb7, 0x9932c1, 0x7248c5, 0x4a5bc2, 0x1a6eba, 0x0077a9, 0x008c62,
        0x009619, 0x039700, 0x238f00, 0x467800, 0x9c4e00, 0xb23c00, 0xb92e59, 0xb6209e,
        0x747474, 0xe852ff, 0xcd60ff, 0xa677ff, 0x7d8aff, 0x4d9eff, 0x32b4ed, 0x29c7a2,
        0x2ad459, 0x39d223, 0x50c11a, 0x72a911, 0xcf831e, 0xf47733, 0xff5f85, 0xfe54d1,
        0xfdfdfc, 0xef8fff, 0xd697ff, 0xb8a4ff, 0x9eb3ff, 0x86c6ff, 0x76d4e7, 0x74ddb3,
        0x77e683, 0x80e170, 0x92d56b, 0xacc466, 0xeaac71, 0xffa385, 0xff95c1, 0xffffff
    ];

    private static readonly uint[] s_rgbColors = BuildRgbColors();
    private static readonly uint[] s_compositeColors = BuildCompositeColors(s_composite, gray: false);
    private static readonly uint[] s_compositeInvertedColors = BuildCompositeColors(s_compositeInverted, gray: false);
    private static readonly uint[] s_compositeGrayColors = BuildCompositeColors(s_composite, gray: true);
    private static readonly uint[] s_compositeInvertedGrayColors = BuildCompositeColors(s_compositeInverted, gray: true);

    private readonly CocoBus _bus;
    private readonly CocoGime _gime;
    private readonly bool _rgb;
    private readonly CocoArtifactColors _artifacts;
    private CocoCompositeDecoder? _composite;
    private uint[]? _artifactLine;
    private readonly uint[] _artifactColors = new uint[128];
    private uint _artifactOff;
    private uint _artifactOn;
    private bool _artifactReverse;
    private readonly uint[] _quarterColors = new uint[1024];
    private readonly uint[] _quarterPalette = new uint[4];
    private bool _quarterReverse;
    private readonly LineState[] _lines = new LineState[CocoTiming.Coco3LinesPerField];
    private readonly bool[] _body = new bool[CocoTiming.Coco3LinesPerField];
    private readonly byte[] _lineBytes = new byte[CocoTiming.Coco3LinesPerField * MaximumBytes];
    private readonly uint[] _linePalettes = new uint[CocoTiming.Coco3LinesPerField * 16];
    private readonly uint[] _lineBorders = new uint[CocoTiming.Coco3LinesPerField];
    private readonly int[] _writes = new int[CocoTiming.Coco3LinesPerField * MaximumWrites];
    private readonly byte[] _writeCounts = new byte[CocoTiming.Coco3LinesPerField];
    private readonly uint[] _segment = new uint[640 + (2 * BorderX)];
    private readonly byte[] _beamPalette = new byte[16];
    private byte _beamBorder;
    private bool _beamColorSet;
    private bool _picturePending;
    private int _unit;
    private int _line;
    private Coco3Scan _scan;
    private int _verticalBorderUnit = -1;
    private int _fieldSyncUnit = -1;

    /// <summary>
    ///  Builds the video for a bus.
    /// </summary>
    /// <param name="bus">The bus, for RAM, the SAM and PIA 1.</param>
    /// <param name="gime">The GIME.</param>
    /// <param name="rgb">Whether the monitor is the RGB one rather than composite.</param>
    /// <param name="artifacts">
    ///  The artifact colors a composite monitor shows in two-color graphics, and at 512 and 640 dots in four colors.
    /// </param>
    internal Coco3Video(CocoBus bus, CocoGime gime, bool rgb, CocoArtifactColors artifacts)
    {
        _bus = bus;
        _gime = gime;
        _rgb = rgb;
        _artifacts = artifacts;
        HorizontalSync = true;
        FieldSync = true;
        _lineBorders.AsSpan().Fill(0xFF000000);
        _linePalettes.AsSpan().Fill(0xFF000000);
        _scan = StartField();
    }

    /// <summary>
    ///  Gets or sets how the composite video is shown.
    /// </summary>
    internal CocoMonitor Monitor { get; set; }

    /// <inheritdoc/>
    public int Width => 640 + (2 * BorderX);

    /// <inheritdoc/>
    public int Height => Rows;

    /// <inheritdoc/>
    public int CyclesPerFrame => CocoTiming.Coco3CyclesPerFrame;

    /// <summary>
    ///  Gets the HS level; low during horizontal sync.
    /// </summary>
    public bool HorizontalSync { get; private set; }

    /// <summary>
    ///  Gets the FS level; low from line 245 to line 249, each edge at the vertical border interrupt's point.
    /// </summary>
    public bool FieldSync { get; private set; }

    /// <summary>
    ///  Gets whether the current body line's picture has not yet been captured.
    /// </summary>
    internal bool PicturePending => _picturePending;

    /// <summary>
    ///  Gets the line the beam is on, 0-262.
    /// </summary>
    public int Line => _line;

    /// <summary>
    ///  Gets the fields completed since power on.
    /// </summary>
    public long Fields { get; private set; }

    /// <summary>
    ///  Gets whether the screen shows text, as the registers are now: the compatible mode's alphanumerics or the
    ///  GIME's text modes.
    /// </summary>
    public bool IsText => _gime.CompatibleVideo
        ? (_bus.VideoMode & 0x80) == 0
        : (_gime.VideoMode & 0x80) == 0;

    /// <summary>
    ///  Gets the body's lines as the lines-per-field bits set it: 192, 200 or 225, or 0 for the setting that never
    ///  ends the top border or the body.
    /// </summary>
    public int ActiveLines
    {
        get
        {
            Geometry(_gime.VideoResolution, out _, out int body);
            return body == Never ? 0 : body;
        }
    }

    /// <summary>
    ///  Gets the frame's row the body starts on as the lines-per-field bits set it, or -1 for the setting that never
    ///  ends the top border.
    /// </summary>
    public int FirstActiveRow
    {
        get
        {
            Geometry(_gime.VideoResolution, out int top, out _);
            return top == Never ? -1 : top - FirstRowLine;
        }
    }

    /// <summary>
    ///  Reads the text screen as characters, for the debugger: the compatible mode's 32 x 16, or the GIME's 32, 40,
    ///  64 or 80 columns.
    /// </summary>
    /// <returns>The rows.</returns>
    public string[] TextRows()
    {
        int start = _gime.VideoBase(_bus.Sam.DisplayOffset);
        if (_gime.CompatibleVideo)
        {
            string[] rows = new string[16];
            Span<char> line = stackalloc char[32];
            for (int row = 0; row < rows.Length; row++)
            {
                for (int column = 0; column < 32; column++)
                {
                    line[column] = CocoVideo.Character(_bus.PhysicalRead(start + (row * 32) + column));
                }

                rows[row] = line.ToString();
            }

            return rows;
        }

        int columns = Columns(_gime.VideoResolution);
        bool attributes = (_gime.VideoResolution & 1) != 0;
        int linesPerRow = LinesPerRow(_gime.VideoMode, legacy: false, 0, 0, 0);
        // The setting that never ends the body has no line count; read the rows a 192-line body would show. Rows
        // that never advance are one row.
        int active = ActiveLines == 0 ? 192 : ActiveLines;
        int rowCount = linesPerRow == Never ? 1 : Math.Max(1, active / linesPerRow);
        string[] text = new string[rowCount];
        char[] buffer = new char[columns];
        int stride = columns * (attributes ? 2 : 1);
        for (int row = 0; row < rowCount; row++)
        {
            for (int column = 0; column < columns; column++)
            {
                byte value = _bus.PhysicalRead(start + (row * stride) + (column * (attributes ? 2 : 1)));
                char character = (char)(value & 0x7F);
                buffer[column] = character is >= ' ' and < (char)0x7F ? character : ' ';
            }

            text[row] = new string(buffer);
        }

        return text;
    }

    /// <summary>
    ///  Advances the beam, raising the GIME's border interrupts and counting its timer.
    /// </summary>
    /// <param name="units">Time units.</param>
    internal void Tick(int units)
    {
        bool lineStarted = false;
        for (int unit = 0; unit < units; unit++)
        {
            if (++_unit == CocoTiming.UnitsPerLine)
            {
                _unit = 0;
                NextLine();
                lineStarted = true;
                _gime.Raise(CocoGime.HorizontalBorderInterrupt);
            }
            else if (_unit == HsyncLowUnit)
            {
                HorizontalSync = false;
            }
            else if (_unit == _verticalBorderUnit)
            {
                _verticalBorderUnit = -1;
                _gime.Raise(CocoGime.VerticalBorderInterrupt);
            }

            if (_unit == _fieldSyncUnit)
            {
                _fieldSyncUnit = -1;
                FieldSync = !FieldSync;
            }

            if (_picturePending && _unit >= PictureStartUnit) { CapturePicture(); }
        }

        _gime.Tick(units, lineStarted);
    }

    /// <summary>
    ///  Restarts the beam at the top of a field.
    /// </summary>
    internal void Reset()
    {
        _unit = 0;
        _line = 0;
        _verticalBorderUnit = -1;
        _fieldSyncUnit = -1;
        _scan = StartField();
        CaptureLine();
        HorizontalSync = true;
        FieldSync = true;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Scanned, each line shows what was captured as the beam last scanned it, its picture as the picture started;
    ///   a body line the beam has started but whose picture has not yet started shows as border. Unscanned, a field
    ///   is built from the registers, palette and memory as they are now.
    ///  </para>
    /// </remarks>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        Span<uint> palette = stackalloc uint[16];
        Span<byte> bytes = stackalloc byte[MaximumBytes];
        Coco3Scan scan = StartField();
        int width = Width;
        for (int rowIndex = 0; rowIndex < Rows; rowIndex++)
        {
            int line = rowIndex + FirstRowLine;
            if (line < 0) { line += CocoTiming.Coco3LinesPerField; }
            Span<uint> row = output.Slice(rowIndex * width, width);
            if (scanned)
            {
                LineState scannedState = _lines[line];
                bool scannedBody = _body[line];
                ReadOnlySpan<byte> lineBytes = _lineBytes.AsSpan(line * MaximumBytes, MaximumBytes);
                ReadOnlySpan<uint> linePalette = _linePalettes.AsSpan(line * 16, 16);
                bool plain = Monitor == CocoMonitor.Color;
                DrawScannedLine(row, line, scannedState, lineBytes, linePalette, scannedBody, plain);
                if (plain) { continue; }
                Span<uint> scannedArtifacts = ArtifactLine();
                if (!scannedArtifacts.IsEmpty)
                {
                    DrawScannedLine(scannedArtifacts, line, scannedState, lineBytes, linePalette, scannedBody, artifacts: true);
                }

                Decode(row, scannedArtifacts, scannedState);
                continue;
            }

            // Lines before the field's first belong to the one before, whose body has ended.
            bool body = rowIndex >= -FirstRowLine && Step(ref scan, line);
            LineState state = body ? Capture(ref scan, bytes) : default;
            uint border = BorderColor(scan.Legacy);
            CapturePalette(palette);
            DrawLine(row, state, bytes, palette, border, body, artifacts: Monitor == CocoMonitor.Color);
            if (Monitor == CocoMonitor.Color) { continue; }
            Span<uint> artifacts = ArtifactLine();
            if (!artifacts.IsEmpty) { DrawLine(artifacts, state, bytes, palette, border, body, artifacts: true); }
            Decode(row, artifacts, state);
        }
    }

    // The line to draw with artifact colors beside the plain one, which only the composite monitor needs.
    private Span<uint> ArtifactLine() => Monitor == CocoMonitor.Composite ? _artifactLine ??= new uint[Width] : default;

    // Draws a line as it was scanned, with what was written during it.
    private void DrawScannedLine(
        Span<uint> row,
        int line,
        LineState state,
        ReadOnlySpan<byte> bytes,
        ReadOnlySpan<uint> palette,
        bool body,
        bool artifacts)
    {
        DrawLine(row, state, bytes, palette, _lineBorders[line], body, artifacts);
        if (_writeCounts[line] != 0) { DrawWrites(row, line, state, bytes, palette, body, artifacts); }
    }

    // Shows a drawn line as a composite monitor or television does, unless the monochrome bit leaves the burst out.
    private void Decode(Span<uint> row, ReadOnlySpan<uint> artifacts, LineState state)
    {
        if ((state.Mode & 0x10) != 0) { return; }
        _composite ??= new(cycleDots: 4, dark: 0xFF000000, lit: 0xFFFFFFFF, blue: 0xFFFF8000, red: 0xFF0080FF);
        _composite.Decode(row, artifacts, Reverse(state));
    }

    // Draws a line: its border, and in the body its picture, with artifacts, if asked for, on composite.
    private void DrawLine(
        Span<uint> row,
        LineState state,
        ReadOnlySpan<byte> bytes,
        ReadOnlySpan<uint> palette,
        uint border,
        bool body,
        bool artifacts)
    {
        row.Fill(border);
        if (!body) { return; }
        Span<uint> picture = row.Slice(BorderX, 640);
        if (state.Legacy) { RenderLegacy(picture.Slice(64, 512), state, bytes, palette); }
        else if ((state.Mode & 0x80) != 0) { RenderGraphics(Active(picture, state), state, bytes, palette); }
        else { RenderText(Active(picture, state), state, bytes, palette); }
        if (artifacts && !_rgb && _artifacts != CocoArtifactColors.None)
        {
            RenderArtifacts(picture, state, bytes, palette, border);
        }
    }

    // Draws, from each write's dot to the line's end, the line as the writes so far leave it: a palette entry, the
    // border, or in the compatible mode the VDG's color set, as gime.cpp flushes its record of the line before each.
    private void DrawWrites(
        Span<uint> row,
        int line,
        LineState state,
        ReadOnlySpan<byte> bytes,
        ReadOnlySpan<uint> initialPalette,
        bool body,
        bool artifacts)
    {
        Span<uint> palette = stackalloc uint[16];
        if (body)
        {
            initialPalette.CopyTo(palette);
        }

        Span<uint> segment = _segment;
        int count = _writeCounts[line];
        int baseIndex = line * MaximumWrites;
        for (int index = 0; index < count; index++)
        {
            int write = _writes[baseIndex + index];
            int x = write & 0x3FF;
            int kind = (write >> 10) & 0x1F;
            byte value = (byte)(write >> 16);
            if (kind < 16)
            {
                if (body)
                {
                    palette[kind] = Color(value, state.Mode);
                }
            }
            else if (kind == BorderWrite)
            {
                state = state with { Border = value };
            }
            else
            {
                state = state with { VdgMode = (byte)((state.VdgMode & 0xF7) | value) };
            }

            if (index + 1 < count && (_writes[baseIndex + index + 1] & 0x3FF) == x)
            {
                continue;
            }

            uint border = BorderColor(state.Legacy, state.VdgMode, state.Border, state.Mode);
            DrawLine(segment, state, bytes, palette, border, body, artifacts);
            segment[x..].CopyTo(row[x..]);
        }
    }

    /// <summary>
    ///  Records a write that changes what the rest of the line shows, at the dot the beam reaches as the write's cycle
    ///  ends: a palette entry, the border (<c>$FF9A</c>) in the GIME's modes, or the color set (PIA 1's CSS bit) in
    ///  the compatible mode. These are the writes gime.cpp flushes its record of the line for, and like it, a write
    ///  that leaves the value as it was is not kept; it places a palette change at the start of the byte being
    ///  fetched rather than at the dot.
    /// </summary>
    /// <param name="address">The register's address.</param>
    /// <param name="units">The write cycle's time units.</param>
    internal void Written(ushort address, int units)
    {
        int kind;
        byte value;
        if (address >= 0xFFB0)
        {
            kind = address & 0x0F;
            value = _gime.Palette(kind);
            if (value == _beamPalette[kind]) { return; }
            _beamPalette[kind] = value;
        }
        else if (address == 0xFF9A)
        {
            if (_scan.Legacy) { return; }
            kind = BorderWrite;
            value = _gime.Border;
            if (value == _beamBorder) { return; }
            _beamBorder = value;
        }
        else
        {
            if (!_scan.Legacy) { return; }
            bool colorSet = (_bus.VideoMode & 0x08) != 0;
            if (colorSet == _beamColorSet) { return; }
            _beamColorSet = colorSet;
            kind = ColorSetWrite;
            value = colorSet ? (byte)0x08 : (byte)0;
        }

        // Dots from the line's start, as gime.cpp's update_border places them in every mode: 46 VDG clocks (23 units)
        // after HS rises in the GIME's modes, and 33 (16.5 units) in the compatible mode, is the frame's dot 96, where
        // the narrow and compatible pictures start; a unit is eight dots.
        int x = ((_unit + units) * 8) - (_scan.Legacy ? 36 : 88);
        if (x >= _segment.Length) { return; }
        int count = _writeCounts[_line];
        if (count == MaximumWrites) { return; }
        _writes[(_line * MaximumWrites) + count] = Math.Max(x, 0) | (kind << 10) | (value << 16);
        _writeCounts[_line] = (byte)(count + 1);
    }

    /// <summary>
    ///  Captures the line's picture before a write through the bus whose cycle ends past the picture's start, so the
    ///  write takes effect at the next line.
    /// </summary>
    /// <param name="units">The write cycle's time units.</param>
    internal void Writing(int units)
    {
        if (_picturePending && _unit + units > PictureStartUnit) { CapturePicture(); }
    }

    private void NextLine()
    {
        HorizontalSync = true;
        if (++_line == CocoTiming.Coco3LinesPerField)
        {
            _line = 0;
            Fields++;
        }

        if (_line == 0)
        {
            _scan = StartField();
        }
        else if (_line is FieldSyncLine or FieldSyncRiseLine)
        {
            // FS changes at the vertical border interrupt's point in its line.
            _fieldSyncUnit = BorderUnit;
        }

        CaptureLine();
    }

    // Records the line the beam starts: its border and palette, and in the body that its picture is to be captured.
    private void CaptureLine()
    {
        bool body = Step(ref _scan, _line);
        if (_scan.BodyEnded) { _verticalBorderUnit = BorderUnit; }
        _lineBorders[_line] = BorderColor(_scan.Legacy);
        _writeCounts[_line] = 0;
        for (int index = 0; index < 16; index++)
        {
            _beamPalette[index] = _gime.Palette(index);
        }

        _beamBorder = _gime.Border;
        _beamColorSet = (_bus.VideoMode & 0x08) != 0;
        if (body) { CapturePalette(_linePalettes.AsSpan(_line * 16, 16)); }

        // Until its picture starts, a body line shows as border.
        _body[_line] = false;
        _picturePending = body;
        _lines[_line] = new LineState
        {
            Legacy = _scan.Legacy,
            Mode = _gime.VideoMode,
            VdgMode = _bus.VideoMode,
            Border = _gime.Border
        };
    }

    // The unit a body line's picture starts at, from HS rising: 46 VDG clocks in the GIME's narrow modes, 30 in its
    // wide ones, and 33 in the compatible mode, gime.cpp's active video clocks, two a unit (16.5 units, so 16, as a
    // write's cycle ends on a whole unit); a write whose cycle ends by then is in the line's picture.
    private int PictureStartUnit => _scan.Legacy
        ? CompatiblePictureUnit
        : (_gime.VideoResolution & 0x04) != 0 ? WidePictureUnit : PictureUnit;

    // Captures a body line's mode, resolution, offset and bytes as its picture starts, where gime.cpp takes $FF98's
    // graphics bit, $FF99's resolution and $FF9F (it takes the lines per row at its first recording of the line's
    // picture in the GIME's modes, and the lines per row, the VDG's other mode bits and the SAM's mode at each
    // recording in the compatible mode). The burst phase and monochrome bits ($FF98 bits 5-4) stay as the line
    // started, with its burst; its border, color set and palette stay as the line started too, as the writes since
    // then change them at their dots.
    private void CapturePicture()
    {
        _picturePending = false;
        LineState start = _lines[_line];
        LineState state = Capture(ref _scan, _lineBytes.AsSpan(_line * MaximumBytes, MaximumBytes));
        _lines[_line] = state with
        {
            Mode = (byte)((state.Mode & ~0x30) | (start.Mode & 0x30)),
            VdgMode = (byte)((state.VdgMode & ~0x08) | (start.VdgMode & 0x08)),
            Border = start.Border
        };

        // In the compatible mode the border follows the VDG's mode; whereas gime.cpp draws it with the mode each
        // recording of the line finds, the line's border takes the mode its picture does.
        if (state.Legacy)
        {
            _lineBorders[_line] = BorderColor(legacy: true, _lines[_line].VdgMode, start.Border, start.Mode);
        }

        _body[_line] = true;
    }

    // Moves a field's scan to a line, returning whether the line is in the body. As gime.cpp's update_geometry and
    // mc6847.cpp's next_scanline do, the body starts once the line reaches the top border's length and ends once it
    // reaches the top border's and body's, each as the lines-per-field bits set them now; the vertical retrace at line
    // 244 ends it, and no body starts after.
    private bool Step(ref Coco3Scan scan, int line)
    {
        scan.BodyEnded = false;
        Geometry(_gime.VideoResolution, out int top, out int body);
        if (!scan.InBody)
        {
            if (!scan.Started && top != Never && line >= top && line < RetraceLine)
            {
                scan.InBody = true;
                scan.Started = true;
            }
        }
        else if (line >= RetraceLine)
        {
            scan.InBody = false;
        }
        else if (top != Never && body != Never && line >= top + body)
        {
            scan.InBody = false;
            scan.BodyEnded = true;
        }

        return scan.InBody;
    }

    // The top border's and body's lines for $FF99's lines-per-field bits, from gime.cpp's update_geometry.
    private static void Geometry(byte resolution, out int top, out int body)
    {
        (top, body) = (resolution & 0x60) switch
        {
            0x20 => (23, 200),
            0x40 => (Never, Never),
            0x60 => (8, 225),
            _ => (25, 192)
        };
    }

    // A field's scan starts at the video base. As gime.cpp's new_frame does, it latches the compatible mode (INIT0
    // bit 7) for the field, and the GIME's own modes start their first row at $FF9C's line, unless the row is
    // shorter.
    private Coco3Scan StartField()
    {
        Coco3Scan scan = new()
        {
            Legacy = _gime.CompatibleVideo,
            Position = _gime.VideoBase(_bus.Sam.DisplayOffset)
        };

        if (!scan.Legacy)
        {
            int line = _gime.VerticalScroll & 0x0F;
            scan.LineInRow = line < LinesPerRow(_gime.VideoMode, legacy: false, 0, 0, 0) ? line : 0;
        }

        return scan;
    }

    // The unit the vertical border interrupt and FS's edges come at: sooner in the GIME's wide modes
    // ($FF99 bit 2: 40 and 80 columns, 20, 40, 80 and 160 bytes a row).
    private int BorderUnit => !_scan.Legacy && (_gime.VideoResolution & 0x04) != 0
        ? WideVerticalBorderUnit
        : VerticalBorderUnit;

    private void CapturePalette(Span<uint> palette)
    {
        byte mode = _gime.VideoMode;
        for (int index = 0; index < 16; index++) { palette[index] = Color(_gime.Palette(index), mode); }
    }

    // The border: $FF9A in the GIME's modes. In the compatible mode, as the field latched it and as gime.cpp's
    // update_border has it, green or white in graphics as CSS selects, green or orange in text with GM2 set and GM1
    // clear, and black otherwise.
    private uint BorderColor(bool legacy) => BorderColor(legacy, _bus.VideoMode, _gime.Border, _gime.VideoMode);

    private uint BorderColor(bool legacy, byte vdg, byte border, byte mode)
    {
        byte color;
        if (!legacy)
        {
            color = border;
        }
        else
        {
            bool css = (vdg & 0x08) != 0;
            if ((vdg & 0x80) != 0) { color = css ? (byte)0x3F : (byte)0x12; }
            else if ((vdg & 0x60) == 0x40) { color = css ? (byte)0x26 : (byte)0x12; }
            else { color = 0; }
        }

        return Color(color, mode);
    }

    /// <inheritdoc/>
    int ICharacterSet.CharacterWidth => 8;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The compatible mode's characters are 12 lines, the GIME's text 8.
    ///  </para>
    /// </remarks>
    int ICharacterSet.CharacterHeight => _gime.CompatibleVideo ? 12 : 8;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   In the compatible mode, as the VDG's alphanumerics and four-element semigraphics draw now, lit where the
    ///   foreground or an element is, with the GIME's lowercase; in the GIME's text modes, a character byte from the
    ///   high-resolution font, as attributes leave it.
    ///  </para>
    /// </remarks>
    bool ICharacterSet.IsLit(byte code, int line, int pixel, bool flashed)
    {
        if (pixel is < 0 or >= 8) { return false; }
        if (!_gime.CompatibleVideo)
        {
            return line is >= 0 and < 8 && (GimeCharacterSet.HighResolution[((code & 0x7F) * 8) + line] & (0x80 >> pixel)) != 0;
        }

        if (line is < 0 or >= 12) { return false; }
        if ((code & 0x80) != 0)
        {
            int element = (line < 6 ? 3 : 1) - (pixel >= 4 ? 1 : 0);
            return (code & (1 << element)) != 0;
        }

        ReadOnlySpan<byte> font = GimeCharacterSet.LowResolution;
        int character = code & 0x3F;
        bool inverse = (code & 0x40) != 0;
        byte vdgMode = _bus.VideoMode;
        byte pattern = font[(character * 12) + line];
        if (!inverse && (vdgMode & 0x10) != 0 && character < 32)
        {
            pattern = (byte)~font[((character + 64) * 12) + line];
        }

        if ((vdgMode & 0x20) != 0) { inverse = !inverse; }
        if (inverse) { pattern = (byte)~pattern; }
        return (pattern & (0x80 >> pixel)) != 0;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   In the compatible mode, uppercase, or the GIME's lowercase for codes 0 to 31 without the inverse bit while
    ///   it is on, and none for semigraphics; in the GIME's text modes, ASCII, and none for control codes.
    ///  </para>
    /// </remarks>
    char ICharacterSet.Character(byte code)
    {
        if (!_gime.CompatibleVideo)
        {
            char ascii = (char)(code & 0x7F);
            return ascii is >= ' ' and < (char)0x7F ? ascii : '\0';
        }

        if ((code & 0x80) != 0) { return '\0'; }
        int character = code & 0x3F;
        char upper = (char)(character < 32 ? character + 64 : character);
        bool lowercase = (code & 0x40) == 0 && (_bus.VideoMode & 0x10) != 0 && character < 32;
        return lowercase ? CocoVideo.LowercaseCharacter(character) : upper;
    }

    // Captures a body line's registers and fetches its bytes. As gime.cpp's record_body_scanline does, the row
    // advances when the line within it reaches the shorter of the last line's and this line's lines per row, by the
    // last line's pitch, so that a mode changed between them neither skips nor repeats the row it fetched.
    private LineState Capture(ref Coco3Scan scan, Span<byte> bytes)
    {
        bool legacy = scan.Legacy;
        byte mode = _gime.VideoMode;
        byte vdgMode = _bus.VideoMode;
        byte samMode = (byte)_bus.Sam.VideoMode;
        byte scroll = _gime.VerticalScroll;
        int linesPerRow = LinesPerRow(mode, legacy, vdgMode, samMode, scroll);
        if (scan.Pitch != 0
            && ++scan.LineInRow >= Math.Min(scan.LinesPerRow, linesPerRow)
            && linesPerRow != Never)
        {
            scan.LineInRow = 0;
            scan.Position += scan.Pitch;
        }

        LineState state = new()
        {
            Legacy = legacy,
            Mode = mode,
            Resolution = _gime.VideoResolution,
            VdgMode = vdgMode,
            SamMode = samMode,
            VerticalScroll = scroll,
            HorizontalOffset = _gime.HorizontalOffset,
            Border = _gime.Border,
            Position = scan.Position,
            LineInRow = (byte)Math.Min(scan.LineInRow, 255),
            Blink = _gime.Blink
        };

        Fetch(state, bytes);
        scan.Pitch = !legacy && (state.HorizontalOffset & 0x80) != 0 ? 256 : BytesPerRow(state);
        scan.LinesPerRow = linesPerRow;
        return state;
    }

    // The bytes the line shows. In the GIME's modes, as gime.cpp's record_scanline_res does, the horizontal offset
    // ($FF9F bits 6-0, in pairs of bytes) is added to each byte's place in the row, wrapping within 256 bytes, and
    // the sum to the row's address.
    private void Fetch(LineState state, Span<byte> bytes)
    {
        int count = Math.Min(BytesPerRow(state), bytes.Length);
        if (state.Legacy)
        {
            for (int index = 0; index < count; index++) { bytes[index] = _bus.PhysicalRead(state.Position + index); }
            return;
        }

        int offset = (state.HorizontalOffset & 0x7F) * 2;
        for (int index = 0; index < count; index++)
        {
            bytes[index] = _bus.PhysicalRead(state.Position + ((offset + index) & 0xFF));
        }
    }

    private static int BytesPerRow(LineState state)
    {
        if (state.Legacy)
        {
            return (state.VdgMode & 0x80) != 0 && (state.SamMode & 1) != 0 ? 16 : 32;
        }

        if ((state.Mode & 0x80) != 0)
        {
            return ((state.Resolution >> 2) & 7) switch
            {
                0 => 16,
                1 => 20,
                2 => 32,
                3 => 40,
                4 => 64,
                5 => 80,
                6 => 128,
                _ => 160
            };
        }

        return Columns(state.Resolution) * ((state.Resolution & 1) != 0 ? 2 : 1);
    }

    private static int Columns(byte resolution) => (resolution & 0x14) switch
    {
        0x04 => 40,
        0x10 => 64,
        0x14 => 80,
        _ => 32
    };

    // The GIME's wide modes ($FF99 bit 2: 40 and 80 columns, 20, 40, 80 and 160 bytes a row) are 640 dots; the
    // rest are 512, centered, as gime.cpp's render_scanline borders them.
    private static Span<uint> Active(Span<uint> picture, LineState state) =>
        (state.Resolution & 0x04) != 0 ? picture : picture.Slice(64, 512);

    // Lines per character row, from gime.cpp's get_lines_per_row: the compatible graphics modes repeat rows as the
    // SAM's mode says, compatible text takes $FF9C's count, and the GIME's own modes take $FF98's. Never means rows
    // never advance.
    private static int LinesPerRow(byte mode, bool legacy, byte vdgMode, byte samMode, byte scroll)
    {
        if (legacy)
        {
            if ((vdgMode & 0x80) != 0)
            {
                return (samMode & 7) switch
                {
                    0 or 1 or 2 => 3,
                    3 or 4 => 2,
                    _ => 1
                };
            }

            return (scroll & 0x0F) switch
            {
                0 => 11,
                1 => 10,
                2 => 9,
                3 => 8,
                4 => 7,
                5 => 6,
                6 => 5,
                7 => 4,
                8 => 3,
                9 => 2,
                10 => 1,
                11 => 4,
                12 => 3,
                13 => 2,
                14 => 1,
                _ => 12
            };
        }

        return (mode & 7) switch
        {
            0 or 1 => 1,
            2 => 2,
            3 => 8,
            4 => 9,
            5 => 10,
            6 => 11,
            _ => Never
        };
    }

    // The VDG modes through the palette: 4-color graphics use entries 0-3 or 4-7, 2-color 8-9 or 10-11, text
    // 12-13 or 14-15, and semigraphics 0-7 on entry 8; the GIME's lowercase acts as the MC6847T1's. As gime.cpp's
    // emit_mc6847_samples has it, the SAM's mode sets the row's bytes, 16 or 32, across the 512 dots, and the VDG's
    // mode how each is drawn; when they disagree, four-color modes from 16 bytes shift one bit a dot (bits 7-6,
    // 6-5 ... 0 and a zero), and two-color modes from 32 bytes show bits 6, 4, 2 and 0 twice.
    private static void RenderLegacy(Span<uint> row, LineState state, ReadOnlySpan<byte> bytes, ReadOnlySpan<uint> palette)
    {
        bool css = (state.VdgMode & 0x08) != 0;
        if ((state.VdgMode & 0x80) != 0)
        {
            int graphicsMode = (state.VdgMode >> 4) & 7;
            int samples = BytesPerRow(state);
            int width = 512 / samples;
            int x = 0;
            for (int index = 0; index < samples; index++)
            {
                byte value = bytes[index];
                if ((graphicsMode & 1) == 0)
                {
                    int colors = css ? 4 : 0;
                    if (samples == 16 && graphicsMode != 0)
                    {
                        int dot = width / 8;
                        for (int bit = 0; bit < 8; bit++)
                        {
                            row.Slice(x, dot).Fill(palette[colors + (((value << bit) >> 6) & 3)]);
                            x += dot;
                        }
                    }
                    else
                    {
                        int dot = width / 4;
                        for (int shift = 6; shift >= 0; shift -= 2)
                        {
                            row.Slice(x, dot).Fill(palette[colors + ((value >> shift) & 3)]);
                            x += dot;
                        }
                    }
                }
                else
                {
                    if (samples == 32 && graphicsMode != 7)
                    {
                        int even = value & 0x55;
                        value = (byte)(even | (even << 1));
                    }

                    int dot = width / 8;
                    for (int bit = 7; bit >= 0; bit--)
                    {
                        row.Slice(x, dot).Fill(palette[(css ? 10 : 8) + ((value >> bit) & 1)]);
                        x += dot;
                    }
                }
            }

            return;
        }

        int cellRow = state.LineInRow;
        ReadOnlySpan<byte> font = GimeCharacterSet.LowResolution;
        for (int column = 0; column < 32; column++)
        {
            byte value = bytes[column];
            Span<uint> cell = row.Slice(column * 16, 16);
            if ((value & 0x80) != 0)
            {
                int element = cellRow < 6 ? 3 : 1;
                uint on = palette[(value >> 4) & 7];
                cell[..8].Fill((value & (1 << element)) != 0 ? on : palette[8]);
                cell[8..].Fill((value & (1 << (element - 1))) != 0 ? on : palette[8]);
                continue;
            }

            int code = value & 0x3F;
            bool inverse = (value & 0x40) != 0;
            byte pattern = cellRow < 12 ? font[(code * 12) + cellRow] : (byte)0;
            if (!inverse && (state.VdgMode & 0x10) != 0 && code < 32)
            {
                pattern = cellRow < 12 ? (byte)~font[((code + 64) * 12) + cellRow] : (byte)0xFF;
            }

            if ((state.VdgMode & 0x20) != 0) { inverse = !inverse; }
            if (inverse) { pattern = (byte)~pattern; }
            uint background = palette[css ? 14 : 12];
            uint foreground = palette[css ? 15 : 13];
            for (int dot = 0; dot < 8; dot++)
            {
                uint pixel = (pattern & (0x80 >> dot)) != 0 ? foreground : background;
                cell[dot * 2] = pixel;
                cell[(dot * 2) + 1] = pixel;
            }
        }
    }

    // Text: a character byte, then with attributes an attribute byte (bit 7 blink, 6 underline, 5-3 the
    // foreground's entry 8-15, 2-0 the background's entry 0-7). As gime.cpp's get_data_with_attributes has it, a
    // blinking character in its blank half is a space without its underline.
    private static void RenderText(Span<uint> row, LineState state, ReadOnlySpan<byte> bytes, ReadOnlySpan<uint> palette)
    {
        int columns = Columns(state.Resolution);
        bool attributes = (state.Resolution & 1) != 0;
        int width = row.Length / columns / 8;
        int underlineLine = (state.Mode & 7) switch
        {
            3 => 7,
            4 or 5 => 8,
            6 => 9,
            _ => -1
        };

        ReadOnlySpan<byte> font = GimeCharacterSet.HighResolution;
        for (int column = 0; column < columns; column++)
        {
            byte character = bytes[column * (attributes ? 2 : 1)];
            byte attribute = attributes ? bytes[(column * 2) + 1] : (byte)0x08;
            if ((attribute & 0x80) != 0 && state.Blink)
            {
                character = 0x20;
                attribute &= 0xBF;
            }

            uint background = palette[attributes ? attribute & 7 : 0];
            uint foreground = palette[attributes ? 8 + ((attribute >> 3) & 7) : 1];
            int line = state.LineInRow;
            byte pattern = line < 8 ? font[((character & 0x7F) * 8) + line] : (byte)0;
            if ((attribute & 0x40) != 0 && line == underlineLine) { pattern = 0xFF; }
            Span<uint> cell = row.Slice(column * 8 * width, 8 * width);
            for (int dot = 0; dot < 8; dot++)
            {
                cell.Slice(dot * width, width).Fill((pattern & (0x80 >> dot)) != 0 ? foreground : background);
            }
        }
    }

    // Graphics: 1, 2 or 4 bits a dot ($FF99 bits 1-0), most significant first, each a palette entry. As gime.cpp's
    // update_screen has it, 128- and 160-byte rows, which two colors would make too wide, take 2 bits a dot then.
    private static void RenderGraphics(Span<uint> row, LineState state, ReadOnlySpan<byte> bytes, ReadOnlySpan<uint> palette)
    {
        int bytesPerRow = BytesPerRow(state);
        int bits = (state.Resolution & 3) switch
        {
            0 => bytesPerRow >= 128 ? 2 : 1,
            1 => 2,
            _ => 4
        };

        int width = row.Length / (bytesPerRow * 8 / bits);
        if (bits == 4 && width == 2)
        {
            int x = 0;
            for (int index = 0; index < bytesPerRow; index++)
            {
                byte value = bytes[index];
                uint high = palette[value >> 4];
                uint low = palette[value & 0x0F];
                row[x] = high;
                row[x + 1] = high;
                row[x + 2] = low;
                row[x + 3] = low;
                x += 4;
            }

            return;
        }

        if (bits == 1 && width == 1)
        {
            uint off = palette[0];
            uint on = palette[1];
            int x = 0;
            for (int index = 0; index < bytesPerRow; index++)
            {
                byte value = bytes[index];
                row[x] = (value & 0x80) != 0 ? on : off;
                row[x + 1] = (value & 0x40) != 0 ? on : off;
                row[x + 2] = (value & 0x20) != 0 ? on : off;
                row[x + 3] = (value & 0x10) != 0 ? on : off;
                row[x + 4] = (value & 0x08) != 0 ? on : off;
                row[x + 5] = (value & 0x04) != 0 ? on : off;
                row[x + 6] = (value & 0x02) != 0 ? on : off;
                row[x + 7] = (value & 0x01) != 0 ? on : off;
                x += 8;
            }

            return;
        }

        if (bits == 2 && width == 1)
        {
            int x = 0;
            for (int index = 0; index < bytesPerRow; index++)
            {
                byte value = bytes[index];
                row[x] = palette[(value >> 6) & 3];
                row[x + 1] = palette[(value >> 4) & 3];
                row[x + 2] = palette[(value >> 2) & 3];
                row[x + 3] = palette[value & 3];
                x += 4;
            }

            return;
        }

        int mask = (1 << bits) - 1;
        int pos = 0;
        for (int index = 0; index < bytesPerRow; index++)
        {
            byte value = bytes[index];
            for (int shift = 8 - bits; shift >= 0; shift -= bits)
            {
                row.Slice(pos, width).Fill(palette[(value >> shift) & mask]);
                pos += width;
            }
        }
    }

    // On composite, two-color graphics whose dots are half a color cycle wide, the compatible mode's 256 dots and the
    // GIME's own 256 and 320 (32 and 40 bytes a row, $FF99 bits 1-0 clear), show artifact colors: as MAME's mc6847.cpp
    // artifacter does it, each pair of dots takes a color from its own and its neighbors' dots, six in all, mixed
    // between the mode's dark and lit colors. MAME artifacts only the compatible mode, on RGB too; the GIME's 256 and
    // 320-dot modes have the same dots to a color cycle, so take the same colors, and RGB shows none. Its 512 and
    // 640-dot modes in two or four colors, whose dots are a quarter of a cycle, take RenderQuarterArtifacts' colors;
    // its 128 and 160-dot modes, four colors at 256 and 320 dots, and 16 colors are left as their dots are. The
    // artifacts option sets the order with $FF98's burst phase bit clear; the bit, which the ROM sets as "the
    // alternate color set" when F1 is held at reset, swaps it. The monochrome bit removes the burst, and with it the
    // artifacts.
    private void RenderArtifacts(
        Span<uint> picture,
        LineState state,
        ReadOnlySpan<byte> bytes,
        ReadOnlySpan<uint> palette,
        uint border)
    {
        if ((state.Mode & 0x10) != 0) { return; }
        Span<uint> row;
        uint off;
        uint on;
        if (state.Legacy)
        {
            if ((state.VdgMode & 0xF0) != 0xF0) { return; }
            bool css = (state.VdgMode & 0x08) != 0;
            row = picture.Slice(64, 512);
            off = palette[css ? 10 : 8];
            on = palette[css ? 11 : 9];
        }
        else
        {
            if ((state.Mode & 0x80) == 0 || (state.Resolution & 0x03) > 1) { return; }
            int bytesPerRow = BytesPerRow(state);
            row = Active(picture, state);
            if (bytesPerRow >= 128 || ((state.Resolution & 0x03) == 0 && bytesPerRow >= 64))
            {
                // 512 or 640 dots, in two colors or four (RenderGraphics' 2 bits a dot at 128 and 160 bytes).
                RenderQuarterArtifacts(row, bytes, bytesPerRow >= 128 ? 2 : 1, palette, Reverse(state), border);
                return;
            }

            if ((state.Resolution & 0x03) != 0 || bytesPerRow is not (32 or 40)) { return; }
            off = palette[0];
            on = palette[1];
        }

        bool reverse = Reverse(state);
        ReadOnlySpan<uint> colors = ArtifactColors(off, on, reverse);
        // The window holds six dots, two before the pair, the pair, and two after, the first in bit 5; dots past
        // either end are lit where the border is the lit color, as MAME reads the border there.
        int dots = row.Length / 2;
        int edge = border == on ? 1 : 0;
        int window = (edge << 1) | edge;
        for (int dot = 0; dot < 4; dot++) { window = (window << 1) | Lit(row, dot, dots, on, edge); }

        for (int dot = 0; dot < dots; dot += 2)
        {
            uint left = colors[window * 2];
            uint right = colors[(window * 2) + 1];
            int next = (window << 1) & 0x3E;
            next |= Lit(row, dot + 4, dots, on, edge);
            next = ((next << 1) & 0x3E) | Lit(row, dot + 5, dots, on, edge);
            int pixel = dot * 2;
            row[pixel] = left;
            row[pixel + 1] = left;
            row[pixel + 2] = right;
            row[pixel + 3] = right;
            window = next;
        }

        static int Lit(Span<uint> row, int dot, int dots, uint on, int edge) =>
            (uint)dot < (uint)dots ? (row[dot * 2] == on ? 1 : 0) : edge;
    }

    // The artifacts option's order, which $FF98's burst phase bit swaps: true where lit then dark shows blue.
    private bool Reverse(LineState state) =>
        (_artifacts == CocoArtifactColors.BlueRed) != ((state.Mode & 0x20) != 0);

    // The GIME's 512 and 640-dot graphics in two or four colors, whose dots are a quarter of a color cycle (14.318 MHz,
    // four times the 3.58 MHz burst). The GIME makes the composite signal itself and drives the jack through a buffer
    // with no luma trap or chroma filter (the service manual's NTSC schematic), so a pattern repeating every four dots
    // reaches the monitor at the burst's frequency and shows as a color, as on the Apple II's double hi-res. Each dot
    // shows the decode of four, from the one before it to the two after, so a lone dot smears across four as the
    // monitor's chroma filter blurs it: each of the four adds its color weighted, channel by channel, by the
    // QuarterArtifactFactors row for the phase it falls on. Grays, which carry no chroma of their own, decode as the
    // NTSC signal they make; colored entries mix channel by channel, as the half-cycle artifacter mixes its dark and
    // lit colors, and a solid run of any entry keeps its own color. A dot's phase is its place in the 640 dots; the
    // 512 start 64 dots in, a whole number of cycles, so show the same colors. Dots past either end are the entry the
    // border matches, or entry 0.
    private void RenderQuarterArtifacts(
        Span<uint> row,
        ReadOnlySpan<byte> bytes,
        int bits,
        ReadOnlySpan<uint> palette,
        bool reverse,
        uint border)
    {
        ReadOnlySpan<uint> colors = QuarterArtifactColors(palette, reverse);
        int dots = row.Length;
        int edge = 0;
        for (int entry = (1 << bits) - 1; entry > 0 && edge == 0; entry--)
        {
            if (border == palette[entry]) { edge = entry; }
        }

        // A window of four dots' palette entries, read from the row's bytes as RenderGraphics reads them, two bits
        // each, the oldest in bits 7-6 once each dot's entry is shifted in; it starts with the edge and dots 0 and 1.
        // Each dot takes the colors for the phase its window's oldest dot falls on.
        int window = (edge << 4) | (Dot(bytes, 0, bits) << 2) | Dot(bytes, 1, bits);
        for (int dot = 0; dot < dots; dot++)
        {
            int next = dot + 2;
            window = ((window << 2) | (next < dots ? Dot(bytes, next, bits) : edge)) & 0xFF;
            row[dot] = colors[(((dot + 3) & 3) << 8) | window];
        }

        static int Dot(ReadOnlySpan<byte> bytes, int dot, int bits)
        {
            int bit = dot * bits;
            return (bytes[bit >> 3] >> (8 - bits - (bit & 7))) & ((1 << bits) - 1);
        }
    }

    // The colors of four quarter-cycle dots, each one of palette entries 0-3, two bits each, the first in bits 7-6, for
    // each phase the first falls on, 256 to a phase: each channel the sum of the dots' channels weighted by
    // QuarterArtifactFactors for their phases, clipped. The other order takes each dot's weights from half a cycle on.
    // Kept until entries 0-3 or the order change.
    private ReadOnlySpan<uint> QuarterArtifactColors(ReadOnlySpan<uint> palette, bool reverse)
    {
        if (_quarterColors[0] != 0 && reverse == _quarterReverse && palette[..4].SequenceEqual(_quarterPalette))
        {
            return _quarterColors;
        }

        ReadOnlySpan<double> factors = QuarterArtifactFactors;
        int turn = reverse ? 0 : 2;
        for (int index = 0; index < 1024; index++)
        {
            int first = index >> 8;
            uint color = 0xFF000000;
            for (int shift = 0; shift < 24; shift += 8)
            {
                double sum = 0.5;
                // Summed by phase, the same order whichever phase the first dot falls on.
                for (int phase = 0; phase < 4; phase++)
                {
                    int dot = (phase - first) & 3;
                    uint entry = palette[(index >> ((3 - dot) * 2)) & 3];
                    sum += ((entry >> shift) & 0xFF) * factors[((((phase + turn) & 3) * 3) + (shift / 8))];
                }

                color |= (uint)Math.Clamp((int)sum, 0, 255) << shift;
            }

            _quarterColors[index] = color;
        }

        palette[..4].CopyTo(_quarterPalette);
        _quarterReverse = reverse;
        return _quarterColors;
    }

    // How much of each channel, red, green then blue, a dot gives the decoded color by the phase it falls on in the
    // blue-red order, phase 0 first: Retrocore's NTSC decode, not a measurement, and the one table to change should a
    // capture of a real CoCo 3 give other colors. Each dot adds a share of its luma and a chroma vector a quarter turn
    // behind the one before; dots at phases 0 and 1 lit, 2 and 3 dark, the same signal as a 256-dot lit then dark, give
    // the 256-dot artifacts' blue (0, 0.5, 1), and 2 and 3 their red, which fixes the vectors and, as the two differ in
    // luma, the shares in YUV: 0.204 of Y for phases 0 and 1, 0.296 for 2 and 3. Each channel's four weights add to 1,
    // so a solid run keeps its color, and opposite phases' to 0.5, so dots alternating every quarter cycle show gray.
    private static ReadOnlySpan<double> QuarterArtifactFactors =>
    [
        0.166, 0.095, 0.863,
        -0.166, 0.405, 0.137,
        0.334, 0.405, -0.363,
        0.666, 0.095, 0.363
    ];

    // The artifacter's 128 colors for a window of six dots, two for each, from mc6847.cpp's update_colors: entries 0
    // and 15 are the dark and lit colors, and 1-14 mix them channel by channel by its factors, red, green then blue;
    // its standard setting takes each pair of factors swapped, which here is red-blue, lit then dark showing red.
    // The colors are kept until the dark, lit or order changes.
    private ReadOnlySpan<uint> ArtifactColors(uint off, uint on, bool reverse)
    {
        if (_artifactColors[127] != 0 && off == _artifactOff && on == _artifactOn && reverse == _artifactReverse)
        {
            return _artifactColors;
        }

        Span<uint> mixed = stackalloc uint[16];
        mixed[0] = off;
        mixed[15] = on;
        ReadOnlySpan<double> factors = ArtifactFactors;
        for (int index = 1; index <= 14; index++)
        {
            int factor = ((index - 1) ^ (reverse ? 0 : 1)) * 3;
            mixed[index] = 0xFF000000
                | Mix(factors[factor], off, on, 0)
                | (Mix(factors[factor + 1], off, on, 8) << 8)
                | (Mix(factors[factor + 2], off, on, 16) << 16);
        }

        ReadOnlySpan<byte> correction = ArtifactCorrection;
        for (int index = 0; index < 128; index++) { _artifactColors[index] = mixed[correction[index]]; }
        _artifactOff = off;
        _artifactOn = on;
        _artifactReverse = reverse;
        return _artifactColors;
    }

    // A channel of a color between the dark and lit colors, a factor of the way to lit.
    private static uint Mix(double factor, uint off, uint on, int shift)
    {
        uint dark = (off >> shift) & 0xFF;
        uint lit = (on >> shift) & 0xFF;
        return (uint)(byte)((dark * (1.0 - factor)) + (lit * factor) + 0.5);
    }

    // mc6847.cpp's artifact_colors: how far each of the 14 mixed colors goes from dark to lit in red, green and blue.
    private static ReadOnlySpan<double> ArtifactFactors =>
    [
        0.157, 0.000, 0.157,
        0.000, 0.157, 0.000,
        1.000, 0.824, 1.000,
        0.824, 1.000, 0.824,
        0.706, 0.236, 0.118,
        0.000, 0.197, 0.471,
        1.000, 0.550, 0.393,
        0.275, 0.785, 1.000,
        0.000, 0.500, 1.000,
        1.000, 0.500, 0.000,
        1.000, 0.942, 0.785,
        0.393, 0.942, 1.000,
        0.236, 0.000, 0.000,
        0.000, 0.000, 0.236
    ];

    // mc6847.cpp's artifact_correction: the mixed color for each window of six dots, left then right of the pair.
    private static ReadOnlySpan<byte> ArtifactCorrection =>
    [
        0, 0, 0, 0, 0, 6, 0, 2, 5, 7, 5, 7, 1, 3, 1, 11,
        8, 6, 8, 14, 8, 9, 8, 9, 4, 4, 4, 15, 12, 12, 12, 15,
        5, 13, 5, 13, 13, 0, 13, 2, 10, 10, 10, 10, 10, 15, 10, 11,
        3, 1, 3, 1, 15, 9, 15, 9, 11, 11, 11, 11, 15, 15, 15, 15,
        14, 0, 14, 0, 14, 6, 14, 2, 0, 7, 0, 7, 1, 3, 1, 11,
        9, 6, 9, 14, 9, 9, 9, 9, 15, 4, 15, 15, 12, 12, 12, 15,
        2, 13, 2, 13, 2, 0, 2, 2, 10, 10, 10, 10, 10, 15, 10, 11,
        12, 1, 12, 1, 12, 9, 12, 9, 15, 11, 15, 11, 15, 15, 15, 15
    ];

    // A 6-bit color as the monitor shows it. RGB takes bits 5 and 2 as red, 4 and 1 as green, 3 and 0 as blue.
    // Composite takes gime.cpp's colors, with the burst's phase inverted while $FF98 bit 5 is set, and as gray, the
    // average of the three, while bit 4 is.
    private uint Color(byte color, byte mode)
    {
        int index = color & 0x3F;
        if (_rgb)
        {
            return s_rgbColors[index];
        }

        return (mode & 0x30) switch
        {
            0x10 => s_compositeGrayColors[index],
            0x20 => s_compositeInvertedColors[index],
            0x30 => s_compositeInvertedGrayColors[index],
            _ => s_compositeColors[index],
        };
    }

    private static uint[] BuildRgbColors()
    {
        uint[] table = new uint[64];
        for (int color = 0; color < table.Length; color++)
        {
            int red = (((color >> 4) & 2) | ((color >> 2) & 1)) * 0x55;
            int green = (((color >> 3) & 2) | ((color >> 1) & 1)) * 0x55;
            int blue = (((color >> 2) & 2) | (color & 1)) * 0x55;
            table[color] = 0xFF000000u | (uint)(blue << 16) | (uint)(green << 8) | (uint)red;
        }

        return table;
    }

    private static uint[] BuildCompositeColors(uint[] source, bool gray)
    {
        uint[] table = new uint[64];
        for (int color = 0; color < table.Length; color++)
        {
            uint rgb = source[color];
            if (gray)
            {
                uint luma = (((rgb >> 16) & 0xFF) + ((rgb >> 8) & 0xFF) + (rgb & 0xFF)) / 3;
                rgb = (luma << 16) | (luma << 8) | luma;
            }

            table[color] = 0xFF000000u | ((rgb & 0xFF) << 16) | (rgb & 0xFF00) | ((rgb >> 16) & 0xFF);
        }

        return table;
    }
}
