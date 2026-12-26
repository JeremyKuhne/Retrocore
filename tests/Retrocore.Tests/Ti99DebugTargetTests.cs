// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Ti99;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The TI-99/4A's debug target: its ROMs from MAME's dumps or the SDK's build, processor steps, the TMS 9900's
///  registers and programs in the scratchpad. The ROMs here are synthetic, laid out as MAME's ti99_4a set.
/// </summary>
[TestClass]
public class Ti99DebugTargetTests
{
    /// <summary>
    ///  The entry of level 1's handler in <see cref="RomFolder"/>'s ROM with interrupts.
    /// </summary>
    internal const byte InterruptEntry = 0x60;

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
            rows.Should().Equal(
                "model",
                "rom",
                "cartridge",
                "cassette",
                "memory",
                "video",
                "sound",
                "keyboard",
                "cartridgeRam",
                "disks",
                "rs232",
                "printer",
                "speech",
                "pcode",
                "joysticks");

            target.Hardware()[2].Value.Should().Be("none");
            target.Hardware()[3].Value.Should().Be("none");
            target.Hardware()[6].Value.Should().Be("off");
            target.Hardware()[8].Value.Should().Be("none");
            target.Hardware()[9].Value.Should().Be("none");
            target.Hardware()[14].Value.Should()
                .Be("controllers off; joystick 1 centered, joystick 2 centered");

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
    ///  A step gives the memory cycles its instruction ran, a byte operand's as its byte's; a run keeps none.
    /// </summary>
    [TestMethod]
    public void AStepGivesItsMemoryCycles()
    {
        string folder = RomFolder(subfolder: null);
        try
        {
            using Ti99DebugTarget target = Launch(folder);
            // MOVB R1,@>8341 in the ROM's workspace, whose R1 is at >83E2.
            target.Load(0x8300, [0xD8, 0x01, 0x83, 0x41]);
            target.Load(0x8340, [0xAA, 0xBB]);
            target.Load(0x83E2, [0x07, 0x99]);
            target.ProgramCounter = 0x8300;

            target.StepCycle().Should().BeTrue();
            target.StepCycles.ToArray()
                .Select(cycle => (cycle.Address, (int)cycle.Value, cycle.Operation, cycle.IsWord, cycle.IsOpcodeFetch))
                .Should().Equal(
                    (0x8300u, 0xD801, BusOperation.Read, true, true),
                    (0x83E2u, 0x07, BusOperation.Read, false, false),
                    (0x8302u, 0x8341, BusOperation.Read, true, false),
                    (0x8341u, 0xBB, BusOperation.Read, false, false),
                    (0x8341u, 0x07, BusOperation.Write, false, false));

            target.Peek(0x8340).Should().Be(0xAA);
            target.Peek(0x8341).Should().Be(0x07);
            target.RunCycles(100);
            target.StepCycles.Length.Should().Be(0);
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
    ///  The call stack follows <c>BL</c> to its <c>B *R11</c> and <c>BLWP</c> to its <c>RTWP</c>, a <c>B</c> past a
    ///  return address that skips inline data, a call fetched from an odd PC, and a reset forgets the calls.
    /// </summary>
    [TestMethod]
    public void FollowsCallsAndReturns()
    {
        string folder = RomFolder(subfolder: null);
        try
        {
            using Ti99DebugTarget target = Launch(folder);
            ushort[] program =
            [
                0x06A0, 0x8310, // >8300 BL @>8310
                0x06A0, 0x8318, // >8304 BL @>8318
                0x10FF, 0, 0, 0, // >8308 JMP $
                0x0420, 0x8320, // >8310 BLWP @>8320
                0x045B, 0, // >8314 B *R11
                0x05CB, 0x045B, // >8318 INCT R11, B *R11
                0, 0,
                0x8340, 0x8330, // >8320 the vector: WP >8340, PC >8330
                0, 0, 0, 0, 0, 0,
                0x0380 // >8330 RTWP
            ];

            target.Load(0x8300, [.. program.SelectMany(word => new[] { (byte)(word >> 8), (byte)word })]);
            target.ProgramCounter = 0x8300;
            IDebugCallStack calls = target.CallStack;

            target.StepCycle();
            calls.Depth().Should().Be(1, "BL called");
            ulong linked = calls.Innermost ?? 0;
            target.StepCycle();
            calls.Depth().Should().Be(2, "BLWP called");
            ulong vectored = calls.Innermost ?? 0;
            DebugFrame[] frames = calls.Frames(target.Frame);
            frames.Select(frame => frame.ProgramCounter).Should().Equal(0x8330u, 0x8310u, 0x8300u);
            frames.Select(frame => frame.StackPointer).Should().Equal(0x8340, ResetWorkspace, ResetWorkspace);
            calls.InInterrupt().Should().BeFalse();

            calls.Watch(vectored);
            target.StepCycle();
            target.ProgramCounter.Should().Be(0x8314);
            calls.Ending(vectored).Should().Be(FrameEnding.Returned, "RTWP returned from the BLWP");
            calls.Depth().Should().Be(1);

            calls.Watch(linked);
            target.StepCycle();
            target.ProgramCounter.Should().Be(0x8304);
            calls.Ending(linked).Should().Be(FrameEnding.Returned, "B *R11 returned from the BL");
            calls.Depth().Should().Be(0);

            target.StepCycle();
            target.StepCycle();
            target.StepCycle();
            target.ProgramCounter.Should().Be(0x830A, "the routine skipped the word after its call");
            calls.Depth().Should().Be(0, "a return past inline data still returns");

            target.ProgramCounter = 0x8301;
            target.StepCycle();
            calls.Depth().Should().Be(1, "an odd PC fetches the BL at the even address below it");
            target.Reset();
            calls.Depth().Should().Be(0, "a reset forgets the calls");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch's <c>cassette1</c> and <c>cassette2</c> recordings go on CS1 and CS2, waiting for PLAY, as the
    ///  hardware shows; a missing file or one that is not a recording is refused.
    /// </summary>
    [TestMethod]
    public void LaunchesWithTapes()
    {
        string folder = RomFolder(subfolder: null);
        try
        {
            string tape = Path.Join(folder, "tape.wav");
            File.WriteAllBytes(tape, WaveFile.Create(samples: 100, rate: 44_100));
            using Ti99DebugTarget target = Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["cassette2"] = tape
            });

            target.Hardware()[3].Value.Should().Be(
                "CS2 waiting for PLAY, motor off",
                "the tape waits for the console to read it, and RESET leaves the motor ports inputs");

            Action missing = () => Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["cassette1"] = Path.Join(folder, "none.wav")
            });

            missing.Should().Throw<ArgumentException>().WithMessage("*none.wav doesn't exist*");
            string text = Path.Join(folder, "tape.txt");
            File.WriteAllText(text, "not a recording");
            Action notWave = () => Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["cassette1"] = text
            });

