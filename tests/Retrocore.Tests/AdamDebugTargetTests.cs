// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Coleco;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Adam under the debugger: its launch from a folder holding MAME's dumps, a cartridge, programs loaded into RAM
///  where the memory map has it, and typed keys, the keys that type no character among them. Synthetic ROMs stand in
///  for Coleco's, which CI does not have.
/// </summary>
[TestClass]
public sealed class AdamDebugTargetTests
{
    /// <summary>
    ///  The launch loads the ROMs by MAME's names from the folder's <c>adam</c>, <c>adam_kb</c>, <c>adam_ddp</c>
    ///  and <c>adam_fdc</c> folders and starts SmartWriter, with a Data Pack drive only where <c>adam_ddp</c>'s ROM is;
    ///  with a cartridge it starts the cartridge; the memory expander is in unless <c>memoryExpander</c> is false;
    ///  a folder without the dumps is refused.
    /// </summary>
    [TestMethod]
    public void LaunchLoadsTheRomsAndTheCartridge()
    {
        string folder = RomFolder();
        try
        {
            using (AdamDebugTarget target = Launch(folder))
            {
                target.Machine.Bus.GameMode.Should().BeFalse();
                target.Peek(0x0000).Should().Be(0x51, "SmartWriter is at $0000");
                target.Peek(0x6000).Should().Be(0xE2, "EOS's second half is there until EOS is enabled");
                target.Hardware()[0].Name.Should().Be("Adam");
                target.Hardware().Single(row => row.Id == "cartridge").Value.Should().Be("none");
                ((string?)target.DisplayState(running: false)["machine"]).Should().Be("adam");
                target.Machine.Bus.DataPack.Should().NotBeNull("adam_ddp's ROM is there");
                target.Machine.Bus.HasMemoryExpander.Should().BeTrue("the expander is in by default");
                target.Hardware().Single(row => row.Id == "memory").Value
                    .Should().Be("64 KB of RAM, 64 KB in the memory expander, 16 KB of video RAM");
            }

            using (AdamDebugTarget target = AdamDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["memoryExpander"] = false,
                ["controllers"] = false
            }))
            {
                target.Machine.Bus.HasMemoryExpander.Should().BeFalse();
                target.Hardware().Single(row => row.Id == "memory").Value
                    .Should().Be("64 KB of RAM, 16 KB of video RAM");
            }

            File.Delete(Path.Join(folder, "adam_ddp", "tape rev a 8865.u24"));
            using (AdamDebugTarget target = Launch(folder))
            {
                target.Machine.Bus.DataPack.Should().BeNull("without adam_ddp's ROM the Adam has no drive");
            }

