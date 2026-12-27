// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <content>
///  <para>
///   The FS-A1WX's memory and I/O.
///  </para>
///  <para>
///   Designed from its schematic, <i>Panasonic MSX2+ FS-A1WX Schematic</i> revision 04a, and the <i>MSX2 Technical
///   Handbook</i> and <i>MSX turbo R Technical Handbook</i>'s maps of an MSX2+'s slots and ports. Where each ROM is within
///   slots 0 and 3, and that the mapper's bit 7 reads 1, are decided within the gate array and the MSX engine, and are from
///   MAME's <c>msx2p.cpp</c> (BSD-3-Clause, Wilbert Pol).
///  </para>
///  <para>
///   Slots 0 and 3 are both four more, each with its own byte at <c>$FFFF</c>, which the slot shown in page 3 answers.
///   0-0 has the 32K ROM at <c>$0000</c> and 0-2 the MSX-MUSIC ROM at <c>$4000</c>; 1 and 2 are the cartridges; 3-0 has
///   the RAM, 3-1 the extension ROM at <c>$0000</c> and the Kanji driver at <c>$4000</c> to <c>$BFFF</c>, 3-2 the disk
///   interface and 3-3 the built-in programs (<see cref="MsxFirmware"/>). The RAM is four 16K segments that the
///   mapper's registers choose.
///  </para>
///  <para>
///   Ports, besides the NMS 8250's: <c>$40</c> to <c>$4F</c>, Panasonic's own (<see cref="MsxPanasonicPorts"/>);
///   <c>$7C</c> and <c>$7D</c>, the YM2413's register number and its byte; <c>$D8</c> to <c>$DB</c>, the Kanji ROM
///   (<see cref="MsxKanjiRom"/>), whose two levels bits 0 and 1 of the last byte at <c>$F5</c> connect; and <c>$F4</c>, a
///   byte that a reset leaves at <c>$FF</c> and that otherwise reads back, by which the BIOS knows a reset from a jump to
///   its start. <c>$F5</c> can't be read.
///  </para>
/// </content>
public sealed partial class MsxBus
{
    /// <summary>
    ///  The size of the FS-A1WX's RAM.
    /// </summary>
    public const int WxRamSize = 0x1_0000;

    private const int WxMusicSubslot = 2;
    private const int WxRamSubslot = 0;
    private const int WxSubRomSubslot = 1;
    private const int WxDiskSubslot = 2;
    private const int WxFirmwareSubslot = 3;

    private readonly byte[] _kanjiDriver = [];
    private readonly byte[] _musicRom = [];

    // The 8255 pins choose the active entry for each page, even when changed outside the processor's port writes.
    private readonly WxPage[] _wxPages = [];

    // Slot 0's register at $FFFF.
    private byte _firstSubslots;

    // Ports $F4 and $F5's Kanji bits.
    private byte _resetStatus;
    private int _kanjiEnabled;

    /// <summary>
    ///  Gets the FS-A1WX's or FS-A1ST's built-in programs, or null for another model.
    /// </summary>
    public MsxFirmware? Firmware { get; }

    /// <summary>
    ///  Gets the FS-A1WX's or FS-A1ST's Kanji driver, empty for another model.
    /// </summary>
    public ReadOnlySpan<byte> KanjiDriver => _kanjiDriver;

    /// <summary>
    ///  Gets the FS-A1WX's or FS-A1ST's MSX-MUSIC ROM, empty for another model.
    /// </summary>
    public ReadOnlySpan<byte> Music => _musicRom;

    /// <summary>
    ///  Gets the FS-A1WX's or FS-A1ST's Kanji ROM, or null for another model.
    /// </summary>
    public MsxKanjiRom? Kanji { get; }

    /// <summary>
    ///  Gets Panasonic's own ports in the FS-A1WX, or null for another model.
    /// </summary>
    public MsxPanasonicPorts? PanasonicPorts { get; }

    private MsxMemoryArea WxAreaAt(ushort address) => WxAreaAt(address, SlotAt(address));

