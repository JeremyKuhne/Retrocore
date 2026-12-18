// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  The 128's bus in C128 mode as the 8502 sees it: the MMU's banking over 128K of RAM and the ROMs, the 8502's port,
///  the colour RAM and the I/O. <see cref="Z80"/> is the same bus as the Z80 sees it.
/// </summary>
/// <remarks>
///  <para>
///   What answers an address is <see cref="C128Pla"/>'s, and where RAM lands is <see cref="C128Mmu.Translate"/>'s.
///   A function ROM selected with no ROM in its socket reads as the open bus, <c>$FF</c> here (<em>Mapping</em>'s
///   <c>$FF00</c> entry: "unpredictable changing values").
///  </para>
///  <para>
///   The 8502's port at <c>$00</c> (direction) and <c>$01</c> (data), from <em>Mapping</em>'s entries for those
///   locations and the guide's chapter 16 ("Other functions"): bit 0 (LORAM) picks the colour RAM bank the processor
///   sees and bit 1 (HIRAM) the one the VIC-IIe sees; bit 2 (CHAREN), low, shows the VIC-IIe the character ROM;
///   bits 3-5 are the cassette's write, key sense and motor lines; bit 6 reads the CAPS LOCK key, high while it is
///   up; bit 7 has no line and reads 0. Inputs read high here, as nothing yet pulls them low. A write to <c>$00</c>
///   or <c>$01</c> also writes the RAM there, as on the 64.
///  </para>
///  <para>
///   The I/O at <c>$D000-$DFFF</c> (the CP/M BIOS's equates in the guide's appendix K and <em>Mapping</em>'s
///   chapter 8): the VIC-IIe at <c>$D000</c>, the SID at <c>$D400</c>, the MMU at <c>$D500</c>, the VDC at
///   <c>$D600</c>, the colour RAM at <c>$D800</c>, CIA 1 at <c>$DC00</c> and CIA 2 at <c>$DD00</c>, and the expansion
///   port's I/O 1 and I/O 2 at <c>$DE00</c> and <c>$DF00</c>. In this step (D1b) only the MMU and the colour RAM are
///   real: the VIC-IIe, SID and CIAs keep what is written to them and read it back, but for the CIAs' ports, which read
///   all lines high (no key down, so the start-up's check for the Commodore key finds none), and the VDC's status reads
///   ready, until steps D1c and D1d put the chips there.
///  </para>
///  <para>
///   C64 mode (MCR bit 6) is phase D2's; until then the bus keeps C128 mode's map.
///  </para>
/// </remarks>
internal sealed class C128Bus : IBus<ushort, byte>
{
    private const byte OpenBus = 0xFF;

    // The port's direction and data registers.
    private byte _portDirection;
    private byte _portData;

    private readonly byte[] _ram = new byte[0x20000];
    private readonly byte[] _colourRam = new byte[0x800];
    private readonly byte[] _basicLow;
    private readonly byte[] _basicHigh;
    private readonly byte[] _kernal;
    private readonly byte[] _characters;

    // The chips D1c and D1d replace: their registers as written.
    private readonly byte[] _vic = new byte[0x40];
    private readonly byte[] _sid = new byte[0x20];
    private readonly byte[] _cia1 = new byte[0x10];
    private readonly byte[] _cia2 = new byte[0x10];
    private readonly byte[] _vdc = new byte[0x40];
    private byte _vdcAddress;

    /// <summary>
    ///  Creates the bus at power-on.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    public C128Bus(C128Roms roms)
    {
        ArgumentNullException.ThrowIfNull(roms);
        _basicLow = roms.BasicLow.ToArray();
        _basicHigh = roms.BasicHigh.ToArray();
        _kernal = roms.Kernal.ToArray();
        _characters = roms.Characters.ToArray();
        Z80 = new(this);
    }

    /// <summary>
    ///  Gets the MMU.
    /// </summary>
    public C128Mmu Mmu { get; } = new();

    /// <summary>
    ///  Gets the bus as the Z80 sees it.
    /// </summary>
    public C128Z80Bus Z80 { get; }

    /// <summary>
    ///  Gets the 128K of RAM, bank 1's from <c>$10000</c>.
    /// </summary>
    public Span<byte> Ram => _ram;

    /// <summary>
    ///  Gets the port's level on each line: the data register where a line is an output, high where it is an input,
    ///  but bit 7, which has no line.
    /// </summary>
    public byte PortLines => (byte)(((_portData & _portDirection) | ~_portDirection) & 0x7F);

