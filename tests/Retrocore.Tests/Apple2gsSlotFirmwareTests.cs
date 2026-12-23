// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2gs;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's firmware behind the ROM pages of slots 5 to 7, called as programs call it.
///  <see cref="Apple2gsMouseFirmwareTests"/> has slot 4's.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without Apple's ROMs (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsSlotFirmwareTests
{
    /// <summary>
    ///  Where the tests put a call's list of parameters.
    /// </summary>
    internal const uint List = 0x380;

    // Where the tests put a program.
    private const uint Program = 0x300;

    /// <summary>
    ///  Starts a machine without a disk, up to AppleSoft's prompt.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <returns>The machine.</returns>
    internal static Apple2gsMachine Applesoft(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        machine.RunUntil("Check startup device!");
        machine.Reset();
        machine.RunUntil("\n]");
        return machine;
    }

    /// <summary>
    ///  SmartPort's status call to unit 0 gives its count of devices, and refuses a wrong count of parameters, a
    ///  command and a unit that do not exist. ProDOS's entry has its parameters in page zero.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void SmartPortChecksItsCalls(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        uint entry = 0xC500u + machine.Bus.Peek(0xC5FF);
        SmartPort(0, 3).Should().Be((0, false));
        machine.Bus.Peek(0x2000).Should().Be(2);
        SmartPort(0, 2).Should().Be((4, true));
        SmartPort(0x3F, 3).Should().Be((1, true));
        SmartPort(0, 3, unit: 9).Should().Be((0x28, true));

        // The status of the first drive, with no disk in it.
        Poke(machine, 0x42, [0, 0x50, 0x00, 0x20, 0, 0]);
        Run(machine, [0x20, (byte)entry, (byte)(entry >> 8)])
            .Should().Be((version == Apple2gsRomVersion.Rom01 ? (byte)0x2B : (byte)0x2F, true));

        (byte Error, bool Carry) SmartPort(byte command, byte count, byte unit = 0)
        {
            Poke(machine, List, [count, unit, 0x00, 0x20, 0]);
            uint call = entry + 3;
            return Run(machine, [0x20, (byte)call, (byte)(call >> 8), command, (byte)(List & 0xFF), (byte)(List >> 8)]);
        }
    }

    /// <summary>
    ///  <c>PR#5</c> and <c>PR#6</c> without a disk show their message and go to <c>BASIC</c>.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="slot">The slot.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00, 5)]
    [DataRow(Apple2gsRomVersion.Rom01, 5)]
    [DataRow(Apple2gsRomVersion.Rom03, 5)]
    [DataRow(Apple2gsRomVersion.Rom00, 6)]
    [DataRow(Apple2gsRomVersion.Rom01, 6)]
    [DataRow(Apple2gsRomVersion.Rom03, 6)]
    public void StartWithoutADiskGoesToBasic(Apple2gsRomVersion version, int slot)
    {
        Apple2gsMachine machine = Applesoft(version);
        machine.Type($"PR#{slot}\r");
        machine.Run(seconds: 8);
        string[] lines = machine.Screen().Split('\n', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries);
        lines.Should().HaveCount(2);
        lines[0].Should().Be(slot == 5 ? "Check startup device!" : "Not a startup disk!");
        lines[1].Should().StartWith("]");
    }

    /// <summary>
    ///  AppleTalk's entries in ROMs 00 and 01 do nothing until the network's code is loaded: BASIC's three return
    ///  with A and X as they were, and Pascal's give $FF in X.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    public void AppleTalkWaitsForItsCode(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        for (uint entry = 0xC70D; entry <= 0xC710; entry++)
        {
            Run(machine, [0xA2, 0xC7, 0xA0, 0x70, 0x20, machine.Bus.Peek(entry), 0xC7]);
            machine.Processor.Registers.X.Should().Be(0xFF);
        }

        foreach (byte entry in (ReadOnlySpan<byte>)[0x00, 0x05, 0x07])
        {
            Run(machine, [0xA9, 0xC1, 0xA2, 0x07, 0x20, entry, 0xC7]).Error.Should().Be(0xC1);
            machine.Processor.Registers.X.Should().Be(0x07);
        }
    }

    /// <summary>
    ///  Writes bytes to a machine's memory.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="address">The address of the first byte.</param>
    /// <param name="values">The bytes.</param>
    internal static void Poke(Apple2gsMachine machine, uint address, ReadOnlySpan<byte> values)
    {
        for (int i = 0; i < values.Length; i++) { machine.Bus.Poke(address + (uint)i, values[i]).Should().BeTrue(); }
    }

    /// <summary>
    ///  Runs a program in emulation mode, up to a <c>JMP</c> to itself after it.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="program">The program.</param>
    /// <returns>A, which has a call's error, and the carry.</returns>
    internal static (byte Error, bool Carry) Run(Apple2gsMachine machine, ReadOnlySpan<byte> program)
    {
        TryRun(machine, program, instructions: 20_000_000).Should().BeTrue();
        return ((byte)machine.Processor.Registers.Accumulator, (machine.Processor.Registers.Status & 1) != 0);
    }

    /// <summary>
    ///  Runs a program as <see cref="Run"/> does, which may not come to its end.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="program">The program.</param>
    /// <param name="instructions">The most instructions to run.</param>
    /// <returns>Whether the program came to its end.</returns>
    internal static bool TryRun(Apple2gsMachine machine, ReadOnlySpan<byte> program, int instructions)
    {
        uint end = Program + (uint)program.Length;
        Poke(machine, Program, [.. program, 0x4C, (byte)end, (byte)(end >> 8)]);
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = new(
            Accumulator: 0,
            X: 0,
            Y: 0,
            StackPointer: 0x01FF,
            DirectPage: 0,
            DataBank: 0,
            ProgramBank: 0,
            ProgramCounter: (ushort)Program,
            Status: 0x30,
            Emulation: true);

        for (int i = 0; i < instructions && machine.Cpu.ProgramCounter != end; i++) { machine.StepInstruction(); }
        return machine.Cpu.ProgramCounter == end;
    }
}
