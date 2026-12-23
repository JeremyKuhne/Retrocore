// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;
using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native source for the Macintosh Plus's ROM, <c>PlusRom.asm</c>, which is being written from the
///  ROM's start on, and the debugger's use of it.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins what the source has so far, so no ROM is needed. With MAME's <c>macplus</c> set in
///   <c>RETROCORE_MAC_ROMS</c>, the build also compares byte for byte, which names the first difference.
///  </para>
/// </remarks>
[TestClass]
public sealed class MacPlusRomSourceTests
{
    // The length and SHA-256 of the part of revision 3, 342-0341-C and 342-0342-B interleaved, that the source has.
    private const int SourceLength = 0x2C50;
    private const string SourceHash = "58A7149B609985F531465E533746FBE7A9BD1153B9C44167C18F20B6839B75D6";

    private const uint RomOrigin = 0x40_0000;

    private static string SourceFolder => Path.Join(AppContext.BaseDirectory, "Sdk", "Roms", "Macintosh");

    /// <summary>
    ///  The source assembles without diagnostics to the ROM's first bytes.
    /// </summary>
    [TestMethod]
    public void SourceMatchesItsDigest()
    {
        AssemblyResult result = Assemble();
        result.Diagnostics.Should().BeEmpty();
        ReadOnlyMemory<byte> bytes = MacDebugTarget.PlusRomBytes(result);
        bytes.Length.Should().Be(SourceLength);
        Convert.ToHexString(SHA256.HashData(bytes.Span)).Should().Be(SourceHash);
    }

    /// <summary>
    ///  With the dump, the source compares byte for byte.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheDump()
    {
        ReadOnlySpan<byte> expected = MacRoms.LoadMachineOrSkip(MacModel.MacPlus).Bus.Rom;
        ReadOnlySpan<byte> actual = MacDebugTarget.PlusRomBytes(Assemble()).Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(actual.Length, $"the first difference is at ${RomOrigin + (uint)first:X6}");
    }

    /// <summary>
    ///  The source beside the host maps the Macintosh Plus's and the 512K enhanced's running ROM when that starts with
    ///  the same bytes: the launch stops at the reset entry in <c>PlusRom.Start.asm</c>, the source's names evaluate,
    ///  and its lines take breakpoints. The ROM is the source's own build, so CI needs no dump.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="model">The launch's <c>model</c>.</param>
    [TestMethod]
    [DataRow("macplus", "")]
    [DataRow("mac512k", "512ke")]
    public void SourceMapsTheRom(string machine, string model)
    {
        string start = Path.GetFullPath(Path.Join(SourceFolder, "PlusRom.Start.asm"));
        AssemblyResult assembled = Assemble();
        string folder = RomFolder(MacDebugTarget.PlusRomBytes(assembled).Span);
        try
        {
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = machine,
                ["model"] = model,
                ["romDirectory"] = folder,
                ["stopOnEntry"] = true
            });

