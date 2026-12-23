// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Machines.Imsai;

/// <summary>
///  The VIO-C video board: a 2 KB screen that the CPU sees as memory, shown as 80 or 40 characters by 24 or 12 lines.
/// </summary>
/// <remarks>
///  <para>
///   The board takes 4 KB of addresses, here the standard <c>$F000</c>-<c>$FFFF</c>: the refresh memory, whose last
///   byte is also the command port, and the VIOROM firmware. Its PHANTOM jumper hides the RAM boards behind it. The
///   characters are taken from memory in order whatever the format, seven dots by ten rows each. A line of 40 shows
///   each dot twice, and a page of 12 each row.
///  </para>
///  <para>
///   Only the CPU's own writes reach the board: it ignores the front panel's DEPOSIT and the FIF's transfers. A real
///   board also blanks the character that the beam is at while the CPU uses its memory, which isn't shown here.
///  </para>
///  <para>
///   From IMSAI's manual of the VIO-D (section III of the VDP-80's), whose schematic is of the VIO Rev. 1, and the
///   PCS-80/15 user manual's section on the VIO-C.
///  </para>
/// </remarks>
public sealed class ImsaiVio : IVideoSource, ICharacterSet
{
    /// <summary>
    ///  The address of the refresh memory.
    /// </summary>
    public const ushort BaseAddress = 0xF000;

    /// <summary>
    ///  The size of the refresh memory.
    /// </summary>
    public const int ScreenSize = 0x800;

    /// <summary>
    ///  The size of the VIOROM firmware, which follows the refresh memory.
    /// </summary>
    public const int FirmwareSize = 0x800;

    /// <summary>
    ///  The size of the character generator's three chips: U49, U48 and U47.
    /// </summary>
    public const int CharacterGeneratorSize = 0xC00;

    /// <summary>
    ///  The most characters on a line.
    /// </summary>
    public const int MaximumColumns = 80;

    /// <summary>
    ///  The most lines on a page.
    /// </summary>
    public const int MaximumRows = 24;

    // Where the command port is in the refresh memory.
    private const int CommandPort = ScreenSize - 1;

    // The dots and scans of a character, and the scans of a frame: 240 shown, then 20 blank.
    private const int DotsPerCharacter = 7;
    private const int ScansPerCharacter = 10;
    private const int ScansPerFrame = 260;

    // The CPU cycle of a frame at which the last shown scan ends.
    private const int ShownCycles =
        (int)((long)ImsaiTiming.CyclesPerFrame * MaximumRows * ScansPerCharacter / ScansPerFrame);

    // The command byte's bits. The board has no use for the other three.
    private const byte FortyColumns = 0x01;
    private const byte TwelveLines = 0x02;
    private const byte ModeBits = 0x0C;
    private const byte ReverseVideo = 0x10;
    private const byte CommandBits = 0x1F;

    // The modes: which characters a code picks, and whether its bit 7 reverses it.
    private const byte BlankMode = 0x00;
    private const byte UpperHalfMode = 0x04;
    private const byte LowerHalfMode = 0x08;

    private static readonly uint s_on = Rgba(0xF0, 0xF0, 0xF0);
    private static readonly uint s_off = Rgba(0x10, 0x10, 0x10);

    private readonly Memory<byte> _memory;
    private readonly byte[] _scanned = new byte[ScreenSize];
    private readonly byte[] _characters;
    private byte _scannedCommand;

    /// <summary>
    ///  Creates the board.
    /// </summary>
    /// <param name="memory">The bus's memory at the refresh memory's addresses.</param>
    /// <param name="characters">The character generator's three chips.</param>
    internal ImsaiVio(Memory<byte> memory, ReadOnlyMemory<byte> characters)
    {
        _memory = memory;
        _characters = characters.ToArray();
    }

    /// <summary>
    ///  Gets the command byte in force: the last one written since a reset, which sets 0, a blank screen.
    /// </summary>
    public byte Command { get; private set; }

    /// <summary>
    ///  Gets the characters on a line: 80 or 40.
    /// </summary>
    public int Columns => ColumnsOf(Command);

    /// <summary>
    ///  Gets the lines on the page: 24 or 12.
    /// </summary>
    public int Rows => RowsOf(Command);

    /// <summary>
    ///  Gets the frames completed.
    /// </summary>
    public ulong Frames { get; private set; }

    /// <summary>
    ///  Gets the CPU cycles into the current frame.
    /// </summary>
    public int CycleInFrame { get; private set; }

    /// <inheritdoc/>
    public int Width => MaximumColumns * DotsPerCharacter;

    /// <inheritdoc/>
    public int Height => MaximumRows * ScansPerCharacter;

    /// <inheritdoc/>
    public int CyclesPerFrame => ImsaiTiming.CyclesPerFrame;

