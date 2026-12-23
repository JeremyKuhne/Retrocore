// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Imsai;
using Retrocore.Media.Floppy;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The IMSAI 8080 under the debugger: its launch options, and the front panel's RUN, which the target presses for the
///  user at power-on and after RESET.
/// </summary>
[TestClass]
public sealed class ImsaiDebugTargetTests
{
    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-imsai-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A launch's options reach the machine, and its defaults are 64 KB, 9600 baud and the switches down.
    /// </summary>
    [TestMethod]
    public void LaunchTakesItsOptions()
    {
        ImsaiConfiguration defaults = ImsaiDebugTarget.Launch([]).Machine.Configuration;
        (defaults.RamKilobytes, defaults.BaudRate, defaults.Switches, defaults.UpperCase).Should().Be((64, 9600, 0, false));

        using ImsaiDebugTarget target = ImsaiDebugTarget.Launch(new JsonObject
        {
            ["ramKilobytes"] = 4,
            ["baudRate"] = 75,
            ["switches"] = 0x5A00,
            ["upperCase"] = true
        });

        ImsaiConfiguration set = target.Machine.Configuration;
        (set.RamKilobytes, set.BaudRate, set.Switches, set.UpperCase).Should().Be((4, 75, 0x5A00, true));
        target.Hardware().Select(row => row.Id).Should()
            .Equal("model", "memory", "serial", "mio", "printer", "interrupts", "disk", "video", "terminal", "panel");

        (defaults.Mio, defaults.CassetteBitRate, defaults.LinePrinter).Should().Be((ImsaiMioPlacement.None, 1500, false));
        (defaults.MemoryProtection, defaults.PriorityInterrupts).Should().Be((false, false));
        defaults.InterruptLevels.Should().Be(new ImsaiInterruptLevels(7, 6, 5, 4));
        defaults.ClockIntervals.Should().Equal(10, 100, 1000);

        using ImsaiDebugTarget boards = ImsaiDebugTarget.Launch(new JsonObject
        {
            ["mio"] = "second",
            ["cassetteBitRate"] = 2400,
            ["linePrinter"] = true,
            ["memoryProtection"] = true,
            ["priorityInterrupts"] = true,
            ["interruptLevels"] = new JsonObject { ["interval"] = 1 },
            ["clockIntervals"] = new JsonArray(0.1, 0.2, 1000)
        });

        set = boards.Machine.Configuration;
        (set.Mio, set.CassetteBitRate, set.LinePrinter).Should().Be((ImsaiMioPlacement.Second, 2400, true));
        (set.MemoryProtection, set.PriorityInterrupts).Should().Be((true, true));
        set.InterruptLevels.Should().Be(new ImsaiInterruptLevels(7, 1, 5, 4));
        set.ClockIntervals.Should().Equal(1, 2, 10000);
        boards.InstalledDevices.Select(device => device.Id).Should().Equal("cassette", "printer");

        Action noBoard = () => ImsaiDebugTarget.Launch(new JsonObject { ["cassette"] = "program.tap" });
        noBoard.Should().Throw<ArgumentException>().WithMessage("A cassette needs the MIO (mio).");
        JsonArray intervals = [1, 1.04, 10];
        Action between = () => ImsaiDebugTarget.Launch(new JsonObject { ["clockIntervals"] = intervals });
        between.Should().Throw<ArgumentException>().WithMessage("The PIC-8's clock has three intervals*");
        Action noLevels = () => ImsaiDebugTarget.Launch(new JsonObject { ["interruptLevels"] = 6 });
        noLevels.Should().Throw<ArgumentException>().WithMessage("interruptLevels must be an object.");
        Action tooMuch = () => ImsaiDebugTarget.Launch(new JsonObject { ["ramKilobytes"] = 65 });
        tooMuch.Should().Throw<ArgumentException>().WithMessage("RAM must be 1 to 64 KB.");
    }