            string game = Path.Join(folder, "game.col");
            File.WriteAllBytes(game, [0x55, 0xAA, 1, 2]);
            using (AdamDebugTarget target = AdamDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["cartridge"] = game,
                ["controllers"] = false
            }))
            {
                target.Machine.Bus.GameMode.Should().BeTrue("it starts as the cartridge reset switch has it");
                target.Peek(0x0000).Should().Be(0x0F, "OS7 is at $0000");
                target.Peek(0x8000).Should().Be(0x55);
                target.CartridgeName.Should().Be("game.col");
                target.Hardware().Single(row => row.Id == "cartridge").Value.Should().Be("game.col");
            }

            File.Delete(Path.Join(folder, "adam_kb", "keyboard.u2"));
            Action missing = () => Launch(folder);
            missing.Should().Throw<ArgumentException>()
                .WithMessage("keyboard.u2 is missing; romDirectory needs MAME's adam*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A program loads into RAM where the memory map has RAM now, <c>$8000</c>-<c>$FFFF</c> as SmartWriter maps it,
    ///  and is refused over SmartWriter and EOS; with the lower 32K mapped to RAM it goes there too.
    /// </summary>
    [TestMethod]
    public void ProgramsLoadIntoRam()
    {
        using AdamDebugTarget target = Launch();
        target.Load(0x8000, [0x3E, 0x05]);
        target.Peek(0x8000).Should().Be(0x3E);
        target.Machine.Bus.Ram[0x8001].Should().Be(0x05);

        Action rom = () => target.Load(0x7FFF, [1, 2]);
        rom.Should().Throw<ArgumentException>().WithMessage("A program goes in RAM, and $7FFF is Eos*");
        target.Peek(0x8000).Should().Be(0x3E, "a refused load writes nothing");

        target.Machine.Bus.Out(0x60, 0x01);
        target.Load(0x0100, [0x77]);
        target.Peek(0x0100).Should().Be(0x77);
    }

    /// <summary>
    ///  Typed characters and the codes from <c>$80</c> up, <c>$80</c> plus a key's place in the matrix, go to the
    ///  keyboard; a code that names no key is refused.
    /// </summary>
    [TestMethod]
    public void TypedKeysIncludeTheKeysThatTypeNothing()
    {
        using AdamDebugTarget target = Launch();
        target.Key('a').Should().BeTrue();
        target.Key(AdamTyping.KeyCodes + (int)AdamKey.SmartI).Should().BeTrue();
        target.Key(AdamTyping.KeyCodes + (int)AdamKey.Home).Should().BeTrue();
        target.Key(AdamTyping.KeyCodes + 58).Should().BeFalse("the matrix has no key at Y7, X2");
        target.Key(0x01).Should().BeFalse();
        target.PendingKeys.Should().Be(3);

        AdamTyping.Key(AdamTyping.KeyCodes + (int)AdamKey.Lock).Should().Be((AdamKey.Lock, false));
        AdamTyping.Key(AdamTyping.KeyCodes + (int)AdamKey.WildCard).Should().Be((AdamKey.WildCard, false));
    }

    /// <summary>
    ///  With <c>roms: sdk</c>, even beside a folder of dumps, the Adam runs the SDK's build of every chip, says so, has
    ///  its Data Pack drive, both disk drives and its printer, and starts SmartWriter; the debugger shows the sources
    ///  of OS7, EOS and SmartWriter.
    /// </summary>
    [TestMethod]
    public void SdkBuildRunsSmartWriter()
    {
        string folder = RomFolder();
        try
        {
            using AdamDebugTarget target = AdamDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["roms"] = "sdk",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco"),
                ["controllers"] = false
            });

            target.Hardware().Single(row => row.Id == "rom").Value.Should().EndWith(", from the SDK's sources");
            AdamBus bus = target.Machine.Bus;
            bus.DataPack.Should().NotBeNull();
            bus.Disk.Should().NotBeNull();
            bus.Disk2.Should().NotBeNull();
            bus.Printer.Should().NotBeNull();
            target.Machine.Run(ColecoTiming.ClockHertz / 10);
            bus.AreaAt(0x0000).Should().Be(AdamMemoryArea.SmartWriter);
            bus.Ram[0x8000..].ToArray().Should().Contain(value => value != 0, "SmartWriter has set up RAM");

            DebugInfo debug = new();
            target.AddSdkModules(debug, Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco"));
            debug.Modules.Count.Should().Be(10, "OS 7, EOS, SmartWriter, SmartBASIC and the six 6801s' firmware");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Each of the Adam's 6801s is a processor of its own, whose code its firmware's source describes and whose
    ///  calls it follows while the machine runs.
    /// </summary>
    [TestMethod]
    public void The6801sAreProcessorsWithTheirFirmwaresSource()
    {
        string folder = RomFolder();
        try
        {
            using AdamDebugTarget target = AdamDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["roms"] = "sdk",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco"),
                ["controllers"] = false
            });

            target.Processors.Select(processor => processor.ThreadName).Should().Equal(
                "Adam Z80",
                "ADAMnet master 6801",
                "Keyboard 6801",
                "Data Pack 6801",
                "Printer 6801",
                "Disk 1 6801",
                "Disk 2 6801");

            target.Banks.Select(bank => bank.Name).Should().Equal("master", "keyboard", "datapack", "printer", "disk1", "disk2");

            DebugInfo debug = new();
            target.AddSdkModules(debug, Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco"));
            // Each 6801's firmware calls its routines from its main loop; the deepest stack seen while running shows
            // that the calls are followed.
            int[] deepest = new int[target.Network.Count];
            for (int slice = 0; slice < 10_000; slice++)
            {
                target.Machine.Run(ColecoTiming.ClockHertz / 100_000);
                for (int index = 0; index < target.Network.Count; index++)
                {
                    M6801DebugProcessor running = target.Network[index];
                    deepest[index] = Math.Max(deepest[index], running.CallStack.Frames(running.Frame).Length);
                }
            }

            string[] sources = ["Master.asm", "Keyboard.asm", "DataPack.asm", "Printer.asm", "Disk.asm", "Disk.asm"];
            for (int index = 0; index < target.Network.Count; index++)
            {
                M6801DebugProcessor view = target.Network[index];
                view.Cpu.Should().Be("M6801");
                view.ProgramCounter.Should().BeGreaterThanOrEqualTo(0xF000u, view.ThreadName);
                (debug.Position(view, view.ProgramCounter)?.Chain[0].Path ?? "").Should().EndWith(
                    sources[index],
                    view.ThreadName);

                (debug.Position(target, view.ProgramCounter)?.Chain[0].Path ?? "").Should().NotEndWith(
                    sources[index],
                    "the Z80's memory there is its own, not the firmware");

                deepest[index].Should().BeGreaterThan(1, view.ThreadName);
            }

            // The internal RAM is the debugger's to write, the registers and ROM are not.
            M6801DebugProcessor keyboard = target.Network[1];
            keyboard.CanPoke(0x0090).Should().BeTrue();
            keyboard.CanPoke(0x0002).Should().BeFalse();
            keyboard.CanPoke(0xF800).Should().BeFalse();
            byte old = keyboard.Peek(0x0090);
            keyboard.Poke(0x0090, (byte)~old);
            keyboard.Peek(0x0090).Should().Be((byte)~old);
            target.Machine.Bus.Keyboard.Processor.Ram[0x10].Should().Be((byte)~old);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Each 6801 counts a boundary for every E cycle that ends at one, an instruction's, an interrupt response's or a
    ///  reset's, but not one it ends waiting in <c>WAI</c>, nor the boundary an interrupt returns to, which it reached
    ///  before the interrupt: the keyboard's timer interrupts are among them.
    /// </summary>
    [TestMethod]
    public void Each6801CountsTheBoundariesItReaches()
    {
        string folder = RomFolder();
        try
        {
            using AdamDebugTarget target = AdamDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["roms"] = "sdk",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco"),
                ["controllers"] = false
            });

            foreach (M6801DebugProcessor view in target.Network)
            {
                // From reset, one E cycle at a time, as each one ends.
                ulong first = view.Boundaries;
                int reached = 0;
                int interrupted = 0;
                bool wasBoundary = view.IsInstructionBoundary && !view.IsWaiting;
                bool wasResponding = false;
                for (int cycle = 0; cycle < 20_000; cycle++)
                {
                    view.StepCycle();

                    // An interrupt response that starts from an instruction boundary, not from WAI's wait.
                    if (view.IsTakingInterrupt && !wasResponding && wasBoundary) { interrupted++; }
                    wasResponding = view.IsTakingInterrupt;
                    wasBoundary = view.IsInstructionBoundary && !view.IsWaiting;
                    if (wasBoundary) { reached++; }
                }

                // Each interrupt's return comes back to a boundary counted before; one still running at the end has not
                // returned yet.
                long counted = (long)(view.Boundaries - first);
                counted.Should().BeInRange(reached - interrupted, reached - interrupted + 2, view.ThreadName);
                reached.Should().BeGreaterThan(1000, view.ThreadName);
                if (view.Area is Adam6801Area.Keyboard)
                {
                    interrupted.Should().BeGreaterThan(2, "the keyboard's TICK runs on its timer, more often than the margin");
                }
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  An untracked run changes only what the debugger remembers, and the 6801s resume observation afterward.
    /// </summary>
    [TestMethod]
    public void FreeRunLeavesThe6801sInTheSameStateAsStepping()
    {
        string folder = RomFolder();
        try
        {
            JsonObject configuration = new()
            {
                ["romDirectory"] = folder,
                ["roms"] = "sdk",
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco"),
                ["controllers"] = false
            };

            using AdamDebugTarget run = AdamDebugTarget.Launch(configuration);
            using AdamDebugTarget stepped = AdamDebugTarget.Launch(configuration);
            const int Cycles = 40_000;
            run.RunCycles(Cycles);
            for (int cycle = 0; cycle < Cycles; cycle++) { stepped.StepCycle(); }

            run.CycleCount.Should().Be(stepped.CycleCount);
            stepped.Network.Should().Contain(view => view.CallStack.Next > 1);
            for (int index = 0; index < run.Network.Count; index++)
            {
                M6801DebugProcessor view = run.Network[index];
                M6801DebugProcessor expected = stepped.Network[index];
                DebugFrame actualFrame = view.Frame;
                DebugFrame expectedFrame = expected.Frame;
                for (int register = 0; register < view.Registers.Listed.Count; register++)
                {
                    actualFrame[register].Should().Be(expectedFrame[register], view.ThreadName);
                }

                for (uint address = 0x80; address <= 0xFF; address++)
                {
                    view.Peek(address).Should().Be(expected.Peek(address), view.ThreadName);
                }

                view.CallStack.Next.Should().Be(1, view.ThreadName);
                view.Boundaries.Should().BeLessThanOrEqualTo(1, view.ThreadName);
            }

            ulong[] boundaries = [.. run.Network.Select(view => view.Boundaries)];
            run.Machine.Run(ColecoTiming.ClockHertz / 10);
            for (int index = 0; index < run.Network.Count; index++)
            {
                M6801DebugProcessor view = run.Network[index];
                view.Boundaries.Should().BeGreaterThan(boundaries[index], view.ThreadName);
            }

            run.Network.Select(view => view.CallStack.Next).Should().Contain(next => next > 1);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  With MAME's dumps, the launch from the folder they are unzipped in starts SmartWriter.
    /// </summary>
    [TestMethod]
    public void LaunchTakesMamesDumps()
    {
        using AdamDebugTarget target = Launch(AdamMameTraces.RomDirectoryOrSkip());
        target.Machine.Run(ColecoTiming.ClockHertz / 10);
        target.Machine.Bus.AreaAt(0x0000).Should().Be(AdamMemoryArea.SmartWriter);
        target.Machine.Bus.Ram[0x8000..].ToArray().Should().Contain(value => value != 0, "SmartWriter has set up RAM");
    }

    /// <summary>
    ///  Creates a folder of synthetic dumps by MAME's names, in its <c>adam</c>, <c>adam_kb</c>, <c>adam_ddp</c> and
    ///  <c>adam_fdc</c> folders: OS7 starts with <c>$0F</c>, SmartWriter starts <c>$51</c> and spins at <c>$0001</c>,
    ///  EOS's first half ends <c>$E3</c> and its second starts <c>$E2</c>, and the 6801s spin.
    /// </summary>
    /// <returns>The folder, for the caller to delete.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-adam-").FullName;
        string adam = Directory.CreateDirectory(Path.Join(folder, "adam")).FullName;
        string keyboard = Directory.CreateDirectory(Path.Join(folder, "adam_kb")).FullName;

        byte[] os7 = new byte[ColecoRoms.Os7Size];
        os7[0] = 0x0F;
        byte[] smartWriter = new byte[0x2000];
        smartWriter[0] = 0x51;
        smartWriter[1] = 0x18;
        smartWriter[2] = 0xFE;
        byte[] eos = new byte[AdamRoms.EosSize];
        eos[0x1FFF] = 0xE3;
        eos[0x2000] = 0xE2;
        byte[] microcontroller = new byte[AdamRoms.MicrocontrollerSize];
        microcontroller[0] = 0x20;
        microcontroller[1] = 0xFE;
        microcontroller[^2] = 0xF8;
        microcontroller[^1] = 0x00;

        File.WriteAllBytes(Path.Join(adam, "os7.u2"), os7);
        File.WriteAllBytes(Path.Join(adam, "alf @1 rev 57 e3d5.u8"), smartWriter);
        File.WriteAllBytes(Path.Join(adam, "alf @2 rev 57 ae6a.u20"), new byte[0x2000]);
        File.WriteAllBytes(Path.Join(adam, "alf @3 rev 57 8534.u21"), new byte[0x2000]);
        File.WriteAllBytes(Path.Join(adam, "eos 6 rev 57 08dd.u22"), eos);
        File.WriteAllBytes(Path.Join(adam, "master rev a 174b.u6"), microcontroller);
        File.WriteAllBytes(Path.Join(keyboard, "keyboard.u2"), microcontroller);
        string dataPack = Directory.CreateDirectory(Path.Join(folder, "adam_ddp")).FullName;
        File.WriteAllBytes(Path.Join(dataPack, "tape rev a 8865.u24"), microcontroller);

        // The disk drive's firmware: a loop at $8000, which its reset vector names.
        byte[] disk = new byte[AdamRoms.DiskSize];
        disk[0] = 0x20;
        disk[1] = 0xFE;
        disk[^2] = 0x80;
        disk[^1] = 0x00;
        string fdc = Directory.CreateDirectory(Path.Join(folder, "adam_fdc")).FullName;
        File.WriteAllBytes(Path.Join(fdc, "adam disk u10 ad 31 rev a 09-27-84.u10"), disk);
        return folder;
    }

    // A target from a folder of dumps, with game controllers off.
    private static AdamDebugTarget Launch(string folder) =>
        AdamDebugTarget.Launch(new() { ["romDirectory"] = folder, ["controllers"] = false });

    // A target from the synthetic dumps.
    private static AdamDebugTarget Launch()
    {
        string folder = RomFolder();
        try
        {
            return Launch(folder);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
