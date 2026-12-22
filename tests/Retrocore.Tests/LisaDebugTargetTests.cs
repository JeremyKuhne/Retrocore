// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Debug;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Isa;
using Retrocore.Machines.Chips.ProFile;
using Retrocore.Machines.Lisa;
using Retrocore.Media;
using System.Reflection;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa under the debugger: its launch from a folder of ROMs, stopping at the 68000's reset entry, breakpoints and
///  the call stack past 64K, its 68000 registers, and its screen. A synthetic boot ROM stands in for Apple's in most
///  tests; Apple's run built from the SDK's sources, and from MAME's sets in <c>RETROCORE_LISA_ROMS</c> or the cache.
/// </summary>
[TestClass]
public sealed class LisaDebugTargetTests
{
    // Where the synthetic boot ROM's code is, once it runs from $FE0000.
    private const uint Call = 0xFE_0080;
    private const uint Back = Call + 6;
    private const uint Routine = 0xFE_0100;

    // The reset vector's entry, in setup mode, where the ROM is at every address with bits 14-16 clear.
    private const uint Entry = 0x00_0008;

    private const string Program = """
                .cpu M68000
                .org 0
                .dbyt $0000, $8000          ; the stack, which is mapped by the time it is used
                .dbyt $0000, Start
        Start:  JMP [Mapped + $FE0000].L
        Mapped: MOVE.W #$0700,[$008000].L    ; segment 0: read/write memory, 128K, origin 0
                MOVE.W #$0000,[$008008].L
                MOVE.W #$0900,[$FC8000].L    ; segment 126: I/O
                MOVE.W #$0000,[$FC8008].L
                MOVE.W #$0F00,[$FE8000].L    ; segment 127: special I/O
                MOVE.W #$0000,[$FE8008].L
                TST.W [$FCE012].L            ; leave setup mode
                JMP [$FE0080].L
                .org $80
                JSR [$FE0100].L
        Done:   BRA Done
                .org $F0
                .dbyt $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF, $FFFF ; line F words, which decode to nothing
                MOVEQ #1,D0
                RTS
        """;

