// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using System.Security.Cryptography;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native sources for the Macintosh SE's chips, <c>SeRom.asm</c> and <c>AdbTransceiver.asm</c>, and
///  the debugger's use of them.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins each source's bytes, so no dump is needed. With MAME's <c>macse</c> set in
///   <c>RETROCORE_MAC_ROMS</c>, they also compare byte for byte, which names the first difference.
///  </para>
/// </remarks>
[TestClass]
public sealed class MacSeRomSourceTests
{
    private const uint RomOrigin = 0x40_0000;

    private static readonly string[] s_managers =
    [
        "Segments", "Utilities", "Memory", "BlockMove", "ToolEvents", "Windows", "Menus", "Controls", "Resources",
        "Dialogs", "HandleCalls", "Numbers", "Desk", "TextEdit", "TextLines", "TextChanges", "TextStyles", "Scrap",
        "Packages", "Buttons", "ScrollBar", "MenuBar", "MenuDefinition", "RoundedWindow", "WindowDefinition",
        "Adb"
    ];

    private static readonly string[] s_drivers =
    [
        "Scsi", "TimeManager", "Sound", "SonyDriver", "SonyDrives", "DriveIcons", "SonySectors", "HardDisk20", "Serial",
        "SerialCalls"
    ];

    /// <summary>
    ///  The ROM's source assembles without diagnostics to Apple's bytes.
    /// </summary>
    [TestMethod]
    public void RomMatchesItsDigest()
    {
        AssemblyResult result = Rom;
        result.Diagnostics.Should().BeEmpty();
        ReadOnlyMemory<byte> bytes = MacDebugTarget.RomBytes(result);
        bytes.Length.Should().Be(MacModel.MacSE.RomSize);
        Convert.ToHexString(SHA256.HashData(bytes.Span)).Should().Be("0DEA05180E66FDDB5F5577C89418DE31B97E2D9DC6AFFE84871B031DF8245487");
    }

    /// <summary>
    ///  With the dump, the ROM's source compares byte for byte.
    /// </summary>
    [TestMethod]
    public void RomMatchesTheDump()
    {
        ReadOnlySpan<byte> expected = MacRoms.LoadSeDumpOrSkip();
        ReadOnlySpan<byte> actual = MacDebugTarget.RomBytes(Rom).Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(actual.Length, $"the first difference is at ${RomOrigin + (uint)first:X6}");
    }

    /// <summary>
    ///  The source of the transceiver's firmware assembles without diagnostics to the chip's bytes.
    /// </summary>
    [TestMethod]
    public void TransceiverMatchesItsDigest()
    {
        AssemblyResult result = AssembleTransceiver();
        result.Diagnostics.Should().BeEmpty();
        ReadOnlyMemory<byte> bytes = MacDebugTarget.RomBytes(result);
        bytes.Length.Should().Be(AdbTransceiver.FirmwareSize);
        Convert.ToHexString(SHA256.HashData(bytes.Span)).Should().Be("22466AE8E4C11509DCC862E85C65239EFCC780D23EDA9FD4C69BB8041CB1318E");
    }

    /// <summary>
    ///  With the dump, the source of the transceiver's firmware compares byte for byte.
    /// </summary>
    [TestMethod]
    public void TransceiverMatchesTheDump()
    {
        ReadOnlySpan<byte> expected = MacRoms.LoadTransceiverDumpOrSkip();
        ReadOnlySpan<byte> actual = MacDebugTarget.RomBytes(AssembleTransceiver()).Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(actual.Length, $"the first difference is at ${first:X3}");
    }

    /// <summary>
    ///  The source beside the host maps the running ROM: the launch stops at the reset entry in
    ///  <c>SeRom.Start.asm</c>, the source's names evaluate, and its lines take breakpoints. The ROM is the source's own
    ///  build, so CI needs no dump.
    /// </summary>
    [TestMethod]
    public void SourceMapsTheRom()
    {
        string start = MacRomSources.PathOf("SeRom.Start.asm");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new() { ["machine"] = "macse", ["roms"] = "sdk", ["stopOnEntry"] = true });