    /// <summary>
    ///  Gets the colour RAM bank the processor sees: LORAM, the port's bit 0.
    /// </summary>
    public int ProcessorColourBank => PortLines & 1;

    /// <summary>
    ///  Resets what the system's RESET line resets: the MMU and the port.
    /// </summary>
    public void Reset()
    {
        Mmu.Reset();
        _portDirection = 0;
        _portData = 0;
    }

    /// <inheritdoc/>
    public byte Read(ushort address) => address switch
    {
        0 => _portDirection,
        1 => PortLines,
        _ => ReadMemory(address)
    };

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (address == 0)
        {
            _portDirection = value;
        }
        else if (address == 1)
        {
            _portData = value;
        }

        WriteMemory(address, value);
    }

    /// <summary>
    ///  Reads the memory map, as either processor sees it past the 8502's port.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    internal byte ReadMemory(int address)
    {
        int configuration = Mmu.Configuration;
        return C128Pla.Processor(address, configuration, write: false) switch
        {
            C128Bank.Ram => _ram[Mmu.Translate(address)],
            C128Bank.BasicLow => _basicLow[address - 0x4000],
            C128Bank.BasicHigh => _basicHigh[address - 0x8000],
            C128Bank.Kernal => _kernal[address - 0xC000],
            C128Bank.CharacterRom => _characters[0x1000 | (address & 0xFFF)],
            C128Bank.Io => ReadIo(address & 0xFFF),
            C128Bank.Mmu => Mmu.ReadHigh(address - 0xFF00),
            _ => OpenBus
        };
    }

    /// <summary>
    ///  Writes the memory map, as either processor sees it past the 8502's port.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    internal void WriteMemory(int address, byte value)
    {
        int configuration = Mmu.Configuration;
        switch (C128Pla.Processor(address, configuration, write: true))
        {
            case C128Bank.Ram:
                bool ram = C128Pla.Processor(address, configuration, write: false) == C128Bank.Ram;
                _ram[Mmu.Translate(address, ram)] = value;
                break;
            case C128Bank.Io:
                WriteIo(address & 0xFFF, value);
                break;
            case C128Bank.Mmu:
                Mmu.WriteHigh(address - 0xFF00, value);
                break;
        }
    }

    /// <summary>
    ///  Reads the I/O block.
    /// </summary>
    /// <param name="offset">The offset from <c>$D000</c>.</param>
    /// <returns>The byte.</returns>
    internal byte ReadIo(int offset) => (offset >> 8) switch
    {
        < 4 => _vic[offset & 0x3F],
        4 => _sid[offset & 0x1F],
        5 => Mmu.ReadIo(offset),

        // The VDC's status register: bit 7, ready. Its data register reads the register the address names.
        6 => (offset & 1) == 0 ? (byte)0x80 : _vdc[_vdcAddress & 0x3F],
        >= 8 and < 0xC => (byte)(_colourRam[(ProcessorColourBank << 10) | (offset & 0x3FF)] | 0xF0),
        0xC or 0xD when (offset & 0xF) < 2 => OpenBus,
        0xC => _cia1[offset & 0xF],
        0xD => _cia2[offset & 0xF],
        _ => OpenBus
    };

    /// <summary>
    ///  Writes the I/O block.
    /// </summary>
    /// <param name="offset">The offset from <c>$D000</c>.</param>
    /// <param name="value">The byte.</param>
    internal void WriteIo(int offset, byte value)
    {
        switch (offset >> 8)
        {
            case < 4:
                _vic[offset & 0x3F] = value;
                break;
            case 4:
                _sid[offset & 0x1F] = value;
                break;
            case 5:
                Mmu.WriteIo(offset, value);
                break;
            case 6 when (offset & 1) == 0:
                _vdcAddress = value;
                break;
            case 6:
                _vdc[_vdcAddress & 0x3F] = value;
                break;
            case >= 8 and < 0xC:
                _colourRam[(ProcessorColourBank << 10) | (offset & 0x3FF)] = (byte)(value & 0x0F);
                break;
            case 0xC:
                _cia1[offset & 0xF] = value;
                break;
            case 0xD:
                _cia2[offset & 0xF] = value;
                break;
        }
    }

    /// <summary>
    ///  Reads the Z80's BIOS ROM: the kernal chip's <c>$D000-$DFFF</c>.
    /// </summary>
    /// <param name="address">The Z80's address, <c>$0000-$0FFF</c>.</param>
    /// <returns>The byte.</returns>
    internal byte ReadBios(int address) => _kernal[0x1000 | (address & 0xFFF)];
}