            // The entry's branch, and the first instruction of the reset's own code.
            string[] lines = File.ReadAllLines(start);
            int entry = Array.IndexOf(lines, "ResetEntry:") + 2;
            int code = Array.IndexOf(lines, "    move #INTERRUPTS_OFF,sr") + 1;
            JsonObject set = client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = start },
                ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = code })
            });

            set["breakpoints"]?[0]?["verified"]?.GetValue<bool>().Should().BeTrue();
            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            Top(client).Should().Be((start, entry));
            client.Request("evaluate", new() { ["expression"] = "FindStartupDisk" })
                .String("result").Should().StartWith($"${assembled.Symbols["FindStartupDisk"]:X6}");

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("breakpoint");
            Top(client).Should().Be((start, code));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  A ROM that differs from the source gets none of its names.
    /// </summary>
    [TestMethod]
    public void AnotherRomHasNoSource()
    {
        byte[] other = MacDebugTarget.PlusRomBytes(Assemble()).ToArray();
        other[^1] ^= 1;
        string folder = RomFolder(other);
        try
        {
            MacDebugTarget target = MacDebugTarget.Launch(new() { ["machine"] = "macplus", ["romDirectory"] = folder });
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            debug.Resolve("Ticks").Should().Be(0x16A);
            Action resolve = () => debug.Resolve("FindStartupDisk");
            resolve.Should().Throw<FormatException>();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Each routine that runs in a startup keeps the registers that the source says. Most run before there is a stack,
    ///  and so return through an address register, where the debugger's own check of <c>Keeps:</c>, which follows calls,
    ///  doesn't see them. Apple's ROM runs to its search for a startup disk; the source's own build, which needs no dump,
    ///  fails its checksum and draws the sad Macintosh.
    /// </summary>
    /// <param name="isApples">Whether the ROM is Apple's.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void RoutinesKeepWhatTheirSourceSays(bool isApples)
    {
        // Each routine and the address register it returns through, or 7 for the stack.
        Dictionary<string, int> routines = new()
        {
            ["ClearScreen"] = 6,
            ["ClockCommand"] = 5,
            ["SendClockByte"] = 6,
            ["ReceiveClockByte"] = 6,
            ["SoundBell"] = 6
        };

        AssemblyResult assembled = Assemble();
        byte[] rom = new byte[MacModel.MacPlus.RomSize];
        if (isApples)
        {
            MacRoms.LoadMachineOrSkip(MacModel.MacPlus).Bus.Rom.CopyTo(rom);
            routines.Add("TestPattern", 5);
            routines.Add("SetErrorVectors", 6);
            string[] called =
            [
                "SetVectors", "ClearQueue", "Enqueue", "ShowCursor", "HideCursor", "MoveCursor"
            ];

            foreach (string routine in called)
            {
                routines.Add(routine, 7);
            }
        }
        else
        {
            MacDebugTarget.PlusRomBytes(assembled).Span.CopyTo(rom);
            routines.Add("DrawIcon", 6);
            routines.Add("DrawFace", 6);
        }

        MacintoshMachine machine = new(MacModel.MacPlus, rom);
        MacRomContractChecker checker = new(machine, assembled, routines);
        checker.RunTo(isApples ? "FindStartupDisk" : "ShowFailure::Count");
        checker.Returned.Should().BeEquivalentTo(routines.Keys);
        checker.Running.Should().Be(0);
    }

    /// <summary>
    ///  The debugger that the programmer's switch brings up does what <em>Macintosh Technical Note</em> 38 and the source
    ///  say, and its routines keep what the source says. It needs the alerts' table, which is in the System file, so the
    ///  Finder is there first; without it the switch shows the sad Macintosh.
    /// </summary>
    [TestMethod]
    public void ScreenDebuggerObeysItsCommands()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacPlus);
        string[] names =
        [
            "FindDebugger", "MakeAlertRegions", "OpenAlertClip", "ClipToAlert", "DrawDoubleFrame", "EraseRectangle",
            "DisplayMemory", "PrintLong", "PrintWord", "PrintByte", "PrintDigit", "SetMemory", "DisplayAll",
            "DataRegister", "AddressRegister", "ProgramCounter", "StatusRegister", "ShowOrSetRegister", "DigitValue",
            "ParseAddress", "ParseNumber", "SendByte", "GetDebuggerPort", "ReceiveByte", "Dequeue", "MoveCursor"
        ];

        Dictionary<string, int> routines = names.ToDictionary(name => name, _ => 7);
        MacRomContractChecker checker = new(machine, Assemble(), routines);
        machine.Bus.Drives.Internal.Insert(MacRoms.LoadDiskOrSkip("system-1.1.img"));
        machine.Run(30 * MacintoshMachine.ClocksPerSecond);
        machine.Bus.InterruptSwitch = true;
        checker.RunTo("Exceptions", offset: 24);
        machine.Bus.InterruptSwitch = false;
        checker.RunTo("ScreenDebugger::NextKey");

        uint counter = Saved(0x40);
        counter.Should().BeInRange(RomOrigin, RomOrigin + 0x1_FFFF);

        Type("sm 60000 4849 2054 6 12345678");
        Convert.ToHexString(machine.Bus.Ram.Slice(0x6_0000, 9)).Should().Be("484920540612345678");
        Saved(0x78).Should().Be(0x6_0000);
        Saved(0x7C).Should().Be(0x6_0060, "96 bytes are shown");
        Type("");
        Saved(0x7C).Should().Be(0x6_00C0, "Return shows the next");
        Type("dm .+@60000-48492054+$20");
        Saved(0x78).Should().Be(0x6_0080, "a sum of the last address, the long at $60000 and two numbers");
        Type("td");
        Saved(0x7C).Should().Be(0x3F_FCE0);

        Type("d3 12345678");
        Saved(3 * 4).Should().Be(0x1234_5678);
        Type("a2 rd3+1");
        Saved(10 * 4).Should().Be(0x1234_5679);
        Type("d4 ra2x\b");
        Saved(4 * 4).Should().Be(0x1234_5679, "a backspace takes the last character off");
        Type("sr 2104");
        (Saved(0x44) >> 16).Should().Be(0x2104);
        Type("pc 60200");
        Saved(0x40).Should().Be(0x6_0200);
        Type("d3");
        Type("a2");
        Type("sr");
        Type("pc");

        // The program goes on at the address, with the registers as they were set: a loop.
        machine.Bus.Ram[0x6_0200] = 0x60;
        machine.Bus.Ram[0x6_0201] = 0xFE;
        Type("g", untilPrompt: false);
        checker.RunTo(0x6_0200);
        machine.Processor.Registers.D3.Should().Be(0x1234_5678);
        machine.Processor.Registers.A2.Should().Be(0x1234_5679);
        machine.Processor.Registers.StatusRegister.Should().Be(0x2104);
        checker.Returned.Should().BeEquivalentTo(routines.Keys);

        // A long of the memory that TD shows, $3FFC80 on.
        uint Saved(int offset) => BinaryPrimitives.ReadUInt32BigEndian(machine.Bus.Ram[(0xF_FC80 + offset)..]);

        // Types a command, and runs until the debugger takes another.
        void Type(string command, bool untilPrompt = true)
        {
            foreach (char character in command + "\r")
            {
                machine.Bus.Keyboard.Type(character).Should().BeTrue();
                checker.RunTo(character == '\r' ? "ScreenDebugger::Enter" : "ScreenDebugger::Capital");
            }

            if (untilPrompt) { checker.RunTo("ScreenDebugger::NextKey"); }
        }
    }

    /// <summary>
    ///  The drivers', the keyboard's and the event queue's routines keep what the source says while System 1.1 starts from
    ///  its disk and the Finder takes a key.
    /// </summary>
    [TestMethod]
    public void DriversAndEventsKeepWhatTheirSourceSays()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacPlus);
        string[] names =
        [
            "StopDriver", "UnlockDriver", "EndRequest", "CallDriver", "FindEntry", "DrvrInstall", "FindUnit",
            "AddDrive", "StartKeyboard", "SendToKeyboard", "ClearKeys", "PostEvent", "FillEvent", "OSEventAvail",
            "GetOSEvent", "RemoveEvent", "FlushEvents"
        ];

        MacRomContractChecker checker = new(machine, Assemble(), names.ToDictionary(name => name, _ => 7));
        machine.Bus.Drives.Internal.Insert(MacRoms.LoadDiskOrSkip("system-1.1.img"));
        while (machine.Clock < 30 * MacintoshMachine.ClocksPerSecond)
        {
            checker.Step();
        }

        machine.Bus.Keyboard.Type('x').Should().BeTrue();
        checker.RunTo("PostEvent");
        machine.Processor.Registers.D0.Should().Be(0x0778, "the key's code and its character");
        checker.RunTo("GetOSEvent::Done");
        checker.Returned.Should().BeEquivalentTo(names);
    }

    private static AssemblyResult Assemble() =>
        MacDebugTarget.AssemblePlusRom(Path.Join(SourceFolder, "PlusRom.asm"));

    // The top frame's source file and line.
    private static (string? Path, int? Line) Top(DapTestClient client)
    {
        JsonNode? top = client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"]?[0];
        return ((string?)top?["source"]?["path"], (int?)top?["line"]);
    }

    // Writes a ROM, or its first bytes with zeros after them, as the Macintosh Plus's two chips, which the 512K
    // enhanced's launch takes too. The caller deletes the folder.
    private static string RomFolder(ReadOnlySpan<byte> rom)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-mac-plus-").FullName;
        byte[] high = new byte[MacModel.MacPlus.RomSize / 2], low = new byte[high.Length];
        for (int index = 0; index < rom.Length; index++)
        {
            (index % 2 == 0 ? high : low)[index / 2] = rom[index];
        }

        File.WriteAllBytes(Path.Join(folder, "342-0341-c.u6d"), high);
        File.WriteAllBytes(Path.Join(folder, "342-0342-b.u8d"), low);
        return folder;
    }
}
