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
///  Verifies the SDK's native source for the Macintosh 128K's and 512K's ROM, <c>Rom64K.asm</c>, and the debugger's use
///  of it.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins the source's bytes, so no ROM is needed. With MAME's <c>mac128k</c> and <c>mac512k</c> sets in
///   <c>RETROCORE_MAC_ROMS</c>, the build also compares byte for byte, which names the first difference.
///  </para>
/// </remarks>
[TestClass]
public sealed class Mac64KRomSourceTests
{
    private const uint RomOrigin = 0x40_0000;

    private const string Source = "Rom64K";

    private static string SourceFolder => Path.Join(AppContext.BaseDirectory, "Sdk", "Roms", "Macintosh");

    /// <summary>
    ///  The source assembles without diagnostics to each Macintosh's ROM.
    /// </summary>
    /// <param name="model">The source's <c>MODEL</c>.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow(128, "13FE8312CF6167A2BB4351297B48CC1EE29C523B788E58270434742BFEDA864C")]
    [DataRow(512, "FE6A1CEFF5B3EEFE32F20EFEA967CDF8CD4CADA291EDE040600E7F6C9E2DFC0E")]
    public void SourceMatchesItsDigest(int model, string hash)
    {
        AssemblyResult result = Assemble(model);
        result.Diagnostics.Should().BeEmpty();
        ReadOnlyMemory<byte> bytes = MacDebugTarget.RomBytes(result);
        bytes.Length.Should().Be(MacModel.Mac512K.RomSize);
        Convert.ToHexString(SHA256.HashData(bytes.Span)).Should().Be(hash);
    }

    /// <summary>
    ///  With the dump, the source compares byte for byte.
    /// </summary>
    /// <param name="model">The source's <c>MODEL</c>.</param>
    [TestMethod]
    [DataRow(128)]
    [DataRow(512)]
    public void SourceMatchesTheDump(int model)
    {
        ReadOnlySpan<byte> expected = MacRoms.Load64KDumpOrSkip(model);
        ReadOnlySpan<byte> actual = MacDebugTarget.RomBytes(Assemble(model)).Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(actual.Length, $"the first difference is at ${RomOrigin + (uint)first:X6}");
    }

    /// <summary>
    ///  The source beside the host maps the running ROM: the launch stops at the reset entry in
    ///  <c>Rom64K.Start.asm</c>, the source's names evaluate, and its lines take breakpoints. The ROM is the source's own
    ///  build, so CI needs no dump.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="model">The source's <c>MODEL</c>.</param>
    [TestMethod]
    [DataRow("mac128k", 128)]
    [DataRow("mac512k", 512)]
    public void SourceMapsTheRom(string machine, int model)
    {
        string start = Path.GetFullPath(Path.Join(SourceFolder, "Rom64K.Start.asm"));
        AssemblyResult assembled = Assemble(model);
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new() { ["machine"] = machine, ["roms"] = "sdk", ["stopOnEntry"] = true });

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
            .String("result").Should().StartWith($"${assembled.Symbols["FindStartupDisk"]:X6}");

        client.Request("continue", new() { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint");
        Top(client).Should().Be((start, line));
    }

    /// <summary>
    ///  Each routine that runs in a startup keeps the registers that the source says. Most run before there is a stack,
    ///  and so return through an address register, where the debugger's own check of <c>Keeps:</c>, which follows calls,
    ///  doesn't see them. The ROM runs to its search for a startup disk; one with a wrong byte fails its checksum and
    ///  draws the sad Macintosh.
    /// </summary>
    /// <param name="model">The source's <c>MODEL</c>.</param>
    /// <param name="isRight">Whether the ROM is as it should be.</param>
    [TestMethod]
    [DataRow(128, true)]
    [DataRow(512, true)]
    [DataRow(512, false)]
    public void RoutinesKeepWhatTheirSourceSays(int model, bool isRight)
    {
        // Each routine and the address register it returns through, or 7 for the stack.
        Dictionary<string, int> routines = new()
        {
            ["TestRom"] = 6,
            ["ClearScreen"] = 6,
            ["SoundBell"] = 6
        };

        AssemblyResult assembled = Assemble(model);
        byte[] rom = MacDebugTarget.RomBytes(assembled).ToArray();
        if (isRight)
        {
            routines.Add("TestMemory", 6);
            routines.Add("TestPattern", 5);
            foreach (string routine in (string[])["SetVectors", "Enqueue", "ShowCursor", "HideCursor", "MoveCursor"])
            {
                routines.Add(routine, 7);
            }
        }
        else
        {
            rom[^1] ^= 1;
            routines.Add("DrawIcon", 6);
            routines.Add("DrawFace", 6);
        }

        MacintoshMachine machine = new(model == 128 ? MacModel.Mac128K : MacModel.Mac512K, rom);
        MacRomContractChecker checker = new(machine, assembled, routines);
        checker.RunTo(isRight ? "FindStartupDisk" : "ShowFailure::Count");
        checker.Returned.Should().BeEquivalentTo(routines.Keys);
        checker.Unfinished.Should().BeEmpty();
    }

    /// <summary>
    ///  The Toolbox's managers' routines keep what they say while a program calls them.
    /// </summary>
    [TestMethod]
    public void ManagersKeepWhatTheirSourceSays()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.Mac512K);
        DiskCopyImage image = MacRoms.LoadDiskOrSkip("system-1.1.img");
        string[] modules =
        [
            "Memory", "BlockMove", "Utilities", "Resources", "Segments", "ToolEvents", "Windows", "Menus", "Controls",
            "Dialogs", "HandleCalls", "Desk", "TextEdit", "Packages"
        ];

