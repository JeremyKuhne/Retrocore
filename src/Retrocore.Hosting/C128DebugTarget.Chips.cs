// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;

namespace Retrocore.Hosting;

// The chips' registers for the Variables view's Chips scope, read without side effects: the VIC-IIe's, the SID's and
// the CIAs' as CommodoreChipViews reads them, the MMU's from the guide's chapter 13 and the VDC's from its figure
// 10-1, "8563 VDC Register Map".
internal sealed partial class C128DebugTarget
{
    // The 8563's registers' names, R0-R36, by number, after the guide's figure 10-1 (whose R37 is a later VDC's).
    private static readonly string[] s_vdcNames =
    [
        "Horizontal total", "Horizontal displayed", "Horizontal sync position", "Vertical and horizontal sync width",
        "Vertical total", "Vertical total adjust", "Vertical displayed", "Vertical sync position", "Interlace mode",
        "Character total vertical", "Cursor mode, start scan line", "Cursor end scan line", "Display start address hi",
        "Display start address lo", "Cursor position hi", "Cursor position lo", "Light pen vertical",
        "Light pen horizontal", "Update address hi", "Update address lo", "Attribute start address hi",
        "Attribute start address lo", "Character total and displayed horizontal", "Character displayed vertical",
        "Vertical smooth scroll", "Horizontal smooth scroll", "Foreground and background colour",
        "Address increment per row", "Character base address", "Underline scan line", "Word count", "Data",
        "Block start address hi", "Block start address lo", "Display enable begin", "Display enable end",
        "DRAM refresh rate"
    ];

    // The I/O bank, which reads the chips whatever the MMU maps at $D000.
    private DebugMemoryBank Io => Banks.Single(bank => bank.Name == "io");

    private List<DebugChip> CreateChips()
    {
        C128Bus bus = _machine.Bus;
        CommodoreChipViews views = new(
            _machine.Vic,
            bus,
            () => (_machine.Mmu.C64Mode ? 0 : _machine.Mmu.VideoBank << 16) | bus.VideoBank,
            _machine.Sid,
            _machine.CpuHertz,
            address => bus.PeekIo((ushort)address) ?? 0xFF,
            "as the RCR's bit 6 (in C128 mode) and CIA 2's port A bits 0 and 1, inverted, choose");

        return
        [
            new("VIC-IIe", views.VicSummary, views.VicRegisters, Io),
            new("SID", views.SidSummary, views.SidRegisters, Io),
            new(
                "CIA 1",
                () => views.CiaSummary(_machine.Cia1, 0xDC00),
                () => views.CiaRegisters(_machine.Cia1, 0xDC00),
                Io),
            new(
                "CIA 2",
                () => views.CiaSummary(_machine.Cia2, 0xDD00),
                () => views.CiaRegisters(_machine.Cia2, 0xDD00),
                Io),
            new("MMU", MmuSummary, MmuRegisters, Io),
            new("VDC", VdcSummary, VdcRegisters, Banks.Single(bank => bank.Name == "vdc")),
            .. RamExpansionUnit.Chips(bus.RamExpansion, Io)
        ];
    }

    // The MMU: the mode, which processor has the bus, and the configuration.
    private string MmuSummary()
    {
        C128Mmu mmu = _machine.Mmu;
        string mode = mmu.C64Mode ? "C64 mode" : "C128 mode";
        string processor = mmu.Z80Enabled ? "the Z80 has the bus" : "the 8502 has the bus";
        return $"{mode}, {processor}, configuration ${mmu.Configuration:X2}";
    }

