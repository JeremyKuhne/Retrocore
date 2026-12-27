// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Msx;

/// <content>
///  <para>
///   The NMS 8250's memory and I/O.
///  </para>
///  <para>
///   Designed from the schematics in Philips's <i>NMS 8250 Service Manual</i> (PDF pages 11 to 24) and its memory layout
///   (page 39), and the <i>MSX2 Technical Handbook</i>, chapter 5 sections 6 and 7 and appendix 6, for what is inside the
///   MSX engine, IC101.
///  </para>
///  <para>
///   Slots: 0 is the 32K ROM at <c>$0000</c>, 1 and 2 the cartridges, and 3 is four more. There, the byte
///   written at <c>$FFFF</c> selects one of the four for each page, as port A of the 8255 does a slot, and reads back
///   inverted: 3-0 has the extension ROM, 3-2 the RAM and 3-3 the disk interface. The extension ROM is on the first 14
///   address lines and its slot's select alone (page 12), so it repeats in all four pages.
///  </para>
///  <para>
///   The RAM is eight 16K segments. A 74LS670, IC149, has the segment each page shows, written at <c>$FC</c> to
///   <c>$FF</c>; these read back in bits 0 to 2. No reset reaches it, and here it comes up cleared. The data bus has
///   pull-ups (RN104), so whatever nothing drives reads 1.
///  </para>
///  <para>
///   Ports: <c>$90</c> and <c>$91</c>, the printer; <c>$98</c> to <c>$9B</c>, the V9938; <c>$A0</c> to <c>$A2</c>, the
///   sound chip; <c>$A8</c> to <c>$AB</c>, the 8255; <c>$B4</c> and <c>$B5</c>, the clock's register number and its digit,
///   while bit 7 of the last byte at <c>$F5</c> is 1, which a reset clears; and the mapper's. IC159 decodes <c>$F5</c>
///   without looking at the direction, so reading it stores the pulled up bus, <c>$FF</c>. The manual doesn't say which
///   address lines the MSX engine decodes, so its ports answer only at the handbook's addresses.
///  </para>
/// </content>
public sealed partial class MsxBus
{
    /// <summary>
    ///  The size of the NMS 8250's RAM.
    /// </summary>
    public const int NmsRamSize = 0x2_0000;

    private const int NmsCartridgeSlot = 1;
    private const int NmsSecondCartridgeSlot = 2;

    // The slot that four more are in, and theirs.
    private const int ExpandedSlot = 3;
    private const int SubRomSubslot = 0;
    private const int RamSubslot = 2;
    private const int DiskSubslot = 3;
    private const ushort SlotRegister = 0xFFFF;

    // The mapper's registers: each page's 16K segment.
    private readonly byte[] _segments = new byte[4];

    // The register at $FFFF.
    private byte _subslots;

    // The clock: the register that port $B4 selected, whether port $F5 lets it answer, and the part of a cycle of its
    // crystal that has passed, in the Z80's clocks times the crystal's rate.
    private int _clockRegister;
    private bool _clockEnabled;
    private int _clockPhase;
    private long _lastCrystalClock;
    private long _nextCrystalClock = long.MaxValue;

    /// <summary>
    ///  Gets the clock, or null on an MSX of the first generation.
    /// </summary>
    public Rp5c01? Clock { get; }

    /// <summary>
    ///  Gets the extension ROM, empty for an MSX.
    /// </summary>
    public ReadOnlySpan<byte> SubRom => _subRom;

    /// <summary>
    ///  Gets the slot within an expanded slot that an address reaches.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The slot, 0 to 3, or null where <see cref="SlotAt"/>'s isn't expanded.</returns>
    public int? SubslotAt(ushort address) =>
        SlotAt(address) switch
        {
            0 when IsPanasonic => WxSubslot(0, address),
            ExpandedSlot when !IsFirstGeneration => Subslot(address),
            _ => null
        };

    /// <summary>
    ///  Gets the RAM's own address for one of the Z80's, wherever RAM is selected for it.
    /// </summary>
    /// <param name="address">The Z80's address.</param>
    /// <returns>The place in <see cref="Ram"/>.</returns>
    public int RamIndex(ushort address) =>
        IsFirstGeneration ? address & (_ram.Length - 1) : ((_segments[address >> 14] << 14) | (address & 0x3FFF)) & (_ram.Length - 1);

    /// <summary>
    ///  Gets whether an address reaches the RAM that the BIOS starts with there: on a machine with a mapper, its segment 3
    ///  at $0000, then 2, 1, and 0 at $C000.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it does, rather than another slot or segment.</returns>
    public bool IsStartingRam(ushort address) =>
        AreaAt(address) == MsxMemoryArea.Ram
            && (IsFirstGeneration || RamIndex(address) >> 14 == 3 - (address >> 14));

    private int Subslot(ushort address) => (_subslots >> ((address >> 14) * 2)) & 3;

