// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Pc;
using Retrocore.Media.Volumes;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The PC AT under the debugger: its launch, its fixed disks and keys, and programs stepped through calls, faults and
///  protected mode. ROMs made here stand in for IBM's, which CI does not have.
/// </summary>
[TestClass]
public sealed class AtDebugTargetTests
{
    private readonly string _folder = PcDebugTargetTests.RomFolder();

    /// <summary>
    ///  Deletes the folder.
    /// </summary>
    [TestCleanup]
    public void DeleteRoms() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  The launch loads the BIOS of the clock asked for, puts the disks in their drives and lists its hardware.
    /// </summary>
    [TestMethod]
    public void LaunchBuildsTheMachineAsked()
    {
        using (AtDebugTarget target = Launch(new() { ["controllers"] = false }))
        {
            target.ProgramCounter.Should().Be(0xFF_FFF0);
            target.IsInstructionBoundary.Should().BeTrue();
            target.ThreadName.Should().Be("IBM PC AT 80286");
            target.Hardware().Select(row => (row.Id, row.Value)).Should().Equal(
                ("model", "80286 at 6 MHz"),
                ("rom", "BIOS 06/10/85"),
                ("memory", "640 KB of RAM"),
                ("drive0", "empty"),
                ("drive1", "empty"),
                ("hardDisk0", "none"),
                ("hardDisk1", "none"),
                ("printer", "none"),
                ("serial", "COM1, to a ready device"),
                ("video", "Color/Graphics Monitor Adapter"),
                ("sound", "speaker"),
                ("joysticks", "controllers off; first not plugged in, second not plugged in"));

            JsonObject state = target.DisplayState(running: false);
            ((string?)state["machine"]).Should().Be("ibmpc", "the clients send it the PC's keys");
            ((string?)state["model"]).Should().Be("IBM PC AT");
            target.Accelerated.Should().BeFalse();
            target.Machine.Bus.HasDiskShortcut.Should().BeFalse("only a clone has it");
        }

        string diskette = Path.Join(_folder, "dos.img");
        File.WriteAllBytes(diskette, new byte[1200 * 1024]);
        string fixedDisk = Path.Join(_folder, "c.img");
        File.WriteAllBytes(fixedDisk, new byte[306 * 4 * 17 * 512]);
        using AtDebugTarget all = Launch(
            new()
            {
                ["processorMegahertz"] = 8,
                ["ramKilobytes"] = 512,
                ["extendedKilobytes"] = 1024,
                ["displayAdapter"] = "ega",
                ["floppyDrives"] = "1200",
                ["disks"] = new JsonArray(diskette),
                ["hardDisks"] = new JsonArray(fixedDisk),
                ["fastDisk"] = false,
                ["printer"] = "mx80",
                ["sound"] = "off",
                ["controllers"] = false
            });

        all.Hardware().Select(row => (row.Id, row.Value)).Should().Equal(
            ("model", "80286 at 8 MHz"),
            ("rom", "BIOS 11/15/85"),
            ("memory", "512 KB of RAM and 1024 KB above the first megabyte"),
            ("drive0", "dos.img"),
            ("hardDisk0", "c.img"),
            ("hardDisk1", "none"),
            ("printer", "Epson MX-80"),
            ("serial", "COM1, to a ready device"),
            ("video", "Enhanced Graphics Adapter, 256 KB, 5154 enhanced color display"),
            ("sound", "off"),
            ("joysticks", "controllers off; first not plugged in, second not plugged in"));

        all.Hardware().Single(row => row.Id == "hardDisk0").Description.Should().StartWith("Type 1: 306 cylinders, 4 heads");
        all.Regions.Should().Contain(new DebugRegion("Extended memory", 0x10_0000, 0x10_0000, "ram"));
        all.FastDisk.Should().BeFalse();
        all.Machine.ClockHertz.Should().Be(8_000_000);
        all.InstalledDevices.Select(device => device.Info.Name).Should().Equal(
            "Drive A",
            "Fixed disk 0",
            "Fixed disk 1",
            "Epson MX-80",
            "Serial port (COM1)");
    }