            notWave.Should().Throw<ArgumentException>().WithMessage("*tape.txt is not a .wav recording*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  CS1 and CS2 are tape drives: one records the tape output, while its motor runs, onto a blank .wav it writes
    ///  first; the recording saves as a .wav that plays in the other deck, and a changed one comes back from the
    ///  recovery journal.
    /// </summary>
    [TestMethod]
    public void RecordsSavesAndRecoversTapes()
    {
        const int PortBit = 16;
        string folder = RomFolder(subfolder: null);
        string id = $"test-{Guid.NewGuid():N}";
        try
        {
            using Ti99DebugTarget target = Launch(folder);
            target.InstalledDevices.Select(device => device.Id).Should().Equal("cs1", "cs2");
            target.Hardware()[3].Devices.Should().Equal("cs1", "cs2");
            Ti99CassetteDrive cs1 = target.Machine.Cs1Drive;
            Ti99CassetteDrive cs2 = target.Machine.Cs2Drive;

            // The blank recording is written first; nothing is recorded while the motor is stopped.
            string recorded = Path.Join(folder, "recorded.wav");
            Act(target, cs1, "record", At(recorded)).Should().BeNull();
            WaveFile.Read(File.ReadAllBytes(recorded)).Frames.Should().Be(0);
            (cs1.Media?.Format).Should().Be("WAV");
            (cs1.Media?.WriteProtected).Should().BeFalse();
            (cs1.Media?.Changed).Should().BeFalse();
            Step(target, 100);
            cs1.Transport.Length.Should().Be(0);

            // With CS1's motor running, the tape output's level is recorded: a square wave, its level turned over
            // every 150 steps.
            Ti99Bus bus = target.Machine.Console.Bus;
            bus.WriteCru(PortBit + Ti99Cassette.Cs1MotorPort, value: true);
            for (int half = 0; half < 8; half++)
            {
                bus.WriteCru(PortBit + Ti99Cassette.OutputPort, value: half % 2 == 0);
                Step(target, 150);
            }

            cs1.Transport.Motor.Should().BeTrue();
            cs1.Activity.Should().Be(DeviceActivity.Writing);

            // With the motor stopped, CS1 records nothing more until the journal's part below.
            bus.WriteCru(PortBit + Ti99Cassette.Cs1MotorPort, value: false);
            Step(target, 1);
            cs1.Activity.Should().Be(DeviceActivity.Idle);
            LevelTape tape = cs1.Tape ?? throw new AssertFailedException("No tape.");
            long frames = cs1.Transport.Length;
            frames.Should().BePositive();
            (cs1.Media?.Changed).Should().BeTrue();

            // Saved, the .wav holds what was recorded: read again, the same levels once the comparator has settled to
            // the signal, from the third edge on.
            (Act(target, cs1, "save", [])?.String("outcome")).Should().Be("saved");
            (cs1.Media?.Changed).Should().BeFalse();
            LevelTape read = LevelTape.FromWave(File.ReadAllBytes(recorded));
            read.Frames.Should().Be(frames);
            int[] edges = [.. Enumerable.Range(1, (int)frames - 1).Where(frame => tape.Level(frame) != tape.Level(frame - 1))];
            edges.Should().HaveCount(7);
            long edge = edges[2];
            Enumerable.Range((int)edge, (int)(frames - edge)).Where(frame => read.Level(frame) != tape.Level(frame))
                .Should().BeEmpty();

            // In CS2 it waits for PLAY, which goes down when the console reads the input with CS2's motor running.
            Act(target, cs2, "insert", At(recorded)).Should().BeNull();
            (cs2.Tape?.Frames).Should().Be(frames);
            (cs2.Media?.WriteProtected).Should().BeTrue();
            cs2.Deck.PlayDown.Should().BeFalse();
            target.Hardware()[3].Value.Should().Be("CS1 recording, motor off, CS2 waiting for PLAY, motor off");
            bus.WriteCru(PortBit + Ti99Cassette.Cs2MotorPort, value: true);
            Step(target, 1);
            bus.ReadCru(Ti99Cassette.InputBit);
            cs2.Deck.PlayDown.Should().BeTrue();
            cs2.Activity.Should().Be(DeviceActivity.Reading);
            bus.WriteCru(PortBit + Ti99Cassette.Cs2MotorPort, value: false);

            // A tape read from a recording saves only as the levels, a loss to accept; recording goes only to a .wav.
            string copy = Path.Join(folder, "copy.wav");
            (Act(target, cs2, "save", At(copy))?.String("outcome")).Should().Be("losses");
            Action toText = () => Act(target, cs1, "record", At(Path.Join(folder, "recorded.txt")));
            toText.Should().Throw<ArgumentException>().WithMessage("*records to a .wav file*");
            (cs1.Media?.Label).Should().Be(recorded, "the refused recording leaves CS1's tape in");

            // More recorded is changed again; the journal keeps it, and a new launch puts it back in CS1.
            (cs1.Media?.Changed).Should().BeFalse();
            bus.WriteCru(PortBit + Ti99Cassette.Cs1MotorPort, value: true);
            Step(target, 1_000);
            (cs1.Media?.Changed).Should().BeTrue();
            byte[] kept = (cs1.Tape ?? throw new AssertFailedException("No tape.")).Snapshot().Image.ToArray();
            RecoveryJournal journal = RecoveryJournal.Open(id, []) ?? throw new AssertFailedException("The journal is taken.");
            journal.Commit(MediaActions.Journal(target.Devices.Installed, journal, whole: true), close: true);

            // As a version before the tape's class had its name wrote it.
            string state = Path.Join(RecoveryJournal.Root, id, "journal.json");
            string old = File.ReadAllText(state).Replace("\"LevelTape\"", "\"Ti99Tape\"", StringComparison.Ordinal);
            old.Should().Contain("\"Ti99Tape\"");
            File.WriteAllText(state, old);

            using Ti99DebugTarget next = Launch(folder);
            RecoveryJournal again = RecoveryJournal.Open(id, []) ?? throw new AssertFailedException("The journal is taken.");
            MediaActions.Recover(next.Devices.Installed, again).Should().BeEmpty();
            Ti99CassetteDrive back = next.Machine.Cs1Drive;
            (back.Tape ?? throw new AssertFailedException("No tape.")).Snapshot().Image.ToArray().Should().Equal(kept);
            (back.Media?.Changed).Should().BeTrue();
            (back.Media?.Label).Should().Be(recorded);
            again.Commit(MediaActions.Journal(next.Devices.Installed, again), close: true);

            // A file that is not a recording leaves CS2's tape in.
            string text = Path.Join(folder, "tape.txt");
            File.WriteAllText(text, "not a recording");
            Action insert = () => Act(target, cs2, "insert", At(text));
            insert.Should().Throw<ArgumentException>().WithMessage("*tape.txt is not a .wav recording*");
            (cs2.Tape?.Frames).Should().Be(frames);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
            string kept = Path.Join(RecoveryJournal.Root, id);
            if (Directory.Exists(kept)) { Directory.Delete(kept, recursive: true); }
        }

        static Ti99DebugTarget Launch(string folder) =>
            Ti99DebugTarget.Launch(new() { ["romDirectory"] = folder, ["sound"] = "off", ["controllers"] = false });

        static void Step(Ti99DebugTarget target, int steps)
        {
            for (int i = 0; i < steps; i++) { target.Machine.Console.Step(); }
        }

        static JsonObject? Act(Ti99DebugTarget target, IDevice device, string action, JsonObject args)
        {
            JsonObject? answer = MediaActions.Device(
                device,
                action,
                args,
                (what, with) => target.DeviceAction(device, what, with));

            if (answer is null) { target.DeviceAction(device, action, args); }
            return answer;
        }

        static JsonObject At(string path) => new() { ["path"] = path };
    }

    /// <summary>
    ///  A launch's cartridge images plug into the cartridge port: the ROM is peeked and shown as a region and in the
    ///  hardware, its GROMs join the console's, and the call stack follows a call into the cartridge's ROM and back.
    ///  A missing image is refused.
    /// </summary>
    [TestMethod]
    public void LaunchesWithACartridge()
    {
        string folder = RomFolder(subfolder: null);
        try
        {
            string rom = Path.Join(folder, "cartridge.bin");
            string groms = Path.Join(folder, "groms.bin");
            File.WriteAllBytes(rom, [0x04, 0x5B]); // >6000 B *R11
            File.WriteAllBytes(groms, new byte[Machines.Chips.Tmc0430.Space + 1]);
            using Ti99DebugTarget target = Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["cartridge"] = rom,
                ["cartridgeGroms"] = groms
            });

            target.Peek(0x6001).Should().Be(0x5B);
            target.Hardware()[2].Value.Should().Be("ROM (1K), GROMs 3-4");
            target.Regions.Select(region => region.Name).Should().Contain("Cartridge ROM");

            target.Load(0x8300, [0x06, 0xA0, 0x60, 0x00]); // >8300 BL @>6000
            target.ProgramCounter = 0x8300;
            target.StepCycle();
            target.ProgramCounter.Should().Be(0x6000);
            target.CallStack.Depth().Should().Be(1, "BL called into the cartridge");
            target.StepCycle();
            target.ProgramCounter.Should().Be(0x8304);
            target.CallStack.Depth().Should().Be(0, "the cartridge's B *R11 returned");

            Action missing = () => Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["cartridge"] = Path.Join(folder, "none.bin")
            });

            missing.Should().Throw<ArgumentException>().WithMessage("*none.bin*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch's <c>disks</c> put the disk controller card in the expansion box with its DSR ROM from MAME's
    ///  <c>ti99_fdc</c> set, the chip with the <c>&gt;AA</c> header at <c>&gt;4000</c>; DSK1-DSK3 are devices that
    ///  take sector dumps. The set may be in the console's folder; without it the SDK's build is the ROM, but half of
    ///  it, none for a launch that asks for dumps, and disks with no controller are refused.
    /// </summary>
    [TestMethod]
    public void DisksBringTheDiskController()
    {
        string folder = RomFolder(subfolder: "ti99_4a");
        try
        {
            string set = WriteDiskDsr(folder);
            byte[] image = new byte[Ti99DiskFormat.Tracks * Ti99DiskFormat.SectorsPerTrack * Ti99DiskFormat.SectorSize];
            image[0] = 0x44;
            string disk = Path.Join(folder, "volume.dsk");
            File.WriteAllBytes(disk, image);

            using Ti99DebugTarget target = Ti99DebugTarget.Launch(new JsonObject
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["disks"] = new JsonArray(null, disk)
            });

            target.InstalledDevices.Select(device => device.Id).Should().Equal("cs1", "cs2", "dsk1", "dsk2", "dsk3");
            Ti99DebugTarget.LoadDiskDsr(folder, build: false)[0].Should().Be(0xAA, "U27 holds the header here");
            Ti99DebugTarget.LoadDiskDsr(folder, build: false)[0x1000].Should().Be(0x11);
            target.Hardware()[9].Value.Should().Be("DSK1: empty, DSK2: volume.dsk, DSK3: empty");
            target.Hardware()[9].Devices.Should().Equal("dsk1", "dsk2", "dsk3");
            target.Hardware()[4].Value.Should().Be("256 bytes of RAM, 16 KB of video RAM", "no 32K card was asked for");

            IDevice dsk2 = target.InstalledDevices[3];
            (dsk2.Media?.Format).Should().Be(Ti99DiskFormat.Name);
            (dsk2.Media?.Label).Should().Be(disk);
            target.DeviceAction(dsk2, "eject", []);
            dsk2.Media.Should().BeNull();
            target.DeviceAction(target.InstalledDevices[2], "insert", new JsonObject { ["path"] = disk });
            (target.InstalledDevices[2].Media?.Label).Should().Be(disk);

            Action contradiction = () => Ti99DebugTarget.Launch(new JsonObject
            {
                ["romDirectory"] = folder,
                ["diskController"] = false,
                ["disks"] = new JsonArray(disk)
            });

            contradiction.Should().Throw<ArgumentException>().WithMessage("disks go in*diskController*");
            File.Move(Path.Join(set, "fdc_dsr.u26"), Path.Join(folder, "ti99_4a", "fdc_dsr.u26"));
            File.Move(Path.Join(set, "fdc_dsr.u27"), Path.Join(folder, "ti99_4a", "fdc_dsr.u27"));
            Ti99DebugTarget.LoadDiskDsr(folder, build: false)[0]
                .Should().Be(0xAA, "the set may sit with the console's dumps");

            File.Delete(Path.Join(folder, "ti99_4a", "fdc_dsr.u27"));
            Action missing = () => Ti99DebugTarget.Launch(new JsonObject
            {
                ["romDirectory"] = folder,
                ["diskController"] = true
            });

            missing.Should().Throw<ArgumentException>().WithMessage("*fdc_dsr.u27 is missing*", "half the set is there");
            File.Delete(Path.Join(folder, "ti99_4a", "fdc_dsr.u26"));
            Action dumps = () => Ti99DebugTarget.Launch(new JsonObject
            {
                ["romDirectory"] = folder,
                ["roms"] = "dumps",
                ["diskController"] = true
            });

            dumps.Should().Throw<ArgumentException>().WithMessage("*fdc_dsr.u26 is missing*");
            Ti99DebugTarget.LoadDiskDsr(folder, build: true).Should().Equal(
                Ti99SdkModules.BuildDisk(),
                "the SDK's build takes a missing set's place");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch's <c>diskController</c> names CorComp's or Myarc's card, with four drives and its DSR ROM from one of
    ///  MAME's sets for it, or without them the SDK's build; without either, with a ROM of the wrong size, with a disk too
    ///  many or with another name, it is refused.
    /// </summary>
    /// <param name="name">The option's value.</param>
    /// <param name="set">The MAME set.</param>
    /// <param name="chips">The set's chips.</param>
    /// <param name="chipSize">Each chip's size.</param>
    [TestMethod]
    [DataRow("corcomp", "ti99_ccdcc", "ccdcc_v89.u3 ccdcc_v89.u4", 0x2000)]
    [DataRow("corcomp", "ti99_ccfdc", "ccfdc_v89mg.u1 ccfdc_v89mg.u2", 0x2000)]
    [DataRow("myarc", "ti99_ddcc1", "ddcc1.u3", 0x2000)]
    public void OtherMakersDiskControllersHaveFourDrives(string name, string set, string chips, int chipSize)
    {
        string folder = RomFolder(subfolder: "ti99_4a");
        try
        {
            string disk = Path.Join(folder, "volume.dsk");
            File.WriteAllBytes(disk, new byte[2 * 40 * 18 * 256]);
            JsonObject Options(int disks = 4)
            {
                JsonArray drives = [.. Enumerable.Range(1, disks).Select(at => (JsonNode?)(at == disks ? disk : null))];
                return new()
                {
                    ["romDirectory"] = folder,
                    ["sound"] = "off",
                    ["controllers"] = false,
                    ["diskController"] = name,
                    ["disks"] = drives
                };
            }

            using (Ti99DebugTarget built = Ti99DebugTarget.Launch(Options()))
            {
                byte[] build = name == "myarc" ? Ti99SdkModules.BuildMyarc() : Ti99SdkModules.BuildCorComp();
                built.Machine.DiskController?.RomImage.Span.SequenceEqual(build).Should().BeTrue();
            }

            JsonObject dumps = Options();
            dumps["roms"] = "dumps";
            Action noRom = () => Ti99DebugTarget.Launch(dumps);
            noRom.Should().Throw<ArgumentException>().WithMessage($"*needs its DSR ROM*{set}*");

            Action launch = () => Ti99DebugTarget.Launch(Options());
            string setFolder = Directory.CreateDirectory(Path.Join(folder, set)).FullName;
            string[] files = [.. chips.Split(' ').Select(chip => Path.Join(setFolder, chip))];
            foreach (string file in files) { File.WriteAllBytes(file, new byte[chipSize]); }
            File.WriteAllBytes(files[0], [0xAA, .. new byte[chipSize - 1]]);

            using (Ti99DebugTarget target = Ti99DebugTarget.Launch(Options()))
            {
                Ti99DiskCard card = target.Machine.DiskController
                    ?? throw new AssertFailedException("There's no disk controller.");

                card.Should().BeOfType(name == "myarc" ? typeof(Ti99MyarcController) : typeof(Ti99CorCompController));
                card.DsrRom.Span[0].Should().Be(0xAA);
                target.InstalledDevices.Select(device => device.Id)
                    .Should().Equal("cs1", "cs2", "dsk1", "dsk2", "dsk3", "dsk4");

                FloppyDisk inserted = card.Drives[3].Disk ?? throw new AssertFailedException("DSK4 is empty.");
                inserted.Track(0, 0).Should().HaveCount(18);
            }

            Action five = () => Ti99DebugTarget.Launch(Options(disks: 5));
            five.Should().Throw<ArgumentException>().WithMessage("*has 4 drives*");

            File.WriteAllBytes(files[0], new byte[chipSize / 2]);
            launch.Should().Throw<ArgumentException>().WithMessage($"*{set}*not {files.Length * chipSize}*");
            if (files.Length > 1)
            {
                File.Delete(files[0]);
                launch.Should().Throw<ArgumentException>().WithMessage($"*{set}*has both of its chips*");
            }

            JsonObject unknown = Options();
            unknown["diskController"] = "atronic";
            Action refused = () => Ti99DebugTarget.Launch(unknown);
            refused.Should().Throw<ArgumentException>()
                .WithMessage("diskController must be true, false, corcomp, myarc or myarc-hfdc.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch's <c>tiExtendedBasic</c> puts in the SDK's build of the TI Extended BASIC cartridge, as a program that names
    ///  that BASIC does, unless the launch has a cartridge of its own or takes only dumps.
    /// </summary>
    [TestMethod]
    public void ExtendedBasicBringsItsCartridge()
    {
        string folder = RomFolder(subfolder: "ti99_4a");
        try
        {
            string program = Path.Join(folder, "program.tixb.bas");
            string plain = Path.Join(folder, "program.tibasic.bas");
            string own = Path.Join(folder, "own.bin");
            File.WriteAllText(program, "10 PRINT 1\n");
            File.WriteAllText(plain, "10 PRINT 1\n");
            File.WriteAllBytes(own, new byte[Ti99Cartridge.RomSpace]);

            Board(("tiExtendedBasic", true)).Should().Be(Ti99CartridgeBoard.Paged);
            Board(("basic", program)).Should().Be(Ti99CartridgeBoard.Paged);
            Board(("tiExtendedBasic", true), ("cartridge", own)).Should().Be(Ti99CartridgeBoard.Standard);
            Board(("basic", program), ("cartridge", own)).Should().Be(Ti99CartridgeBoard.Standard);
            Board().Should().BeNull();
            Board(("basic", plain)).Should().BeNull();
            Board(("basic", program), ("tiExtendedBasic", false)).Should().BeNull();
            Board(("basic", program), ("roms", "dumps")).Should().BeNull();
            Action refused = () => Board(("tiExtendedBasic", true), ("roms", "dumps"));
            refused.Should().Throw<ArgumentException>().WithMessage("tiExtendedBasic is the SDK's build*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        Ti99CartridgeBoard? Board(params ReadOnlySpan<(string Name, JsonNode Value)> options)
        {
            JsonObject args = new() { ["romDirectory"] = folder, ["sound"] = "off", ["controllers"] = false };
            foreach ((string name, JsonNode value) in options) { args[name] = value; }
            using Ti99DebugTarget target = Ti99DebugTarget.Launch(args);
            return target.Machine.Cartridge?.Board;
        }
    }

    /// <summary>
    ///  A launch's <c>hardDisks</c> bring Myarc's Hard and Floppy Disk Controller, with its ROM from MAME's
    ///  <c>ti99_hfdc</c> set, for WDS1-WDS3 and DSK1-DSK4. Another controller, a disk too many, one that isn't there or
    ///  one that isn't whole sectors is refused.
    /// </summary>
    [TestMethod]
    public void HardDisksBringMyarcsController()
    {
        string folder = RomFolder(subfolder: "ti99_4a");
        try
        {
            string disk = Path.Join(folder, "work.img");
            File.WriteAllBytes(disk, Ti99HardDisk.CreateBlank(cylinders: 153, "WORK"));
            JsonObject Options(params string?[] disks) => new()
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["hardDisks"] = new JsonArray([.. disks.Select(path => (JsonNode?)path)])
            };

            JsonObject dumps = Options(disk);
            dumps["roms"] = "dumps";
            Action noRom = () => Ti99DebugTarget.Launch(dumps);
            noRom.Should().Throw<ArgumentException>().WithMessage("*needs its DSR ROM*ti99_hfdc*");
            using (Ti99DebugTarget built = Ti99DebugTarget.Launch(Options(disk)))
            {
                built.Machine.DiskController?.RomImage.Span.SequenceEqual(Ti99SdkModules.BuildHfdc()).Should().BeTrue();
            }

            string setFolder = Directory.CreateDirectory(Path.Join(folder, "ti99_hfdc")).FullName;
            File.WriteAllBytes(Path.Join(setFolder, "hfdc_dsr.u34"), new byte[Ti99HfdcController.RomSize]);

            using (Ti99DebugTarget target = Ti99DebugTarget.Launch(Options(null, disk)))
            {
                Ti99DiskCard card = target.Machine.DiskController
                    ?? throw new AssertFailedException("There's no disk controller.");

                card.Should().BeOfType<Ti99HfdcController>();
                target.InstalledDevices.Select(device => device.Id).Should()
                    .Equal("cs1", "cs2", "dsk1", "dsk2", "dsk3", "dsk4", "wds1", "wds2", "wds3");

                card.HardDrives[0].Media.Should().BeNull();
                card.HardDrives[1].Media?.Label.Should().Be(disk);
                card.HardDrives[1].Drive.Geometry.Should().Be((153, 4, 32));

                target.DeviceAction(card.HardDrives[1], "eject", []);
                card.HardDrives[1].Media.Should().BeNull();
                target.DeviceAction(card.HardDrives[0], "insert", new() { ["path"] = disk });
                card.HardDrives[0].Media?.Label.Should().Be(disk);
            }

            JsonObject other = Options(disk);
            other["diskController"] = "myarc";
            Action otherCard = () => Ti99DebugTarget.Launch(other);
            otherCard.Should().Throw<ArgumentException>().WithMessage("hardDisks go on Myarc's controller*");
            other["diskController"] = false;
            otherCard.Should().Throw<ArgumentException>().WithMessage("hardDisks go on Myarc's controller*");
            Action four = () => Ti99DebugTarget.Launch(Options(null, null, null, disk));
            four.Should().Throw<ArgumentException>().WithMessage("*takes 3 hard disks*");
            Action missing = () => Ti99DebugTarget.Launch(Options(Path.Join(folder, "none.img")));
            missing.Should().Throw<ArgumentException>().WithMessage("*none.img*");
            File.WriteAllBytes(disk, new byte[300]);
            Action partial = () => Ti99DebugTarget.Launch(Options(disk));
            partial.Should().Throw<ArgumentException>().WithMessage("*work.img cannot be loaded*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch's <c>pcodeCard</c> puts the P-Code card in the expansion box, with the memory expansion, which it needs,
    ///  and its chips from MAME's <c>ti99_pcode</c> set, or from the SDK's build when there are none of them. It is refused
    ///  with only some of the chips or one of the wrong size, and with none for a launch that asks for dumps.
    /// </summary>
    [TestMethod]
    public void ThePcodeCardBringsTheMemoryExpansion()
    {
        string folder = RomFolder(subfolder: "ti99_4a");
        try
        {
            string set = Directory.CreateDirectory(Path.Join(folder, "ti99_pcode")).FullName;
            string[] groms = ["0.u11", "1.u13", "2.u14", "3.u16", "4.u19", "5.u20", "6.u21", "7.u22"];
            for (int number = 0; number < groms.Length; number++)
            {
                byte[] grom = new byte[Tmc0430.Size];
                grom[0] = (byte)number;
                File.WriteAllBytes(Path.Join(set, $"pcode_grom{groms[number]}"), grom);
            }

            File.WriteAllBytes(Path.Join(set, "pcode_rom0.u1"), new byte[Ti99PcodeCard.RomSize]);
            string paged = Path.Join(set, "pcode_rom1.u18");
            File.WriteAllBytes(paged, new byte[Ti99PcodeCard.PagedRomSize]);

            JsonObject args = new()
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["pcodeCard"] = true
            };

            using (Ti99DebugTarget target = Ti99DebugTarget.Launch(args))
            {
                target.Hardware()[13].Value.Should().Be("P-Code card");
                target.Machine.ExpansionBox?.MemoryExpansion.Should().NotBeNull();
                Ti99PcodeCard? card = target.Machine.ExpansionBox?.Cards.OfType<Ti99PcodeCard>().Single();
                card?.Groms.Select(grom => (int)grom.Contents[0]).Should().Equal(0, 1, 2, 3, 4, 5, 6, 7);
            }

            args["memoryExpansion"] = "16-bit";
            using (Ti99DebugTarget target = Ti99DebugTarget.Launch(args))
            {
                target.Machine.ExpansionBox?.Cards.Should().ContainSingle().Which.Should().BeOfType<Ti99PcodeCard>();
                target.Machine.HasMemoryExpansion.Should().BeTrue();
            }

            args["memoryExpansion"] = false;
            Action bare = () => Ti99DebugTarget.Launch(args);
            bare.Should().Throw<ArgumentException>().WithMessage("*needs the memory expansion*");
            args.Remove("memoryExpansion");

            args["basic"] = "program.bas";
            bare.Should().Throw<ArgumentException>().WithMessage("*which pcodeCard's p-System replaces*");
            args.Remove("basic");

            File.WriteAllBytes(paged, new byte[0x1000]);
            Action wrongSize = () => Ti99DebugTarget.Launch(args);
            wrongSize.Should().Throw<ArgumentException>().WithMessage("*4096 bytes*");
            File.Delete(paged);
            wrongSize.Should().Throw<ArgumentException>().WithMessage("*pcode_rom1.u18 is missing*");

            Directory.Delete(set, recursive: true);
            using (Ti99DebugTarget target = Ti99DebugTarget.Launch(args))
            {
                Ti99PcodeCard? card = target.Machine.ExpansionBox?.Cards.OfType<Ti99PcodeCard>().Single();
                card?.DsrRom.Span[0].Should().Be(0xAA, "the SDK's build has the DSR's header");
            }

            args["roms"] = "dumps";
            wrongSize.Should().Throw<ArgumentException>().WithMessage("*The P-Code card needs MAME's ti99_pcode set*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch's <c>rs232Card</c> puts the RS232 card in the expansion box with its DSR ROM from MAME's
    ///  <c>ti99_rs232</c> set, which may be in <c>romDirectory</c>, its <c>ti99_rs232</c> folder or the
    ///  <c>ti99_4a</c> folder with the console's dumps, or from the SDK's build when it is in none of them; its serial
    ///  ports are the devices RS232/1 and RS232/2, and a ROM of the wrong size is refused, as is none for a launch
    ///  that asks for dumps.
    /// </summary>
    [TestMethod]
    public void TheRs232CardBringsItsPorts()
    {
        string folder = RomFolder(subfolder: "ti99_4a");
        try
        {
            string set = Directory.CreateDirectory(Path.Join(folder, "ti99_rs232")).FullName;
            byte[] dsr = new byte[Ti99Rs232Card.DsrRomSize];
            dsr[0] = 0xAA; // a marker to find the ROM by
            File.WriteAllBytes(Path.Join(set, "rs232pio_dsr.u1"), dsr);

            using Ti99DebugTarget target = Ti99DebugTarget.Launch(new JsonObject
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["rs232Card"] = true
            });

            target.InstalledDevices.Select(device => device.Id).Should().Equal("cs1", "cs2", "rs232-1", "rs232-2");
            target.Hardware()[10].Value.Should().Be("RS232/1, RS232/2");
            target.Hardware()[10].Devices.Should().Equal("rs232-1", "rs232-2");
            target.Hardware()[9].Value.Should().Be("none", "no disk controller was asked for");

            File.Move(Path.Join(set, "rs232pio_dsr.u1"), Path.Join(folder, "ti99_4a", "rs232pio_dsr.u1"));
            Ti99DebugTarget.LoadRs232Dsr(folder, build: false)[0].Should().Be(0xAA, "the set may sit with the console's dumps");
            File.WriteAllBytes(Path.Join(folder, "ti99_4a", "rs232pio_dsr.u1"), new byte[0x2000]);
            Action wrongSize = () => Ti99DebugTarget.LoadRs232Dsr(folder, build: true);
            wrongSize.Should().Throw<ArgumentException>().WithMessage("*8192 bytes*");
            File.Delete(Path.Join(folder, "ti99_4a", "rs232pio_dsr.u1"));
            Action missing = () => Ti99DebugTarget.Launch(new JsonObject
            {
                ["romDirectory"] = folder,
                ["roms"] = "dumps",
                ["rs232Card"] = true
            });

            missing.Should().Throw<ArgumentException>().WithMessage("*rs232pio_dsr.u1 is missing*");
            Ti99DebugTarget.LoadRs232Dsr(folder, build: true).Should().Equal(
                Ti99SdkModules.BuildRs232(),
                "the SDK's build takes a missing dump's place");

            using Ti99DebugTarget bare = Ti99DebugTarget.Launch(new JsonObject
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false
            });

            bare.Hardware()[10].Value.Should().Be("none");
            bare.Hardware()[10].Devices.Should().BeEmpty();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch's <c>speech</c> plugs in the Speech Synthesizer, with the expansion box behind it, and its speech ROMs
    ///  from MAME's <c>ti99_speech</c> set, which may be in <c>romDirectory</c>, its <c>ti99_speech</c> folder or
    ///  the <c>ti99_4a</c> folder; the first chip is the vocabulary's first 16 KB, and a chip of the wrong size or
    ///  only one is refused. The SDK's build of the console takes them from there too. Without them, the vocabulary is
    ///  the SDK's build of it, unless the launch wants dumps.
    /// </summary>
    [TestMethod]
    public void TheSpeechSynthesizerTakesItsRoms()
    {
        string folder = RomFolder(subfolder: "ti99_4a");
        try
        {
            Ti99DebugTarget.LoadSpeechRoms(folder, build: true).Should().Equal(Ti99SdkModules.BuildSpeech());
            Action none = () => Ti99DebugTarget.LoadSpeechRoms(folder, build: false);
            none.Should().Throw<ArgumentException>().WithMessage("*cd2325a.u2a is missing*");

            string set = Directory.CreateDirectory(Path.Join(folder, "ti99_speech")).FullName;
            byte[] first = new byte[Ti99SpeechSynthesizer.RomSize];
            first[0] = 0xAA;
            byte[] second = new byte[Ti99SpeechSynthesizer.RomSize];
            second[0] = 0x55;
            File.WriteAllBytes(Path.Join(set, "cd2325a.u2a"), first);
            File.WriteAllBytes(Path.Join(set, "cd2326a.u2b"), second);

            using Ti99DebugTarget target = Ti99DebugTarget.Launch(new JsonObject
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["memoryExpansion"] = true,
                ["speech"] = true
            });

            target.Hardware()[12].Value.Should().Be("Speech Synthesizer");
            target.Machine.Speech.Should().NotBeNull();
            target.Machine.Speech?.Through.Should().BeSameAs(target.Machine.ExpansionBox);
            using Ti99DebugTarget built = Ti99DebugTarget.Launch(new JsonObject
            {
                ["roms"] = "sdk",
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["speech"] = true
            });

            built.Machine.Speech.Should().NotBeNull("the folder's speech ROMs serve the SDK's console too");
            byte[] vocabulary = Ti99DebugTarget.LoadSpeechRoms(folder, build: true);
            vocabulary.Should().HaveCount(2 * Ti99SpeechSynthesizer.RomSize);
            vocabulary[0].Should().Be(0xAA);
            vocabulary[Ti99SpeechSynthesizer.RomSize].Should().Be(0x55);

            File.Move(Path.Join(set, "cd2325a.u2a"), Path.Join(folder, "ti99_4a", "cd2325a.u2a"));
            File.Move(Path.Join(set, "cd2326a.u2b"), Path.Join(folder, "ti99_4a", "cd2326a.u2b"));
            Ti99DebugTarget.LoadSpeechRoms(folder, build: true)[0].Should().Be(0xAA, "the set may sit with the console's dumps");
            File.WriteAllBytes(Path.Join(folder, "ti99_4a", "cd2326a.u2b"), new byte[0x2000]);
            Action wrongSize = () => Ti99DebugTarget.LoadSpeechRoms(folder, build: true);
            wrongSize.Should().Throw<ArgumentException>().WithMessage("*8192 bytes*");
            File.Delete(Path.Join(folder, "ti99_4a", "cd2326a.u2b"));
            Action missing = () => Ti99DebugTarget.Launch(new JsonObject
            {
                ["romDirectory"] = folder,
                ["speech"] = true
            });

            missing.Should().Throw<ArgumentException>().WithMessage("*cd2326a.u2b is missing*");

            using Ti99DebugTarget bare = Ti99DebugTarget.Launch(new JsonObject
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false
            });

            bare.Hardware()[12].Value.Should().Be("none");
            bare.Machine.Speech.Should().BeNull();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch's <c>memoryExpansion</c> connects the expansion box with the 32K card [4 §8.3]: the debugger shows its
    ///  two blocks, a program loads and runs at <c>&gt;A000</c>, which source debugging maps, and the scratchpad is
    ///  no longer a place to load one.
    /// </summary>
    [TestMethod]
    public void TheMemoryExpansionTakesPrograms()
    {
        string folder = RomFolder(subfolder: null);
        try
        {
            using Ti99DebugTarget target = Ti99DebugTarget.Launch(new JsonObject
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["memoryExpansion"] = true
            });

            target.DefaultLoadAddress.Should().Be(0xA000);
            target.ProgramArea.Should().Be(Ti99MemoryArea.HighExpansion);
            (int, int)[] blocks =
            [
                .. target.Regions
                    .Where(region => region.Name.StartsWith("Memory expansion", StringComparison.Ordinal))
                    .Select(region => ((int)region.Start, region.Length))
            ];

            blocks.Should().Equal((0x2000, 0x2000), (0xA000, 0x6000));
            target.Hardware()[4].Value.Should().Be(
                "256 bytes of RAM, the 32K memory expansion, 16 KB of video RAM");

            target.Load(0xA000, [(byte)(Idle >> 8), Idle & 0xFF]);
            target.Peek(0xA001).Should().Be(Idle & 0xFF);
            target.ProgramCounter = 0xA000;
            target.StepCycle().Should().BeTrue("IDLE is an instruction");
            target.ProgramCounter.Should().Be(0xA002);

            Action scratchpad = () => target.Load(0x8300, [0, 0]);
            Action end = () => target.Load(0xFFFF, [0, 0]);
            scratchpad.Should().Throw<ArgumentException>().WithMessage("*>A000->FFFF*");
            end.Should().Throw<ArgumentException>().WithMessage("*>A000->FFFF*");

            using Ti99DebugTarget bare = Ti99DebugTarget.Launch(new JsonObject
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false
            });

            bare.ProgramArea.Should().Be(Ti99MemoryArea.Scratchpad);
            bare.Regions.Should().NotContain(
                region => region.Name.StartsWith("Memory expansion", StringComparison.Ordinal));

            bare.Peek(0xA000).Should().Be(0xFF);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch's <c>memoryExpansion</c> <c>16-bit</c> puts the 32K in the console, with no expansion box: programs
    ///  load and run there as in the card's, without wait states, the debugger can change it, and switching the
    ///  console off clears it. Any other text is refused.
    /// </summary>
    [TestMethod]
    public void TheMemoryExpansionCanBeTheConsoles()
    {
        string folder = RomFolder(subfolder: null);
        try
        {
            JsonObject args = new()
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["memoryExpansion"] = true
            };

            // NOP (JMP to the next instruction): one fetch, whose wait states are all that differ.
            const ushort Nop = 0x1000;
            ulong Clocks(Ti99DebugTarget target)
            {
                target.Load(0xA000, [Nop >> 8, Nop & 0xFF]);
                target.ProgramCounter = 0xA000;
                ulong start = target.Machine.Console.Processor.Clocks;
                target.StepCycle().Should().BeTrue();
                return target.Machine.Console.Processor.Clocks - start;
            }

            using Ti99DebugTarget card = Ti99DebugTarget.Launch(args);
            args["memoryExpansion"] = "16-bit";
            using Ti99DebugTarget console = Ti99DebugTarget.Launch(args);
            console.Machine.ExpansionBox.Should().BeNull();
            console.DefaultLoadAddress.Should().Be(0xA000);
            console.Regions.Should().Equal(card.Regions);
            console.Hardware()[4].Value.Should().Be(
                "256 bytes of RAM, the 32K memory expansion on the 16-bit bus, 16 KB of video RAM");

            (Clocks(card) - Clocks(console)).Should().Be(Ti99Bus.MultiplexedWaitClocks);

            console.Poke(0x3FFF, 0x5A);
            console.Peek(0x3FFF).Should().Be(0x5A);
            console.Machine.Console.Bus.ExpansionRam[0x1FFF].Should().Be(0x5A);
            console.Machine.PowerOn();
            console.Peek(0x3FFF).Should().Be(0);
            console.Peek(0xA000).Should().Be(0);

            args["memoryExpansion"] = "16bit";
            Action wrong = () => Ti99DebugTarget.Launch(args);
            wrong.Should().Throw<ArgumentException>().WithMessage("memoryExpansion must be true, false, 16-bit or one of ams-128k*");

            // Every other kind the pickers offer is a card that gives its name in the memory row.
            MachineChoice choice = MachineCatalog.Machines
                .Single(machine => machine.Id == "ti99-4a").Choices
                .Single(choice => choice.Option == "memoryExpansion");

            string[] names =
            [
                .. choice.Values.Select(value => value.Value).OfType<string>().Where(name => name != "16-bit")
            ];

            names.Should().HaveCount(7);
            foreach (string name in names)
            {
                args["memoryExpansion"] = name;
                using Ti99DebugTarget other = Ti99DebugTarget.Launch(args);
                string size = name == "ams-1m" ? "1 MB" : name[(name.IndexOf('-') + 1)..].ToUpperInvariant();
                other.Hardware()[4].Value.Should().Contain(size).And.Contain("card (");
                other.DefaultLoadAddress.Should().Be(0xA000);
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The launch's <c>cartridgeRam</c> file keeps Mini Memory's RAM between sessions, as its battery does: a new file
    ///  is written as the session ends, an existing one loads at the launch, a checkpoint writes it only once the RAM
    ///  has changed, and a file of the wrong size, or the option without a cartridge with RAM, is refused.
    /// </summary>
    [TestMethod]
    public void CartridgeRamIsKeptBetweenSessions()
    {
        string folder = RomFolder(subfolder: null);
        try
        {
            string package = Path.Join(folder, "minimem.rpk");
            File.WriteAllBytes(package, Ti99CartridgePackageTests.Package(
                Ti99CartridgePackageTests.Layout("minimem", ("r", "c.bin", "rom_socket")),
                ("c.bin", [0])));

            string path = Path.Join(folder, "minimem.nv");
            JsonObject Args() => new()
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["cartridge"] = package,
                ["cartridgeRam"] = path
            };

            using (Ti99DebugTarget first = Ti99DebugTarget.Launch(Args()))
            {
                first.CartridgeRamPath.Should().Be(path);
                first.Hardware()[8].Value.Should().Be(path);
                File.Exists(path).Should().BeFalse("the file is written as the session ends");
                first.Poke(0x7010, 0x5A);
                first.SaveRecordings();
                File.ReadAllBytes(path).Should().HaveCount(0x1000).And.Subject.ElementAt(0x10).Should().Be(0x5A);
            }

            using (Ti99DebugTarget second = Ti99DebugTarget.Launch(Args()))
            {
                second.Peek(0x7010).Should().Be(0x5A, "the launch loads the file");
                File.Delete(path);
                second.CheckpointRecordings();
                File.Exists(path).Should().BeFalse("the RAM is as the launch loaded it");
                second.Poke(0x7011, 0xA5);
                second.CheckpointRecordings();
                File.ReadAllBytes(path)[0x10..0x12].Should().Equal(0x5A, 0xA5);
            }

            File.WriteAllBytes(path, new byte[16]);
            Action wrong = () => Ti99DebugTarget.Launch(Args());
            wrong.Should().Throw<ArgumentException>().WithMessage("*has 16 bytes; the cartridge's RAM has 4096.");
            Action none = () => Ti99DebugTarget.Launch(new() { ["romDirectory"] = folder, ["cartridgeRam"] = path });
            none.Should().Throw<ArgumentException>().WithMessage("*no cartridge with RAM*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  SUPER SPACE II's manual's own routine switches its banks: <c>LI R12,&gt;0800</c>, <c>LI R1,2</c>,
    ///  <c>SLA R0,1</c>, <c>SLA R1,0</c> and <c>LDCR R1,0</c>, with the bank in R0. The hardware view follows it, and
    ///  the <c>cartridgeRam</c> file holds all four banks.
    /// </summary>
    [TestMethod]
    public void SuperSpacesOwnRoutineSwitchesItsBanks()
    {
        string folder = RomFolder(subfolder: null);
        try
        {
            string package = Path.Join(folder, "super.rpk");
            string path = Path.Join(folder, "super.nv");
            File.WriteAllBytes(package, Ti99CartridgePackageTests.Package(
                Ti99CartridgePackageTests.Layout("super", ("g", "g.bin", "grom_socket")),
                ("g.bin", new byte[0x1800])));

            using Ti99DebugTarget target = Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["cartridge"] = package,
                ["cartridgeRam"] = path
            });

            target.Hardware()[2].Value.Should().Be("RAM (32K, bank 1 of 4), GROM 3");
            target.Regions.Single(region => region.Name == "Cartridge RAM").Length.Should().Be(0x2000);
            byte[] routine =
            [
                0x02, 0xE0, 0x83, 0x40, // LWPI >8340
                0x02, 0x00, 0x00, 0x02, // LI   R0,2
                0x02, 0x0C, 0x08, 0x00, // LI   R12,>0800
                0x02, 0x01, 0x00, 0x02, // LI   R1,2
                0x0A, 0x10,             // SLA  R0,1
                0x0A, 0x01,             // SLA  R1,0
                0x30, 0x01              // LDCR R1,0
            ];

            target.Load(0x8300, routine);

            target.ProgramCounter = 0x8300;
            for (int step = 0; step < 7; step++) { target.StepCycle(); }
            target.ProgramCounter.Should().Be(0x8316);
            target.Hardware()[2].Value.Should().Be("RAM (32K, bank 3 of 4), GROM 3");
            target.Poke(0x6001, 0x5A);
            target.SaveRecordings();
            File.ReadAllBytes(path).Should().HaveCount(0x8000).And.Subject.ElementAt(0x4001).Should().Be(0x5A);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A ROM image over 8 KB is a banked cartridge's, and shows its banks in the hardware view.
    /// </summary>
    [TestMethod]
    public void LaunchesABankedImage()
    {
        string folder = RomFolder(subfolder: null);
        try
        {
            string image = Path.Join(folder, "game9.bin");
            byte[] rom = new byte[0x8000];
            rom[0x6000] = 0xAA;
            File.WriteAllBytes(image, rom);
            using Ti99DebugTarget target = Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["cartridge"] = image
            });

            target.Hardware()[2].Value.Should().Be("ROM (32K, bank 4 of 4)");
            target.Peek(0x6000).Should().Be(0xAA, "the inverted latch comes up at the last bank");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch's <c>cartridge</c> may be a <c>.rpk</c> package, which holds its own GROMs, so <c>cartridgeGroms</c>
    ///  is refused beside it, as is a package given as <c>cartridgeGroms</c>; a package the launch can't read is
    ///  refused with its path, as is an image too large for its space. A paged board's bank shows in the hardware view
    ///  and follows the program's writes; Mini Memory's RAM is a region the memory view can change, and an MBX
    ///  cartridge's RAM one between its ROM's two.
    /// </summary>
    [TestMethod]
    public void LaunchesACartridgePackage()
    {
        string folder = RomFolder(subfolder: null);
        try
        {
            string package = Path.Join(folder, "game.rpk");
            File.WriteAllBytes(package, Ti99CartridgePackageTests.Package(
                Ti99CartridgePackageTests.Layout("standard", ("romimage", "gamec.bin", "rom_socket")),
                ("gamec.bin", [0x04, 0x5B])));

            using (Ti99DebugTarget target = Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["cartridge"] = package
            }))
            {
                target.Peek(0x6000).Should().Be(0x04);
                target.Hardware()[2].Value.Should().Be("ROM (1K)");
            }

            string paged = Path.Join(folder, "xb.rpk");
            File.WriteAllBytes(paged, Ti99CartridgePackageTests.Package(
                Ti99CartridgePackageTests.Layout(
                    "paged",
                    ("romimage", "xbc.bin", "rom_socket"),
                    ("rom2image", "xbd.bin", "rom2_socket")),
                ("xbc.bin", [0x04, 0x5B]),
                ("xbd.bin", new byte[0x2000])));

            using (Ti99DebugTarget target = Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["cartridge"] = paged
            }))
            {
                target.Hardware()[2].Value.Should().Be("paged ROM (1K + 8K, bank 1)");
                target.Regions.Single(region => region.Name == "Cartridge ROM").Length.Should().Be(0x2000);
                target.Load(0x8300, [0x04, 0xE0, 0x60, 0x02]); // >8300 CLR @>6002
                target.ProgramCounter = 0x8300;
                target.StepCycle();
                target.Hardware()[2].Value.Should().Be("paged ROM (1K + 8K, bank 2)");
                target.Peek(0x6000).Should().Be(0x00, "the second bank answers now");
            }

            Action both = () => Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["cartridge"] = package,
                ["cartridgeGroms"] = package
            });

            both.Should().Throw<ArgumentException>().WithMessage("*not cartridgeGroms*");

            string minimem = Path.Join(folder, "minimem.rpk");
            File.WriteAllBytes(minimem, Ti99CartridgePackageTests.Package(
                Ti99CartridgePackageTests.Layout("minimem", ("r", "c.bin", "rom_socket")),
                ("c.bin", [0])));

            using (Ti99DebugTarget target = Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["cartridge"] = minimem
            }))
            {
                target.Hardware()[2].Value.Should().Be("ROM (1K), RAM (4K)");
                target.Regions.Single(region => region.Name == "Cartridge RAM").Start.Should().Be(0x7000);
                target.Hardware()[4].Value.Should().Be("256 bytes of RAM, 4K of cartridge RAM, 16 KB of video RAM");
                target.CanPoke(0x7001).Should().BeTrue();
                target.Poke(0x7001, 0x34);
                target.Peek(0x7001).Should().Be(0x34, "the memory view changes Mini Memory's RAM");
                Action load = () => target.Load(0x7000, [0x12]);
                load.Should().Throw<ArgumentException>("a program loads into the scratchpad only");
            }

            string mbx = Path.Join(folder, "mbx.rpk");
            File.WriteAllBytes(mbx, Ti99CartridgePackageTests.Package(
                Ti99CartridgePackageTests.Layout("mbx", ("r", "c.bin", "rom_socket")),
                ("c.bin", new byte[0x4000])));

            using (Ti99DebugTarget target = Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["cartridge"] = mbx
            }))
            {
                target.Hardware()[2].Value.Should().Be("ROM (16K, bank 1 of 4), RAM (1K)");
                (int, int)[] regions = [.. target.Regions
                    .Where(region => region.Name.StartsWith("Cartridge", StringComparison.Ordinal))
                    .Select(region => ((int)region.Start, region.Length))];

                regions.Should().Equal((0x6000, 0xC00), (0x7000, 0x1000), (0x6C00, 0x400));
                target.InRom(0x6BFF).Should().BeTrue();
                target.InRom(0x6C00).Should().BeFalse();
            }

            string unknown = Path.Join(folder, "odd.rpk");
            File.WriteAllBytes(unknown, Ti99CartridgePackageTests.Package(
                Ti99CartridgePackageTests.Layout("odd", ("r", "c.bin", "rom_socket")),
                ("c.bin", [0])));

            Action unread = () => Ti99DebugTarget.Launch(new() { ["romDirectory"] = folder, ["cartridge"] = unknown });
            unread.Should().Throw<ArgumentException>().WithMessage("*odd.rpk cannot be loaded*\"odd\"*");

            string rom = Path.Join(folder, "game.bin");
            File.WriteAllBytes(rom, [0x04, 0x5B]);
            Action twice = () => Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["cartridge"] = package,
                ["cartridgeGroms"] = rom
            });

            twice.Should().Throw<ArgumentException>().WithMessage("*leave cartridgeGroms out*");

            string big = Path.Join(folder, "big.bin");
            File.WriteAllBytes(big, new byte[0x2001]);
            Action oversized = () => Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["cartridge"] = big
            });

            string message = oversized.Should().Throw<ArgumentException>().Which.Message;
            message.Should().Match("*big.bin cannot be loaded*8 KB*");
            message.Should().NotContain("Parameter");
            File.WriteAllBytes(big, new byte[0xA001]);
            Action gromsOnly = () => Ti99DebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["cartridgeGroms"] = big
            });

            gromsOnly.Should().Throw<ArgumentException>()
                .WithMessage("*cartridge GROMs *big.bin cannot be loaded*5 GROMs*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A folder without the dumps is refused. Asked for the SDK's build, the launch runs the console ROM and GROMs
    ///  that the SDK's sources assemble to.
    /// </summary>
    [TestMethod]
    public void LaunchesOnTheSdksBuildOfTheConsole()
    {
        string empty = Directory.CreateTempSubdirectory().FullName;
        try
        {
            Action missing = () => Ti99DebugTarget.Launch(new() { ["romDirectory"] = empty });
            missing.Should().Throw<ArgumentException>().WithMessage("*994a_rom_hb.u610*");
            using Ti99DebugTarget sdk = Ti99DebugTarget.Launch(new() { ["roms"] = "sdk", ["controllers"] = false });
            Ti99Bus bus = sdk.Machine.Console.Bus;
            Ti99Roms built = Ti99SdkModules.BuildConsole();
            bus.Rom.SequenceEqual(built.Rom.Span).Should().BeTrue();
            bus.Groms.Should().HaveCount(Ti99Roms.ConsoleGroms);
            for (int grom = 0; grom < Ti99Roms.ConsoleGroms; grom++)
            {
                bus.Groms[grom].Contents.SequenceEqual(built.Groms[grom]).Should().BeTrue($"GROM {grom} is the build's");
            }

            DebugMachines.Require("ti99-4a").Should().Be(DebugMachines.Ti99);
        }
        finally
        {
            Directory.Delete(empty, recursive: true);
        }
    }

    /// <summary>
    ///  The 99/4 launches from its own dumps, in their folder beside the 99/4A's or alone, or from the SDK's build, and is
    ///  refused with a folder without them and as a PAL console.
    /// </summary>
    [TestMethod]
    public void LaunchesTheOriginalConsole()
    {
        string folder = RomFolder(subfolder: "ti99_4a");
        try
        {
            JsonObject Arguments(string? name = null, string? value = null)
            {
                JsonObject args = new()
                {
                    ["romDirectory"] = folder,
                    ["model"] = "99-4",
                    ["sound"] = "off",
                    ["controllers"] = false
                };

                if (name is not null) { args[name] = value; }
                return args;
            }

            Action launch = () => Ti99DebugTarget.Launch(Arguments());
            launch.Should().Throw<ArgumentException>().WithMessage("994_rom_hb.u610 is missing; romDirectory needs*ti99_4 set*");
            JsonObject sdk = new()
            {
                ["model"] = "99-4",
                ["roms"] = "sdk",
                ["sound"] = "off",
                ["controllers"] = false
            };

            using (Ti99DebugTarget built = Ti99DebugTarget.Launch(sdk))
            {
                built.Machine.Console.Keyboard.IsOriginal.Should().BeTrue();
                DebugInfo debug = new();
                built.AddSdkModules(debug, Path.Join(AppContext.BaseDirectory, "Inputs", "Ti99"));
                debug.Modules.Should().HaveCount(3, "the ROM, GROM 0 and TI BASIC have their sources");
            }

            Action pal = () => Ti99DebugTarget.Launch(Arguments("video", "pal"));
            pal.Should().Throw<ArgumentException>().WithMessage("video pal is*");

            string set = Directory.CreateDirectory(Path.Join(folder, "ti99_4")).FullName;
            WriteOriginalRoms(set);
            foreach (string directory in new[] { folder, set })
            {
                JsonObject args = Arguments("romDirectory", directory);
                using Ti99DebugTarget target = Ti99DebugTarget.Launch(args);
                target.Machine.Console.Bus.Rom[2].Should().Be(0x12);
                target.Machine.Console.Bus.Rom[3].Should().Be(0x34);
                target.Machine.Console.Bus.Groms[2].Contents[0].Should().Be(0x02);
                target.Machine.Console.Keyboard.IsOriginal.Should().BeTrue();
                target.Hardware()[0].Value.Should().Be("TI-99/4");
                target.ThreadName.Should().Be("TI-99/4 TMS 9900");
                target.ReadTextSurface("visibleText").Should().NotBeNull();
                target.Machine.Console.Bus.Video.WriteControl(0x02);
                target.Machine.Console.Bus.Video.WriteControl(0x80);
                target.ReadTextSurface("visibleText").Should().NotBeNull("the TMS9918 has no bitmap mode");
                target.Hardware()[5].Value.Should().Be("TMS9918");
                ((string?)target.MachineState()["model"]).Should().Be("TI-99/4");
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>video</c> picks the video chip and <c>model</c> the 99/4QI's GROM 0, from its own folder of dumps beside the
    ///  99/4A's, from the folder with them, or from the SDK's build. Other values are refused.
    /// </summary>
    [TestMethod]
    public void LaunchesThePalConsoleAndTheQi()
    {
        string folder = RomFolder(subfolder: "ti99_4a");
        try
        {
            JsonObject Arguments(params ReadOnlySpan<(string Name, string Value)> options)
            {
                JsonObject args = new() { ["romDirectory"] = folder, ["sound"] = "off", ["controllers"] = false };
                foreach ((string name, string value) in options)
                {
                    args[name] = value;
                }

                return args;
            }

            using (Ti99DebugTarget pal = Ti99DebugTarget.Launch(Arguments(("video", "pal"))))
            {
                pal.Machine.Console.Bus.Video.Model.Should().Be(Tms9918Model.Tms9929A);
                pal.Hardware()[0].Value.Should().Be("TI-99/4A (PAL)");
                pal.Hardware()[5].Value.Should().Be("TMS9929A");
            }

            Action missing = () => Ti99DebugTarget.Launch(Arguments(("model", "99-4qi")));
            missing.Should().Throw<ArgumentException>().WithMessage("994qi_grom0.u29 is missing; romDirectory needs*");
            byte[] grom = new byte[Ti99SdkModules.GromSize];
            grom[7] = 0x5A;
            string set = Directory.CreateDirectory(Path.Join(folder, "ti99_4qi")).FullName;
            File.WriteAllBytes(Path.Join(set, "994qi_grom0.u29"), grom);
            using (Ti99DebugTarget qi = Ti99DebugTarget.Launch(Arguments(("model", "99-4qi"))))
            {
                qi.Machine.Console.Bus.Groms[0].Contents[7].Should().Be(0x5A);
                qi.Machine.Console.Bus.Groms[1].Contents[5].Should().Be(0x15, "the 99/4A's GROM 1");
                qi.Hardware()[0].Value.Should().Be("TI-99/4QI");
                qi.Hardware()[5].Value.Should().Be("TMS9918A");
            }

            using (Ti99DebugTarget first = Ti99DebugTarget.Launch(Arguments(("model", "99-4a"), ("video", "ntsc"))))
            {
                first.Machine.Console.Bus.Groms[0].Contents[7].Should().Be(0x07);
                first.Hardware()[0].Value.Should().Be("TI-99/4A");
            }

            string alone = Path.Join(folder, "ti99_4a");
            Ti99DebugTarget.LoadRoms(alone, Ti99Model.Ti994QI).Groms[0][7].Should().Be(0x5A, "the set is beside the 99/4A's");
            grom[7] = 0x3C;
            File.WriteAllBytes(Path.Join(folder, "994qi_grom0.u29"), grom);
            Ti99DebugTarget.LoadRoms(folder, Ti99Model.Ti994QI).Groms[0][7].Should().Be(0x3C, "it is in romDirectory itself");
            grom[7] = 0xA5;
            File.WriteAllBytes(Path.Join(alone, "994qi_grom0.u29"), grom);
            Ti99DebugTarget.LoadRoms(alone, Ti99Model.Ti994QI).Groms[0][7].Should().Be(0xA5);
            Ti99DebugTarget.LoadRoms(folder, Ti99Model.Ti994QI).Groms[0][7].Should().Be(0xA5);

            JsonObject args = Arguments(("model", "99-4qi"), ("video", "pal"), ("roms", "sdk"));
            args.Remove("romDirectory");
            byte[] source = Ti99SdkModules.BuildConsole(model: Ti99Model.Ti994QI).Groms[0].ToArray();
            using (Ti99DebugTarget built = Ti99DebugTarget.Launch(args))
            {
                built.Machine.Console.Bus.Groms[0].Contents.SequenceEqual(source).Should().BeTrue();
                built.Hardware()[0].Value.Should().Be("TI-99/4QI (PAL)");
                ((string?)built.MachineState()["model"]).Should().Be("TI-99/4QI (PAL)");
            }

            Action model = () => Ti99DebugTarget.Launch(Arguments(("model", "99-8")));
            model.Should().Throw<ArgumentException>().WithMessage("model is 99-4a, 99-4qi or 99-4, not 99-8.");
            Action video = () => Ti99DebugTarget.Launch(Arguments(("video", "secam")));
            video.Should().Throw<ArgumentException>().WithMessage("video is ntsc or pal, not secam.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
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
                ["controllers"] = false,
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

    /// <summary>
    ///  <c>retro/joystick</c> and the game controllers each move a joystick, together, and disposing the target lets
    ///  go of what the controllers held.
    /// </summary>
    [TestMethod]
    public void JoysticksTakeKeysAndControllers()
    {
        string folder = RomFolder(subfolder: null);
        try
        {
            using Ti99DebugTarget target = Launch(folder);
            Func<JsonObject, JsonObject> joystick = target.Requests["retro/joystick"];
            JsonObject state = joystick(new() { ["port"] = 2, ["up"] = true, ["fire"] = true });
            ((string?)state["port1"]).Should().Be("centered");
            ((string?)state["port2"]).Should().Be("fire, up");
            LowRows(7).Should().Be(0b1_0001);

            target.ApplyControllers(
            [
                new("One", 0, 0, ControllerButtons.Left | ControllerButtons.South),
                new("Two", 32767, 16384, ControllerButtons.None)
            ]);

            LowRows(6).Should().Be(0b0_0011);
            LowRows(7).Should().Be(0b1_0101, "past half way pushes, as the keys do; half way doesn't");
            target.Hardware()[14].Value.Should()
                .Be("controllers off; joystick 1 fire, left, joystick 2 fire, right, up");

            target.Dispose();
            LowRows(6).Should().Be(0);
            LowRows(7).Should().Be(0b1_0001);
            Action wrong = () => joystick(new() { ["port"] = 3 });
            wrong.Should().Throw<ArgumentException>().WithMessage("port must be 1 or 2.");
            Action none = () => joystick([]);
            none.Should().Throw<ArgumentException>().WithMessage("port is required.");

            // The joystick's switches, fire, left, right, down and up from bit 0, on the line P2-P4 select.
            int LowRows(int line)
            {
                Ti99Bus bus = target.Machine.Console.Bus;
                for (int bit = 0; bit < 3; bit++) { bus.WriteCru((ushort)(18 + bit), (line >> bit & 1) != 0); }
                target.Machine.Console.Keyboard.Apply(bus.Psi);
                return Enumerable.Range(0, 5).Where(row => !bus.ReadCru((ushort)(3 + row))).Sum(row => 1 << row);
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Off, the Machine view's joystick row says controllers are read once it runs, unless the launch turns them off.
    /// </summary>
    [TestMethod]
    public void OffMachineSaysControllersAreReadWhileItRuns()
    {
        string folder = RomFolder(subfolder: null);
        try
        {
            Joysticks([]).Should().Be("Controllers, read while it runs");
            Joysticks(new() { ["controllers"] = false }).Should().StartWith("controllers off");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        string? Joysticks(JsonObject configuration)
        {
            configuration["machine"] = "ti99-4a";
            configuration["romDirectory"] = folder;
            return (OffMachine.Describe(new() { ["configuration"] = configuration })["hardware"] as JsonArray ?? [])
                .OfType<JsonObject>()
                .Single(row => row.String("id") == "joysticks")
                .String("value");
        }
    }

    private static Ti99DebugTarget Launch(string folder) =>
        Ti99DebugTarget.Launch(new() { ["romDirectory"] = folder, ["sound"] = "off", ["controllers"] = false });

    /// <summary>
    ///  Through the debugger: a continue stops at a breakpoint on an interrupt handler's first instruction, which the
    ///  step that takes the interrupt reaches.
    /// </summary>
    [TestMethod]
    public void StopsAtAnInterruptHandlersBreakpoint()
    {
        string folder = RomFolder(subfolder: null, interrupts: true);
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "ti99-4a",
                ["romDirectory"] = folder,
                ["sound"] = "off",
                ["controllers"] = false,
                ["stopOnEntry"] = true
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"0x{InterruptEntry:X4}" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = 1 });
            string? pc = (trace["stackFrames"] as JsonArray)?[0]?["instructionPointerReference"]?.GetValue<string>();
            Convert.ToUInt32(pc, 16).Should().Be(InterruptEntry);
            (trace["stackFrames"] as JsonArray).Should().HaveCount(2, "the handler, then the interrupted program");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Writes stand-ins for MAME's <c>ti99_fdc</c> DSR chips in a <c>ti99_fdc</c> folder: <c>fdc_dsr.u26</c> starts
    ///  with <c>&gt;11</c> and <c>fdc_dsr.u27</c> with the DSR header's <c>&gt;AA</c>, so U27 goes at <c>&gt;4000</c>.
    /// </summary>
    /// <param name="folder">The ROM folder to write the set's folder in.</param>
    /// <returns>The set's folder.</returns>
    internal static string WriteDiskDsr(string folder)
    {
        string set = Directory.CreateDirectory(Path.Join(folder, "ti99_fdc")).FullName;
        byte[] u26 = new byte[0x1000];
        byte[] u27 = new byte[0x1000];
        u26[0] = 0x11;
        u27[0] = 0xAA;
        File.WriteAllBytes(Path.Join(set, "fdc_dsr.u26"), u26);
        File.WriteAllBytes(Path.Join(set, "fdc_dsr.u27"), u27);
        return set;
    }

    /// <summary>
    ///  Writes synthetic dumps to a new temporary folder: the ROM's halves, whose first words are the reset vector and
    ///  whose word at the entry is <c>JMP $</c>, and three GROMs, each byte its GROM's number and offset.
    /// </summary>
    /// <param name="subfolder">
    ///  A folder within the temporary folder to put the dumps in, as MAME's set is unzipped, or null for the temporary
    ///  folder itself.
    /// </param>
    /// <param name="interrupts">
    ///  Whether the entry instead runs a program that lets the VDP's interrupt in, with level 1's vector going to a
    ///  handler at <c>InterruptEntry</c>.
    /// </param>
    /// <returns>The temporary folder, which the caller deletes.</returns>
    internal static string RomFolder(string? subfolder, bool interrupts = false)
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
        if (interrupts)
        {
            ushort[] program =
            [
                0x0300, 0x0002,         // LIMI 2
                0x020C, 0x0000,         // LI R12,0: the 9901's CRU base
                0x1D02,                 // SBO 2: unmask INT2, the VDP's interrupt
                0x0200, 0xE081,         // LI R0,>E081: VDP register 1 = >E0, its interrupt enabled
                0xD800, 0x8C02,         // MOVB R0,@>8C02
                0x06C0,                 // SWPB R0
                0xD800, 0x8C02,         // MOVB R0,@>8C02
                JumpToSelf
            ];

            for (int index = 0; index < program.Length; index++)
            {
                rom[ResetEntry + (index * 2)] = (byte)(program[index] >> 8);
                rom[ResetEntry + (index * 2) + 1] = (byte)program[index];
            }

            // Level 1's vector, and its handler: JMP $+2, which leaves the handler's entry, then JMP $.
            rom[4] = 0x83;
            rom[5] = 0xC0;
            rom[6] = 0;
            rom[7] = InterruptEntry;
            rom[InterruptEntry] = 0x10;
            rom[InterruptEntry + 2] = JumpToSelf >> 8;
            rom[InterruptEntry + 3] = JumpToSelf & 0xFF;
        }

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

    /// <summary>
    ///  Writes stand-ins for the TI-99/4's ROM, whose reset entry is <c>&gt;1234</c>, and GROMs, each byte its number.
    /// </summary>
    /// <param name="folder">The folder to write them in.</param>
    internal static void WriteOriginalRoms(string folder)
    {
        byte[] high = new byte[Ti99Bus.RomSize / 2], low = new byte[Ti99Bus.RomSize / 2];
        (high[0], low[0], high[1], low[1]) = (0x83, 0xE0, 0x12, 0x34);
        File.WriteAllBytes(Path.Join(folder, "994_rom_hb.u610"), high);
        File.WriteAllBytes(Path.Join(folder, "994_rom_lb.u611"), low);
        for (int number = 0; number < Ti99Roms.ConsoleGroms; number++)
        {
            byte[] grom = new byte[Ti99SdkModules.GromSize];
            Array.Fill(grom, (byte)number);
            File.WriteAllBytes(Path.Join(folder, $"994_grom{number}.u50{number}"), grom);
        }
    }
}
