// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Ti99;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The TI-99/4A's debug target: its ROMs from MAME's dumps, processor steps, the TMS 9900's registers and programs in
///  the scratchpad. The ROMs here are synthetic, laid out as MAME's ti99_4a set.
/// </summary>
[TestClass]
public class Ti99DebugTargetTests
{
    // The reset vector's workspace and entry, and JMP $ there.
    private const ushort ResetWorkspace = 0x83E0;
    private const ushort ResetEntry = 0x0024;
    private const ushort JumpToSelf = 0x10FF;
    private const ushort Idle = 0x0340;

    /// <summary>
    ///  A launch interleaves the ROM's halves, high bytes even, loads the GROMs and runs RESET's sequence to the
    ///  vector's entry; a step runs the instruction there. A reset stops at the entry only once its sequence has run.
    /// </summary>
    [TestMethod]
    public void LaunchesFromMameDumps()
    {
        string folder = RomFolder(subfolder: "ti99_4a");
        try
        {
            using Ti99DebugTarget target = Launch(folder);
            target.Peek(0x0000).Should().Be(0x83, "the high half holds the even bytes");
            target.Peek(0x0001).Should().Be(0xE0);
            Ti99DebugTarget.LoadRoms(folder).Groms[1][5].Should().Be(0x15, "GROM 1's own dump");
            target.ThreadName.Should().Be("TI-99/4A TMS 9900");
            target.Cpu.Should().Be("TMS9900");
            ((string?)target.MachineState()["machine"]).Should().Be("ti99-4a");
            string[] rows = [.. target.Hardware().Select(row => row.Id)];
            rows.Should().Equal("model", "rom", "memory", "video", "sound", "keyboard");
            target.Hardware()[4].Value.Should().Be("off");

            target.ProgramCounter.Should().Be(ResetEntry, "the launch ran RESET's sequence");
            DebugFrame frame = target.Frame;
            target.Registers.Value(frame, "WP").Should().Be(ResetWorkspace);
            target.Registers.Value(frame, "PC").Should().Be(ResetEntry);
            frame.StackPointer.Should().Be(ResetWorkspace, "the workspace pointer stands for the stack");

            ulong before = target.CycleCount;
            target.StepCycle().Should().BeTrue("JMP $ ran");
            target.ProgramCounter.Should().Be(ResetEntry);
            target.CycleCount.Should().Be(before + 10, "JMP takes 10 clocks");
            target.IsInstructionBoundary.Should().BeTrue();
            target.InInstruction.Should().BeFalse();
            target.CallStack.Frames(target.Frame).Should().HaveCount(1);

            target.Reset();
            target.TakeResetStop().Should().BeFalse("PC is at the entry, but RESET's sequence has not run");
            Action early = () => target.ProgramCounter = ResetEntry;
            early.Should().Throw<InvalidOperationException>("the sequence would load PC over it");
            target.StepCycle().Should().BeFalse("RESET's sequence fetches no opcode");
            target.TakeResetStop().Should().BeTrue("the reset stops at the vector's entry");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A program loads into the scratchpad and runs there from a launch, with the ROM's workspace; <c>IDLE</c>
    ///  fetches its opcode and leaves the processor waiting, until the program counter is set. Bytes outside the
    ///  scratchpad are refused.
    /// </summary>
    [TestMethod]
    public void RunsAProgramInTheScratchpad()
    {
        string folder = RomFolder(subfolder: null);
        try
        {
            using Ti99DebugTarget target = Launch(folder);
            target.DefaultLoadAddress.Should().Be(0x8300);
            target.Load(0x8300, [(byte)(Idle >> 8), Idle & 0xFF]);
            target.Peek(0x8301).Should().Be(Idle & 0xFF);
            target.ProgramCounter = 0x8300;

            target.StepCycle().Should().BeTrue("IDLE is an instruction");
            target.ProgramCounter.Should().Be(0x8302);
            target.IsWaiting.Should().BeTrue();
            target.IsIdle.Should().BeTrue();
            target.StepCycle().Should().BeFalse("a pass of the idle state fetches nothing");
            target.ProgramCounter = 0x8300;
            target.IsWaiting.Should().BeFalse("setting PC leaves the idle state");
            target.Registers.Value(target.Frame, "WP").Should().Be(ResetWorkspace);

            Action outside = () => target.Load(0x82FF, [0, 0]);
            outside.Should().Throw<ArgumentException>().WithMessage("*scratchpad*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Without the dumps, or asked for the SDK's build, which doesn't exist yet, the launch is refused.
    /// </summary>
    [TestMethod]
    public void RefusesALaunchWithoutDumps()
    {
        string empty = Directory.CreateTempSubdirectory().FullName;
        try
        {
            Action missing = () => Ti99DebugTarget.Launch(new() { ["romDirectory"] = empty });
            missing.Should().Throw<ArgumentException>().WithMessage("*994a_rom_hb.u610*");
            Action sdk = () => Ti99DebugTarget.Launch(new() { ["roms"] = "sdk" });
            sdk.Should().Throw<ArgumentException>().WithMessage("*can't build*");
            DebugMachines.Require("ti99-4a").Should().Be(DebugMachines.Ti99);
        }
        finally
        {
            Directory.Delete(empty, recursive: true);
        }
    }

    /// <summary>
    ///  Through the debugger: a <c>ti99-4a</c> launch stops at entry, and an instruction step runs one.
    /// </summary>
    [TestMethod]
    public void DebuggerLaunchesTheTi99()
    {
        string folder = RomFolder(subfolder: null);
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "ti99-4a",
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("stepIn", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = 1 });
            string? pc = (trace["stackFrames"] as JsonArray)?[0]?["instructionPointerReference"]?.GetValue<string>();
            Convert.ToUInt32(pc, 16).Should().Be(ResetEntry, "JMP $ stays put");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static Ti99DebugTarget Launch(string folder) =>
        Ti99DebugTarget.Launch(new() { ["romDirectory"] = folder, ["sound"] = "off" });

    // A folder of synthetic dumps: the ROM's halves, whose first words are the reset vector and whose word at the
    // entry is JMP $, and three GROMs, each byte its GROM's number and offset.
    private static string RomFolder(string? subfolder)
    {
        string root = Directory.CreateTempSubdirectory().FullName;
        string folder = subfolder is null ? root : Directory.CreateDirectory(Path.Join(root, subfolder)).FullName;
        byte[] rom = new byte[Ti99Bus.RomSize];
        rom[0] = ResetWorkspace >> 8;
        rom[1] = ResetWorkspace & 0xFF;
        rom[2] = ResetEntry >> 8;
        rom[3] = ResetEntry & 0xFF;
        rom[ResetEntry] = JumpToSelf >> 8;
        rom[ResetEntry + 1] = JumpToSelf & 0xFF;

        File.WriteAllBytes(Path.Join(folder, "994a_rom_hb.u610"), [.. rom.Where((_, index) => index % 2 == 0)]);
        File.WriteAllBytes(Path.Join(folder, "994a_rom_lb.u611"), [.. rom.Where((_, index) => index % 2 == 1)]);
        for (int number = 0; number < Ti99Roms.ConsoleGroms; number++)
        {
            byte[] grom = new byte[6144];
            for (int index = 0; index < grom.Length; index++) { grom[index] = (byte)((number << 4) | (index & 0xF)); }
            File.WriteAllBytes(Path.Join(folder, $"994a_grom{number}.u50{number}"), grom);
        }

        return root;
    }
}