    /// <summary>
    ///  A launch's software is in RAM and runs, with capital letters and its source, and needs its room and an empty drive 0.
    /// </summary>
    /// <param name="name">The software's name.</param>
    /// <param name="line">What is typed.</param>
    /// <param name="shown">What its terminal then shows.</param>
    /// <param name="symbol">A name in its source.</param>
    [TestMethod]
    [DataRow("scs1", "DUMP 0 1", "C3 40", "COMM")]
    [DataRow("basic4k", "print 6*7", " 42", "EXPR")]
    [DataRow("basic8k", "print 6*7", " 42", "EXPR")]
    [DataRow("basic9k", "print 6*7", " 42", "FIX")]
    public void LaunchStartsTheSoftware(string name, string line, string shown, string symbol)
    {
        using ImsaiDebugTarget target = ImsaiDebugTarget.Launch(new JsonObject { ["software"] = name });
        ImsaiMachine machine = target.Machine;
        machine.Configuration.UpperCase.Should().BeTrue();
        machine.Run(ImsaiTiming.ClockHertz);
        if (name != "scs1") { ImsaiSoftwareTests.Type(machine, "new"); }
        ImsaiSoftwareTests.Type(machine, line);
        CpmPrompt.Lines(machine.Terminal).Should().Contain(row => row.Contains(shown));

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        debug.Modules.Should().ContainSingle();
        debug.Resolve(symbol, target).Should().BePositive();

        Refuses(new JsonObject { ["software"] = name, ["ramKilobytes"] = 3 }).Should().Contain("3 KB");
        string disk = Path.Join(_folder, "disk.dsk");
        File.WriteAllBytes(disk, new byte[77 * 26 * 128]);
        Refuses(new JsonObject { ["software"] = name, ["disks"] = new JsonArray(disk) }).Should().Contain("drive 0");
        Refuses(new JsonObject { ["software"] = "basic" }).Should().Contain("basic9k");
    }

    /// <summary>
    ///  The machine powers up and resets stopped, so the target presses RUN: a program runs after the launch, and
    ///  again after a reset.
    /// </summary>
    [TestMethod]
    public void TheTargetPressesRunAtPowerOnAndAfterReset()
    {
        using ImsaiDebugTarget target = ImsaiDebugTarget.Launch([]);

        // INR A / JMP 0.
        target.Load(0, [0x3C, 0xC3, 0x00, 0x00]);
        target.RunCycles(1_500);
        target.Machine.Processor.Registers.A.Should().BeGreaterThan(50);

        target.Reset();
        target.Machine.FrontPanel.Running.Should().BeTrue();
        target.ProgramCounter.Should().Be(0);
        byte before = target.Machine.Processor.Registers.A;
        target.RunCycles(150);
        target.Machine.Processor.Registers.A.Should().NotBe(before);
    }

    /// <summary>
    ///  A program loads only into the RAM there is.
    /// </summary>
    [TestMethod]
    public void AProgramMustFitInTheRam()
    {
        using ImsaiDebugTarget target = ImsaiDebugTarget.Launch(new JsonObject { ["ramKilobytes"] = 4 });
        target.Load(0x0FFF, [0x76]);
        target.Peek(0x0FFF).Should().Be(0x76);
        Action past = () => target.Load(0x0FFF, [0x00, 0x00]);
        past.Should().Throw<ArgumentException>().WithMessage("Program must fit in RAM; $1000 is not RAM.");
        target.Peek(0x0FFF).Should().Be(0x76, "nothing loads when part of it does not fit");
    }

    /// <summary>
    ///  A launch with a disk starts at the FIF's loader, with the SDK's firmware, and so does a reset. The disk's first
    ///  sector then runs.
    /// </summary>
    [TestMethod]
    public void ALaunchWithADiskBootsIt()
    {
        string path = Path.Join(_folder, "boot.dsk");
        File.WriteAllBytes(path, BootImage());
        using ImsaiDebugTarget target = Launch(path);
        target.Drives.Should().HaveCount(4);
        target.Drives[0].Media?.Format.Should().Be("3740");
        for (int pass = 0; pass < 2; pass++)
        {
            target.Peek(1).Should().Be(0x87);
            target.Peek(0x4000).Should().Be(0);
            target.RunCycles(2_000_000);
            target.Peek(0x4000).Should().Be(0xA5);
            target.Machine.Bus.Write(0x4000, 0);
            target.Reset();
        }

        target.Requests["retro/media"](new JsonObject { ["action"] = "eject", ["device"] = "disk0" });
        target.Drives[0].Disk.Should().BeNull();
    }

