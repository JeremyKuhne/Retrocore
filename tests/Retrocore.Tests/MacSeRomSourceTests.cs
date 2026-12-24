// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug;
using Retrocore.Debug.Language;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native sources for the chips of the Macintosh SE, SE FDHD and Classic, <c>SeRom.asm</c>
///  and <c>AdbTransceiver.asm</c>, and the debugger's use of them.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins each source's bytes, so no dump is needed. With MAME's <c>macse</c>, <c>macsefd</c>
///   and <c>macclasc</c> sets in <c>RETROCORE_MAC_ROMS</c>, they also compare byte for byte, which names the first
///   difference, but for the Macintosh Classic's: its source has all of the ROM but the startup disk in it, and sums
///   of its own.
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
        "Scsi", "TimeManager", "Sound", "SonyDriver", "SonyDrives", "DriveIcons", "SonySectors", "SonyWriting",
        "SonyFormatting", "HardDisk20", "Serial", "SerialCalls"
    ];

    /// <summary>
    ///  The ROM's source assembles without diagnostics to Apple's bytes.
    /// </summary>
    /// <param name="id">The machine, in <see cref="MacRomSources"/>.</param>
    /// <param name="digest">The bytes' SHA-256.</param>
    [TestMethod]
    [DataRow("macse", "0DEA05180E66FDDB5F5577C89418DE31B97E2D9DC6AFFE84871B031DF8245487")]
    [DataRow("macsefdhd", "BB0CB4786E2E004B701DDA9BEC475598BC82A4F27EB7B11E6B78DFCEE1434F71")]
    [DataRow("macclassic", "0818CDC555D22117418457C013FB36884FD2D313CEEA4B31BC4ECAE62A2E9A90")]
    public void RomMatchesItsDigest(string id, string digest)
    {
        AssemblyResult result = MacRomSources.Assembled(id);
        result.Diagnostics.Should().BeEmpty();
        ReadOnlyMemory<byte> bytes = MacDebugTarget.RomBytes(result);
        bytes.Length.Should().Be(MacRomSources.Model(id).RomSize);
        Convert.ToHexString(SHA256.HashData(bytes.Span)).Should().Be(digest);
    }

    /// <summary>
    ///  With the dump, the ROM's source compares byte for byte.
    /// </summary>
    /// <param name="id">The machine, in <see cref="MacRomSources"/>.</param>
    [TestMethod]
    [DataRow("macse")]
    [DataRow("macsefdhd")]
    [DataRow("macclassic")]
    public void RomMatchesTheDump(string id)
    {
        MacModel model = MacRomSources.Model(id);
        ReadOnlySpan<byte> expected = MacRoms.LoadSeDumpOrSkip(model);
        ReadOnlySpan<byte> actual = MacDebugTarget.RomBytes(MacRomSources.Assembled(id)).Span;
        if (model.IsClassic)
        {
            MacDebugTarget.IsBuildOf(expected, actual, model).Should().BeTrue();
            byte[] other = [.. actual];
            other[0x3_FFFF] ^= 1;
            MacDebugTarget.IsBuildOf(expected, other, model).Should().BeFalse("the first half's last byte counts");
            return;
        }

        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(actual.Length, $"the first difference is at ${RomOrigin + (uint)first:X6}");
    }

    /// <summary>
    ///  The sums in the header of the Macintosh Classic's ROM, which its self-tests check, are those of the source's
    ///  build: the first half's words after the first sum, and its even and odd bytes with the places of all three left
    ///  out.
    /// </summary>
    [TestMethod]
    public void ClassicSumsAreRight()
    {
        const int Half = 0x4_0000;
        const int ChipSums = 0x30;
        ReadOnlySpan<byte> rom = MacDebugTarget.RomBytes(MacRomSources.Assembled("macclassic")).Span;
        uint words = 0, even = 0, odd = 0;
        for (int index = 4; index < Half; index += 2)
        {
            words += BinaryPrimitives.ReadUInt16BigEndian(rom[index..]);
            if (index is >= ChipSums and < ChipSums + 8) { continue; }
            even += rom[index];
            odd += rom[index + 1];
        }

        BinaryPrimitives.ReadUInt32BigEndian(rom).Should().Be(words);
        BinaryPrimitives.ReadUInt32BigEndian(rom[ChipSums..]).Should().Be(even);
        BinaryPrimitives.ReadUInt32BigEndian(rom[(ChipSums + 4)..]).Should().Be(odd);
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
    /// <param name="id">The machine, in <see cref="MacRomSources"/>.</param>
    [TestMethod]
    [DataRow("macse")]
    [DataRow("macsefdhd")]
    [DataRow("macclassic")]
    public void StartupKeepsWhatItsSourceSays(string id)
    {
        ReadOnlySpan<byte> rom = MacDebugTarget.RomBytes(MacRomSources.Assembled(id)).Span;
        MacintoshMachine machine = new(MacRomSources.Model(id), rom, transceiver: MacRoms.LoadTransceiver());
        MacRomContractChecker checker = CheckStartup(machine, out List<string> names, id);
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
    private static MacRomContractChecker CheckStartup(
        MacintoshMachine machine,
        out List<string> names,
        string id = "macse")
    {
        string[] withoutStack = ["DrawDigits", "DrawFace", "DrawIcon", "DrawHappyMac", "SetErrorVectors"];
        names = MacRomSources.Entries(id, "Start", "SelfTest", "ScsiStart", "Bell");

        return new(machine, MacRomSources.Assembled(id), names.ToDictionary(name => name, name => withoutStack.Contains(name) ? 6 : 7));
    }

    /// <summary>
    ///  Steps until the ROM goes to the program of a disk.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="checker">What runs it.</param>
    internal static void RunToProgram(MacintoshMachine machine, MacRomContractChecker checker)
    {
        const uint RomStart = 0x40_0000;
        ulong limit = machine.Clock + 60UL * MacintoshMachine.ClocksPerSecond;
        while (machine.Processor.Registers.ProgramCounter >= RomStart)
        {
            if (machine.Clock >= limit) { Assert.Fail("The disk's program did not start within a minute."); }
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
    /// <param name="id">The machine, in <see cref="MacRomSources"/>.</param>
    [TestMethod]
    [DataRow("macse")]
    [DataRow("macsefdhd")]
    [DataRow("macclassic")]
    public void DriversKeepWhatTheirSourceSays(string id)
    {
        // Those left out wait with a timer's interrupt, or return to another place than they were called from. That is so
        // for the SCSI Manager's calls, which have the caller's address in a frame.
        string[] names =
        [
            .. MacRomSources.Entries(id, s_drivers).Except([
                "ScsiInstall", "ScsiStatus", "ScsiReset", "ScsiGet", "ScsiSelect", "ScsiCommand", "ScsiReadData",
                "ScsiWriteData", "ScsiComplete", "ScsiReadMessage", "ScsiSendMessage", "BeginScsiCall", "WaitWithTimer",
                "MoveHeads", "FindTrack0", "FindSpeeds"
            ])
        ];

        MacintoshMachine machine = MacRoms.LoadMachine(MacRomSources.Model(id));
        MacRomContractChecker checker = new(
            machine,
            MacRomSources.Assembled(id),
            names.ToDictionary(name => name, _ => 7));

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
        // measured. The SE FDHD's status calls are for HighDensityDisksKeepWhatTheirSourceSays.
        string[] unused = ["SendScsiMessage", "WaitForFree", "SkipToPhase", "FreeCache", "PointToDrive", "MeasureSpeed", "WaitPulse"];
        string[] later = id == "macse" ? [] : ["ListFormats", "GetController"];
        names.Except(checker.Returned).Should().BeEquivalentTo([.. unused, .. later]);
    }

    /// <summary>
    ///  The Macintosh SE FDHD's driver formats a 1.4 MB disk, writes and reads it, and says what its drives and disks are,
    ///  and its routines for the SWIM keep what they say. It starts from such a disk too.
    /// </summary>
    [TestMethod]
    public void HighDensityDisksKeepWhatTheirSourceSays()
    {
        const string Id = "macsefdhd";
        List<string> swim = MacRomSources.Entries(Id, "SwimDrives", "MfmSectors");
        string[] names = [.. swim, "ListFormats", "GetController"];
        MacintoshMachine machine = MacRoms.LoadMachine(MacModel.MacSEFdhd);
        MacRomContractChecker checker = new(
            machine,
            MacRomSources.Assembled(Id),
            names.ToDictionary(name => name, _ => 7));

        byte[] data = new byte[2880 * DiskCopyImage.SectorSize];
        ((byte[])[0x4C, 0x4B, 0x60, 0xFE, 0, 0, 0x44]).CopyTo(data, 0);
        machine.Bus.Drives.Internal.Insert(Disk35Disk.Load(data));
        machine.Bus.Drives.HasExternal = true;
        Disk35Disk blank = Disk35Disk.Blank(Disk35Format.Mfm1440);
        machine.Bus.Drives.External.Insert(blank);
        checker.RunFor(10 * MacintoshMachine.ClocksPerSecond);
        RunToProgram(machine, checker);
        MacManagerCalls calls = new(machine, checker);
        checker.Step();
        calls.UseHighDensityDisk(drive: 2);
        checker.Unfinished.Should().BeEmpty();
        names.Except(checker.Returned).Should().BeEmpty();
    }

    /// <summary>
    ///  The routines that only the Macintosh Classic's ROM has keep what they say: opening its drivers, the
    ///  brightness, the disk in the ROM, which only a dump has, and the digest of a server's program. The start from a
    ///  server is followed to AppleTalk; <see cref="MacLocalTalkTests"/> has the rest.
    /// </summary>
    [TestMethod]
    public void ClassicDriversKeepWhatTheirSourceSays()
    {
        const string Id = "macclassic";

        // The end of a call to the disk's driver goes on to the Device Manager.
        string[] own =
        [
            .. MacRomSources.Entries(Id, "ClassicStart", "Brightness", "RomDisk", "Digest").Except(["EndRomDiskCall"])
        ];

        string[] network = [.. MacRomSources.Entries(Id, "NetStart", "AppleTalkStart", "StartImage", "CLibrary")];
        MacintoshMachine machine = MacRoms.LoadMachine(MacModel.MacClassic);
        MacRomContractChecker checker = new(
            machine,
            MacRomSources.Assembled(Id),
            own.Concat(network).ToDictionary(name => name, _ => 7));

        // The keys that ask for the disk in the ROM. The program is the other disk's.
        machine.Bus.Drives.Internal.Insert(LoopDisk());
        checker.RunFor(3 * MacintoshMachine.ClocksPerSecond);
        MacKey[] keys = [MacKey.Command, MacKey.Option, MacKey.X, MacKey.O];
        foreach (MacKey key in keys) { machine.Bus.Keyboard.Press(key); }
        checker.RunTo("StartFromDisk");
        foreach (MacKey key in keys) { machine.Bus.Keyboard.Release(key); }
        RunToProgram(machine, checker);
        MacManagerCalls calls = new(machine, checker);
        checker.Step();
        calls.UseBrightness();
        byte[]? disk = calls.UseRomDisk();
        if (disk is not null)
        {
            const int VolumeName = (2 * DiskCopyImage.SectorSize) + 36;
            disk.AsSpan(VolumeName, 10).SequenceEqual("\u0009Boot Disk"u8).Should().BeTrue();
        }

        // As a separate program for Snefru has it, with one pass, the first two tables and the length in each block.
        byte[] program = [.. Enumerable.Range(0, 1000).Select(index => (byte)(index * 7))];
        Convert.ToHexString(calls.MakeDigest(program)).Should().Be("69A0653C91E822587E1940BD81974661");
        checker.Unfinished.Should().BeEmpty();

        // Nothing closes the drivers or calls the last one here, and no block of the ROM's disk is kept inverted.
        string[] unused = ["CloseScreen", "CloseRomDisk", "CopyOpposite", "FindHashTables"];
        string[] withDisk =
        [
            "MakeRomDrive", "UnpackRows", "UnpackFrequent", "EndRomDiskCalls", "EjectRomDisk", "GetRomDriveInfo",
            "FindRomDrive", "GiveOpenedValue"
        ];

        own.Except(checker.Returned).Should().BeEquivalentTo(disk is null ? unused.Concat(withDisk) : unused);

        // <NetStartSettings>: AppleTalk, and the bit that turns the start from a server on.
        ((byte[])[0, 1, 0, 0x80]).CopyTo(machine.Bus.RealTimeClock.Ram[4..]);
        machine.Bus.Drives.Internal.Eject();
        machine.PressReset();
        checker.RunTo("OpenMpp");
        checker.Unfinished.Should().Equal("GetNetBlocks", "FindNetDriver", "InstallAppleTalkStart");
        network.Intersect(checker.Returned).Should().BeEquivalentTo(
            "InstallNetStart", "CopyNetStartSettings", "GetNetStartSettings", "MakeNetDrive", "CopySettingsPieces",
            "ReadSettingsPieces", "AddNetDrive", "ClearBytes", "NewPointer", "NewClearSystemPointer", "DisposePointer");
    }

    /// <summary>
    ///  The Macintosh Classic's self-tests for burning in run to their end, and keep what they say. Only that of the
    ///  SWIM finds a failure: it wants a parameter back without a bit that it has written, which this chip keeps.
    /// </summary>
    [TestMethod]
    public void BurnInTestsKeepWhatTheirSourceSays()
    {
        const string Id = "macclassic";
        const int Mark = 0xC8;
        const int RoundsLeft = 0xCC;
        const int Tests = 0xCE;
        const int Failed = 0xD0;
        const int DiskController = 1 << 8;

        // These two are the ends of interrupts, which nothing calls.
        string[] names =
        [
            .. MacRomSources.Entries(Id, "BurnIn").Except(["CountSerialInterrupt", "CountViaInterrupts"])
        ];

        MacintoshMachine machine = MacRoms.LoadMachine(MacModel.MacClassic);
        MacRomContractChecker checker = new(
            machine,
            MacRomSources.Assembled(Id),
            names.ToDictionary(name => name, _ => 7));

        // One round of all eight.
        "chin"u8.CopyTo(machine.Bus.RealTimeClock.Ram[Mark..]);
        machine.Bus.RealTimeClock.Ram[RoundsLeft + 1] = 1;
        machine.Bus.RealTimeClock.Ram[Tests] = 0xFF;

        // Goes on from the test of the connector's line, 32 bytes before the end of what it is for, as if the line were
        // low: past the branch.
        uint asked = checker.AddressOf("TestHardware::JumperRead") - 32;
        checker.RunTo(asked);
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = asked + 2 };
        checker.RunTo("TestMonitor");
        names.Except(checker.Returned).Should().BeEmpty();
        BinaryPrimitives.ReadUInt16BigEndian(machine.Bus.RealTimeClock.Ram[Failed..]).Should().Be(DiskController);
    }

    /// <summary>
    ///  The source passes the editor's lint as the later ROMs too. The editor itself checks it as the Macintosh SE's.
    /// </summary>
    /// <param name="id">The machine, in <see cref="MacRomSources"/>.</param>
    [TestMethod]
    [DataRow("macsefdhd")]
    [DataRow("macclassic")]
    public void LaterSourceIsClean(string id)
    {
        AssemblyResult result = MacRomSources.Assembled(id);
        SourceMapModule module = new(result, MacMemoryArea.Rom);
        DocumentationResolver resolver = new(
            module.Documentation,
            [],
            isDirective: name => DirectiveDocs.Describe(name) is not null,
            isInstruction: InstructionDocs.IsMnemonic);

        resolver.Lint(
                [.. new AnalysisLint().Check(result, module.Documentation), .. AssemblyLint.Warnings(result)],
                [.. DocumentationRules.AnalysisRules, .. DocumentationRules.AssemblerRules])
            .Select(problem => $"{Path.GetFileName(problem.Path)}:{problem.Line + 1}: {problem.Text}")
            .Should().BeEmpty();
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

    /// <summary>
    ///  Makes a disk that the ROM starts from: it reads the first two blocks, and goes to the second word, BRA to
    ///  itself, for a version of $44. A sector near the end has $5A for the disk driver's calls.
    /// </summary>
    /// <returns>The disk.</returns>
    internal static DiskCopyImage LoopDisk()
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
