// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using System.Buffers.Binary;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh 128K and 512K under the debugger: the launch from a folder of ROMs, stopping at the 68000's reset
///  entry, breakpoints and the call stack in the ROM, programs in RAM, the disks, the clock and its parameter RAM. A
///  synthetic ROM stands in for Apple's in most tests; Apple's runs from MAME's sets (see <see cref="MacRoms"/>).
/// </summary>
[TestClass]
public sealed class MacDebugTargetTests
{
    private const uint Entry = 0x40_0008;
    private const uint Call = 0x40_0080;
    private const uint Routine = 0x40_0100;

    // Turns the overlay off, by VIA port A's bit 4, and calls a routine.
    private const string Rom = """
                .cpu M68000
                .org 0
                .dbyt $0000, $8000          ; the stack
                .dbyt $0040, $0008          ; the entry, in the ROM's own addresses
                MOVE.B #$00,[$EFFFFE].L
                MOVE.B #$7F,[$EFE7FE].L
                JMP [$400080].L
                .org $80
                JSR [$400100].L
        Done:   BRA Done
                .org $100
                MOVEQ #1,D0
                RTS
        """;

    /// <summary>
    ///  Each model's launch stops at the ROM's reset entry with its own memory, one floppy drive and the speaker on,
    ///  and lists its hardware and devices; the sound request turns the sound off.
    /// </summary>
    /// <param name="id">The machine.</param>
    /// <param name="name">Its name.</param>
    /// <param name="kilobytes">Its RAM.</param>
    [TestMethod]
    [DataRow("mac128k", "Macintosh 128K", 128)]
    [DataRow("mac512k", "Macintosh 512K", 512)]
    public void LaunchStopsAtTheResetEntry(string id, string name, int kilobytes)
    {
        string folder = RomFolder();
        try
        {
            MacDebugTarget target = MacDebugTarget.Launch(new() { ["machine"] = id, ["romDirectory"] = folder });
            target.IsInstructionBoundary.Should().BeTrue();
            target.ProgramCounter.Should().Be(Entry);
            target.Frame.StackPointer.Should().Be(0x8000);
            target.Peek(Entry).Should().Be(0x13, "MOVE.B's opcode, from the ROM");
            target.Peek(0x05).Should().Be(0x40, "the overlay has the ROM at 0 until the program turns it off");
            target.CallStack.Depth().Should().Be(0);
            target.ContractModel.Should().Be(name);
            target.Machine.Bus.Ram.Length.Should().Be(kilobytes * 1024);
            string[] rows = ["model", "rom", "memory", "chips", "sound", "disk", "serial", "parameterMemory"];
            target.Hardware().Select(row => row.Id).Should().Equal(rows);
            target.Devices.Installed.Should().HaveCount(3, "the internal drive and the two ports");
            target.MachineState().String("machine").Should().Be(id);
            ((string?)target.DisplayState(running: false)["sound"]).Should().Be("speaker");
            target.Requests["retro/sound"](new() { ["mode"] = "off" }).String("mode").Should().Be("off");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  MAME's two sets unzipped side by side give each model its own ROM, and a chip of the wrong size is refused.
    /// </summary>
    [TestMethod]
    public void EachModelTakesItsSetsRom()
    {
        string folder = RomFolder();
        try
        {
            foreach ((string id, char revision) in new[] { ("mac128k", 'a'), ("mac512k", 'b') })
            {
                Directory.CreateDirectory(Path.Join(folder, id));
                foreach (string chip in new[] { $"342-0220-{revision}.u6d", $"342-0221-{revision}.u8d" })
                {
                    File.Move(Path.Join(folder, chip), Path.Join(folder, id, chip));
                }
            }

            string high = Path.Join(folder, "mac512k", "342-0220-b.u6d");
            byte[] bytes = File.ReadAllBytes(high);
            bytes[0x1000] = 0x5A;
            File.WriteAllBytes(high, bytes);
            Launch("mac128k").Peek(0x40_2000).Should().Be(0);
            Launch("mac512k").Peek(0x40_2000).Should().Be(0x5A);

            File.WriteAllBytes(high, new byte[16]);
            Action launch = () => Launch("mac512k");
            launch.Should().Throw<ArgumentException>().WithMessage("*342-0220-b.u6d has 16 bytes, not 32768*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        MacDebugTarget Launch(string id) =>
            MacDebugTarget.Launch(new() { ["machine"] = id, ["romDirectory"] = folder });
    }

    /// <summary>
    ///  A launch without the dumps, or that asks for the SDK's ROMs, says what it needs.
    /// </summary>
    /// <param name="roms">The launch's <c>roms</c>.</param>
    [TestMethod]
    [DataRow("dumps")]
    [DataRow("sdk")]
    public void LaunchNeedsTheDumps(string roms)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-mac-").FullName;
        try
        {
            JsonObject args = new() { ["machine"] = "mac128k", ["roms"] = roms, ["romDirectory"] = folder };
            Action launch = () => MacDebugTarget.Launch(args);
            launch.Should().Throw<ArgumentException>().WithMessage("*mac128k*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>retrocore test</c> asks after each model's own chips: they are missing where the folder lacks them, and not
    ///  where it has them; a chip of the wrong size is a fault.
    /// </summary>
    [TestMethod]
    public void MissingRomsAreTheModels()
    {
        string folder = RomFolder();
        try
        {
            JsonObject args = new() { ["romDirectory"] = folder };
            MacDebugTarget.MissingRoms("mac128k", args).Should().BeNull();
            MacDebugTarget.MissingRoms("mac512k", args).Should().BeNull();
            File.Delete(Path.Join(folder, "342-0221-b.u8d"));
            MacDebugTarget.MissingRoms("mac128k", args).Should().BeNull();
            MacDebugTarget.MissingRoms("mac512k", args).Should().Contain("342-0221-b.u8d is missing").And.NotEndWith(".");
            args["roms"] = "sdk";
            MacDebugTarget.MissingRoms("mac128k", args).Should().StartWith("The Macintosh 128K needs its ROM");

            args["roms"] = "auto";
            File.WriteAllBytes(Path.Join(folder, "342-0221-a.u8d"), [0]);
            Action wrong = () => MacDebugTarget.MissingRoms("mac128k", args);
            wrong.Should().Throw<ArgumentException>().WithMessage("*has 1 bytes*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The clock is set to the launch's <c>time</c>, in seconds from the start of 1904; one that isn't a time is
    ///  refused.
    /// </summary>
    [TestMethod]
    public void LaunchSetsTheClock()
    {
        string folder = RomFolder();
        try
        {
            JsonObject args = new() { ["romDirectory"] = folder, ["time"] = "1904-01-02T00:00:05" };
            MacDebugTarget.Launch(args).Machine.Bus.RealTimeClock.Seconds.Should().Be(86_405);
            args["time"] = "noon";
            Action wrong = () => MacDebugTarget.Launch(args);
            wrong.Should().Throw<ArgumentException>().WithMessage("time must be a date and time*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The <c>parameterMemory</c> file keeps the clock chip's RAM between sessions: it is written as a session ends,
    ///  loaded by the next launch, checkpointed only once the RAM has changed, and refused at the wrong size.
    /// </summary>
    [TestMethod]
    public void ParameterMemoryIsKeptBetweenSessions()
    {
        string folder = RomFolder();
        string path = Path.Join(folder, "mac.pram");
        try
        {
            JsonObject args = new() { ["romDirectory"] = folder, ["parameterMemory"] = path };
            MacDebugTarget first = MacDebugTarget.Launch(args);
            File.Exists(path).Should().BeFalse("the file is written as the session ends");
            first.Machine.Bus.RealTimeClock.Ram[3] = 0x5A;
            first.SaveRecordings();
            File.ReadAllBytes(path).Should().HaveCount(20);

            MacDebugTarget second = MacDebugTarget.Launch(args);
            second.Machine.Bus.RealTimeClock.Ram[3].Should().Be(0x5A);
            File.Delete(path);
            second.CheckpointRecordings();
            File.Exists(path).Should().BeFalse("the RAM is as the launch loaded it");
            second.Machine.Bus.RealTimeClock.Ram[4] = 0xA5;
            second.CheckpointRecordings();
            File.ReadAllBytes(path)[3..5].Should().Equal(0x5A, 0xA5);

            File.WriteAllBytes(path, new byte[16]);
            Action wrong = () => MacDebugTarget.Launch(args);
            wrong.Should().Throw<ArgumentException>().WithMessage("*has 16 bytes; the clock chip's RAM has 20.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>disks</c> fills the internal drive, then the external one, which the second disk or <c>externalDrive</c>
    ///  plugs in; the media request ejects and inserts by drive number, and names no drive that isn't there.
    /// </summary>
    [TestMethod]
    public void DisksGoInTheDrives()
    {
        string folder = RomFolder();
        string disk = Path.Join(folder, "first.dc42"), other = Path.Join(folder, "second.image");
        try
        {
            MacintoshMachine machine = new(MacModel.Mac128K, new byte[MacModel.Mac128K.RomSize]);
            MacFloppyDrive drive = machine.Bus.Drives.Internal;
            IMedium blank = drive.CreateBlank("400K", size: null);
            File.WriteAllBytes(disk, new DiskCopyCodec("DC42").Encode(blank.Snapshot()).Bytes.ToArray());
            File.Copy(disk, other);

            JsonObject one = new() { ["romDirectory"] = folder, ["disks"] = new JsonArray(disk) };
            MacDebugTarget target = MacDebugTarget.Launch(one);
            target.Machine.Bus.Drives.HasExternal.Should().BeFalse();
            JsonObject eject = new() { ["device"] = "disk", ["drive"] = 0, ["action"] = "eject" };
            Disks(target.Requests["retro/media"](eject))[0].Bool("mounted").Should().BeFalse();
            JsonObject insert = new() { ["device"] = "disk", ["drive"] = 0, ["action"] = "insert", ["path"] = other };
            Disks(target.Requests["retro/media"](insert))[0].String("path").Should().EndWith("second.image");
            insert["drive"] = 1;
            Action absent = () => target.Requests["retro/media"](insert);
            absent.Should().Throw<ArgumentException>().WithMessage("There is no drive 1.");

            JsonObject two = new() { ["romDirectory"] = folder, ["disks"] = new JsonArray(disk, other) };
            target = MacDebugTarget.Launch(two);
            target.Machine.Bus.Drives.HasExternal.Should().BeTrue();
            Disks(target.DeviceState()["media"]).Select(item => item.Bool("mounted")).Should().Equal(true, true);
            target.Devices.Installed.Should().HaveCount(4);

            JsonObject gone = new() { ["romDirectory"] = folder, ["disks"] = new JsonArray(disk, null) };
            target = MacDebugTarget.Launch(gone);
            Disks(target.DeviceState()["media"]).Select(item => item.Bool("mounted")).Should().Equal([true, false], "an "
                + "entry left empty keeps its drive");

            two["externalDrive"] = false;
            Action nowhere = () => MacDebugTarget.Launch(two);
            nowhere.Should().Throw<ArgumentException>().WithMessage("The second disk goes in the external drive*");
            one["externalDrive"] = true;
            Disks(MacDebugTarget.Launch(one).DeviceState()["media"])
                .Select(item => item.Bool("mounted")).Should().Equal(true, false);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        static JsonNode?[] Disks(JsonNode? media) => [.. media.Array("disks") ?? []];
    }

    /// <summary>
    ///  Under the debug adapter, a breakpoint in the ROM stops inside a call the call stack follows back to its caller,
    ///  the video request gives the whole screen, and the mouse request moves the mouse.
    /// </summary>
    [TestMethod]
    public void BreakpointCallStackVideoAndMouse()
    {
        string folder = RomFolder();
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "mac128k",
                ["romDirectory"] = folder,
                ["stopOnEntry"] = true
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"0x{Routine:X6}" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            Target(client).ProgramCounter.Should().Be(Routine);

            JsonArray frames = client.Request("stackTrace", new() { ["threadId"] = 1 }).Array("stackFrames") ?? [];
            frames.Should().HaveCount(2, "the routine, and its caller");
            frames[1].String("instructionPointerReference").Should().Be($"0x{Call:X6}");

            JsonObject video = client.Request("retro/video", []);
            video.Int("width").Should().Be(512);
            video.Int("height").Should().Be(342);
            Convert.FromBase64String(video.String("pixels") ?? "").Length.Should().Be(512 * 342 * 4);

            client.Request("mac/mouse", new() { ["dx"] = 3, ["dy"] = -2, ["pressed"] = true });
            MacMouse mouse = Target(client).Machine.Bus.Mouse;
            (mouse.PendingRight, mouse.PendingDown, mouse.ButtonPressed).Should().Be((3L, -2L, true));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  With Apple's ROM, a launch's program loads into RAM once the ROM has tested memory, turned the overlay off and
    ///  looked for a disk, and runs from there.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [DataRow("mac128k")]
    [DataRow("mac512k")]
    public void ProgramRunsOnceTheRomIsReady(string id)
    {
        MacModel model = id == "mac512k" ? MacModel.Mac512K : MacModel.Mac128K;
        MacRoms.LoadMachineOrSkip(model);
        string folder = Directory.CreateTempSubdirectory("retrocore-mac-").FullName;
        try
        {
            string source = Path.Join(folder, "program.s");
            File.WriteAllText(source, """
                .cpu M68000
                        MOVE.W #$1234,[$018000].L
                        MOVEQ #1,D0
                """);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = id,
                ["romDirectory"] = MacRoms.Directory,
                ["source"] = source,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            MacDebugTarget target = Target(client);
            target.ProgramCounter.Should().Be(0x01_0000);
            target.Machine.Bus.IsOverlaid.Should().BeFalse();
            Span<byte> ram = target.Machine.Bus.Ram;
            BinaryPrimitives.ReadUInt32BigEndian(ram[0x108..]).Should().Be((uint)model.RamSize, "MemTop");
            BinaryPrimitives.ReadUInt16BigEndian(ram[0x210..]).Should().BeInRange(1, 2, "the drive the ROM looks in");
            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x010008" })
            });

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            target.ProgramCounter.Should().Be(0x01_0008);
            target.Machine.Bus.Ram[0x1_8000..0x1_8002].ToArray().Should().Equal(0x12, 0x34);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  With Apple's ROM, the disassembly writes trap words as their macros, a routine one reached is named with it in
    ///  the call stack, a step out returns after the word, and a step over runs the call.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [DataRow("mac128k")]
    [DataRow("mac512k")]
    public void TrapsAreCallsByName(string id)
    {
        MacRoms.LoadMachineOrSkip(id == "mac512k" ? MacModel.Mac512K : MacModel.Mac128K);
        string folder = Directory.CreateTempSubdirectory("retrocore-mac-").FullName;
        try
        {
            string source = Path.Join(folder, "program.s");
            File.WriteAllText(source, """
                .cpu M68000
                        SUBQ.W #4,A7
                        .dbyt $A975                 ; TickCount
                        MOVE.L [A7]+,D3
                        MOVEQ #16,D0
                        .dbyt $A71E                 ; NewPtr ,SYS,CLEAR
                        MOVE.L A0,D4
                        CLR.L -[A7]
                        PEA [$5678].W
                        PEA [$1234].W
                        .dbyt $A858                 ; BitAnd, which pulls its return address first
                        MOVE.L [A7]+,D5
                        .dbyt $A0FF
                Done:   BRA Done
                """);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = id,
                ["romDirectory"] = MacRoms.Directory,
                ["source"] = source,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            MacDebugTarget target = Target(client);
            JsonArray listing = client.Request("disassemble", new()
            {
                ["memoryReference"] = "0x010000",
                ["instructionCount"] = 12
            }).Array("instructions") ?? [];

            listing.Select(row => row?["instruction"]?.GetValue<string>()).Should().ContainInOrder(
                "_TickCount", "_NewPtr ,SYS,CLEAR", "_BitAnd", ".dbyt $A0FF");

            // The dispatch table's words are half offsets from the ROM's base, which the dispatcher adds at $2AE.
            Span<byte> ram = target.Machine.Bus.Ram;
            BinaryPrimitives.ReadUInt32BigEndian(ram[0x2A6..]).Should().Be(0xB00, "LowMemory.asm ends at the heap");
            uint routine = BinaryPrimitives.ReadUInt32BigEndian(ram[0x2AE..])
                + (2u * BinaryPrimitives.ReadUInt16BigEndian(ram[(0x400 + (2 * 0x175))..]));

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"0x{routine:X6}" })
            });

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            target.ProgramCounter.Should().Be(routine);
            JsonArray frames = client.Request("stackTrace", new() { ["threadId"] = 1 }).Array("stackFrames") ?? [];
            frames.Should().HaveCount(2);
            frames[0].String("name").Should().EndWith("(_TickCount)");
            frames[1].String("instructionPointerReference").Should().Be("0x010002");

            client.Request("stepOut", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("step");
            target.ProgramCounter.Should().Be(0x01_0004, "the call returns after its word");
            for (int step = 0; step < 3; step++)
            {
                client.Request("next", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            target.ProgramCounter.Should().Be(0x01_000A, "a step over runs the call");
            for (int step = 0; step < 6; step++)
            {
                client.Request("next", new() { ["threadId"] = 1, ["granularity"] = "instruction" });
                client.Event("stopped").String("reason").Should().Be("step");
            }

            target.ProgramCounter.Should().Be(0x01_001A, "the routine returns through a register");
            target.Machine.Processor.Registers.D5.Should().Be(0x1230);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The system's low-memory globals have their names in the Memory view and its listing once the ROM turns the
    ///  overlay off: until then the ROM is there.
    /// </summary>
    [TestMethod]
    public void LowMemoryGlobalsAreNamed()
    {
        string folder = RomFolder();
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "mac128k",
                ["romDirectory"] = folder,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            JsonArray Labels() => client.Request("retro/memory/labels", new()
            {
                ["memoryReference"] = "0x000000"
            }).Array("labels") ?? [];

            Labels().Should().NotContain(label => label.String("name") == "Ticks", "the ROM is at 0");

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = "0x400100" })
            });

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            JsonArray labels = Labels();
            labels.Should().Contain(label => label.String("name") == "Ticks" && label.Int("address") == 0x016A);
            labels.Should().Contain(label => label.String("name") == "ResErr" && label.Int("address") == 0x0A60);

            // MOVE.L [Ticks].W,D0
            MacDebugTarget target = Target(client);
            new byte[] { 0x20, 0x38, 0x01, 0x6A }.CopyTo(target.Machine.Bus.Ram[0x1_0000..]);
            JsonObject listing = client.Request("retro/memory/listing", new()
            {
                ["memoryReference"] = "0x010000",
                ["address"] = 0,
                ["count"] = 1
            });

            listing.Array("lines")?[0].String("text").Should().Contain("Ticks");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Each of the SDK's equates of low memory has an address of its own there, and a description.
    /// </summary>
    [TestMethod]
    public void LowMemoryEquatesAreDocumented()
    {
        string source = Path.Join(AppContext.BaseDirectory, "Sdk", "Roms", "Macintosh", "LowMemory.asm");
        AssemblyResult result = MacDebugTarget.AssembleLowMemory(source);
        result.Success.Should().BeTrue();
        AssemblySymbol[] symbols = [.. result.SymbolDefinitions];
        symbols.Should().HaveCount(142);
        symbols.Select(symbol => symbol.Value).Should().OnlyHaveUniqueItems().And.BeInAscendingOrder();
        symbols.Should().OnlyContain(symbol => symbol.IsConstant && symbol.Value >= 0x100 && symbol.Value < 0xB00);
        SourceMapModule module = new(result, area: null, equates: M68000Isa.Description);
        module.AddressConstants.Should().HaveCount(symbols.Length);
        symbols.Where(symbol => string.IsNullOrEmpty(module.Documentation.Find(symbol.Name)?.Summary))
            .Should().BeEmpty();


        module.TryResolve("SysParam", out long parameters).Should().BeTrue("its historical name works too");
        parameters.Should().Be(0x1F8);
    }

    private static MacDebugTarget Target(DapTestClient client) => (MacDebugTarget)(typeof(DebugSession)
        .GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
        ?.GetValue(client.Session) ?? throw new AssertFailedException("No target field."));

    /// <summary>
    ///  Writes the synthetic ROM as both models' chips, in one folder.
    /// </summary>
    /// <returns>The folder, which the caller deletes.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-mac-").FullName;
        byte[] rom = LisaBusTests.Rom(Rom);
        byte[] high = new byte[MacModel.Mac128K.RomSize / 2], low = new byte[high.Length];
        for (int index = 0; index < rom.Length / 2; index++)
        {
            high[index] = rom[2 * index];
            low[index] = rom[(2 * index) + 1];
        }

        foreach (char revision in "ab")
        {
            File.WriteAllBytes(Path.Join(folder, $"342-0220-{revision}.u6d"), high);
            File.WriteAllBytes(Path.Join(folder, $"342-0221-{revision}.u8d"), low);
        }

        return folder;
    }
}
