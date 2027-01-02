// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Machines.Chips;
using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  Videx's Videoterm, in slot 3 of an Apple II or II Plus: a 6845, 2K of screen memory, 1K of firmware and a character
///  generator, for 80 columns by 24 rows with lowercase letters.
/// </summary>
/// <remarks>
///  <para>
///   Built from the <i>Videoterm Installation and Operation Manual</i> (Videx, January 1982), chapters 5 and 6, and the
///   card's schematic. An access to <c>$C0B0</c>-<c>$C0BF</c> reaches the 6845's address register with address bit 0 low
///   and the register it selects with it high; bit 1 would choose characters 8 dots wide, and is ignored, as the card is
///   wired for 9. Bits 2 and 3 choose which 512 bytes of the screen memory answer at <c>$CC00</c>-<c>$CDFF</c> from then
///   on, for reads and writes alike. The firmware answers at <c>$C800</c>-<c>$CBFF</c>, and its last page is the card's page.
///  </para>
///  <para>
///   The card has its own crystal, 17.430 MHz, and draws 9 dots to a character: the shift register's serial input is
///   wired to its last data input, so the ninth dot is the eighth again. Characters with bit 7 set come from a second
///   character generator. Videx's inverse chip is taken to be there, which has the first one's characters with every dot
///   changed.
///  </para>
///  <para>
///   Nothing a program can read depends on the 6845's counters, as no light pen is modeled, so they don't run. The
///   picture is taken from the registers and the memory once a frame, whose time the registers set. An interlaced picture
///   is drawn as one that isn't, and the moments that the card blanks while the 6502 uses its memory are not drawn.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class Apple2VideotermCard : IApple2SlotCard, IVideoSource
{
    /// <summary>
    ///  The size of the card's firmware.
    /// </summary>
    public const int RomSize = 0x400;

    /// <summary>
    ///  The size of its character generator.
    /// </summary>
    public const int CharacterRomSize = 0x800;

    /// <summary>
    ///  The only slot that its firmware, version 2.4, works in.
    /// </summary>
    public const int Slot = 3;

    /// <summary>
    ///  The card's dot clock, in hertz.
    /// </summary>
    public const int DotHertz = 17_430_000;

    /// <summary>
    ///  The lines of the frame for the firmware's own registers.
    /// </summary>
    public const int UsualHeight = 24 * 9;

    // The dots in a character, and the lines the character generator has for each.
    private const int CharacterDots = 9;
    private const int CharacterLines = 16;
    private const int MostColumns = 80;

    // What a television's frame has room for, about, should a program make the rows taller.
    private const int MostLines = 288;
    private const int MemorySize = 0x800;

    // Where the card's page is in the firmware.
    private const int PageOffset = 0x300;

    private static readonly uint s_on = Rgba(0xF0, 0xF0, 0xF0);
    private static readonly uint s_off = Rgba(0, 0, 0);

    [NotState("ROM")]
    private readonly byte[] _rom;

    [NotState("ROM")]
    private readonly byte[] _characters;

    private readonly byte[] _memory = new byte[MemorySize];
    private readonly Crtc6845 _crtc = new();

    // The picture as the last frame had it.
    private readonly byte[] _shownMemory = new byte[MemorySize];
    private readonly byte[] _shownRegisters = new byte[18];

    // Where the chosen 512 bytes start.
    private int _bank;

    // The dots drawn since the frame began and those in all of it, both times the machine's clock rate. There is
    // no frame until a program writes a register.
    private long _dots;
    private long _frameDots = long.MaxValue;
    private int _frames;

    /// <summary>
    ///  Creates a card.
    /// </summary>
    /// <param name="rom">The card's 1K firmware.</param>
    /// <param name="characters">Its 2K character generator.</param>
    /// <exception cref="ArgumentException">A ROM is not its size.</exception>
    public Apple2VideotermCard(ReadOnlySpan<byte> rom, ReadOnlySpan<byte> characters)
    {
        if (rom.Length != RomSize)
        {
            throw new ArgumentException($"The Videoterm's firmware is 1 KB, not {rom.Length} bytes.", nameof(rom));
        }

        if (characters.Length != CharacterRomSize)
        {
            throw new ArgumentException(
                $"The Videoterm's character generator is 2 KB, not {characters.Length} bytes.",
                nameof(characters));
        }

        _rom = rom.ToArray();
        _characters = characters.ToArray();
    }

    /// <summary>
    ///  Gets the 6845, whose counters don't run.
    /// </summary>
    public Crtc6845 Crtc => _crtc;

    /// <summary>
    ///  Gets the card's screen memory.
    /// </summary>
    public ReadOnlySpan<byte> Memory => _memory;

    /// <summary>
    ///  Gets the characters in a row.
    /// </summary>
    public int Columns => Math.Min((int)_crtc[1], MostColumns);

    /// <summary>
    ///  Gets the rows.
    /// </summary>
    public int Rows => _crtc[6];

    /// <inheritdoc/>
    public int Width => MostColumns * CharacterDots;

    /// <inheritdoc/>
    public int Height => Math.Clamp(_shownRegisters[6] * (_shownRegisters[9] + 1), UsualHeight, MostLines);

    /// <inheritdoc/>
    public int CyclesPerFrame => _frameDots == long.MaxValue
        ? Apple2Machine.ReferenceHertz / 60
        : (int)(_frameDots / DotHertz);

    /// <summary>
    ///  Gets the code at a place on the screen.
    /// </summary>
    /// <param name="row">The row.</param>
    /// <param name="column">The column.</param>
    /// <returns>The code, whose bit 7 chooses the second character generator.</returns>
    public byte CodeAt(int row, int column) =>
        _memory[(_crtc.StartAddress + (row * _crtc[1]) + column) & (MemorySize - 1)];

    /// <inheritdoc/>
    bool IApple2SlotCard.UsesExpansionSpace => true;

    /// <inheritdoc/>
    bool IApple2SlotCard.HasExpansionSpace { get; set; }

    /// <inheritdoc/>
    byte IApple2SlotCard.ReadPort(int port, byte floatingBus)
    {
        SelectBank(port);
        return _crtc.Read(port & 1);
    }

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekPort(int port, byte floatingBus) => _crtc.Read(port & 1);

    /// <inheritdoc/>
    void IApple2SlotCard.WritePort(int port, byte value)
    {
        SelectBank(port);
        _crtc.Write(port & 1, value);
        if ((port & 1) != 0) { UpdateFrameTime(); }
    }

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekPage(byte offset) => _rom[PageOffset + offset];

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekExpansion(ushort address) => address switch
    {
        < 0xCC00 => _rom[address - 0xC800],
        < 0xCE00 => _memory[_bank + (address - 0xCC00)],
        _ => 0xFF
    };

    /// <inheritdoc/>
    void IApple2SlotCard.WriteExpansion(ushort address, byte value)
    {
        if (address is >= 0xCC00 and < 0xCE00) { _memory[_bank + (address - 0xCC00)] = value; }
    }

    /// <inheritdoc/>
    (byte[] Memory, int Offset)? IApple2SlotCard.ExpansionStorage(ushort address) =>
        address is >= 0xCC00 and < 0xCE00 ? (_memory, _bank + (address - 0xCC00)) : null;

    /// <inheritdoc/>
    void IApple2SlotCard.Tick()
    {
        if (_frameDots == long.MaxValue) { return; }
        _dots += DotHertz;
        if (_dots < _frameDots) { return; }
        _dots -= _frameDots;
        _frames++;
        _memory.CopyTo(_shownMemory, 0);
        _crtc.Registers.CopyTo(_shownRegisters);
    }

    /// <inheritdoc/>
    void IApple2SlotCard.Reset() => ((IApple2SlotCard)this).HasExpansionSpace = false;

    private void SelectBank(int port) => _bank = (port & 0x0C) << 7;

    // A frame is the characters of a line times the lines, which R4 and R9 count in rows and R5 adds to.
    private void UpdateFrameTime()
    {
        long lines = ((_crtc[4] + 1) * (_crtc[9] + 1)) + _crtc[5];
        _frameDots = (_crtc[0] + 1) * lines * CharacterDots * Apple2Machine.ReferenceHertz;
    }

    /// <inheritdoc/>
    public void Render(Span<byte> pixels, bool scanned)
    {
        int width = Width;
        int height = Height;
        IVideoSource.ThrowIfNotFrame(pixels, width, height);
        Span<uint> output = MemoryMarshal.Cast<byte, uint>(pixels);
        output.Fill(s_off);

        ReadOnlySpan<byte> registers = scanned ? _shownRegisters : _crtc.Registers;
        ReadOnlySpan<byte> memory = scanned ? _shownMemory : _memory;
        int displayed = registers[1];
        int columns = Math.Min(displayed, MostColumns);
        int linesPerRow = registers[9] + 1;
        int lines = Math.Min(registers[6] * linesPerRow, height);
        int start = (registers[12] << 8) | registers[13];
        int cursor = ((registers[14] << 8) | registers[15]) & (MemorySize - 1);
        int cursorStart = registers[10] & 0x1F;
        int cursorEnd = registers[11];
        bool cursorShown = (registers[10] & 0x60) switch
        {
            0x00 => true,
            0x20 => false,
            0x40 => (_frames & 8) == 0,
            _ => (_frames & 16) == 0
        };

        int left = (MostColumns - columns) / 2 * CharacterDots;
        int top = (height - lines) / 2;
        for (int y = 0; y < lines; y++)
        {
            (int row, int line) = Math.DivRem(y, linesPerRow);
            Span<uint> scan = output.Slice(((top + y) * width) + left, columns * CharacterDots);
            bool onCursorLine = cursorShown && line >= cursorStart && line <= cursorEnd;
            for (int column = 0; column < columns; column++)
            {
                int address = (start + (row * displayed) + column) & (MemorySize - 1);
                int dots = Dots(memory[address], line);
                if (onCursorLine && address == cursor) { dots ^= 0x1FF; }
                for (int dot = 0; dot < CharacterDots; dot++)
                {
                    scan[(column * CharacterDots) + dot] = (dots & (0x100 >> dot)) != 0 ? s_on : s_off;
                }
            }
        }
    }

    // A character's nine dots on a line, the first in bit 8.
    private int Dots(byte code, int line)
    {
        int dots = _characters[((code & 0x7F) * CharacterLines) + (line & (CharacterLines - 1))];
        if ((code & 0x80) != 0) { dots ^= 0xFF; }
        return (dots << 1) | (dots & 1);
    }

    private static uint Rgba(byte red, byte green, byte blue) =>
        (uint)(red | (green << 8) | (blue << 16) | (0xFF << 24));
}
