// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

// The VIC-II's, SID's and CIAs' registers for the Variables view's Chips scope, as CommodoreChipViews reads them.
internal sealed partial class C64DebugTarget
{
    // The I/O bank, which reads the chips whatever the PLA maps at $D000.
    private DebugMemoryBank Io => Banks.Single(bank => bank.Name == "io");

    private List<DebugChip> CreateChips()
    {
        CommodoreChipViews views = new(
            _machine.Vic,
            _machine.Bus,
            () => _machine.Bus.VideoBank,
            _machine.Sid,
            _machine.CpuHertz,
            address => _machine.Bus.PeekIo((ushort)address) ?? 0xFF);

        return
        [
            new("VIC-II", views.VicSummary, views.VicRegisters, Io),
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
            .. RamExpansionUnit.Chips(_machine.RamExpansion, Io)
        ];
    }
}
