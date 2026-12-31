// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu;

namespace Retrocore.Machines.Commodore.C128;

/// <summary>
///  The 128's bus as the Z80 sees it: the 8502's map with the BIOS ROM at <c>$0000-$0FFF</c>, and the I/O through
///  the Z80's I/O cycles.
/// </summary>
/// <remarks>
///  <para>
///   The BIOS: the guide's chapter 13 ("The Mode Configuration Register": "When the Z80A takes control of the
///   Commodore 128, all memory references from $0000 through $0FFF are translated to $D000 through $DFFF, where the
///   CP/M BIOS exists in ROM") and chapter 16 ("The Translated Address Bus"). It is there only in RAM bank 0: the
///   128's CP/M map (the plans repository's
///   <c>RetroCore/assets/docs/c128/C128CPM.txt</c>) has the ROM at bank 0's
///   <c>$0000-$0FFF</c> and CP/M's page zero at bank 1's, and <em>Mapping</em>'s <c>$D505</c> entry says the Z80
///   "never disturbs the lowest 4K of block 0 RAM". (Chapter 16's "Processor switching" says the BIOS "overlays
///   that critical section of RAM Bank 1", right after saying it spares the 8502's pointers and stack in bank 0;
///   the CP/M map and <em>Mapping</em> agree on bank 0.) The ROM's own start-up shows it is there whatever the
///   configuration register's I/O bit says: it writes <c>$3F</c> (RAM everywhere, no I/O) to the configuration
///   register and goes on running from <c>$008C</c>. A write there is translated too, to bank 0's RAM at
///   <c>$D000-$DFFF</c>, and so are the I/O cycles there, whose reads find that RAM rather than the ROM (VICE's
///   <c>tstouti2</c>, <c>c128modez80-16</c>, <c>-17</c> and <c>-21</c>). It goes away with either of the configuration
///   register's bank bits set, though a 128K machine wires only the lower to the RAM (VICE's <c>c128z80timing</c>
///   programs run under <c>$BE</c>), and in C64 mode (<c>c64modez80-00</c>).
///  </para>
///  <para>
///   Above <c>$0FFF</c>, and in bank 1, the Z80 sees the 8502's map: ROMs and RAM as the configuration register selects
///   them (the guide's chapter 14: "different ROM areas can overlay the RAM (with bleed-through on write operations)").
///   Its memory cycles don't reach the I/O block, even while the configuration register selects it, but what is under
///   it (<c>tstouti2</c>). The 8502's port at <c>$00</c> and <c>$01</c> is not the Z80's; it sees RAM there. In C64
///   mode, which the guide calls undefined with the Z80, it sees all of the 8502's map but the port, the I/O too.
///  </para>
///  <para>
///   While the configuration register selects I/O (bit 0 low), the Z80's memory cycles at <c>$1000-$13FF</c> reach
///   the colour RAM, as its I/O cycles there do (inferred from CP/M's BIOS, which writes the 40-column screen's
///   attributes there with <c>LD</c> under configuration <c>$3E</c> and keeps its keyboard tables in bank 0's RAM
///   at <c>$1000</c> under <c>$3F</c>, the CP/M map's "Keyboard definition tables").
///  </para>
///  <para>
///   The I/O space (<c>C128CPM.txt</c> and the CP/M BIOS's equates in the guide's appendix K): the I/O block at
///   <c>$D000-$DFFF</c> and the colour RAM at <c>$1000-$13FF</c>, each at the full 16-bit port address an
///   <c>IN r,(C)</c> or <c>OUT (C),r</c> puts on the bus. The I/O block is there whatever the configuration register's
///   I/O bit says, but the MMU doesn't answer a read while the bit deselects it (chapter 14: "The MMU can be accessed
///   in the I/O area (only when I/O is enabled in Z80 space)"; <c>c128modez80-10</c>), though it takes a write
///   (<c>tstz80bk</c>). At other addresses the Z80's I/O cycles reach what its memory cycles do (<c>c128modez80-14</c>
///   and <c>c64modemmu</c>'s other programs). A read of <c>$D700-$D7FF</c>, where no chip is, finds <c>$FF</c> with the
///   I/O selected and the VIC-IIe's last byte without (<c>c128modez80-23</c> and <c>-24</c>).
///  </para>
/// </remarks>
internal sealed class C128Z80Bus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    private readonly C128Bus _bus;

    /// <summary>
    ///  Creates the Z80's view of a bus.
    /// </summary>
    /// <param name="bus">The bus.</param>
    public C128Z80Bus(C128Bus bus) => _bus = bus;

    /// <inheritdoc/>
    public byte Read(ushort address)
    {
        if (InBios(address))
        {
            return _bus.ReadBios(address);
        }

        return InColourRam(address) ? _bus.ReadIo(0x800 | (address & 0x3FF)) : _bus.ReadMemory(address, z80: true);
    }

    /// <inheritdoc/>
    public void Write(ushort address, byte value)
    {
        if (InBios(address))
        {
            _bus.Ram[0xD000 | address] = value;
        }
        else if (InColourRam(address))
        {
            _bus.WriteIo(0x800 | (address & 0x3FF), value);
        }
        else
        {
            _bus.WriteMemory(address, value, z80: true);
        }
    }

    /// <summary>
    ///  Reads what the Z80 reads at an address, without a read's side effects, for the debugger.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The byte.</returns>
    public byte Peek(ushort address)
    {
        if (InBios(address))
        {
            return _bus.ReadBios(address);
        }

        return InColourRam(address)
            ? _bus.ReadIo(0x800 | (address & 0x3FF), sideEffects: false)
            : _bus.ReadMemory(address, sideEffects: false, z80: true);
    }

    /// <summary>
    ///  Gets what answers the Z80's read or write of an address, as the MMU and the PLA map it now: the BIOS, in the
    ///  kernal's ROM, at <c>$0000-$0FFF</c> of bank 0, whose writes reach bank 0's RAM at <c>$D000-$DFFF</c>; the
    ///  colour RAM at <c>$1000-$13FF</c> while the I/O is selected; and the 8502's map elsewhere, without its port or,
    ///  in C128 mode, the I/O block.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="write">Whether the access writes.</param>
    /// <returns>The area.</returns>
    public C128MemoryArea Area(ushort address, bool write = false)
    {
        if (InBios(address))
        {
            return write ? C128MemoryArea.Ram0 : C128MemoryArea.Kernal;
        }

        return InColourRam(address) ? C128MemoryArea.ColourRam : _bus.Area(address, write, z80: true);
    }

    /// <summary>
    ///  Writes a byte where the Z80 reads it, for the debugger: to the RAM or the colour RAM it reads there now.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The byte.</param>
    /// <returns>False where the Z80 reads ROM or I/O, which is left as it is.</returns>
    public bool TryPoke(ushort address, byte value)
    {
        switch (Area(address))
        {
            case C128MemoryArea.Ram0 or C128MemoryArea.Ram1:
                _bus.Ram[_bus.RamAddress(address, z80: true)] = value;
                return true;
            case C128MemoryArea.ColourRam:
                _bus.ColourRam[(_bus.ProcessorColourBank << 10) | (address & 0x3FF)] = (byte)(value & 0x0F);
                return true;
            default:
                return false;
        }
    }

    /// <summary>
    ///  Gets whether <see cref="TryPoke"/> writes an address now: where the Z80 reads RAM or the colour RAM.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>True where a byte poked there is what the Z80 reads back.</returns>
    public bool CanPoke(ushort address) =>
        Area(address) is C128MemoryArea.Ram0 or C128MemoryArea.Ram1 or C128MemoryArea.ColourRam;

    /// <summary>
    ///  Gets the address the 8502 reaches what the Z80 reads or writes at an address through: the BIOS at
    ///  <c>$D000-$DFFF</c> (the kernal chip's ROM for a read, bank 0's RAM for a write), the colour RAM at
    ///  <c>$D800-$DBFF</c>, and the same address elsewhere, though the 8502 may have the I/O at <c>$D000-$DFFF</c>,
    ///  over what the Z80 reaches there.
    /// </summary>
    /// <param name="address">The Z80's address.</param>
    /// <returns>The 8502's address.</returns>
    public ushort MachineAddress(ushort address)
    {
        if (InBios(address))
        {
            return (ushort)(0xD000 | address);
        }

        return InColourRam(address) ? (ushort)(0xD800 | (address & 0x3FF)) : address;
    }

    // The BIOS is at $0000-$0FFF in bank 0, with both of the configuration register's bank bits low.
    private bool InBios(ushort address) =>
        address < 0x1000 && !_bus.Mmu.C64Mode && (_bus.Mmu.Configuration & 0xC0) == 0;

    // Whether the configuration register selects I/O.
    private bool IoSelected => (_bus.Mmu.Configuration & 1) == 0;

    // The colour RAM is at $1000-$13FF while the configuration register selects I/O, in C64 mode too, as VICE's
    // c64modez80-03 and c64modez80-05 programs find.
    private bool InColourRam(ushort address) => address is >= 0x1000 and < 0x1400 && IoSelected;

    /// <inheritdoc/>
    public byte In(ushort port) => port switch
    {
        // The address is translated as a memory cycle's is, but the ROM doesn't answer, so the RAM does.
        < 0x1000 when InBios(port) => _bus.Ram[0xD000 | port],

        // Nothing drives the bus where the MMU has gone or no chip is, so it keeps the VIC-IIe's last byte.
        (>= 0xD500 and <= 0xD5FF) or (>= 0xD700 and <= 0xD7FF) when !_bus.Mmu.C64Mode && !IoSelected =>
            _bus.Vic.LastFetch,
        >= 0xD000 and <= 0xDFFF => _bus.ReadIo(port & 0xFFF),
        >= 0x1000 and <= 0x13FF => _bus.ReadIo(0x800 | (port & 0x3FF)),
        _ => Read(port)
    };

    /// <inheritdoc/>
    public void Out(ushort port, byte value)
    {
        switch (port)
        {
            case >= 0xD000 and <= 0xDFFF:
                _bus.WriteIo(port & 0xFFF, value);
                break;
            case >= 0x1000 and <= 0x13FF:
                _bus.WriteIo(0x800 | (port & 0x3FF), value);
                break;
            case < 0x1000 when InBios(port):
                _bus.Ram[0xD000 | port] = value;
                break;
            default:
                _bus.WriteMemory(port, value, z80: true);
                break;
        }
    }
}