    /// <summary>
    ///  A program launched with a disk in drive 0 runs in place of the loader, and a reset stops at 0 and then boots the
    ///  disk, though the program wrote over the loader.
    /// </summary>
    [TestMethod]
    public void AProgramRunsWithADiskInDrive0()
    {
        string path = Path.Join(_folder, "boot.dsk");
        File.WriteAllBytes(path, BootImage());
        string program = Path.Join(_folder, "loop.bin");

        // MVI A,$76 (a HLT) / STA $0087 / JMP to itself.
        File.WriteAllBytes(program, [0x3E, 0x76, 0x32, 0x87, 0x00, 0xC3, 0x05, 0x01]);
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = "imsai",
            ["program"] = program,
            ["disks"] = new JsonArray(path),
            ["speed"] = "max",
            ["stopOnEntry"] = true
        });

        client.Request("setInstructionBreakpoints", new JsonObject
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0105" })
        });

        client.Request("setExceptionBreakpoints", new JsonObject { ["filters"] = new JsonArray("machineReset") });
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        Address(client).Should().Be("0x0100");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
        client.Request("readMemory", new JsonObject { ["memoryReference"] = "0x0087", ["count"] = 1 })
            .String("data").Should().Be(Convert.ToBase64String([0x76]));

        client.Request("retro/reset", []);
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("description").Should().Be("The machine reset.");
        Address(client).Should().Be("0x0000");
        client.Request("readMemory", new JsonObject { ["memoryReference"] = "0x0000", ["count"] = 3 })
            .String("data").Should().Be(Convert.ToBase64String([0xC3, 0x87, 0x00]));

        // The boot sector's second instruction.
        client.Request("setInstructionBreakpoints", new JsonObject
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0002" })
        });

        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
        Address(client).Should().Be("0x0002");
    }

    /// <summary>
    ///  A host that looks at a disk in the middle of a write sees that it changed, and the write goes on.
    /// </summary>
    [TestMethod]
    public void ADiskInMidWriteHasChanged()
    {
        string path = Path.Join(_folder, "work.dsk");
        File.WriteAllBytes(path, BootImage());
        using ImsaiDebugTarget target = Launch(null, path);
        ImsaiFloppyDrive drive = target.Drives[1];
        target.Load(0x9000, [.. Enumerable.Repeat((byte)0x5C, 128)]);
        target.Load(0x2000, [0x12, 0, 0, 1, 1, 0x00, 0x90]);

        // OUT $FD with 2, then a loop.
        target.Load(0x0100, [0x3E, 0x02, 0xD3, 0xFD, 0xC3, 0x04, 0x01]);
        target.ProgramCounter = 0x0100;
        for (int run = 0; run < 40_000 && drive.Activity != DeviceActivity.Writing; run++)
        {
            target.RunCycles(100);
        }

        target.RunCycles(4_000);
        drive.Activity.Should().Be(DeviceActivity.Writing);
        (drive.Media?.Changed).Should().Be(expected: true);
        (drive.Medium?.IsDirty).Should().Be(expected: true);
        target.RunCycles(100_000);
        target.Peek(0x2001).Should().Be(1);
        FloppySector sector = drive.Disk.Should().NotBeNull().And.Subject.As<FloppyDisk>().Track(1, side: 0)[0];
        sector.Data.ToArray().Should().Equal(Enumerable.Repeat((byte)0x5C, 128));
        sector.CrcError.Should().BeFalse();
    }

    /// <summary>
    ///  A disk that the machine changed saves back to its file, and to a new one with another format's extension.
    /// </summary>
    [TestMethod]
    public void AChangedDiskSaves()
    {
        string path = Path.Join(_folder, "work.dsk");
        File.WriteAllBytes(path, BootImage());
        using ImsaiDebugTarget target = Launch(null, path);
        ImsaiFloppyDrive drive = target.Drives[1];
        byte[] data = [.. Enumerable.Repeat((byte)0x5C, 128)];
        target.Load(0x9000, data);
        RunString(target, [0x12, 0, 0, 1, 1, 0x00, 0x90]);
        (drive.Media?.Changed).Should().Be(expected: true);
        MediaActions.Device(drive, "save", [])?.String("outcome").Should().Be("saved");
        byte[] saved = File.ReadAllBytes(path);
        saved.Length.Should().Be(Ibm3740Format.Length);
        saved.AsSpan(26 * 128, 128).IndexOfAnyExcept((byte)0x5C).Should().Be(-1);
        (drive.Media?.Changed).Should().Be(expected: false);

        string copy = Path.Join(_folder, "copy.imd");
        MediaActions.Device(drive, "save", new JsonObject { ["path"] = copy })?.String("outcome").Should().Be("saved");
        ImdFormat.Read(File.ReadAllBytes(copy)).Track(1, side: 0)[0].Data[0].Should().Be(0x5C);
        string raw = Path.Join(_folder, "copy.dsk");
        MediaActions.Device(drive, "save", new JsonObject { ["path"] = raw })?.String("outcome").Should().Be("saved");
        File.ReadAllBytes(raw).Should().Equal(saved);
    }

    /// <summary>
    ///  A step is a whole instruction, also when the FIF takes the bus after it or in it.
    /// </summary>
    [TestMethod]
    public void AStepWaitsForTheFloppysTransfers()
    {
        string path = Path.Join(_folder, "work.dsk");
        File.WriteAllBytes(path, BootImage());
        using ImsaiDebugTarget target = Launch(null, path);
        target.RunCycles(200_000);
        target.Load(0x2000, [0x22, 0, 0, 0, 1, 0x00, 0x90]);

        // MVI A,2 / OUT $FD, then INR B / JMP back to it.
        target.Load(0x0100, [0x3E, 0x02, 0xD3, 0xFD, 0x04, 0xC3, 0x04, 0x01]);
        target.ProgramCounter = 0x0100;
        Step(target).Should().Be(7);
        Step(target);
        int held = 0;
        for (int step = 0; step < 200_000 && target.Peek(0x2001) == 0; step++)
        {
            target.ProgramCounter.Should().Be(step % 2 == 0 ? 0x0104u : 0x0105u);
            if (Step(target) > (step % 2 == 0 ? 5UL : 10UL)) { held++; }
        }

        target.Peek(0x2001).Should().Be(1);
        held.Should().BeGreaterThan(100, "128 bytes and the string go through the bus");
    }

    /// <summary>
    ///  The debugger steps and runs through a hold of any length: an <c>OUT $FD</c> sent while the FIF moves a sector
    ///  holds the CPU until the command's end.
    /// </summary>
    [TestMethod]
    public void TheDebuggerWaitsOutAHold()
    {
        string path = Path.Join(_folder, "work.dsk");
        File.WriteAllBytes(path, BootImage());
        string program = Path.Join(_folder, "hold.bin");

        // MVI A,2 / OUT $FD, which reads the sector, MVI A,$20 / OUT $FD, NOP, and a JMP to itself.
        byte[] code = [0x3E, 0x02, 0xD3, 0xFD, 0x3E, 0x20, 0xD3, 0xFD, 0x00, 0xC3, 0x09, 0x01];
        File.WriteAllBytes(program, code);
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = "imsai",
            ["program"] = program,
            ["disks"] = new JsonArray(null, path),
            ["speed"] = "max",
            ["stopOnEntry"] = true
        });

        client.Request("writeMemory", new JsonObject
        {
            ["memoryReference"] = "0x2000",
            ["data"] = Convert.ToBase64String([0x22, 0, 0, 30, 1, 0x00, 0x90])
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        foreach (string expected in (string[])["0x0102", "0x0104", "0x0106", "0x0108", "0x0109", "0x0109"])
        {
            client.Request("stepIn", new JsonObject { ["threadId"] = 1, ["granularity"] = "instruction" });
            client.Event("stopped").String("reason").Should().Be("step");
            Address(client).Should().Be(expected);
        }

        // The CPU samples HOLD in the NOP's fetch and stops after it, so the hold is part of the JMP's step.
        client.Request("readMemory", new JsonObject { ["memoryReference"] = "0x2001", ["count"] = 1 })
            .String("data").Should().Be(Convert.ToBase64String([1]));

        client.Request("setInstructionBreakpoints", new JsonObject
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0109" })
        });

        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
        Address(client).Should().Be("0x0109");
    }

    private static string? Address(DapTestClient client) =>
        client.Request("stackTrace", new JsonObject { ["threadId"] = 1 })["stackFrames"]?[0] is JsonObject frame
            ? frame.String("instructionPointerReference")
            : null;

    /// <summary>
    ///  A launch refuses more disks than the FIF has drives, disks without the FIF, a file that is not a disk, and
    ///  firmware that is not 2 KB.
    /// </summary>
    [TestMethod]
    public void ALaunchChecksItsDisks()
    {
        string path = Path.Join(_folder, "work.dsk");
        File.WriteAllBytes(path, BootImage());
        Action many = () => Launch(path, path, path, path, path);
        many.Should().Throw<ArgumentException>().WithMessage("*4 drives*");
        JsonObject without = new() { ["disks"] = new JsonArray(path), ["diskController"] = false };
        Refuses(without).Should().Contain("diskController");
        string small = Path.Join(_folder, "small.dsk");
        File.WriteAllBytes(small, new byte[1000]);
        Action load = () => Launch(small);
        load.Should().Throw<InvalidDataException>();
        Refuses(new JsonObject { ["floppyFirmware"] = small }).Should().Contain("2048 bytes");
        using ImsaiDebugTarget empty = ImsaiDebugTarget.Launch(new JsonObject { ["diskController"] = true });
        empty.Drives.Should().HaveCount(4);
        empty.Peek(0).Should().Be(0, "without a disk the firmware leaves the memory alone");
    }

    /// <summary>
    ///  A disk that goes in drive 0 as the saved machine is restored boots as the launch's own does, and one that was
    ///  there when the machine started is not booted again.
    /// </summary>
    [TestMethod]
    public void ASavedMachinesDiskBoots()
    {
        string path = Path.Join(_folder, "saved.dsk");
        File.WriteAllBytes(path, BootImage());
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new JsonObject
        {
            ["machine"] = "imsai",
            ["diskController"] = true,
            ["stopOnEntry"] = true,
            ["speed"] = "max",
            ["machineState"] = new JsonObject
            {
                ["media"] = new JsonObject { ["disk0"] = new JsonObject { ["path"] = path } }
            }
        });

        client.Request("setInstructionBreakpoints", new JsonObject
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x0005" })
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
        client.Request("readMemory", new JsonObject { ["memoryReference"] = "0x4000", ["count"] = 1 })
            .String("data").Should().Be(Convert.ToBase64String([0xA5]));

        using ImsaiDebugTarget booted = Launch(path);
        booted.RunCycles(1_000);
        ulong ran = booted.CycleCount;
        booted.BootInserted();
        booted.CycleCount.Should().Be(ran);
    }

    /// <summary>
    ///  Software runs beside a disk that a saved machine or the journal puts in drive 0, which boots only at a RESET.
    /// </summary>
    [TestMethod]
    public void ASavedMachinesDiskLeavesTheSoftware()
    {
        string disk = Path.Join(_folder, "saved.dsk");
        File.WriteAllBytes(disk, BootImage());
        using ImsaiDebugTarget target = ImsaiDebugTarget.Launch(new JsonObject
        {
            ["software"] = "basic8k",
            ["diskController"] = true
        });

        ImsaiFloppyController floppy = target.Machine.Bus.Floppy.Should().BeOfType<ImsaiFloppyController>().Subject;
        FloppyMedia.Insert(floppy.Interface.Drives[0], disk);
        target.BootInserted();
        target.Machine.Run(ImsaiTiming.ClockHertz);
        ImsaiSoftwareTests.Type(target.Machine, "new");
        ImsaiSoftwareTests.Type(target.Machine, "print 6*7");
        CpmPrompt.Lines(target.Machine.Terminal).Should().Contain(row => row.Contains(" 42"));

        target.Reset();
        target.Machine.Run(ImsaiTiming.ClockHertz);
        target.Machine.Bus.Peek(0x4000).Should().Be(0xA5);
    }

    /// <summary>
    ///  A program launched beside a saved machine's disk runs as it was loaded: the disk does not boot, and the FIF puts
    ///  no loader over it.
    /// </summary>
    /// <param name="project">Whether a bare project's target is launched, and not a program file.</param>
    [TestMethod]
    [DataRow(data: false, DisplayName = "program")]
    [DataRow(data: true, DisplayName = "bare project")]
    public void ASavedMachinesDiskLeavesTheProgram(bool project)
    {
        string disk = Path.Join(_folder, "saved.dsk");
        File.WriteAllBytes(disk, BootImage());

        // LXI H,0; DCX H; MOV A,H; ORA L; JNZ the DCX; INR A; and a JMP to itself: a delay in which the FIF could write, then a stop.
        // A program file is at 0, where the loader would go, and the project's is at $0100.
        byte page = (byte)(project ? 1 : 0);
        byte[] image = new byte[0x100];
        ((byte[])[0x21, 0, 0, 0x2B, 0x7C, 0xB5, 0xC2, 3, page, 0x3C, 0xC3, 0x0A, page]).CopyTo(image, 0);
        JsonObject args = new()
        {
            ["machine"] = "imsai",
            ["diskController"] = true,
            ["stopOnEntry"] = true,
            ["speed"] = "max",
            ["machineState"] = new JsonObject
            {
                ["media"] = new JsonObject { ["disk0"] = new JsonObject { ["path"] = disk } }
            }
        };

        if (project)
        {
            args.Remove("machine");
            args["project"] = _folder;
            args["target"] = "imsai";
            File.WriteAllText(Path.Join(_folder, "retrocore.json"), """
                { "sdk": "1", "name": "delay", "cpu": "8080", "sources": ["main.asm"],
                  "targets": { "imsai": { "machine": "imsai", "environment": "bare" } } }
                """);

            string bytes = string.Join(',', image.Select(value => $"${value:X2}"));
            File.WriteAllText(Path.Join(_folder, "main.asm"), $".byte {bytes}\n");
        }
        else
        {
            string program = Path.Join(_folder, "program.bin");
            File.WriteAllBytes(program, image);
            args["program"] = program;
            args["loadAddress"] = 0;
        }

        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", args);
        client.Request("setInstructionBreakpoints", new JsonObject
        {
            ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"0x{page:X2}0A" })
        });

        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        Address(client).Should().Be($"0x{page:X2}00");
        client.Request("continue", new JsonObject { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
        client.Request("readMemory", new JsonObject { ["memoryReference"] = "0x0000", ["count"] = 0x100 })
            .String("data").Should().Be(Convert.ToBase64String(project ? new byte[0x100] : image));
    }

    private static ImsaiDebugTarget Launch(params string?[] disks)
    {
        JsonObject args = new() { ["disks"] = new JsonArray([.. disks.Select(disk => (JsonNode?)disk)]) };
        return ImsaiDebugTarget.Launch(args);
    }

    private static string Refuses(JsonObject args)
    {
        Action launch = () => ImsaiDebugTarget.Launch(args);
        return launch.Should().Throw<ArgumentException>().Which.Message;
    }

    private static ulong Step(ImsaiDebugTarget target)
    {
        ulong start = target.CycleCount;
        do { target.StepCycle(); } while (!target.IsInstructionBoundary);
        return target.CycleCount - start;
    }

    // Has a program send the pointer to a command string at $2000, and waits for its status.
    private static void RunString(ImsaiDebugTarget target, byte[] command)
    {
        target.RunCycles(200_000);
        target.Load(0x2000, command);
        target.Load(0x0100, [0x3E, 0x02, 0xD3, 0xFD, 0xC3, 0x04, 0x01]);
        target.ProgramCounter = 0x0100;
        target.RunCycles(3_000_000);
        target.Peek(0x2001).Should().Be(1);
    }

    // A disk whose first sector is MVI A,$A5; STA $4000; HLT.
    private static byte[] BootImage()
    {
        byte[] image = new byte[Ibm3740Format.Length];
        ((byte[])[0x3E, 0xA5, 0x32, 0x00, 0x40, 0x76]).CopyTo(image, 0);
        return image;
    }
}