    /// <summary>
    ///  The launch runs from power-up until the COP turns the power on and the 68000 takes its reset exception, and
    ///  stops at the reset vector's entry, with the 68000's registers in its frame. Its hardware rows list the sound
    ///  after the chips, the sound starts as the speaker, and the sound request turns it off.
    /// </summary>
    [TestMethod]
    public void LaunchStopsAtTheResetEntry()
    {
        string folder = RomFolder();
        try
        {
            LisaDebugTarget target = LisaDebugTarget.Launch(new JsonObject { ["romDirectory"] = folder });
            target.IsInstructionBoundary.Should().BeTrue();
            target.ProgramCounter.Should().Be(Entry);
            target.TakeResetStop().Should().BeFalse("the launch is not a reset");
            target.Frame.StackPointer.Should().Be(0x8000);
            target.Frame.ProgramCounter.Should().Be(Entry);
            target.StackMask.Should().Be(0xFF_FFFF);
            target.PointsTo(new IsaRegister("A0", 32), 0x12FE_0000).Should().Be(0xFE_0000, "the base masks to 24 bits");
            target.PointsTo(new IsaRegister("SR", 16), 0x2700).Should().BeNull("a 16-bit register holds no address");
            target.InstructionSet.AddressMask.Should().Be(0xFF_FFFF);
            target.Peek(Entry).Should().Be(0x4E, "JMP's opcode, from the ROM");
            target.CallStack.Depth().Should().Be(0);
            string[] deviceRows = ["disk", "profile", "serial", "parameterMemory"];
            string[] rows = ["model", "rom", "memory", "chips", "sound", .. deviceRows];
            target.Hardware().Select(row => row.Id).Should().Equal(rows);
            target.Devices.Installed.Select(device => device.Id).Should().Equal("floppy", "profile", "serialA", "serialB");
            ((string?)target.DisplayState(running: false)["sound"]).Should().Be("speaker");
            JsonObject sound = target.Requests["retro/sound"](new JsonObject { ["mode"] = "off" });
            ((string?)sound["mode"]).Should().Be("off");
            ((string?)target.DisplayState(running: false)["sound"]).Should().Be("off");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The launch's <c>floppyDrive</c> picks the Lisa 2's 400K drive, the default, or Sun Remarketing's double-sided
    ///  800K drive with its floppy disk controller ROM, 341-8003-B, which the launch needs; the hardware rows say which.
    /// </summary>
    [TestMethod]
    public void FloppyDriveOptionPicksThe800KDrive()
    {
        string folder = RomFolder();
        try
        {
            LisaDebugTarget standard = LisaDebugTarget.Launch(new JsonObject { ["romDirectory"] = folder });
            standard.Machine.Bus.Floppy.Drive.IsDoubleSided.Should().BeFalse();
            standard.Hardware().Single(row => row.Id == "disk").Value.Should().Be("6504 and a 400K Sony drive");

            JsonObject launch = new() { ["romDirectory"] = folder, ["floppyDrive"] = "800K" };
            Action missing = () => LisaDebugTarget.Launch(launch);
            missing.Should().Throw<ArgumentException>().WithMessage("*341-8003-b*");

            byte[] sun = [.. LisaVideoProms.IdleFloppy];
            sun[0x800] = 0x5A;
            Directory.CreateDirectory(Path.Join(folder, "sun800k"));
            File.WriteAllBytes(Path.Join(folder, "sun800k", "341-8003-b"), sun);
            LisaDebugTarget wide = LisaDebugTarget.Launch(launch);
            wide.Machine.Bus.Floppy.Drive.IsDoubleSided.Should().BeTrue();
            wide.Machine.Bus.Floppy.Rom[0x800].Should().Be(0x5A, "Sun's ROM is the controller's program");
            wide.Hardware().Single(row => row.Id == "disk").Value.Should().Be("6504 and Sun Remarketing's 800K Sony drive");

            launch["floppyDrive"] = "1.4M";
            Action wrong = () => LisaDebugTarget.Launch(launch);
            wrong.Should().Throw<ArgumentException>().WithMessage("floppyDrive is 400K or 800K, not 1.4M.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The launch's <c>profileSize</c> puts a blank ProFile on the parallel port: Apple's 5 MB and 10 MB drives' blocks,
    ///  or 2,048 blocks a megabyte for a larger one, in memory without <c>profile</c>, or written to a <c>profile</c> file
    ///  that isn't there yet, as its extension says, by a launch, though not by an off machine's build, which only looks.
    ///  An image already there keeps its size, the drive's description follows the image, and a size or a new file's
    ///  kind the launch doesn't know is refused.
    /// </summary>
    [TestMethod]
    public void ProFileSizeMakesABlankDrive()
    {
        string folder = RomFolder();
        string path = Path.Join(folder, "hard.dc42");
        try
        {
            ProFileDrive empty = Drive(size: null, file: null);
            empty.Connected.Should().BeFalse("none is the default");
            empty.Info.Description.Should().Be("ProFile hard disk");

            ProFileDrive five = Drive("5MB", file: null);
            five.BlockCount.Should().Be(9728);
            five.Info.Description.Should().Be("ProFile 5 MB hard disk");
            ProFileDrive ten = Drive("10MB", file: null);
            ten.BlockCount.Should().Be(19456);
            ten.Info.Description.Should().Be("ProFile 10 MB hard disk");
            (ten.Media?.Label).Should().Be("blank");

            ProFileDrive written = Drive("32MB", path);
            written.BlockCount.Should().Be(65536);
            written.Info.Description.Should().Be("32 MB hard disk answering as a ProFile");
            ProFileImage.IsDiskCopy(File.ReadAllBytes(path)).Should().BeTrue("a .dc42 is written as DiskCopy");
            Drive("5MB", path).BlockCount.Should().Be(65536, "the image there keeps its size");
            Drive("65MB", path).BlockCount.Should().Be(65536, "the creation limit does not apply to an existing image");

            Action wrongSize = () => Drive("2.5MB", file: null);
            wrongSize.Should().Throw<ArgumentException>().WithMessage("profileSize is none, 5MB, 10MB*not 2.5MB.");
            Action tooLarge = () => Drive("65MB", file: null);
            tooLarge.Should().Throw<ArgumentException>().WithMessage("*up to 64MB*");
            string other = Path.Join(folder, "new.po");
            Action wrongKind = () => Drive("5MB", other);
            wrongKind.Should().Throw<ArgumentException>().WithMessage("*a new ProFile is a .image or a .dc42.");
            File.Exists(other).Should().BeFalse();

            string looked = Path.Join(folder, "looked.dc42");
            JsonObject off = new()
            {
                ["machine"] = "lisa",
                ["romDirectory"] = folder,
                ["profileSize"] = "5MB",
                ["profile"] = looked
            };

            ProFileDrive shown = LisaDebugTarget.Launch(off, writesMedia: false).Machine.Bus.ProFile.Drive;
            shown.BlockCount.Should().Be(9728, "an off machine shows the blank in memory");
            File.Exists(looked).Should().BeFalse("describing an off machine only looks");
            OffMachine.Describe(new JsonObject { ["configuration"] = off.DeepClone() });
            File.Exists(looked).Should().BeFalse("the off-machine host builds without writing");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        ProFileDrive Drive(string? size, string? file)
        {
            JsonObject launch = new() { ["romDirectory"] = folder, ["profileSize"] = size, ["profile"] = file };
            return LisaDebugTarget.Launch(launch).Machine.Bus.ProFile.Drive;
        }
    }

    /// <summary>
    ///  The launch sets the COP's clock to the launch's <c>time</c>: 2026-12-15 09:30:15.5 is day 349 at 09:30:15.5,
    ///  with the year moved by twelve years at a time into 1983-1994 (1990, nibble 10), which keeps its leap years, so
    ///  2024's last day is 1988's day 366. A time that isn't one is refused.
    /// </summary>
    /// <param name="time">The launch's time.</param>
    /// <param name="expected">
    ///  The clock's nibbles from <c>$10</c>: tenths, seconds, minutes, hours, day and year.
    /// </param>
    [TestMethod]
    [DataRow("2026-12-15T09:30:15.5", new byte[] { 5, 5, 1, 0, 3, 9, 0, 9, 4, 3, 10 })]
    [DataRow("1983-01-01T00:00:00", new byte[] { 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 3 })]
    [DataRow("2024-12-31T23:59:59", new byte[] { 0, 9, 5, 9, 5, 3, 2, 6, 6, 3, 8 })]
    public void LaunchSetsTheClock(string time, byte[] expected)
    {
        string folder = RomFolder();
        try
        {
            JsonObject launch = new() { ["romDirectory"] = folder, ["time"] = time };
            LisaDebugTarget target = LisaDebugTarget.Launch(launch);
            target.Machine.Bus.Cops.IoCop.Ram[0x10..0x1B].ToArray().Should().Equal(expected);
            JsonObject noon = new() { ["romDirectory"] = folder, ["time"] = "noon" };
            Action wrong = () => LisaDebugTarget.Launch(noon);
            wrong.Should().Throw<ArgumentException>().WithMessage("time must be a date and time*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The launch's <c>parameterMemory</c> file keeps the disk controller's RAM between sessions, as the battery does:
    ///  a new file is written as the session ends, an existing one loads at the launch, a checkpoint writes
    ///  it only once the RAM has changed, and a file of the wrong size is refused.
    /// </summary>
    [TestMethod]
    public void ParameterMemoryIsKeptBetweenSessions()
    {
        string folder = RomFolder();
        string path = Path.Join(folder, "lisa.pram");
        try
        {
            JsonObject Args() => new() { ["romDirectory"] = folder, ["parameterMemory"] = path };
            LisaDebugTarget first = LisaDebugTarget.Launch(Args());
            first.ParameterMemoryPath.Should().Be(path);
            File.Exists(path).Should().BeFalse("the file is written as the session ends");
            first.Machine.Bus.Floppy.Ram[0xC0] = 0x5A;
            first.SaveRecordings();
            File.ReadAllBytes(path).Should().Equal(first.Machine.Bus.Floppy.Ram.ToArray());

            LisaDebugTarget second = LisaDebugTarget.Launch(Args());
            second.Machine.Bus.Floppy.Ram[0xC0].Should().Be(0x5A, "the launch loads the file");
            File.Delete(path);
            second.CheckpointRecordings();
            File.Exists(path).Should().BeFalse("the RAM is as the launch loaded it");
            second.Machine.Bus.Floppy.Ram[0xC1] = 0xA5;
            second.CheckpointRecordings();
            File.ReadAllBytes(path)[0xC0..0xC2].Should().Equal(0x5A, 0xA5);

            File.WriteAllBytes(path, new byte[16]);
            Action wrong = () => LisaDebugTarget.Launch(Args());
            wrong.Should().Throw<ArgumentException>().WithMessage($"The parameter memory {path} has 16 bytes; the disk controller's RAM has 1024.");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>roms: dumps</c> without the dumps fails, saying what it needs.
    /// </summary>
    [TestMethod]
    public void LaunchNeedsTheDumps()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-lisa-").FullName;
        try
        {
            JsonObject args = new() { ["roms"] = "dumps", ["romDirectory"] = folder };
            Action launch = () => LisaDebugTarget.Launch(args);
            launch.Should().Throw<ArgumentException>().WithMessage("*missing*lisa2*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  <c>roms: sdk</c> builds every chip from the SDK's sources, Sun's floppy disk controller ROM for the 800K
    ///  drive, and the COP's firmware turns the power on: the launch stops at the boot ROM's reset entry.
    /// </summary>
    /// <param name="drive">The launch's floppyDrive.</param>
    [TestMethod]
    [DataRow("400K")]
    [DataRow("800K")]
    public void LaunchBuildsEveryChipFromTheSdk(string drive)
    {
        JsonObject args = new() { ["roms"] = "sdk", ["floppyDrive"] = drive };
        LisaDebugTarget target = LisaDebugTarget.Launch(args);
        target.ProgramCounter.Should().Be(0xFE00F6u);
        string source = Path.Join(LisaDebugTarget.SourceFolder(directory: null), "BootRom.asm");
        ReadOnlySpan<byte> built = LisaDebugTarget.AssembleBootRom(source).Sections[0].Bytes.Span;
        target.Machine.Bus.BootRom.SequenceEqual(built).Should().BeTrue();
        target.Machine.Bus.Floppy.Drive.IsDoubleSided.Should().Be(drive == "800K");
        target.Hardware().Single(row => row.Id == "rom").Description.Should().StartWith("The SDK's build");
    }

    /// <summary>
    ///  <c>roms: sdk</c> with an <c>sdkRoms</c> folder that lacks the sources names the first that is missing.
    /// </summary>
    [TestMethod]
    public void LaunchNamesAMissingSource()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-lisa-").FullName;
        try
        {
            JsonObject args = new() { ["roms"] = "sdk", ["sdkRoms"] = folder };
            Action launch = () => LisaDebugTarget.Launch(args);
            launch.Should().Throw<ArgumentException>().WithMessage("*BootRom.asm is missing*");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A breakpoint in the ROM past 64K stops there, inside a call that the call stack follows back to its caller, and
    ///  a step over the call's return lands after the call.
    /// </summary>
    [TestMethod]
    public void BreakpointAndCallStackPast64K()
    {
        string folder = RomFolder();
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "lisa",
                ["romDirectory"] = folder,
                ["stopOnEntry"] = true
            });

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"0x{Routine:X6}" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            Pc(client).Should().Be(Entry);

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("instruction breakpoint");
            Pc(client).Should().Be(Routine);

            JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = 1 });
            JsonArray frames = trace["stackFrames"] as JsonArray ?? throw new AssertFailedException("No frames.");
            frames.Should().HaveCount(2, "the routine, and its caller");
            (frames[1]?["instructionPointerReference"]?.GetValue<string>()).Should().Be($"0x{Call:X6}");
            client.Request("evaluate", new() { ["expression"] = "A7" }).String("result").Should().StartWith("$7FFC ");

            // The words before the breakpoint that are no instruction are listed as words, on even addresses, as the
            // 68000's instructions are.
            JsonObject listing = client.Request("disassemble", new()
            {
                ["memoryReference"] = $"0x{Routine:X6}",
                ["instructionOffset"] = -3,
                ["instructionCount"] = 4
            });

            JsonObject[] instructions = [.. (listing["instructions"] as JsonArray ?? []).OfType<JsonObject>()];
            instructions.Should().HaveCount(4);
            uint[] addresses = [.. instructions.Select(item => Convert.ToUInt32(item.String("address"), 16))];
            addresses.Should().AllSatisfy(address => (address % 2).Should().Be(0));
            addresses[^1].Should().Be(Routine);
            instructions[^1].String("instruction").Should().StartWith("MOVEQ");
            instructions[0].String("instruction").Should().Be(".dbyt $FFFF");

            JsonObject step = new() { ["threadId"] = 1, ["granularity"] = "instruction" };
            client.Request("next", step.DeepClone().AsObject());
            client.Event("stopped").String("reason").Should().Be("step");
            Pc(client).Should().Be(Routine + 2);
            client.Request("stepOut", step.DeepClone().AsObject());
            client.Event("stopped").String("reason").Should().Be("step");
            Pc(client).Should().Be(Back);

            JsonObject video = client.Request("retro/video", []);
            int width = video.Int("width") ?? 0, height = video.Int("height") ?? 0;
            width.Should().Be(720, "the synthetic PROM fetches the Lisa's 45 words a line");
            height.Should().BePositive();
            Convert.FromBase64String(video.String("pixels") ?? "").Length.Should().Be(width * height * 4);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A launch's 68000 program assembles for the Lisa's CPU, loads into main memory at its physical address, and
    ///  the PC is set to it.
    /// </summary>
    [TestMethod]
    public void ProgramLoadsIntoMainMemory()
    {
        string folder = RomFolder();
        try
        {
            string source = Path.Join(folder, "program.s");
            File.WriteAllText(source, """
                .cpu M68000
                        MOVEQ #1,D0
                """);

            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "lisa",
                ["romDirectory"] = folder,
                ["source"] = source,
                ["stopOnEntry"] = true
            });

            LisaDebugTarget target = (LisaDebugTarget)(typeof(DebugSession)
                .GetField("_target", BindingFlags.Instance | BindingFlags.NonPublic)
                ?.GetValue(client.Session) ?? throw new AssertFailedException("No target field."));

            target.Machine.Bus.Ram[0x2_0000..0x2_0002].ToArray().Should().Equal(0x70, 0x01);
            target.ProgramCounter.Should().Be(0x2_0000u, "the PC is set to the program's address, past 64K");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Apple's ROMs: the launch stops at the boot ROM's reset entry, and a run of a second leaves the 68000 in its self
    ///  tests, in the ROM.
    /// </summary>
    [TestMethod]
    public void AppleRomsStopAtTheBootRomsEntry()
    {
        // Apple's dumps, not the SDK's builds: inconclusive without every chip the launch reads.
        string[] chips = ["lisa2/341-0175-h", "lisa2/341-0176-h", LisaRoms.VideoProm, LisaRoms.CopRom, LisaRoms.FloppyRom];
        chips = [.. chips, LisaRoms.FloppyStateProm];
        if (!chips.All(chip => File.Exists(Path.Join(LisaVideoProms.Directory, chip))))
        {
            Assert.Inconclusive("Set RETROCORE_LISA_ROMS to a folder with MAME's lisa2, lisa2fdc and lisavideo sets unzipped.");
        }

        LisaDebugTarget target = LisaDebugTarget.Launch(new JsonObject { ["romDirectory"] = LisaVideoProms.Directory });
        target.ProgramCounter.Should().Be(0xFE_00F6);
        target.Boot(1);
        target.IsInstructionBoundary.Should().BeTrue();
        target.ProgramCounter.Should().BeInRange(0xFE_0000, 0xFE_3FFF);
    }

    /// <summary>
    ///  A data breakpoint past 64K stops at the word write that covers its byte, the odd one of the word, with the
    ///  word and both its bytes in the stop's description; one that runs past the 68000's addresses is refused.
    /// </summary>
    [TestMethod]
    public void DataBreakpointPast64K()
    {
        string folder = RomFolder();
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "lisa",
                ["romDirectory"] = folder,
                ["stopOnEntry"] = true
            });

            // The program's MOVE.W #$0900,[$FC8000].L writes segment 126's limit, a word whose odd byte is $FC8001.
            JsonObject Info(string name, int bytes)
            {
                return client.Request("dataBreakpointInfo", new()
                {
                    ["name"] = name,
                    ["asAddress"] = true,
                    ["bytes"] = bytes
                });
            }

            JsonObject info = Info("$FC8001", 1);
            info.String("dataId").Should().Be("mem:FC8001:1");
            info.String("description").Should().Be("$FC8001");
            JsonObject far = Info("$FFFFFF", 2);
            far.String("dataId").Should().BeNull();
            far.String("description").Should().Be("The bytes watched must be within the CPU's addresses, $0-$FFFFFF.");

            // The byte below the word is not written; the word's odd byte is; TST.W [$FCE012].L reads $FCE013 too; and
            // bytes past the 68000's addresses are refused.
            static JsonObject Watch(string id, string access) => new() { ["dataId"] = id, ["accessType"] = access };
            JsonArray watches = [Watch("mem:FC7FFF:1", "write"), Watch("mem:FC8001:1", "write"), Watch("mem:FCE013:1", "read"), Watch("mem:FFFFFF:2", "write")];
            JsonObject answer = client.Request("setDataBreakpoints", new() { ["breakpoints"] = watches });
            JsonArray set = answer.Array("breakpoints") ?? [];
            set.Select(item => item?["verified"]?.GetValue<bool>()).Should().Equal(true, true, true, false);
            int? Id(int index) => set[index].Int("id");
            static IEnumerable<int?> Hits(JsonObject stop) => (stop.Array("hitBreakpointIds") ?? []).Select(item => (int?)item?.GetValue<int>());

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("data breakpoint");
            stop.String("description").Should().Be("Wrote $0900 to $FC8000-$FC8001.");
            Hits(stop).Should().Equal(Id(1));

            client.Request("continue", new() { ["threadId"] = 1 });
            stop = client.Event("stopped");
            stop.String("reason").Should().Be("data breakpoint");
            stop.String("description").Should().StartWith("Read $").And.EndWith(" from $FCE012-$FCE013.");
            Hits(stop).Should().Equal(Id(2));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  With contracts checked, the boot ROM's source documents what its routines keep, such as SendCopsCommand's
    ///  <c>Keeps: d0-d4, a0-a2</c>, which the debugger builds a contract for at its $FExxxx address, and the launch
    ///  checks contracts (it offers their filter). With contracts set to stop, the boot reaches the routine that shows
    ///  an error code without a contract stopping it. (That the checks catch a
    ///  68000 routine that breaks its promise is <c>ContractAnalysisTests</c>' to show.)
    /// </summary>
    [TestMethod]
    public void BootRomKeepsWhatItsSourceSays()
    {
        string sources = Path.Join(AppContext.BaseDirectory, "Sdk", "Roms", "Lisa");
        AssemblyResult assembled = LisaDebugTarget.AssembleBootRom(Path.Join(sources, "BootRom.asm"));
        long showErrorCode = assembled.Symbols["ShowErrorCode"];
        SourceMapModule module = new(assembled, LisaMemoryArea.Rom);
        long? Symbol(string name) => module.TryResolve(name, out long value) ? value : null;
        DebugRegisters registers = new(M68000Isa.Description);
        DocumentationResolver resolver = new(module.Documentation);
        Dictionary<uint, DebugContract> contracts = DebugContracts.Build(resolver, "Lisa", registers, Symbol, 0xFFFFFF);

        contracts[(uint)assembled.Symbols["SendCopsCommand"]].Registers.Should().Equal(
            "D0", "D1", "D2", "D3", "D4", "A0", "A1", "A2");

        string folder = RomFolder(assembled.Sections[0].Bytes.ToArray());
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            JsonObject launch = new() { ["machine"] = "lisa", ["romDirectory"] = folder };
            launch["stopOnEntry"] = true;
            launch["checkContracts"] = "stop";
            client.Request("launch", launch);

            // The session offers the contracts filter only when it checks contracts.
            JsonObject capabilities = client.Event("capabilities");
            JsonArray filters = capabilities["capabilities"]?["exceptionBreakpointFilters"] as JsonArray ?? [];
            filters.Select(filter => filter?["filter"]?.GetValue<string>()).Should().Contain("contracts");

            client.Request("setInstructionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["instructionReference"] = $"0x{showErrorCode:X6}" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            client.Request("continue", new() { ["threadId"] = 1 });
            JsonObject stop = client.Event("stopped", TimeSpan.FromSeconds(60));
            stop.String("reason").Should().Be("instruction breakpoint", stop.ToJsonString());
            Pc(client).Should().Be((uint)showErrorCode);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // The top frame's source file and line.
    private static (string? Path, int? Line) Top(DapTestClient client)
    {
        JsonNode? top = client.Request("stackTrace", new JsonObject { ["threadId"] = 1 })["stackFrames"]?[0];
        return ((string?)top?["source"]?["path"], (int?)top?["line"]);
    }

    // The value of PC, from the start of the result the debugger evaluates it to, such as $FE0100.
    private static uint Pc(DapTestClient client)
    {
        string result = client.Request("evaluate", new JsonObject { ["expression"] = "PC" }).String("result") ?? "";
        return Convert.ToUInt32(result.TrimStart('$').Split(' ')[0], 16);
    }

    /// <summary>
    ///  The boot ROM's source beside the host maps the running ROM when it builds the same bytes: the launch stops at
    ///  the reset entry in <c>BootRom.Kernel.asm</c>, the source's names evaluate, and its lines take breakpoints. The
    ///  ROM is the source's own build, which its digest pins to revision H, so CI needs no dump.
    /// </summary>
    [TestMethod]
    public void BootRomSourceMapsTheRom()
    {
        string sources = Path.Join(AppContext.BaseDirectory, "Sdk", "Roms", "Lisa");
        string kernel = Path.Join(sources, "BootRom.Kernel.asm");
        byte[] boot = LisaDebugTarget.AssembleBootRom(Path.Join(sources, "BootRom.asm")).Sections[0].Bytes.ToArray();
        string folder = RomFolder(boot);
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "lisa",
                ["romDirectory"] = folder,
                ["stopOnEntry"] = true
            });

            // The reset entry's first instruction, and the line after it.
            string[] lines = File.ReadAllLines(kernel);
            int reset = Array.IndexOf(lines, ".proc Reset") + 1;
            int first = reset;
            while (!lines[first].StartsWith("    move.w", StringComparison.Ordinal)) { first++; }

            first++;
            JsonObject set = client.Request("setBreakpoints", new JsonObject
            {
                ["source"] = new JsonObject { ["path"] = kernel },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = first + 1 })
            });

            (set["breakpoints"]?[0]?["verified"]?.GetValue<bool>()).Should().BeTrue();
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            Pc(client).Should().Be(0xFE_00F6);
            Top(client).Should().Be((Path.GetFullPath(kernel), first));
            client.Request("evaluate", new JsonObject { ["expression"] = "JumpTable" })
                .String("result").Should().StartWith("$FE0080");

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("breakpoint");
            Top(client).Should().Be((Path.GetFullPath(kernel), first + 1));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Retrocore Memory's requests show a 64K window of the 68000's space: the one its reference is in, such as the
    ///  boot ROM's at $FE0000, with every address an offset in it, so its labels, listing and inspector give the ROM's
    ///  source names at their offsets, find searches from an offset and the map covers the window.
    /// </summary>
    [TestMethod]
    public void MemoryRequestsShowAWindowOfTheSpace()
    {
        string sources = Path.Join(AppContext.BaseDirectory, "Sdk", "Roms", "Lisa");
        byte[] boot = LisaDebugTarget.AssembleBootRom(Path.Join(sources, "BootRom.asm")).Sections[0].Bytes.ToArray();
        string folder = RomFolder(boot);
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "lisa",
                ["romDirectory"] = folder,
                ["stopOnEntry"] = true
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            JsonObject Ask(string command, JsonObject arguments)
            {
                arguments["memoryReference"] = "0xFE0000";
                return client.Request(command, arguments);
            }

            JsonNode? cpu = client.Request("retro/memoryBanks", []).Array("banks")?[0];
            cpu.Int("addressDigits").Should().Be(6, "the editor shows the 68000's addresses in six digits");
            cpu.String("reads").Should().Be("$000000-$FFFFFF");

            JsonArray labels = Ask("retro/memory/labels", []).Array("labels") ?? [];
            labels.Should().Contain(label => label.String("name") == "Reset" && label.Int("address") == 0x00F6);
            labels.Should().Contain(label => label.String("name") == "JumpTable" && label.Int("address") == 0x0080);
            labels.Should().OnlyContain(label => label.Int("address") >= 0 && label.Int("address") < 0x10000);

            JsonObject listing = Ask("retro/memory/listing", new JsonObject { ["address"] = 0x00F6, ["count"] = 2 });
            JsonNode? line = listing.Array("lines")?[0];
            line.Int("address").Should().Be(0x00F6);
            line.String("label").Should().Be("Reset");
            line.String("kind").Should().Be("code");
            line.String("text").Should().StartWith("MOVE.W", "the reset entry starts with a move.w");
            line.String("path").Should().EndWith("BootRom.Kernel.asm");

            JsonObject inspected = Ask("retro/memory/inspect", new JsonObject { ["address"] = 0x0080 });
            inspected.Int("address").Should().Be(0x0080);
            inspected.String("label").Should().Be("JumpTable");

            JsonObject found = Ask("retro/memory/find", new JsonObject { ["pattern"] = "MOVE.W *", ["from"] = 0x00F8 });
            found.Int("address").Should().BeInRange(0x00F8, 0xFFFF, "the search starts at its offset in the window");

            JsonArray areas = Ask("retro/memory/map", []).Array("areas") ?? [];
            areas[0].Int("start").Should().Be(0);
            areas.Sum(area => area.Int("length") ?? 0).Should().Be(0x10000);

            client.Fails("retro/memory/listing", new JsonObject { ["memoryReference"] = "0x1000000", ["address"] = 0 })
                .Should().Contain("outside the CPU's addresses");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Writes a folder of chips named as MAME's are, all in one folder: the boot ROM split into its high and low
    ///  bytes, a synthetic video PROM, COP firmware that turns the power on at once, and an idle floppy controller.
    /// </summary>
    /// <param name="boot">The boot ROM, or null for the synthetic one.</param>
    /// <returns>The folder, which the caller deletes.</returns>
    internal static string RomFolder(byte[]? boot = null)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-lisa-").FullName;
        boot ??= LisaBusTests.Rom(Program);
        byte[] high = new byte[boot.Length / 2], low = new byte[boot.Length / 2];
        for (int index = 0; index < high.Length; index++)
        {
            high[index] = boot[2 * index];
            low[index] = boot[(2 * index) + 1];
        }

        File.WriteAllBytes(Path.Join(folder, "341-0175-h"), high);
        File.WriteAllBytes(Path.Join(folder, "341-0176-h"), low);
        File.WriteAllBytes(Path.Join(folder, "341-0229-a.rom"), LisaVideoProms.Synthetic);
        File.WriteAllBytes(Path.Join(folder, "341-0064a.u9f"), LisaVideoProms.PowerOnCop);
        File.WriteAllBytes(Path.Join(folder, "341-0290-b"), LisaVideoProms.IdleFloppy);
        File.WriteAllBytes(Path.Join(folder, "341-0172-a"), LisaVideoProms.IdleFloppyState);
        return folder;
    }
}
