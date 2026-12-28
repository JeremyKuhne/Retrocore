// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Zx81;

/// <summary>
///  The ZX80's and ZX81's memory and I/O.
/// </summary>
/// <remarks>
///  <para>
///   A14 chooses between the ROM and the RAM, and neither A15 nor A13 is looked at, so both are in the Z80's space
///   several times over: the ROM at <c>$0000</c>, <c>$2000</c>, <c>$8000</c> and <c>$A000</c>, and the RAM, as often as
///   it fits, from <c>$4000</c> and <c>$C000</c>. A ZX80's 4K ROM needs A12 clear besides (the circuit diagram in the
///   ZX80's <i>Assembly Instructions</i>; Ferranti's drawing of the ULA, 2C210).
///  </para>
///  <para>
///   A RAM pack of 16K takes the place of the RAM inside.
///  </para>
///  <para>
///   Reading a port with A0 clear reads the keyboard: bits 0 to 4 are the keys of the half-rows that A8 to A15 select,
///   bit 6 is clear on a machine for 60 Hz, and bit 7 is the tape input. What it does besides, and what writing a port
///   does, is the display's (<see cref="Zx81Display"/>). A <see cref="Printer"/> answers the ports with A2 clear. A port or memory that
///   nothing answers reads <c>$FF</c>.
///  </para>
/// </remarks>
public sealed class Zx81Bus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    private const byte OpenBus = 0xFF;
    private const byte Nop = 0x00;

    // The bit of a byte in the display file that makes it an instruction instead of a character.
    private const byte InstructionBit = 0x40;

    // The address line that is low for the printer.
    private const ushort NotPrinter = 0x0004;

    private const byte KeyBits = 0x1F;
    private const byte UnusedBit = 0x20;
    private const byte Has50Hertz = 0x40;
    private const byte TapeBit = 0x80;

    private readonly byte[] _rom;
    private readonly byte[] _ram;

    // Whether the Z80 gets a NOP from its next read, in place of the character it fetches.
    private bool _hidesCharacter;

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="roms">Its ROM.</param>
    /// <param name="ramSize">The bytes of RAM.</param>
    internal Zx81Bus(Zx81Model model, Zx81Roms roms, int ramSize)
    {
        bool isZx80 = model == Zx81Model.Zx80;
        _rom = roms.Rom.ToArray();
        _ram = new byte[ramSize];
        Is60Hertz = model is Zx81Model.Ts1000 or Zx81Model.Ts1500;
        Display = new(isZx80, Is60Hertz);
        Keyboard = new();
        bool hasZx80Rom = roms.Rom.Length == Zx81Roms.Zx80Size;
        CassetteDrive = new(Cassette, hasZx80Rom);
        Typing = new(Keyboard, _ram, hasZx80Rom, Display.CyclesPerFrame);
    }

    /// <summary>
    ///  Gets the part of the board that turns what the Z80 does into a picture.
    /// </summary>
    public Zx81Display Display { get; }

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public Zx81Keyboard Keyboard { get; }

    /// <summary>
    ///  Gets the typing on it.
    /// </summary>
    public Zx81Typing Typing { get; }

    /// <summary>
    ///  Gets the cassette recorder.
    /// </summary>
    public Zx81Cassette Cassette { get; } = new();

    /// <summary>
    ///  Gets the cassette recorder as a device.
    /// </summary>
    public Zx81CassetteDrive CassetteDrive { get; }

    /// <summary>
    ///  Gets the ZX Printer on the expansion port, or null without one.
    /// </summary>
    public ZxPrinter? Printer { get; internal set; }

    /// <summary>
    ///  Gets whether the board tells the ROM to make a picture of 60 Hz instead of 50.
    /// </summary>
    public bool Is60Hertz { get; }

    /// <summary>
    ///  Gets the ROM, 4 or 8 KB.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the RAM.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the character that the board took from the last opcode fetch, or -1 if it took none.
    /// </summary>
    internal int Character { get; private set; } = -1;

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        if (_hidesCharacter)
        {
            _hidesCharacter = false;
            return Nop;
        }

        return Peek(address);
    }

    /// <summary>
    ///  Reads what is in memory, which the Z80 may get a <c>NOP</c> in place of (<see cref="StartFetch"/>).
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(ushort address)
    {
        if ((address & 0x4000) != 0) { return _ram[address & (_ram.Length - 1)]; }
        int offset = address & (Zx81Roms.Zx81Size - 1);
        return offset < _rom.Length ? _rom[offset] : OpenBus;
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if ((address & 0x4000) != 0) { _ram[address & (_ram.Length - 1)] = value; }
    }

    /// <inheritdoc/>
    public byte In(ushort port)
    {
        bool isKeyboard = (port & 1) == 0;
        Display.UsePort(port, isWrite: false);
        byte driven = Printer is { } printer && (port & NotPrinter) == 0 ? printer.Read() : OpenBus;
        if (!isKeyboard) { return driven; }
        if (!Display.MakesInterrupts) { Cassette.Read(); }
        byte value = (byte)((Keyboard.Read((byte)(port >> 8)) & KeyBits) | UnusedBit);
        if (!Is60Hertz) { value |= Has50Hertz; }
        if (Cassette.IsMoving && Cassette.Input) { value |= TapeBit; }
        return (byte)(value & driven);
    }

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        Display.UsePort(port, isWrite: true);
        if ((port & NotPrinter) == 0) { Printer?.Write(value); }
    }

    /// <summary>
    ///  Looks at the opcode the Z80 is about to fetch, as the board does: above <c>$8000</c>, a byte with bit 6 clear
    ///  is a character, which the board keeps, and the Z80 gets a <c>NOP</c>.
    /// </summary>
    /// <param name="address">Where the Z80 fetches.</param>
    /// <param name="halted">Whether it is halted, and fetches only to pass the time.</param>
    internal void StartFetch(ushort address, bool halted)
    {
        Character = -1;
        _hidesCharacter = false;
        if ((address & 0x8000) == 0 || halted) { return; }
        byte value = Peek(address);
        if ((value & InstructionBit) != 0) { return; }
        Character = value;
        _hidesCharacter = true;
    }

    /// <summary>
    ///  Reads the dots of the character that <see cref="StartFetch"/> kept, as the Z80 refreshes, and shows them.
    /// </summary>
    /// <param name="refresh">The Z80's refresh address, I and R.</param>
    /// <remarks>
    ///  <para>
    ///   The ROM's address is I's upper seven bits, the character's lower six and the display's three-bit count of
    ///   lines. The RAM is on the other side of the resistors that keep that address from the Z80's, so if I is the
    ///   RAM's, its byte at I and R is shown instead, which programs with high resolution use. A RAM pack that answers
    ///   only reads would need a modification for that; the one here answers.
    ///  </para>
    /// </remarks>
    internal void ShowCharacter(ushort refresh)
    {
        byte dots = Peek((refresh & 0x4000) != 0
            ? refresh
            : (ushort)((refresh & 0xFE00) | ((Character & 0x3F) << 3) | Display.CharacterLine));

        Display.Show((Character & 0x80) != 0 ? (byte)~dots : dots);
        Character = -1;
    }

    /// <summary>
    ///  Gets what an address reaches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public Zx81MemoryArea AreaAt(ushort address) => (address & 0x4000) != 0
        ? Zx81MemoryArea.Ram
        : (address & (Zx81Roms.Zx81Size - 1)) < _rom.Length ? Zx81MemoryArea.Rom : Zx81MemoryArea.Empty;
}
