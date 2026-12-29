// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.JupiterAce;

/// <summary>
///  The Jupiter Ace's memory and I/O.
/// </summary>
/// <remarks>
///  <para>
///   The board's memory is in the first 16K, a 4K block for each chip or pair: the ROM's two, then the screen's and the
///   characters' RAM, which A11 tells apart, and the RAM of the dictionary, whose 1K comes four times. A RAM pack
///   starts at <c>$4000</c> (B. Wenzel's circuit diagram, Z29; the manual, chapter 24).
///  </para>
///  <para>
///   The characters' RAM can't be read back: while the Z80 reads it, seven of its address lines reach the data bus
///   through resistors too, so the model gives the byte with A3 to A9 mixed in, as
///   <see cref="JupiterAceVideo.FloatingBus"/> does.
///  </para>
///  <para>
///   The board looks at A0 alone for its port. Reading it gives the keys of the half-rows that A8 to A15 select in bits
///   0 to 4, and lets the loudspeaker go; writing it puts bit 3 on the tape and pushes the loudspeaker (chapter 26).
///   Bit 5 is the tape's input, which reads 0 with no tape running. The buffer that reads the port, Z14, has no bits 6
///   and 7.
///  </para>
/// </remarks>
public sealed class JupiterAceBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    /// <summary>
    ///  Where the ROM ends and the RAM that the picture shares starts.
    /// </summary>
    internal const int SharedStart = 0x2000;

    /// <summary>
    ///  Where the shared RAM ends and the dictionary's starts.
    /// </summary>
    internal const int SharedEnd = 0x3000;

    /// <summary>
    ///  Where a RAM pack starts.
    /// </summary>
    internal const int PackStart = 0x4000;

    // The address lines that choose the characters' RAM and the addresses that wait for the picture.
    private const int CharactersBit = 0x0800;
    private const int WaitBit = 0x0400;

    private const int RamMask = JupiterAceVideo.RamSize - 1;

    private const byte TapeOutput = 0x08;
    private const byte TapeInput = 0x20;
    private const byte UndrivenBits = 0xC0;

    private readonly byte[] _rom;
    private readonly byte[] _ram = new byte[JupiterAceVideo.RamSize];
    private readonly byte[] _pack;

    /// <summary>
    ///  Creates the bus.
    /// </summary>
    /// <param name="roms">The ROM.</param>
    /// <param name="packSize">The bytes of the RAM pack, or 0 without one.</param>
    internal JupiterAceBus(JupiterAceRoms roms, int packSize)
    {
        _rom = roms.Rom.ToArray();
        _pack = new byte[packSize];
        Typing = new(Keyboard, _ram);
        CassetteDrive = new(Cassette);
    }

    /// <summary>
    ///  Gets the picture.
    /// </summary>
    public JupiterAceVideo Video { get; } = new();

    /// <summary>
    ///  Gets the sound.
    /// </summary>
    public JupiterAceAudio Audio { get; } = new();

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public JupiterAceKeyboard Keyboard { get; } = new();

    /// <summary>
    ///  Gets the typing on it.
    /// </summary>
    public JupiterAceTyping Typing { get; }

    /// <summary>
    ///  Gets the cassette recorder.
    /// </summary>
    public SpectrumCassette Cassette { get; } = new(JupiterAceMachine.ClockHertz);

    /// <summary>
    ///  Gets the cassette recorder as a device.
    /// </summary>
    public JupiterAceCassetteDrive CassetteDrive { get; }

    /// <summary>
    ///  Gets or sets whether the Z80 has read the port since this was last set to false.
    /// </summary>
    internal bool HasReadPort { get; set; }

    /// <summary>
    ///  Gets the ROM.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the 1K of RAM at <c>$3C00</c>.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the RAM pack, empty without one.
    /// </summary>
    public Span<byte> RamPack => _pack;

    /// <summary>
    ///  Gets the level the computer writes to the tape.
    /// </summary>
    public bool TapeLevel { get; private set; }

    /// <summary>
    ///  Gets whether an address is the RAM's that the picture shares.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsShared(ushort address) => address is >= SharedStart and < SharedEnd;

    /// <summary>
    ///  Gets whether an address in the shared RAM gives way to the picture.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it does.</returns>
    internal static bool Waits(ushort address) => (address & WaitBit) != 0;

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        byte value = Peek(address);
        if (!IsShared(address)) { return value; }

        // The picture gets the RAM's own byte, before the resistors.
        Video.Transfer(value);
        if ((address & CharactersBit) != 0) { value |= (byte)((address >> 3) & 0x7F); }
        return value;
    }

    /// <summary>
    ///  Reads what is in memory, the characters' shapes too, which the Z80 can't.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte, or what floats on the bus where there is nothing.</returns>
    public byte Peek(ushort address) => address < SharedStart
        ? _rom[address]
        : Cell(address, out byte[] memory) is >= 0 and int offset ? memory[offset] : Video.FloatingBus;

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        Poke(address, value);
        if (IsShared(address)) { Video.Transfer(value); }
    }

    /// <summary>
    ///  Changes a byte of RAM, without the Z80's access. Anywhere else it does nothing.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    internal void Poke(ushort address, byte value)
    {
        if (address < SharedStart) { return; }
        int offset = Cell(address, out byte[] memory);
        if (offset >= 0) { memory[offset] = value; }
    }

    // The RAM above the ROM that an address reaches, and the place in it, or -1 for none.
    private int Cell(ushort address, out byte[] memory)
    {
        if (address >= PackStart)
        {
            memory = _pack;
            int offset = address - PackStart;
            return offset < _pack.Length ? offset : -1;
        }

        memory = !IsShared(address)
            ? _ram
            : (address & CharactersBit) != 0 ? Video.CharacterMemory : Video.ScreenMemory;

        return address & RamMask;
    }

    /// <inheritdoc/>
    public byte In(ushort port)
    {
        byte floating = Video.FloatingBus;
        if ((port & 1) != 0) { return floating; }
        Audio.Speaker = false;
        HasReadPort = true;
        int tape = Cassette.IsMoving && Cassette.Mode == TapeMode.Playing && Cassette.Input ? TapeInput : 0;
        return (byte)((floating & UndrivenBits) | tape | Keyboard.Read((byte)(port >> 8)));
    }

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        if ((port & 1) != 0) { return; }
        Audio.Speaker = true;
        TapeLevel = (value & TapeOutput) != 0;
    }

    /// <summary>
    ///  Gets what an address reaches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The area.</returns>
    public JupiterAceMemoryArea AreaAt(ushort address) => address switch
    {
        < SharedStart => JupiterAceMemoryArea.Rom,
        < SharedEnd => (address & CharactersBit) != 0 ? JupiterAceMemoryArea.Characters : JupiterAceMemoryArea.Screen,
        < PackStart => JupiterAceMemoryArea.Ram,
        _ => address - PackStart < _pack.Length ? JupiterAceMemoryArea.RamPack : JupiterAceMemoryArea.Empty
    };
}