        // These leave something on the stack for their caller, or go on into a program or a package. One ends a routine that
        // another has started.
        string[] names =
        [
            .. modules.SelectMany(module => MacPlusRomSourceTests.EntriesWithKeeps("Rom64K", module)).Except([
                "EnterForZone::RestoreRegisters", "PushRegion", "StopIfEmpty", "SetUpFolding", "EnterForPointer",
                "EnterForHandle", "EnterForZone", "ExitWithResult", "GetMasterPointer", "UseControlPort", "BeginCall",
                "PushDrawnBox", "BeginDialogCall", "LoadSeg", "CallPackage", "NoProcedure"
            ])
        ];

        Dictionary<string, int> routines = names.ToDictionary(name => name, _ => 7);
        MacRomContractChecker checker = new(machine, Assemble(), routines);
        machine.Bus.Drives.Internal.Insert(DiskCopyImage.Create("", image.Data.ToArray(), [], image.FormatByte));

        // What the ROM's table has before a System changes it: the disk's first read is its start.
        machine.Run(3 * MacintoshMachine.ClocksPerSecond);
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
        calls.UseDialogs();
        calls.UseScrap();
        calls.UseAccessories();
        checker.Unfinished.Should().BeEmpty();

        // System 1.1 has its own of the first two, and nothing calls the third.
        names.Except(checker.Returned).Should().BeEquivalentTo(
            "SetGrowZoneRoutine", "SetGrowZoneRoutine::SetApplLimitRoutine", "IsItemEnabled");
    }

    /// <summary>
    ///  QuickDraw and the Font Manager do what the source says, as for the Macintosh Plus's ROM. Each routine keeps what
    ///  the source says all the while.
    /// </summary>
    [TestMethod]
    public void DrawingKeepsWhatItsSourceSays()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.Mac512K);
        DiskCopyImage image = MacRoms.LoadDiskOrSkip("system-1.1.img");

        // Two leave something on the stack for their caller.
        string[] names =
        [
            .. MacPlusRomSourceTests.DrawingModules
                .SelectMany(module => MacPlusRomSourceTests.RoutinesWithKeeps("Rom64K", module))
                .Except(["PushVerbPattern", "StartRegionMask"])
        ];

        MacRomContractChecker checker = new(machine, Assemble(), names.ToDictionary(name => name, _ => 7));
        machine.Bus.Drives.Internal.Insert(DiskCopyImage.Create("", image.Data.ToArray(), [], image.FormatByte));
        machine.Run(3 * MacintoshMachine.ClocksPerSecond);
        MacManagerCalls calls = new(machine, checker);
        calls.Start(calls.ReadVectors());
        checker.Forget();
        MacPlusRomSourceTests.Draw(new(machine, checker), machine);
        checker.Unfinished.Should().BeEmpty();

        // The first is only for a thin line straight down, which isn't drawn here. The others aren't for drawing.
        names.Except(checker.Returned).Should().BeEquivalentTo("MaskAt", "HiWord", "LoWord");
    }

    /// <summary>
    ///  The drivers' and the interrupts' routines keep what they say, and do what their calls ask.
    /// </summary>
    [TestMethod]
    public void DriversKeepWhatTheirSourceSays()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.Mac512K);
        string[] modules =
        [
            "Sound", "SonyDriver", "SonyDrives", "SonySectors", "Serial", "SerialCalls", "Devices", "Keyboard",
            "Interrupts"
        ];

        // Those left out wait with a timer's interrupt, or return to another place than they were called from.
        string[] names =
        [
            .. modules.SelectMany(module => MacPlusRomSourceTests.EntriesWithKeeps(Source, module)).Except([
                "WaitWithTimer", "MoveHeads", "FindTrack0", "FindSpeeds"
            ])
        ];

        Dictionary<string, int> routines = names.ToDictionary(name => name, _ => 7);
        MacRomContractChecker checker = new(machine, Assemble(), routines);

        // The ROM reads the disk's first two blocks, and goes to the second word: BRA to itself.
        byte[] data = new byte[800 * DiskCopyImage.SectorSize];
        ((byte[])[0x4C, 0x4B, 0x60, 0xFE]).CopyTo(data, 0);
        data.AsSpan(790 * DiskCopyImage.SectorSize, DiskCopyImage.SectorSize).Fill(0x5A);
        machine.Bus.Drives.Internal.Insert(DiskCopyImage.Create("", data, [], 0x02));
        machine.Bus.Drives.HasExternal = true;
        byte[] empty = new byte[800 * DiskCopyImage.SectorSize];
        machine.Bus.Drives.External.Insert(DiskCopyImage.Create("", empty, [], 0x02));
        checker.RunFor(6 * MacintoshMachine.ClocksPerSecond);
        MacManagerCalls calls = new(machine, checker);

        // The machine may just be in an interrupt's routine.
        while (machine.Processor.Registers.ProgramCounter != 0x1_0002) { checker.Step(); }
        (machine.Processor.Registers.StatusRegister & 0x700).Should().Be(0);
        calls.UseSound();
        calls.UseSerialPorts();
        calls.UseDisks();
        calls.RemoveDisks();
        checker.Running.Should().Be(0);
        checker.Returned.Should().BeEquivalentTo(names);
    }

    /// <summary>
    ///  Assembles the source.
    /// </summary>
    /// <param name="model">The source's <c>MODEL</c>, 128 or 512.</param>
    /// <returns>The result.</returns>
    internal static AssemblyResult Assemble(int model = 512) =>
        MacDebugTarget.AssembleRom64K(Path.Join(SourceFolder, $"{Source}.asm"), model);

    // The top frame's source file and line.
    private static (string? Path, int? Line) Top(DapTestClient client)
    {
        JsonNode? top = client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"]?[0];
        return ((string?)top?["source"]?["path"], (int?)top?["line"]);
    }
}