    private MsxMemoryArea NmsAreaAt(ushort address)
    {
        switch (SlotAt(address))
        {
            case 0:
                return address < MsxRoms.BiosSize ? MsxMemoryArea.Rom : MsxMemoryArea.Empty;
            case NmsCartridgeSlot:
                return Cartridge?.Answers(address) == true ? MsxMemoryArea.Cartridge : MsxMemoryArea.Empty;
            case NmsSecondCartridgeSlot:
                return SecondCartridge?.Answers(address) == true ? MsxMemoryArea.Cartridge2 : MsxMemoryArea.Empty;
            case ExpandedSlot when address == SlotRegister:
                return MsxMemoryArea.SlotRegister;
            default:
                return ExpandedAreaAt(address);
        }
    }

    private MsxMemoryArea ExpandedAreaAt(ushort address) => Subslot(address) switch
    {
        SubRomSubslot => MsxMemoryArea.SubRom,
        RamSubslot => MsxMemoryArea.Ram,
        DiskSubslot when DiskInterface?.Answers(address) == true => MsxMemoryArea.DiskInterface,
        _ => MsxMemoryArea.Empty
    };

    private byte NmsRead(ushort address) => NmsAreaAt(address) switch
    {
        MsxMemoryArea.Rom => _bios[address],
        MsxMemoryArea.SubRom => _subRom[address & (MsxRoms.SubRomSize - 1)],
        MsxMemoryArea.Ram => _ram[RamIndex(address)],
        MsxMemoryArea.Cartridge => Cartridge?.Read(address) ?? OpenBus,
        MsxMemoryArea.Cartridge2 => SecondCartridge?.Read(address) ?? OpenBus,
        MsxMemoryArea.DiskInterface => DiskInterface?.Read(address) ?? OpenBus,
        MsxMemoryArea.SlotRegister => (byte)~_subslots,
        _ => OpenBus
    };

    private void NmsWrite(ushort address, byte value)
    {
        switch (SlotAt(address))
        {
            case NmsCartridgeSlot:
                Cartridge?.Write(address, value);
                break;
            case NmsSecondCartridgeSlot:
                SecondCartridge?.Write(address, value);
                break;
            case ExpandedSlot when address == SlotRegister:
                _subslots = value;
                break;
            case ExpandedSlot when Subslot(address) == RamSubslot:
                _ram[RamIndex(address)] = value;
                break;
            case ExpandedSlot when Subslot(address) == DiskSubslot:
                DiskInterface?.Write(address, value);
                break;
        }
    }

    private byte NmsIn(int port)
    {
        switch (port)
        {
            case 0x90:
                return ReadPrinter();
            case 0x98:
                return _v9938?.ReadData() ?? OpenBus;
            case 0x99:
                return _v9938?.ReadStatus() ?? OpenBus;
            case 0xA2:
                return ReadSound();
            case >= 0xA8 and <= 0xAB:
                return ReadPpi(port & 3);
            case 0xB5 when _clockEnabled && Clock is { } clock:
                return (byte)(0xF0 | clock.Read(_clockRegister));
            case 0xF5:
                _clockEnabled = true;
                return OpenBus;
            case >= 0xFC:
                return (byte)(0xF8 | _segments[port & 3]);
            default:
                return OpenBus;
        }
    }

    private void NmsOut(int port, byte value)
    {
        switch (port)
        {
            case 0x90:
                WriteStrobe(value);
                break;
            case 0x91:
                _printerData = value;
                break;
            case 0x98:
                _v9938?.WriteData(value);
                break;
            case 0x99:
                _v9938?.WriteControl(value);
                break;
            case 0x9A:
                _v9938?.WritePalette(value);
                break;
            case 0x9B:
                _v9938?.WriteIndirect(value);
                break;
            case 0xA0:
                Audio.Chip.LatchAddress(value);
                break;
            case 0xA1:
                Audio.Chip.Write(value);
                break;
            case >= 0xA8 and <= 0xAB:
                WritePpi(port & 3, value);
                break;
            case 0xB4 when _clockEnabled:
                _clockRegister = value & 0x0F;
                break;
            case 0xB5 when _clockEnabled:
                Clock?.Write(_clockRegister, value);
                break;
            case 0xF5:
                _clockEnabled = (value & 0x80) != 0;
                break;
            case >= 0xFC:
                _segments[port & 3] = (byte)(value & 7);
                break;
        }
    }

    private void TickClock(long next)
    {
        _clockPhase += ((int)(next - _lastCrystalClock) * RicohClock.CrystalHertz) - MsxTiming.ClockHertz;
        _lastCrystalClock = next;
        Clock?.Advance(1);
        SetCrystalDeadline();
    }

    private void SetCrystalDeadline()
    {
        int ticks = (MsxTiming.ClockHertz - _clockPhase + RicohClock.CrystalHertz - 1) / RicohClock.CrystalHertz;
        _nextCrystalClock = _lastCrystalClock + ticks;
    }
}
