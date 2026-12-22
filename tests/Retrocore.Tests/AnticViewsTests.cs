// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Machines.Atari;

namespace Retrocore.Tests;

/// <summary>
///  ANTIC and its display list, as the Variables view's Chips scope shows them.
/// </summary>
[TestClass]
public sealed class AnticViewsTests
{
    private const ushort List = 0x3000;

    /// <summary>
    ///  The GRAPHICS 0 list is three blank instructions, 24 lines of text whose first loads the screen's address, and
    ///  the jump back.
    /// </summary>
    [TestMethod]
    public void TheTextScreensListIsShown()
    {
        using AtariDebugTarget target = Launch();
        AtariMachineTests.RunToReady(target.Machine);
        IReadOnlyList<DebugChipRegister> rows = Chip(target, "Display list").Registers();
        rows.Should().HaveCount(3 + 24 + 1);
        ushort list = Word(target, 0x0230);
        ushort screen = Word(target, 0x58);
        rows[0].Address.Should().Be(list);
        rows[0].Name.Should().Be($"${list:X4} line 8");
        rows[0].Value.Should().StartWith("$70: 8 lines blank");
        rows[3].Name.Should().EndWith("line 32");
        rows[3].Value.Should().StartWith($"$42: mode 2, text (GRAPHICS 0), 8 lines; 40 bytes from ${screen:X4}, loaded");
        rows[26].Value.Should().StartWith($"$02: mode 2, text (GRAPHICS 0), 8 lines; 40 bytes from ${screen + (23 * 40):X4}");
        rows[27].Value.Should().StartWith($"$41: waits for vertical blank, then ${list:X4}");
        DebugChip antic = Chip(target, "ANTIC");
        antic.Summary().Should().StartWith("line ");
        antic.Registers().Single(register => register.Name.Contains("DMACTL", StringComparison.Ordinal))
            .Value.Should().Be("$22: display list on, normal playfield, no players or missiles, two-line resolution");
    }

    /// <summary>
    ///  Each row's scan line and screen address are where ANTIC runs that instruction and reads from, through scrolling,
    ///  jumps, every width of line and a 4K boundary of the screen's memory; and the one running is marked.
    /// </summary>
    [TestMethod]
    public void TheRowsAreWhatAnticRuns()
    {
        using AtariDebugTarget target = Launch();
        AtariMachineTests.RunToReady(target.Machine);
        byte[] program =
        [
            0x70, 0x30, 0x80,
            0x62, 0xF0, 0x3F, 0x22, 0x02,
            0x01, 0x20, 0x30
        ];

        byte[] rest = [0x10, 0x56, 0x00, 0x38, 0x07, 0x08, 0x19, 0x0A, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x24, 0x01, 0x40, 0x30];

        // Scrolling ends at the second jump, which takes its address three more times, each from the last.
        byte[] last = [0x44, 0x30, 0x00, 0x00, 0x48, 0x30, 0x00, 0x00, 0x4C, 0x30, 0x00, 0x00, 0x03, 0x04, 0x85, 0x41, 0x00, 0x30];
        for (int index = 0; index < program.Length; index++) { target.Poke((uint)(List + index), program[index]); }
        for (int index = 0; index < rest.Length; index++) { target.Poke((uint)(0x3020 + index), rest[index]); }
        for (int index = 0; index < last.Length; index++) { target.Poke((uint)(0x3040 + index), last[index]); }
        target.Poke(0x0230, 0x00);
        target.Poke(0x0231, 0x30);
        AtariMachine machine = target.Machine;
        Antic antic = machine.Bus.Antic;
        antic.Write(5, 3);
        ToLine(machine, 260);
        ToLine(machine, 260);

        DebugChip chip = Chip(target, "Display list");
        IReadOnlyList<DebugChipRegister> rows = chip.Registers();
        chip.Summary().Should().Be("$3000");
        rows.Should().NotContain(row => row.Value.Contains("running", StringComparison.Ordinal));

        List<(ushort Address, int Line, ushort Scan)> ran = [];
        ushort previous = 0;
        while (antic.Line is 260 or 261 or < 248)
        {
            machine.StepCycle();
            bool fetched = antic.Cycle is >= 10 and <= 20 && antic.Line is >= 8 and < 248;
            if (!fetched || antic.InstructionAddress == previous) { continue; }
            previous = antic.InstructionAddress;
            ran.Add((previous, antic.Line, antic.MemoryScan));
            chip.Registers().Where(row => row.Value.EndsWith("running", StringComparison.Ordinal))
                .Select(row => row.Address).Should().Equal([previous], $"it runs on line {antic.Line}");
        }

        rows.Select(row => row.Name).Should().Equal(ran.Select(step => $"${step.Address:X4} line {step.Line}"));
        for (int index = 0; index < rows.Count; index++)
        {
            int from = rows[index].Value.IndexOf(" from $", StringComparison.Ordinal);
            if (from < 0) { continue; }
            rows[index].Value.Substring(from + 7, 4).Should().Be($"{ran[index].Scan:X4}", rows[index].Value);
        }

        rows[2].Value.Should().Be("$80: 1 line blank; interrupt");
        rows[^1].Value.Should().Be("$41: waits for vertical blank, then $3000");
    }

    private static void ToLine(AtariMachine machine, int line)
    {
        while (machine.Bus.Antic.Line == line) { machine.StepCycle(); }
        while (machine.Bus.Antic.Line != line) { machine.StepCycle(); }
    }

    private static DebugChip Chip(AtariDebugTarget target, string name) => target.Chips.Single(chip => chip.Name == name);

    private static ushort Word(AtariDebugTarget target, uint address) =>
        (ushort)(target.Peek(address) | (target.Peek(address + 1) << 8));

    private static AtariDebugTarget Launch() => AtariDebugTarget.Launch(new JsonObject
    {
        ["machine"] = "atari800",
        ["roms"] = "sdk",
        ["diskDrives"] = 0,
        ["controllers"] = false
    });
}