    /// <inheritdoc/>
    public int CharacterWidth => DotsPerCharacter;

    /// <inheritdoc/>
    public int CharacterHeight => ScansPerCharacter;

    /// <summary>
    ///  Gets a line's text, with a space for each code that shows no ASCII character.
    /// </summary>
    /// <param name="row">The line, from 0.</param>
    /// <returns>Its characters.</returns>
    public string Line(int row)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(row);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(row, Rows);
        char[] line = new char[Columns];
        for (int column = 0; column < line.Length; column++)
        {
            char character = Character(_memory.Span[(row * line.Length) + column]);
            line[column] = character == '\0' ? ' ' : character;
        }

        return new string(line);
    }

    /// <summary>
    ///  Writes the refresh memory, and the command port with its last byte.
    /// </summary>
    /// <param name="offset">The offset from <see cref="BaseAddress"/>.</param>
    /// <param name="value">The byte.</param>
    internal void Write(int offset, byte value)
    {
        _memory.Span[offset] = value;
        if (offset == CommandPort) { Command = (byte)(value & CommandBits); }
    }

    /// <summary>
    ///  Blanks the screen, as a reset does. The refresh memory keeps its contents, the command port's byte too.
    /// </summary>
    internal void Reset() => Command = 0;

    /// <summary>
    ///  Advances the beam one CPU cycle.
    /// </summary>
    internal void Tick()
    {
        CycleInFrame++;
        if (CycleInFrame == ShownCycles)
        {
            _memory.CopyTo(_scanned);
            _scannedCommand = Command;
        }
        else if (CycleInFrame == ImsaiTiming.CyclesPerFrame)
        {
            CycleInFrame = 0;
            Frames++;
        }
    }

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        IVideoSource.ThrowIfNotFrame(pixels, Width, Height);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        ReadOnlySpan<byte> codes = scanned ? _scanned : _memory.Span;
        byte command = scanned ? _scannedCommand : Command;
        int columns = ColumnsOf(command);
        int dotWidth = MaximumColumns / columns;
        int scanHeight = MaximumRows / RowsOf(command);
        for (int scan = 0; scan < Height; scan++)
        {
            int line = scan / scanHeight;
            int first = line / ScansPerCharacter * columns;
            Span<uint> pixel = output.Slice(scan * Width, Width);
            for (int column = 0; column < columns; column++)
            {
                int dots = Dots(codes[first + column], line % ScansPerCharacter, command);
                for (int x = 0; x < DotsPerCharacter * dotWidth; x++)
                {
                    pixel[(column * DotsPerCharacter * dotWidth) + x] =
                        (dots & (1 << (x / dotWidth))) != 0 ? s_on : s_off;
                }
            }
        }
    }

    /// <inheritdoc/>
    public bool IsLit(byte code, int line, int pixel, bool flashed) => (Dots(code, line, Command) & (1 << pixel)) != 0;

    /// <inheritdoc/>
    public char Character(byte code)
    {
        int character = (Command & ModeBits) switch
        {
            BlankMode or UpperHalfMode => 0,
            LowerHalfMode => code & 0x7F,
            _ => code
        };

        return character is >= 0x20 and < 0x7F ? (char)character : '\0';
    }

    // A row of a code's dots as the screen shows them, the leftmost in bit 0 and lit where set.
    private int Dots(byte code, int row, byte command)
    {
        // The board's reverse video follows the choice of mode, so it turns a blank screen light.
        int reverse = (command & ReverseVideo) != 0 ? 0x7F : 0;
        int mode = command & ModeBits;
        if (mode == BlankMode) { return reverse; }
        bool halfSet = mode is LowerHalfMode or UpperHalfMode;
        bool upperHalf = halfSet ? mode == UpperHalfMode : code >= 0x80;

        // The chips have a row of 128 characters after another: U49 the first eight of the lower half, U48 of the
        // upper, and U47 the last two of the lower half in its first 256 bytes and of the upper in its third.
        int chip = row < 8 ? (upperHalf ? 0x400 : 0x000) : (upperHalf ? 0xA00 : 0x800);
        int dots = ~_characters[chip + ((row & 7) << 7) + (code & 0x7F)] & 0x7F;
        if (halfSet && code >= 0x80) { dots ^= 0x7F; }
        return dots ^ reverse;
    }

    private static int ColumnsOf(byte command) => (command & FortyColumns) != 0 ? MaximumColumns / 2 : MaximumColumns;

    private static int RowsOf(byte command) => (command & TwelveLines) != 0 ? MaximumRows / 2 : MaximumRows;

    private static uint Rgba(byte red, byte green, byte blue) =>
        (uint)(red | (green << 8) | (blue << 16) | (0xFF << 24));
}
