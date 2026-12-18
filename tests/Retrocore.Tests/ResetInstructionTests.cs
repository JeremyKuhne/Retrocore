// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  Whether a machine's reset abandons the instruction a step began, as the debugger reads it to drop the data
///  breakpoints that instruction hit: a CPU reset does, and the Model I's and Model III's resets, non-maskable
///  interrupts, do not.
/// </summary>
[TestClass]
public class ResetInstructionTests
{
    /// <summary>
    ///  The CoCo's reset resets its 6809, leaving no instruction in flight.
    /// </summary>
    [TestMethod]
    public void CocoResetAbandonsTheInstruction()
    {
        // LDA $00 and BRA back to it, from the reset vector at $A000.
        byte[] rom = new byte[0x2000];
        rom[0] = 0x96;
        rom[1] = 0x00;
        rom[2] = 0x20;
        rom[3] = 0xFC;
        rom[^2] = 0xA0;
        CocoMachine machine = new(new() { Model = CocoModel.Coco2, RamKilobytes = 64 }, CocoRoms.ForCoco12(rom, []));
        CocoDebugTarget target = new(machine);

        StepIntoAnInstruction(target);
        target.Reset();
        target.InInstruction.Should().BeFalse("the reset abandoned the instruction");
    }

    /// <summary>
    ///  The Kaypro's reset resets its Z80, leaving no instruction in flight.
    /// </summary>
    [TestMethod]
    public void KayproResetAbandonsTheInstruction()
    {
        KayproMachine machine = KayproTests.Create();
        KayproDebugTarget target = new(machine);

        StepIntoAnInstruction(target);
        target.Reset();
        target.InInstruction.Should().BeFalse("the reset abandoned the instruction");
    }

    /// <summary>
    ///  The Model I's reset is a non-maskable interrupt, taken once the Z80's instruction finishes, and its handler
    ///  then runs.
    /// </summary>
    [TestMethod]
    public void ModelIResetKeepsTheInstruction()
    {
        // LD A,($3C00), from $0000 again and again.
        byte[] system = new byte[0x3000];
        for (int address = 0; address < 0x2FFD; address += 3)
        {
            system[address] = 0x3A;
            system[address + 1] = 0x00;
            system[address + 2] = 0x3C;
        }

        Trs80Machine machine = new(new Trs80Configuration(), new Trs80Roms(system, new byte[Trs80Roms.CharacterGeneratorSize]));
        Trs80DebugTarget target = new(machine, revision: null);

        StepIntoAnInstruction(target);
        target.Reset();
        target.InInstruction.Should().BeTrue("the NMI waits for the instruction to finish");
        ReachesTheResetHandler(target);
    }

    /// <summary>
    ///  The Model III's reset is a non-maskable interrupt too, taken once the Z80's instruction finishes, and its handler
    ///  then runs.
    /// </summary>
    [TestMethod]
    public void ModelIIIResetKeepsTheInstruction()
    {
        // LD A,($3C00), from $0000 again and again.
        byte[] system = new byte[Trs80Model3Roms.SystemSize];
        for (int address = 0; address < system.Length - 2; address += 3)
        {
            system[address] = 0x3A;
            system[address + 1] = 0x00;
            system[address + 2] = 0x3C;
        }

        Trs80Model3Configuration configuration = new() { Variant = Trs80Model3Variant.Model3, RamKilobytes = 48 };
        Trs80Model3Roms roms = new(system, new byte[Trs80Model3Roms.CharacterGeneratorSize]);
        Trs80Model3Machine machine = new(configuration, roms);
        Trs80Model3DebugTarget target = new(machine);

        StepIntoAnInstruction(target);
        target.Reset();
        target.InInstruction.Should().BeTrue("the NMI waits for the instruction to finish");
        ReachesTheResetHandler(target);
    }

    // Finishes the instruction, then steps on until the reset reaches its handler, so a reset that did nothing fails.
    private static void ReachesTheResetHandler(IDebugTarget target)
    {
        bool reached = false;
        for (int cycle = 0; cycle < 200 && !reached; cycle++)
        {
            target.Processor.StepCycle();
            reached = target.TakeResetStop();
        }

        reached.Should().BeTrue("the NMI is taken once the instruction finishes");
        target.Processor.ProgramCounter.Should().Be(0x0066, "the Z80's NMI handler");
    }

    // Steps to a boundary, then into the instruction there.
    private static void StepIntoAnInstruction(IDebugTarget target)
    {
        IDebugProcessor cpu = target.Processor;
        for (int cycle = 0; cycle < 100 && !cpu.IsInstructionBoundary; cycle++) { cpu.StepCycle(); }
        target.Processor.IsInstructionBoundary.Should().BeTrue();
        target.Processor.StepCycle();
        target.Processor.InInstruction.Should().BeTrue();
    }
}