    /// <summary>
    ///  The model <c>clone286</c> is a faster AT with cards at 8 MHz, on the SDK's build whatever dumps there are, or on
    ///  another BIOS.
    /// </summary>
    [TestMethod]
    public void LaunchBuildsAClone()
    {
        using (AtDebugTarget target = Launch(new() { ["model"] = "clone286" }))
        {
            target.Machine.ClockHertz.Should().Be(16_000_000);
            target.Machine.IsClone.Should().BeTrue();
            ((IMachine)target.Machine).Id.Should().Be("clone286");
            target.ThreadName.Should().Be("286 clone 80286");
            target.Hardware().Take(2).Select(row => (row.Name, row.Value)).Should().Equal(
                ("286 clone", "80286 at 16 MHz"),
                ("ROM", "BIOS Retrocore's own"));

            ((string?)target.DisplayState(running: false)["model"]).Should().Be("286 clone");
            target.Machine.Bus.HasDiskShortcut.Should().BeTrue();
            target.FastDisk = false;
            target.Machine.Bus.HasDiskShortcut.Should().BeFalse();
        }

        using (AtDebugTarget target = Launch(new() { ["model"] = "clone286", ["fastDisk"] = false }))
        {
            target.Machine.Bus.HasDiskShortcut.Should().BeFalse();
        }

        using (AtDebugTarget target = Launch(new() { ["model"] = "clone286", ["bios"] = "ibm" }))
        {
            target.Hardware()[1].Value.Should().Be("BIOS 11/15/85, for any speed");
        }

        foreach (int megahertz in new[] { 12, 20, 25 })
        {
            using AtDebugTarget target = Launch(new() { ["model"] = "clone286", ["processorMegahertz"] = megahertz });
            target.Machine.ClockHertz.Should().Be(megahertz * 1_000_000);
        }

        byte[] bios = new byte[0x1_0000];
        new Random(286).NextBytes(bios);
        string file = Path.Join(_folder, "clone.bin");
        File.WriteAllBytes(file, bios);
        using (AtDebugTarget target = Launch(new() { ["model"] = "clone286", ["biosImage"] = file }))
        {
            target.Hardware()[1].Value.Should().Be("BIOS clone.bin");
            Enumerable.Range(0, bios.Length).Select(index => target.Peek(0xF_0000 + (uint)index)).Should().Equal(bios);
        }

        File.WriteAllBytes(file, new byte[0x8000]);
        Refused("biosImage", file, "biosImage is a BIOS of 65536 bytes, not 32768.");
        Refused("biosImage", file + "x", "biosImage cannot be read*");
        Refused("bios", "award", "A 286 clone's bios is retrocore or ibm, not \"award\".");
        Action both = () => Launch(new() { ["model"] = "clone286", ["bios"] = "ibm", ["biosImage"] = file });
        both.Should().Throw<ArgumentException>().WithMessage("bios and biosImage both name the BIOS.*");
        Refused("processorMegahertz", 8, "A 286 clone's processorMegahertz is 12, 16, 20 or 25, not 8.");
        Refused("roms", "dumps", "A 286 clone has no dumps*");
        Refused("roms", "mine", "roms must be auto, sdk or dumps.");
        Refused("floppyDrives", "2880", "A floppy drive is 1440, 1200, 720 or 360, not \"2880\".");
        Action ibm = () => Launch(new() { ["model"] = "clone286", ["bios"] = "ibm", ["floppyDrives"] = "1440" });
        ibm.Should().Throw<ArgumentException>().WithMessage("IBM's BIOS of 1985 knows no 3.5-inch drive.*");
        Refused("hardDisks", new JsonArray(null, null, "e.img"), "The 286 clone's adapter takes 2 hard disks, not 3.");

        void Refused(string option, JsonNode value, string message)
        {
            Action launch = () => Launch(new() { ["model"] = "clone286", [option] = value });
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  A clone with Retrocore's BIOS gets a 1.44 MB drive for a 3½-inch diskette, and its hard disks have their images' own
    ///  shapes. With IBM's it has the AT's drives and the types of its table.
    /// </summary>
    [TestMethod]
    public void ACloneTakesSmallDiskettesAndAnyHardDisk()
    {
        JsonArray Disks(params int[] kilobytes) =>
            [.. kilobytes.Select(size =>
            {
                string path = Path.Join(_folder, $"{size}.img");
                File.WriteAllBytes(path, new byte[size * 1024]);
                return (JsonNode)path;
            })];

        Drives(new() { ["disks"] = Disks(1440, 720) }).Should().Equal("1.44 MB", "1.44 MB");
        Drives(new() { ["disks"] = Disks(1200, 1440) }).Should().Equal("1.2 MB", "1.44 MB");
        Drives(new() { ["disks"] = Disks(360) }).Should().Equal("1.2 MB", "40 tracks");
        Drives(new() { ["floppyDrives"] = "720,1440" }).Should().Equal("720 KB", "1.44 MB");
        Drives(new() { ["disks"] = Disks(720), ["bios"] = "ibm" }).Should().Equal("1.2 MB", "40 tracks");

        (string, string)[] shapes =
        [
            ("retrocore", "Type 47: 81 cylinders, 16 heads, 63 sectors a track."),
            ("ibm", "Type 11: 855 cylinders, 5 heads, 17 sectors a track.")
        ];

        foreach ((string bios, string text) in shapes)
        {
            JsonObject options = new() { ["model"] = "clone286", ["bios"] = bios, ["hardDisks"] = Disks(41_000) };
            using AtDebugTarget target = Launch(options);
            target.Hardware().Single(row => row.Id == "hardDisk0").Description.Should().StartWith(text);
        }

        string[] Drives(JsonObject options)
        {
            options["model"] = "clone286";
            using AtDebugTarget target = Launch(options);
            return
            [
                .. target.Machine.Bus.Diskettes.Slots.Select(slot => slot.Info.Description.Split(", ") is [_, var size, _] ? size : "40 tracks")
            ];
        }
    }

    /// <summary>
    ///  Wrong options are refused, and a folder without the ROMs says which it lacks.
    /// </summary>
    [TestMethod]
    public void LaunchRefusesWhatThereIsNot()
    {
        Refused(new() { ["processorMegahertz"] = 10 }, "processorMegahertz is 6 or 8, not 10.");
        Refused(new() { ["ramKilobytes"] = 128 }, "The board's ramKilobytes is 256, 512 or 640, not 128.");
        Refused(new() { ["extendedKilobytes"] = 600 }, "extendedKilobytes is 0 to 14848 in steps of 512, not 600.");
        Refused(
            new() { ["extendedKilobytes"] = 15_360 },
            "extendedKilobytes is 0 to 14848 in steps of 512, not 15360.");

        Refused(new() { ["floppyDrives"] = "720" }, "A floppy drive is 1200 or 360, not \"720\".");
        Refused(new() { ["floppyDrives"] = "360,360,360" }, "There are one or two floppy drives, not 3.");
        Refused(
            new() { ["floppyDrives"] = "1200", ["disks"] = new JsonArray(null, "b.img") },
            "There are 2 disks for 1 floppy drives.");

        Refused(
            new() { ["hardDisks"] = new JsonArray(null, null, "e.img") },
            "The PC AT's adapter takes 2 hard disks, not 3.");

        File.Delete(Path.Join(_folder, "ibm5170a", "62x0821.u47"));
        JsonObject args = new() { ["romDirectory"] = _folder, ["roms"] = "dumps", ["processorMegahertz"] = 8 };
        AtDebugTarget.MissingRoms(args).Should().Contain("62x0821.u47");
        args.Remove("processorMegahertz");
        AtDebugTarget.MissingRoms(args).Should().BeNull();

        void Refused(JsonObject options, string message)
        {
            Action launch = () => Launch(options);
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  At 6 MHz the BIOS of January 1984 is used when the later one isn't there.
    /// </summary>
    [TestMethod]
    public void TheFirstBiosServesToo()
    {
        string set = Path.Join(_folder, "ibm5170");
        File.Move(Path.Join(set, "6480090.u27"), Path.Join(set, "6181028.u27"));
        File.Move(Path.Join(set, "6480091.u47"), Path.Join(set, "6181029.u47"));
        using AtDebugTarget target = Launch([]);
        target.Hardware().Single(row => row.Id == "rom").Value.Should().Be("BIOS 01/10/84");
    }

    /// <summary>
    ///  A program loads in RAM, the program counter moves to it, and stepping it follows a near call, a software
    ///  interrupt and a far call.
    /// </summary>
    [TestMethod]
    public void AProgramStepsThroughItsCalls()
    {
        using AtDebugTarget target = Launch([]);
        target.Boot(0.01);

        // MOV AX,0; MOV SS,AX; MOV SP,1000; CALL 0015; INT 60; CALL 1000:0016; NOP; NOP; NOP; RET; RETF; IRET.
        byte[] program =
        [
            0xB8, 0x00, 0x00, 0x8E, 0xD0, 0xBC, 0x00, 0x10, 0xE8, 0x0A, 0x00, 0xCD, 0x60, 0x9A, 0x16, 0x00, 0x00, 0x10,
            0x90, 0x90, 0x90, 0xC3, 0xCB, 0xCF
        ];

        target.Load(0x1_0000, program);
        target.Load(0x60 * 4, [0x17, 0x00, 0x00, 0x10]);
        target.ProgramCounter = 0x1_0000;
        target.IsInstructionBoundary.Should().BeTrue();
        target.Frame[target.Registers.IndexOf("CS")].Should().Be(0x1000);
        for (int count = 0; count < 3; count++) { Step(target); }
        target.StackPointer.Should().Be(0x1000);
        target.ProgramCounter.Should().Be(0x1_0008);

        target.CallAt(target.ProgramCounter).Should().Be((0x1_0015u, 3));
        Call(target, 0x1_0015, back: 0x1_000B);
        target.CallAt(target.ProgramCounter).Should().Be((0x1_0017u, 2));
        Call(target, 0x1_0017, back: 0x1_000D);
        target.CallAt(target.ProgramCounter).Should().Be((0x1_0016u, 5));
        Call(target, 0x1_0016, back: 0x1_0012);
        target.CallAt(target.ProgramCounter).Should().BeNull();
    }

    /// <summary>
    ///  A fault's handler returns to the instruction that did not run.
    /// </summary>
    [TestMethod]
    public void AFaultReturnsToItsInstruction()
    {
        using AtDebugTarget target = Launch([]);
        target.Boot(0.01);

        // MOV SP,1000; XOR BL,BL; DIV BL; NOP; the handler: IRET.
        target.Load(0x1_0000, [0xBC, 0x00, 0x10, 0x30, 0xDB, 0xF6, 0xF3, 0x90, 0xCF]);
        target.Load(0, [0x08, 0x00, 0x00, 0x10]);
        target.ProgramCounter = 0x1_0000;
        Step(target);
        Step(target);
        Call(target, 0x1_0008, back: 0x1_0005);
    }

    /// <summary>
    ///  An INT whose vector is past the interrupt table's limit faults, and its handler returns to the INT.
    /// </summary>
    [TestMethod]
    public void AnIntThatFaultsReturnsToItself()
    {
        using AtDebugTarget target = Launch([]);
        target.Boot(0.01);

        // MOV SP,1000; CS LIDT [0040]; INT 60; the handler of 8 at 0010: IRET.
        target.Load(0x1_0000, [0xBC, 0x00, 0x10, 0x2E, 0x0F, 0x01, 0x1E, 0x40, 0x00, 0xCD, 0x60]);
        target.Load(0x1_0010, [0xCF]);
        target.Load(0x1_0040, [0x7F, 0x00, 0x00, 0x00, 0x00, 0x00]);
        target.Load(8 * 4, [0x10, 0x00, 0x00, 0x10]);
        target.ProgramCounter = 0x1_0000;
        Step(target);
        Step(target);
        Step(target);
        target.ProgramCounter.Should().Be(0x1_0010);
        (target.CallStack.ReturnTarget()?.Address).Should().Be(0x1_0009);
        target.CallStack.InInterrupt().Should().BeTrue();
        Step(target);
        target.ProgramCounter.Should().Be(0x1_0009);
        target.CallStack.ReturnTarget().Should().BeNull();
    }

    /// <summary>
    ///  A call's return address is found also when it is still on its way to memory: a word at an odd address takes two
    ///  bus cycles, and refresh can hold them up.
    /// </summary>
    /// <param name="stack">The low byte of SP.</param>
    [TestMethod]
    [DataRow((byte)0x00)]
    [DataRow((byte)0x01)]
    public void CallsAreFollowedBeforeTheirWrites(byte stack)
    {
        using AtDebugTarget target = Launch([]);
        target.Boot(0.01);

        // MOV SP,10xx; CALL 0010; JMP to the CALL; the routine: PUSH BP; POP BP; ADD SP,0; RET.
        target.Load(0x1_0000, [0xBC, stack, 0x10, 0xE8, 0x0A, 0x00, 0xEB, 0xFB]);
        target.Load(0x1_0010, [0x55, 0x5D, 0x83, 0xC4, 0x00, 0xC3]);
        target.ProgramCounter = 0x1_0000;
        Step(target);
        uint slot = ((uint)target.Machine.Processor.Registers.SS << 4) + 0x1000 + stack - 2;
        for (int count = 0; count < 500; count++)
        {
            target.Poke(slot, 0);
            target.Poke(slot + 1, 0xFF);
            Step(target);
            target.ProgramCounter.Should().Be(0x1_0010);
            (target.CallStack.ReturnTarget()?.Address).Should().Be(0x1_0006);
            for (int instruction = 0; instruction < 5; instruction++) { Step(target); }
            target.ProgramCounter.Should().Be(0x1_0003);
            target.CallStack.ReturnTarget().Should().BeNull();
        }
    }

    /// <summary>
    ///  A store's value is in memory for the debugger once the store has run, and what the debugger then writes stays.
    /// </summary>
    /// <param name="offset">Where it goes.</param>
    [TestMethod]
    [DataRow((byte)0x80)]
    [DataRow((byte)0x81)]
    public void AStoreIsSeenAtOnce(byte offset)
    {
        using AtDebugTarget target = Launch([]);
        target.Boot(0.01);

        // MOV AX,1234; CS MOV [offset],AX; NOPs.
        target.Load(0x1_0000, [0xB8, 0x34, 0x12, 0x2E, 0xA3, offset, 0x00, 0x90, 0x90, 0x90, 0x90, 0x90]);
        target.ProgramCounter = 0x1_0000;
        Step(target);
        Step(target);
        uint address = 0x1_0000u + offset;
        target.Machine.Processor.TryGetPendingWrite(address + 1, out _).Should().BeTrue();
        target.Peek(address).Should().Be(0x34);
        target.Peek(address + 1).Should().Be(0x12);
        target.Poke(address + 1, 0x56);
        target.Peek(address + 1).Should().Be(0x56);
        for (int count = 0; count < 4; count++) { Step(target); }
        target.Machine.Processor.TryGetPendingWrite(address + 1, out _).Should().BeFalse();
        target.Peek(address).Should().Be(0x34);
        target.Peek(address + 1).Should().Be(0x56);
    }

    /// <summary>
    ///  So is the last element of a repeated string move, whose data goes from memory to memory.
    /// </summary>
    [TestMethod]
    public void ARepeatedMoveIsSeenAtOnce()
    {
        using AtDebugTarget target = Launch([]);
        target.Boot(0.01);

        // MOV AX,1000; MOV DS,AX; MOV ES,AX; MOV SI,100; MOV DI,200; MOV CX,3; CLD; REP MOVSW; NOPs.
        target.Load(
            0x1_0000,
            [
                0xB8, 0x00, 0x10, 0x8E, 0xD8, 0x8E, 0xC0, 0xBE, 0x00, 0x01, 0xBF, 0x00, 0x02, 0xB9, 0x03, 0x00, 0xFC,
                0xF3, 0xA5, 0x90, 0x90, 0x90, 0x90, 0x90
            ]);

        target.Load(0x1_0100, [1, 2, 3, 4, 5, 6]);
        target.ProgramCounter = 0x1_0000;
        for (int count = 0; count < 8; count++) { Step(target); }
        target.ProgramCounter.Should().Be(0x1_0013);
        target.Machine.Processor.TryGetPendingWrite(0x1_0205, out _).Should().BeTrue();
        for (uint index = 0; index < 6; index++) { target.Peek(0x1_0200 + index).Should().Be((byte)(index + 1)); }
        target.Poke(0x1_0205, 0x77);
        for (int count = 0; count < 4; count++) { Step(target); }
        target.Peek(0x1_0204).Should().Be(5);
        target.Peek(0x1_0205).Should().Be(0x77);
    }

    /// <summary>
    ///  The calls in progress end with the keyboard controller's RESET, whatever the processor does when it comes.
    /// </summary>
    /// <param name="first">The first byte of the instruction that waits for it.</param>
    /// <param name="second">The second byte.</param>
    [TestMethod]
    [DataRow((byte)0xF4, (byte)0xF4)]
    [DataRow((byte)0xEB, (byte)0xFE)]
    public void ResetEndsTheCalls(byte first, byte second)
    {
        using AtDebugTarget target = Launch([]);
        target.Boot(0.01);

        // CLI; MOV SP,1000; CALL 0010; the routine: MOV AL,FE; OUT 64,AL; and the wait.
        target.Load(0x1_0000, [0xFA, 0xBC, 0x00, 0x10, 0xE8, 0x09, 0x00]);
        target.Load(0x1_0010, [0xB0, 0xFE, 0xE6, 0x64, first, second]);
        target.ProgramCounter = 0x1_0000;
        for (int count = 0; count < 3; count++) { Step(target); }
        (target.CallStack.ReturnTarget()?.Address).Should().Be(0x1_0007);
        for (int clock = 0; clock < 100_000 && target.ProgramCounter < 0xF_0000; clock++) { target.StepCycle(); }
        while (!target.IsInstructionBoundary) { target.StepCycle(); }
        target.ProgramCounter.Should().BeGreaterThan(0xF_0000);
        target.CallStack.ReturnTarget().Should().BeNull();
    }

    /// <summary>
    ///  At power-on CS's base isn't its selector's, and a move to the BIOS's own place still goes there.
    /// </summary>
    [TestMethod]
    public void TheProgramCounterMovesFromPowerOn()
    {
        using AtDebugTarget target = Launch([]);
        target.ProgramCounter.Should().Be(0xFF_FFF0);
        target.ProgramCounter = 0xF_E05B;
        target.ProgramCounter.Should().Be(0xF_E05B);
        target.Machine.Processor.Registers.CS.Should().Be(0xF000);
    }

    /// <summary>
    ///  An interrupt to an inner level goes to another stack, and the calls on the outer one stay in progress.
    /// </summary>
    [TestMethod]
    public void AnotherStackKeepsTheCalls()
    {
        using AtDebugTarget target = Launch([]);
        I80286CallStack calls = new(target);
        target.Load(0x1_0000, [0xE8, 0x0D, 0x00]);
        target.Load(0x2_00FE, [0x03, 0x00]);
        I80286Context outer = new(new() { CS = 0x1000, SP = 0x100 }, Status: default, 0x1_0000, 0x2_0000, 0, 0);
        I80286Context routine = outer with { Registers = outer.Registers with { IP = 0x10, SP = 0xFE } };
        calls.Complete(outer, routine, I8086Instruction.At(target, 0x1000, 0), faulted: false);
        (calls.ReturnTarget()?.Address).Should().Be(0x1_0003);
        I80286Context inner = routine with
        {
            Registers = routine.Registers with { CS = 0x3000, IP = 0, SP = 0xFF6 },
            CodeBase = 0x3_0000,
            StackBase = 0x4_0000
        };

        calls.Complete(routine, inner, ran: null, faulted: false);
        calls.Complete(inner, routine, ran: null, faulted: false);
        (calls.ReturnTarget()?.Address).Should().Be(0x1_0003);
    }

    /// <summary>
    ///  A program can take the place of one that waits in HLT for the timer, at whatever clock the boot ends.
    /// </summary>
    [TestMethod]
    public void AProgramReplacesAHalt()
    {
        using AtDebugTarget target = Launch([]);
        target.Boot(0.01);

        // STI; HLT; JMP to the HLT, and an interrupt handler that ends with the 8259 told so. The timer's count is 100.
        target.Load(
            0x1_0000,
            [
                0xB0, 0x34, 0xE6, 0x43, 0xB0, 0x64, 0xE6, 0x40, 0xB0, 0x00, 0xE6, 0x40,
                0xB0, 0x11, 0xE6, 0x20, 0xB0, 0x08, 0xE6, 0x21, 0xB0, 0x04, 0xE6, 0x21, 0xB0, 0x01, 0xE6, 0x21,
                0xB0, 0xFE, 0xE6, 0x21, 0xBC, 0x00, 0x10, 0xFB, 0xF4, 0xEB, 0xFD
            ]);

        target.Load(0x1_0080, [0xB0, 0x20, 0xE6, 0x20, 0xCF]);
        target.Load(8 * 4, [0x80, 0x00, 0x00, 0x10]);
        target.ProgramCounter = 0x1_0000;
        int waits = 0;
        for (int count = 0; count < 2000; count++)
        {
            target.RunCycles(251);
            if (target.IsWaiting) { waits++; }
            target.Boot(0.0001 + (count * 0.0000002));
            target.ProgramCounter = 0x1_0000;
        }

        waits.Should().BeGreaterThan(100);
    }

    /// <summary>
    ///  Making room on the stack is no interrupt, though the last one left the same return address there.
    /// </summary>
    [TestMethod]
    public void RoomOnTheStackIsNoInterrupt()
    {
        using AtDebugTarget target = Launch([]);
        target.Boot(0.01);

        // MOV SP,1000; SUB SP,6.
        target.Load(0x1_0000, [0xBC, 0x00, 0x10, 0x83, 0xEC, 0x06, 0x90, 0xEB, 0xFD]);
        target.ProgramCounter = 0x1_0000;
        Step(target);
        uint stack = I80286Context.Of(target.Machine.Processor).StackBase;
        target.Poke(stack + 0xFFA, 0x03);
        target.Poke(stack + 0xFFB, 0x00);
        target.Poke(stack + 0xFFC, 0x00);
        target.Poke(stack + 0xFFD, 0x10);
        Step(target);
        target.StackPointer.Should().Be(0xFFA);
        target.CallStack.ReturnTarget().Should().BeNull();
    }

    /// <summary>
    ///  After a run that follows no instruction, a boundary is the processor's own again.
    /// </summary>
    [TestMethod]
    public void AFreeRunEndsWhereItIs()
    {
        using AtDebugTarget target = Launch([]);
        bool inside = false;
        for (int count = 0; count < 200; count++)
        {
            target.RunCycles(1);
            target.IsInstructionBoundary.Should().Be(target.Machine.Processor.IsInstructionNext);
            inside |= !target.IsInstructionBoundary;
        }

        inside.Should().BeTrue();
    }

    /// <summary>
    ///  In protected mode addresses come from the segments' descriptors, calls are followed on a stack above the first
    ///  megabyte, an exception's error code is under its return address, and the program counter stays in its segment.
    /// </summary>
    [TestMethod]
    public void ProtectedModeUsesDescriptors()
    {
        using AtDebugTarget target = Launch(new() { ["extendedKilobytes"] = 512 });
        target.Boot(0.01);

        // Selectors 08, code at 1_2000, and 10, data at 10_0000. The interrupt table is at 1_4000, and its gate 13 goes to
        // 08:0040.
        byte[] descriptors =
        [
            0, 0, 0, 0, 0, 0, 0, 0,
            0xFF, 0xFF, 0x00, 0x20, 0x01, 0x9B, 0, 0,
            0xFF, 0xFF, 0x00, 0x00, 0x10, 0x93, 0, 0
        ];

        target.Load(0x1_3000, descriptors);
        target.Load(0x1_3100, [0x17, 0x00, 0x00, 0x30, 0x01, 0x00, 0x7F, 0x00, 0x00, 0x40, 0x01, 0x00]);
        target.Load(0x1_4000 + (13 * 8), [0x40, 0x00, 0x08, 0x00, 0x00, 0x86, 0x00, 0x00]);

        // In real mode: CS LGDT [3100]; CS LIDT [3106]; MOV AX,1; LMSW AX; JMP 08:0000.
        target.Load(
            0x1_0000,
            [
                0x2E, 0x0F, 0x01, 0x16, 0x00, 0x31, 0x2E, 0x0F, 0x01, 0x1E, 0x06, 0x31, 0xB8, 0x01, 0x00, 0x0F, 0x01, 0xF0,
                0xEA, 0x00, 0x00, 0x08, 0x00
            ]);

        // At 08:0000: MOV AX,10; MOV SS,AX; MOV SP,1000; CALL 0010; MOV AX,50; MOV DS,AX. At 0010: RET.
        target.Load(
            0x1_2000,
            [0xB8, 0x10, 0x00, 0x8E, 0xD0, 0xBC, 0x00, 0x10, 0xE8, 0x05, 0x00, 0xB8, 0x50, 0x00, 0x8E, 0xD8, 0xC3]);

        target.ProgramCounter = 0x1_0000;
        for (int count = 0; count < 5; count++) { Step(target); }
        target.ProgramCounter.Should().Be(0x1_2000);
        target.Frame[target.Registers.IndexOf("CS")].Should().Be(8);
        for (int count = 0; count < 3; count++) { Step(target); }
        Pointed("SP").Should().Be(0x10_0010);
        Pointed("CS", 8).Should().Be(0x1_2000);
        Pointed("ES", 0x20).Should().BeNull("no segment register holds the selector");
        target.CallAt(0x1_2008).Should().Be((0x1_2010u, 3));
        Call(target, 0x1_2010, back: 0x1_200B);
        Step(target);
        Step(target);
        target.ProgramCounter.Should().Be(0x1_2040, "a selector past the table is a general protection fault");
        target.StackPointer.Should().Be(0x1000 - 8);
        target.Peek(0x10_0FF8).Should().Be(0x50, "the error code");
        (target.CallStack.ReturnTarget()?.Address).Should().Be(0x1_200E);

        target.ProgramCounter = 0x1_2003;
        target.ProgramCounter.Should().Be(0x1_2003);
        Action outside = () => target.ProgramCounter = 0x5_0000;
        outside.Should().Throw<ArgumentException>().WithMessage("$050000 is outside the code segment*");

        int? Pointed(string name, int value = 0x10) =>
            target.PointsTo(target.Registers.Listed.Single(register => register.Name == name), value);
    }

    /// <summary>
    ///  Fixed disks connect and go through <c>retro/media</c>, which says what is in each place.
    /// </summary>
    [TestMethod]
    public void FixedDisksChange()
    {
        using AtDebugTarget target = Launch([]);
        string path = Path.Join(_folder, "d.img");
        File.WriteAllBytes(path, new byte[615 * 4 * 17 * 512]);
        AtFixedDisk drive = target.Machine.Bus.FixedDisks.Drives[1];
        Func<JsonObject, JsonObject> media = target.Requests["retro/media"];
        JsonObject state = media(
            new() { ["action"] = "insert", ["device"] = "hardDisk", ["drive"] = 1, ["path"] = path });

        drive.Type.Should().Be(2);
        ((string?)state["hardDisks"]?[1]?["path"]).Should().Be(path);
        ((bool?)state["hardDisks"]?[0]?["mounted"]).Should().BeFalse();
        (state["disks"]?.AsArray()).Should().HaveCount(2);
        target.DeviceAction(drive, "eject", []);
        drive.Type.Should().Be(0);
        Action none = () => media(new() { ["action"] = "eject", ["device"] = "hardDisk", ["drive"] = 2 });
        none.Should().Throw<ArgumentException>().WithMessage("There is no drive 2.");
    }

    /// <summary>
    ///  The master boot record that Retrocore puts on a new fixed disk starts the partition marked to start from, as the
    ///  SDK's BIOS gives it control with no diskette: the partition's boot sector says that it has no system. One without
    ///  the signature is missing, and two marked make the table invalid.
    /// </summary>
    [TestMethod]
    public void ANewFixedDiskStarts()
    {
        const int Table = 0x1BE;
        NewImageKind kind = NewImage.Kinds.Single(each => each.Id == "msdos-hd");
        byte[] disk = NewImage.Create(kind, ".hda");
        Screen(Start(disk)).Should().Contain("This disk has no system.");

        byte[] missing = [.. disk];
        missing[(17 * 512) + 0x1FE] = 0;
        Screen(Start(missing)).Should().Contain("Missing operating system");

        // The largest of the BIOS's drives has a logical drive too, whose extended partition is in the second entry.
        byte[] large = NewImage.Create(kind, ".hda", kilobytes: 900 * 15 * 17 / 2);
        large[Table + 16 + 4].Should().Be(0x05);
        large[Table + 16] = 0x80;
        Screen(Start(large)).Should().Contain("Invalid partition table");

        AtDebugTarget Start(byte[] image)
        {
            string path = Path.Join(_folder, $"{Guid.NewGuid():N}.hda");
            File.WriteAllBytes(path, image);
            AtDebugTarget target = AtDebugTarget.Launch(
                new()
                {
                    ["roms"] = "sdk",
                    ["hardDisks"] = new JsonArray(path)
                });

            target.Boot(target.ReadySeconds + 10);
            return target;
        }

        static string Screen(AtDebugTarget target)
        {
            using (target)
            {
                char[] text = new char[80 * 25];
                for (int cell = 0; cell < text.Length; cell++)
                {
                    byte code = target.Peek((uint)(0xB8000 + (cell * 2)));
                    text[cell] = code is >= 0x20 and < 0x7F ? (char)code : ' ';
                }

                return new(text);
            }
        }
    }

    /// <summary>
    ///  The keys are the PC's, by the same codes, and the AT's keyboard has System Request too.
    /// </summary>
    [TestMethod]
    public void KeysAreHeld()
    {
        using AtDebugTarget target = Launch([]);
        AtKeyboard keyboard = target.Machine.Bus.Keyboard.Keyboard;
        Request(new() { ["code"] = (int)PcKey.F1, ["pressed"] = true });
        Request(new() { ["code"] = 0x54, ["pressed"] = true });
        Request(new() { ["code"] = 0x7F, ["pressed"] = true });
        keyboard.IsDown(PcKey.F1).Should().BeTrue();
        keyboard.IsDown(AtKeyboardController.SystemRequest).Should().BeTrue();
        keyboard.IsDown((PcKey)0x7F).Should().BeFalse();
        Request(new() { ["releaseAll"] = true });
        keyboard.IsDown(PcKey.F1).Should().BeFalse();

        void Request(JsonObject args) => target.Devices.Requests["ibmpc/key"](args);
    }

    /// <summary>
    ///  A program in the monochrome adapter's memory while its clock is off hangs the AT, and not the debugger.
    /// </summary>
    [TestMethod]
    public void AHungFetchEnds()
    {
        using AtDebugTarget target = Launch(new() { ["displayAdapter"] = "mda" });
        target.ProgramCounter = 0xB_0000;
        ulong start = target.CycleCount;
        for (int step = 0; step < 100; step++) { target.StepCycle(); }
        target.CycleCount.Should().BeInRange(start + 100, start + 20_000);
        target.IsInstructionBoundary.Should().BeFalse();
    }

    /// <summary>
    ///  Before a program loads, IBM's BIOSes and Retrocore's own get past their tests, but for the memory's, to a screen and interrupts that
    ///  work.
    /// </summary>
    /// <param name="megahertz">The processor's clock, of an AT or from 12 MHz a clone.</param>
    /// <param name="adapter">The display adapter.</param>
    /// <param name="extended">The memory above the first megabyte.</param>
    [TestMethod]
    [DataRow(6, "cga", 0)]
    [DataRow(6, "ega", 0)]
    [DataRow(6, "cga", AtOptions.MostExtendedKilobytes)]
    [DataRow(6, "ega", AtOptions.MostExtendedKilobytes)]
    [DataRow(6, "mda", AtOptions.MostExtendedKilobytes)]
    [DataRow(6, "vga", AtOptions.MostExtendedKilobytes)]
    [DataRow(8, "cga", AtOptions.MostExtendedKilobytes)]
    [DataRow(8, "ega", AtOptions.MostExtendedKilobytes)]
    [DataRow(8, "mda", AtOptions.MostExtendedKilobytes)]
    [DataRow(8, "vga", AtOptions.MostExtendedKilobytes)]
    [DataRow(12, "cga", AtOptions.MostExtendedKilobytes)]
    [DataRow(12, "ega", AtOptions.MostExtendedKilobytes)]
    [DataRow(12, "mda", AtOptions.MostExtendedKilobytes)]
    [DataRow(12, "vga", AtOptions.MostExtendedKilobytes)]
    public void TheBiosIsReadyForAProgram(int megahertz, string adapter, int extended)
    {
        // The dumps, or without them the SDK's build.
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_IBMPC_ROMS");
        using AtDebugTarget target = AtDebugTarget.Launch(
            new()
            {
                ["romDirectory"] = folder,
                ["model"] = megahertz < 12 ? "5170" : "clone286",
                ["processorMegahertz"] = megahertz,
                ["displayAdapter"] = adapter,
                ["extendedKilobytes"] = extended
            });

        target.Boot(target.ReadySeconds);
        target.IsWaiting.Should().BeFalse();
        target.Peek(0x449).Should().Be((byte)(adapter == "mda" ? 7 : 3));
        int ticks = Ticks();
        target.RunCycles(target.Machine.ClockHertz / 2);

        // The BIOS starts its count at the time of day, so the low word can wrap meanwhile, as it does each hour.
        ((ushort)(Ticks() - ticks)).Should().BeInRange(8, 10, "the timer's interrupt works");
        (target.Peek(0x410) & 1).Should().Be(1, "the BIOS found its drives");

        // A program goes in place of the BIOS wherever that is.
        for (int more = 0; more < 200; more++)
        {
            target.Boot(0.0001);
            target.Load(0x1_0000, [0x90, 0xEB, 0xFD]);
            target.ProgramCounter = 0x1_0000;
            Step(target);
            target.ProgramCounter.Should().Be(0x1_0001);
        }

        int Ticks() => target.Peek(0x46C) | (target.Peek(0x46D) << 8);
    }

    private static void Call(AtDebugTarget target, uint routine, uint back)
    {
        int stack = target.StackPointer;
        Step(target);
        target.ProgramCounter.Should().Be(routine);
        (target.CallStack.ReturnTarget()?.Address).Should().Be(back);
        Step(target);
        target.ProgramCounter.Should().Be(back);
        target.StackPointer.Should().Be(stack);
        target.CallStack.ReturnTarget().Should().BeNull();
    }

    private static void Step(AtDebugTarget target)
    {
        do { target.StepCycle(); }
        while (!target.IsInstructionBoundary);
    }

    private AtDebugTarget Launch(JsonObject options)
    {
        options["romDirectory"] = _folder;
        return AtDebugTarget.Launch(options);
    }
}