    private MsxMemoryArea WxAreaAt(ushort address, int slot)
    {
        if (slot is NmsCartridgeSlot or NmsSecondCartridgeSlot) { return NmsAreaAt(address); }
        if (address == SlotRegister) { return MsxMemoryArea.SlotRegister; }
        int page = address >> 14;
        return (slot, WxSubslot(slot, address)) switch
        {
            (0, 0) when page < 2 => MsxMemoryArea.Rom,
            (0, WxMusicSubslot) when page == 1 => MsxMemoryArea.Music,
            (ExpandedSlot, WxRamSubslot) => MsxMemoryArea.Ram,
            (ExpandedSlot, WxSubRomSubslot) when page == 0 => MsxMemoryArea.SubRom,
            (ExpandedSlot, WxSubRomSubslot) when page < 3 => MsxMemoryArea.KanjiDriver,
            (ExpandedSlot, WxDiskSubslot) when DiskInterface?.Answers(address) == true => MsxMemoryArea.DiskInterface,
            (ExpandedSlot, WxFirmwareSubslot) when page < 3 => MsxMemoryArea.Firmware,
            _ => MsxMemoryArea.Empty
        };
    }

    private int WxSubslot(int slot, ushort address) =>
        ((slot == 0 ? _firstSubslots : _subslots) >> ((address >> 14) * 2)) & 3;

    private byte WxRead(ushort address)
    {
        int slot = SlotAt(address);
        ref readonly WxPage page = ref _wxPages[(slot << 2) | (address >> 14)];
        int offset = address & 0x3FFF;
        if (address != SlotRegister && page.Bytes is { } bytes) { return bytes[page.Offset + offset]; }
        if (page.Area == MsxMemoryArea.DiskInterface && offset < 0x3FF0 && DiskInterface is MsxTc8566DiskInterface disks)
        {
            return disks.RomByte(address);
        }

        return WxRead(address, WxAreaAt(address, slot));
    }

    /// <summary>
    ///  Gets the R800's wait for memory, using the same physical mapping as a read.
    /// </summary>
    /// <param name="address">The address reached by the processor.</param>
    /// <param name="previousRamPage">The last 256-byte DRAM page reached, updated on a page break.</param>
    /// <returns>The additional clocks, not including refresh.</returns>
    internal int WxMemoryWaits(ushort address, ref int previousRamPage)
    {
        int slot = SlotAt(address);
        if (slot is NmsCartridgeSlot or NmsSecondCartridgeSlot) { return MsxR800Waits.ExternalWaits; }
        if (address == SlotRegister) { return 0; }
        ref readonly WxPage page = ref _wxPages[(slot << 2) | (address >> 14)];
        if (page.Bytes != _ram) { return MsxR800Waits.RomWaits; }
        int ramPage = (page.Offset + (address & 0x3FFF)) >> 8;
        if (ramPage == previousRamPage) { return 0; }
        previousRamPage = ramPage;
        return MsxR800Waits.PageBreakWaits;
    }

    private void RebuildWxPages()
    {
        for (int page = 0; page < 4; page++)
        {
            RebuildWxPage(0, page);
            RebuildWxPage(ExpandedSlot, page);
        }
    }

    private void RebuildWxPage(int slot, int page)
    {
        ushort first = (ushort)(page << 14);
        MsxMemoryArea area = WxAreaAt(first, slot);
        _wxPages[(slot << 2) | page] = RamSource(first, area) is { } index
            ? new(_ram, index, area)
            : area switch
            {
                MsxMemoryArea.Rom => new(_bios, first, area),
                MsxMemoryArea.Music => new(_musicRom, 0, area),
                MsxMemoryArea.SubRom => new(_subRom, 0, area),
                MsxMemoryArea.KanjiDriver => new(_kanjiDriver, first - 0x4000, area),
                _ => new(Bytes: null, Offset: 0, Area: area)
            };
    }

    private byte WxRead(ushort address, MsxMemoryArea area) => area switch
    {
        MsxMemoryArea.Rom => _bios[address],
        MsxMemoryArea.Cartridge => Cartridge?.Read(address) ?? OpenBus,
        MsxMemoryArea.Cartridge2 => SecondCartridge?.Read(address) ?? OpenBus,
        MsxMemoryArea.SubRom => _subRom[address],
        MsxMemoryArea.KanjiDriver => _kanjiDriver[address - 0x4000],
        MsxMemoryArea.Music => _musicRom[address - 0x4000],
        MsxMemoryArea.DiskInterface => DiskInterface?.Read(address) ?? OpenBus,
        MsxMemoryArea.Firmware => Firmware?.Read(address) ?? OpenBus,
        MsxMemoryArea.SlotRegister => (byte)~(SlotAt(address) == 0 ? _firstSubslots : _subslots),
        _ => OpenBus
    };