    private List<DebugChipRegister> MmuRegisters()
    {
        C128Mmu mmu = _machine.Mmu;
        int configuration = mmu.Configuration;
        int mode = mmu.ReadIo(5);
        int ram = mmu.RamConfiguration;
        List<DebugChipRegister> registers =
        [
            new("$D500 Configuration (CR)", $"${configuration:X2}: {Configuration(configuration)}", 0xD500),
            .. Enumerable.Range(1, 4).Select(index => new DebugChipRegister(
                $"$D50{index} Preconfiguration {(char)('A' + index - 1)} (PCR{(char)('A' + index - 1)})",
                $"${mmu.ReadIo(index):X2}: {Configuration(mmu.ReadIo(index))}",
                (ushort)(0xD500 + index))),
            new(
                "$D505 Mode configuration (MCR)",
                $"${mode:X2}: {(mmu.Z80Enabled ? "Z80" : "8502")}, {(mmu.C64Mode ? "C64 mode" : "C128 mode")}, "
                    + $"fast serial {(mmu.FastSerialOut ? "out" : "in")}, GAME {Line(mode, C128Mmu.McrGame)}, "
                    + $"EXROM {Line(mode, C128Mmu.McrExRom)}, "
                    + $"40/80 key {((mode & C128Mmu.Mcr4080) != 0 ? "up" : "down")}",
                0xD505),
            new(
                "$D506 RAM configuration (RCR)",
                $"${ram:X2}: VIC-IIe in bank {mmu.VideoBank}, common RAM {Common(ram)}",
                0xD506),
            new(
                "$D507 Page 0 pointer (P0L, P0H)",
                $"page ${mmu.ReadIo(7):X2}, bank byte ${mmu.ReadIo(8) & 0x0F:X}",
                0xD507),
            new(
                "$D509 Page 1 pointer (P1L, P1H)",
                $"page ${mmu.ReadIo(9):X2}, bank byte ${mmu.ReadIo(10) & 0x0F:X}",
                0xD509),
            new("$D50B Version (VR)", $"${mmu.ReadIo(11):X2}", 0xD50B)
        ];

        return registers;

        static string Line(int mode, int bit) => (mode & bit) != 0 ? "high" : "low";
    }

    // What a configuration maps, by the guide's chapter 13 bit by bit: bit 0 the I/O, bit 1 $4000-$7FFF, bits 2-3
    // $8000-$BFFF, bits 4-5 $C000-$FFFF, bit 6 the RAM bank.
    private static string Configuration(int value)
    {
        string middle = ((value >> 2) & 3) switch
        {
            0 => "BASIC",
            1 => "the function ROM",
            2 => "the expansion port's ROM",
            _ => "RAM"
        };

        string high = ((value >> 4) & 3) switch
        {
            0 => "the kernal",
            1 => "the function ROM",
            2 => "the expansion port's ROM",
            _ => "RAM"
        };

        return $"bank {(value >> 6) & 1}, {((value & 2) != 0 ? "RAM" : "BASIC")} at $4000, {middle} at $8000, "
            + $"{high} at $C000, {((value & 1) != 0 ? "no I/O" : "I/O")} at $D000";
    }

    // The common RAM the RAM configuration register sets: 1K, 4K, 8K or 16K at the bottom, the top, both or neither.
    private static string Common(int value)
    {
        string size = (value & 3) switch
        {
            0 => "1K",
            1 => "4K",
            2 => "8K",
            _ => "16K"
        };

        return (value & 0x0C) switch
        {
            0 => "off",
            4 => $"{size} at the bottom",
            8 => $"{size} at the top",
            _ => $"{size} at the bottom and the top"
        };
    }

    // The VDC: its screen, where it starts, and the cursor.
    private string VdcSummary()
    {
        C128Vdc vdc = _machine.Vdc;
        bool bitmap = (vdc.PeekRegister(25) & 0x80) != 0;
        return $"{vdc.Columns}x{vdc.Rows} {(bitmap ? "bitmap" : "text")}, display ${vdc.DisplayStart:X4}, "
            + $"attributes ${vdc.AttributeStart:X4}, cursor ${vdc.CursorAddress:X4}";
    }

    private List<DebugChipRegister> VdcRegisters()
    {
        C128Vdc vdc = _machine.Vdc;
        List<DebugChipRegister> registers =
        [
            new("Status", $"${vdc.Peek(0):X2}{(vdc.VerticalBlank ? ", vertical blank" : "")}"),
            new("Update address", $"${vdc.UpdateAddress:X4}")
        ];

        for (int register = 0; register < s_vdcNames.Length; register++)
        {
            registers.Add(new($"R{register} {s_vdcNames[register]}", $"${vdc.PeekRegister(register):X2}"));
        }

        return registers;
    }
}