        string[] lines = File.ReadAllLines(start);
        int line = Array.IndexOf(lines, "    move #INTERRUPTS_OFF,sr") + 1;
        JsonObject set = client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = start },
            ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = line })
        });

        set["breakpoints"]?[0]?["verified"]?.GetValue<bool>().Should().BeTrue();
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        Top(client).Path.Should().Be(start);
        client.Request("evaluate", new() { ["expression"] = "FindStartupDisk" })
            .String("result").Should().StartWith($"${Rom.Symbols["FindStartupDisk"]:X6}");

        client.Request("continue", new() { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint");
        Top(client).Should().Be((start, line));
    }

    /// <summary>
    ///  Each routine that runs in a startup keeps the registers that the source says. The ROM tests the machine, gives a
    ///  disk back that it can't start from, and starts from the next one, which has a loop for a program. After the
    ///  settings name the empty second drive, it still starts from this one, as every drive of the disk's driver passes.
    ///  The ROM is the source's own build, so CI needs no dump.
    /// </summary>
    [TestMethod]
    public void StartupKeepsWhatItsSourceSays()
    {
        MacintoshMachine machine = new(MacModel.MacSE, MacDebugTarget.RomBytes(Rom).Span, transceiver: MacRoms.LoadTransceiver());
        MacRomContractChecker checker = CheckStartup(machine, out List<string> names);
        machine.Bus.Drives.Internal.Insert((DiskCopyImage)machine.Bus.Drives.Internal.CreateBlank("800K", size: null));

        // The ROM waits 15 seconds for a SCSI disk first.
        checker.RunFor(24 * MacintoshMachine.ClocksPerSecond);
        machine.Bus.Drives.Internal.Disk.Should().BeNull("the disk comes out");
        machine.Bus.Drives.Internal.Insert(LoopDisk());
        RunToProgram(machine, checker);
        checker.Unfinished.Should().BeEmpty();

        new MacManagerCalls(machine, checker).UseStartupSettings();
        machine.PressReset();
        checker.RunFor(MacintoshMachine.ClocksPerSecond);
        RunToProgram(machine, checker);
        checker.Unfinished.Should().BeEmpty();

        // The first is only for a failure, and the others for drives that aren't there or that have a driver on them.
        names.Except(checker.Returned).Should().BeEquivalentTo(
            "DrawDigits", "LeaveOutDrive", "IsHardDisk20", "IsScsiDisk");
    }

    /// <summary>
    ///  The sad Macintosh of a ROM with a wrong byte is drawn by routines that keep what the source says.
    /// </summary>
    [TestMethod]
    public void FailureKeepsWhatItsSourceSays()
    {
        byte[] rom = MacDebugTarget.RomBytes(Rom).ToArray();
        rom[^1] ^= 1;
        MacintoshMachine machine = new(MacModel.MacSE, rom, transceiver: MacRoms.LoadTransceiver());
        MacRomContractChecker checker = CheckStartup(machine, out _);
        checker.RunFor(5 * MacintoshMachine.ClocksPerSecond);
        checker.Returned.Should().Contain(["DrawFace", "DrawIcon", "DrawDigits"]);
    }

    // Checks the routines of the startup, some of which run without a stack and return through A6.
    private static MacRomContractChecker CheckStartup(MacintoshMachine machine, out List<string> names)
    {
        string[] withoutStack = ["DrawDigits", "DrawFace", "DrawIcon", "DrawHappyMac", "SetErrorVectors"];
        names = MacRomSources.Entries("macse", "Start", "SelfTest", "ScsiStart", "Bell");
        return new(machine, Rom, names.ToDictionary(name => name, name => withoutStack.Contains(name) ? 6 : 7));
    }

    // Steps until the ROM goes to the program of a disk.
    private static void RunToProgram(MacintoshMachine machine, MacRomContractChecker checker)
    {
        const uint RomStart = 0x40_0000;
        ulong limit = machine.Clock + 60UL * MacintoshMachine.ClocksPerSecond;
        while (machine.Processor.Registers.ProgramCounter >= RomStart)
        {
            machine.Clock.Should().BeLessThan(limit);
            checker.Step();
        }
    }

    /// <summary>
    ///  The Toolbox's managers' routines keep what they say while a program calls them.
    /// </summary>
    [TestMethod]
    public void ManagersKeepWhatTheirSourceSays()
    {
        // These leave something on the stack for their caller, go on into a program or a package, or return
        // through an address register.
        string[] names =
        [
            .. MacRomSources.Entries("macse", s_managers).Except([
                "SetUpFolding", "EnterForPointer", "EnterForHandle", "EnterForZone", "EnterForZone::ForBlock",
                "PaintTitle", "ExitWithResult", "GetMasterPointer",
                "PushRegion", "StopIfEmpty", "UseControlPort", "BeginCall", "PushDrawnBox", "BeginDialogCall", "EnterMath",
                "LoadSeg", "CallPackage", "NoProcedure", "ClockCommand", "SendClockByte", "ReceiveClockByte"
            ])
        ];

        MacintoshMachine machine = StartSystem();
        MacRomContractChecker checker = new(machine, Rom, names.ToDictionary(name => name, _ => 7));

        // What the ROM's vectors are before a System changes them.
        checker.RunTo("StartFromDisk");
        MacManagerCalls calls = new(machine, checker);
        calls.Start(calls.ReadVectors());
        calls.UseMemory();
        calls.UseNumbers();
        calls.UseUtilities();
        calls.UseResources();
        calls.UseWindows();
        calls.UseMenus();
        calls.UseControls();
        calls.UseText();
        calls.UseStyledText();
        calls.UseColors();
        calls.UseDialogs();
        calls.UseScrap();
        calls.UseAccessories();
        calls.UseOwnMenuBar();
        calls.UseBus();
        checker.Unfinished.Should().BeEmpty();

        // Nothing calls the first two, nothing makes a title striped, and the trap $A0BE does nothing. The next is for
        // files that no program makes. Of the bus's, nothing calls the first, the second runs in a startup,
        // the next two need a device that answers the transceiver just as a command goes out, and the last a keyboard whose
        // lights the ROM sets.
        names.Except(checker.Returned).Should().BeEquivalentTo(
            "IsItemEnabled", "MeasureUpTo",
            "SelectTitle::Stripe", "RDrvrInstallRoutine::DoNothing", "GetBufferedData",
            "CheckBus", "ClearKeys", "PutBack", "TakePollBack", "FreeKeyBuffer");
    }

    /// <summary>
    ///  QuickDraw and the Font Manager do what the source says, as for the Macintosh Plus's ROM. Each routine keeps what
    ///  the source says all the while.
    /// </summary>
    [TestMethod]
    public void DrawingKeepsWhatItsSourceSays()
    {
        // Two leave something on the stack for their caller.
        string[] names =
        [
            .. MacRomSources.Routines("macse", MacPlusRomSourceTests.DrawingModules)
                .Except(["PushVerbPattern", "StartRegionMask"])
        ];

        MacintoshMachine machine = StartSystem();
        MacRomContractChecker checker = new(machine, Rom, names.ToDictionary(name => name, _ => 7));
        checker.RunTo("StartFromDisk");
        MacManagerCalls calls = new(machine, checker);
        calls.Start(calls.ReadVectors());
        checker.Forget();
        MacPlusRomSourceTests.Draw(new(machine, checker), machine);
        checker.Unfinished.Should().BeEmpty();
        names.Except(checker.Returned).Should().BeEquivalentTo("MaskAt");
    }

    /// <summary>
    ///  The drivers', the SCSI Manager's and the Time Manager's routines keep what they say, and do what their calls ask.
    /// </summary>
    [TestMethod]
    public void DriversKeepWhatTheirSourceSays()
    {
        // Those left out wait with a timer's interrupt, or return to another place than they were called from. That is so
        // for the SCSI Manager's calls, which have the caller's address in a frame.
        string[] names =
        [
            .. MacRomSources.Entries("macse", s_drivers).Except([
                "ScsiInstall", "ScsiStatus", "ScsiReset", "ScsiGet", "ScsiSelect", "ScsiCommand", "ScsiReadData",
                "ScsiWriteData", "ScsiComplete", "ScsiReadMessage", "ScsiSendMessage", "BeginScsiCall", "WaitWithTimer",
                "MoveHeads", "FindTrack0", "FindSpeeds"
            ])
        ];

        MacintoshMachine machine = MacRoms.LoadMachine(MacModel.MacSE);
        MacRomContractChecker checker = new(machine, Rom, names.ToDictionary(name => name, _ => 7));
        machine.Bus.Drives.Internal.Insert(LoopDisk());
        machine.Bus.Drives.HasExternal = true;
        machine.Bus.Drives.External.Insert((DiskCopyImage)machine.Bus.Drives.External.CreateBlank("800K", size: null));
        machine.Bus.HardDisks[0].Mount(machine.Bus.HardDisks[0].CreateBlank("MB", 1), "disk.hda", "HDA");
        MacHardDisk20Slot hardDisk = machine.Bus.Drives.HardDisks[0];
        hardDisk.Insert((MemoryBlockDevice)hardDisk.CreateBlank("MB", 1));
        checker.RunFor(10 * MacintoshMachine.ClocksPerSecond);
        RunToProgram(machine, checker);
        MacManagerCalls calls = new(machine, checker);
        checker.Step();
        calls.UseTasks();
        calls.UseSound();
        calls.UseSerialPorts();
        calls.UseScsi(id: 0);
        calls.UseHardDisk(drive: 4, (uint)hardDisk.BlockCount);
        calls.UseDisks();
        checker.Unfinished.Should().BeEmpty();

        // Nothing calls WaitForFree, nor PointToDrive by its first entry. Nothing sends a message or ends a command early
        // here, or asks the disk's driver to give its cache back. Only the drives of a single side have their speed
        // measured.
        names.Except(checker.Returned).Should().BeEquivalentTo(
            "SendScsiMessage", "WaitForFree", "SkipToPhase",
            "FreeCache", "PointToDrive", "MeasureSpeed", "WaitPulse");
    }

    private static AssemblyResult Rom => MacRomSources.Assembled("macse");

    // A machine that starts from System 4.1.
    private static MacintoshMachine StartSystem()
    {
        MacintoshMachine machine = MacRoms.LoadMachine(MacModel.MacSE);
        DiskCopyImage image = MacRoms.LoadDiskOrSkip("system-tools-2.0.img");
        machine.Bus.Drives.Internal.Insert(DiskCopyImage.Create("", image.Data.ToArray(), [], image.FormatByte));
        machine.Run(8 * MacintoshMachine.ClocksPerSecond);
        return machine;
    }

    // A disk that the ROM starts from: it reads the first two blocks, and goes to the second word, BRA to itself, for a
    // version of $44. A sector near the end has $5A for the disk driver's calls.
    private static DiskCopyImage LoopDisk()
    {
        byte[] data = new byte[1600 * DiskCopyImage.SectorSize];
        ((byte[])[0x4C, 0x4B, 0x60, 0xFE, 0, 0, 0x44]).CopyTo(data, 0);
        data.AsSpan(1590 * DiskCopyImage.SectorSize, DiskCopyImage.SectorSize).Fill(0x5A);
        return DiskCopyImage.Create("", data, [], 0x22);
    }

    private static AssemblyResult AssembleTransceiver() =>
        MacDebugTarget.AssembleTransceiver(MacRomSources.PathOf("AdbTransceiver.asm"));

    // The top frame's source file and line.
    private static (string? Path, int? Line) Top(DapTestClient client)
    {
        JsonNode? top = client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"]?[0];
        return ((string?)top?["source"]?["path"], (int?)top?["line"]);
    }
}