    private void WxWrite(ushort address, byte value)
    {
        switch (WxAreaAt(address))
        {
            case MsxMemoryArea.Ram:
                WriteRam(RamIndex(address), value);
                break;
            case MsxMemoryArea.SlotRegister when SlotAt(address) == 0:
                _firstSubslots = value;
                RebuildWxPages();
                break;
            case MsxMemoryArea.SlotRegister:
                _subslots = value;
                RebuildWxPages();
                break;
            case MsxMemoryArea.DiskInterface:
                DiskInterface?.Write(address, value);
                break;
            case MsxMemoryArea.Firmware:
                Firmware?.Write(address, value);
                break;
            default:
                // A cartridge's registers may be where it answers no read.
                int slot = SlotAt(address);
                if (slot == NmsCartridgeSlot) { Cartridge?.Write(address, value); }
                if (slot == NmsSecondCartridgeSlot) { SecondCartridge?.Write(address, value); }
                break;
        }
    }

    // What a reset leaves at port $F4.
    private byte ResetStatus => (byte)(Model == MsxModel.FsA1st ? 0 : 0xFF);

    private byte WxIn(int port)
    {
        if (SystemIc?.Read(port, _boardClock) is { } value) { return value; }
        switch (port)
        {
            case >= 0x40 and <= 0x4F:
                return PanasonicPorts?.Read(port) ?? OpenBus;
            case 0xD9 when (_kanjiEnabled & 1) != 0:
                return Kanji?.Read(0) ?? OpenBus;
            case 0xDB when (_kanjiEnabled & 2) != 0:
                return Kanji?.Read(1) ?? OpenBus;
            case 0xF4:
                return _resetStatus;
            case 0xF5:
                return OpenBus;
            case >= 0xFC:
                return (byte)(0x80 | _segments[port & 3]);
            default:
                return NmsIn(port);
        }
    }

    private void WxOut(int port, byte value)
    {
        bool wasDram = SystemIc?.IsRomInRam == true;
        if (SystemIc is { } system && system.Write(port, value, _boardClock))
        {
            if (wasDram != system.IsRomInRam) { RebuildWxPages(); }
            if (port == 0xA4)
            {
                _nextPcmClock = system.NextSample(_boardClock);
                SetBoardDeadline();
            }

            return;
        }

        switch (port)
        {
            case >= 0x40 and <= 0x4F:
                PanasonicPorts?.Write(port, value);
                break;
            case 0x7C or 0x7D:
                Audio.Music?.Write(port & 1, value);
                break;
            case 0xD8 or 0xD9 when (_kanjiEnabled & 1) != 0:
                Kanji?.Write(0, high: port == 0xD9, value);
                break;
            case 0xDA or 0xDB when (_kanjiEnabled & 2) != 0:
                Kanji?.Write(1, high: port == 0xDB, value);
                break;
            case 0xF4:
                _resetStatus = value;
                break;
            case 0xF5:
                _kanjiEnabled = value & 3;
                _clockEnabled = (value & 0x80) != 0;
                break;
            case >= 0xFC:
                _segments[port & 3] = (byte)(value & 0x7F);
                RebuildWxPage(ExpandedSlot, port & 3);
                break;
            default:
                NmsOut(port, value);
                break;
        }
    }

    // What the reset line reaches in the FS-A1WX and FS-A1ST alone: their V9958 and YM2413 among it.
    private void ResetWx()
    {
        _v9938?.Reset();
        Audio.Music?.Reset();
        Firmware?.Reset();
        PanasonicPorts?.Reset();
        _firstSubslots = 0;
        SystemIc?.Reset();
        _nextPcmClock = long.MaxValue;
        SetBoardDeadline();
        _resetStatus = ResetStatus;
        _kanjiEnabled = 0;
        RebuildWxPages();
    }
}
