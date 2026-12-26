// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Msx;

/// <content>
///  <para>
///   The CX5M's memory. Its I/O is the SVI-728's, but for reading the sound chip.
///  </para>
///  <para>
///   Designed from the memory map, I/O map and schematic of Yamaha's <i>MSX Computer CX-5M, YIS503F Service
///   Manual</i> (pages 4, 5 and 28 to 30). Slots: 0 has the 32K ROM at <c>$0000</c> and 32K of RAM at <c>$8000</c>; 1
///   is the cartridge slot on top; 2 the one at the back, for a cartridge or a disk interface; and 3 the one at
///   the side, with the FM unit (<see cref="MsxFmUnit"/>), or nothing, as the YIS503F was sold.
///  </para>
///  <para>
///   Yamaha's gate array, the YM5214, selects the slots and the ports, and is given A3 to A7 alone of a port's
///   address, so each port repeats through its eight, as the SVI-728's do; but the sound chip's gates (page 29) let it
///   be read at <c>$A2</c> and <c>$A6</c> alone. From a reset until the 8255 is written it shows slot 0, and it makes
///   a wait state in each opcode fetch (the YIS503's manual, sections 2-4-11 to 2-4-14). Resistors
///   pull the data bus up, so an address where nothing answers reads <c>$FF</c>.
///  </para>
/// </content>
public sealed partial class MsxBus
{
    /// <summary>
    ///  The size of the CX5M's RAM.
    /// </summary>
    public const int Cx5mRamSize = 0x8000;

    /// <summary>
    ///  Gets the CX5M's FM unit, or null for none.
    /// </summary>
    public MsxFmUnit? FmUnit { get; }

    /// <summary>
    ///  Gets whether an address reaches the FM unit's registers, where the Z80 waits a clock.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>Whether it does.</returns>
    internal bool ReachesFmRegisters(ushort address) =>
        FmUnit is not null && SlotAt(address) == ExpandedSlot && MsxFmUnit.AreaAt(address) == MsxMemoryArea.FmRegisters;

    private MsxMemoryArea Cx5mAreaAt(ushort address) => SlotAt(address) switch
    {
        0 => address < MsxRoms.BiosSize ? MsxMemoryArea.Rom : MsxMemoryArea.Ram,
        NmsCartridgeSlot when Cartridge?.Answers(address) == true => MsxMemoryArea.Cartridge,
        NmsSecondCartridgeSlot when DiskInterface?.Answers(address) == true => MsxMemoryArea.DiskInterface,
        NmsSecondCartridgeSlot when SecondCartridge?.Answers(address) == true => MsxMemoryArea.Cartridge2,
        ExpandedSlot when FmUnit is not null => MsxFmUnit.AreaAt(address),
        _ => MsxMemoryArea.Empty
    };

    private byte Cx5mRead(ushort address) => SlotAt(address) switch
    {
        0 => address < MsxRoms.BiosSize ? _bios[address] : _ram[RamIndex(address)],
        NmsCartridgeSlot => Cartridge?.Read(address) ?? OpenBus,
        NmsSecondCartridgeSlot => DiskInterface?.Read(address) ?? SecondCartridge?.Read(address) ?? OpenBus,
        _ => FmUnit?.Read(address) ?? OpenBus
    };

    private void Cx5mWrite(ushort address, byte value)
    {
        switch (SlotAt(address))
        {
            case 0 when address >= MsxRoms.BiosSize:
                _ram[RamIndex(address)] = value;
                break;
            case NmsCartridgeSlot:
                Cartridge?.Write(address, value);
                break;
            case NmsSecondCartridgeSlot:
                DiskInterface?.Write(address, value);
                SecondCartridge?.Write(address, value);
                break;
            case ExpandedSlot:
                FmUnit?.Write(address, value);
                break;
        }
    }
}
