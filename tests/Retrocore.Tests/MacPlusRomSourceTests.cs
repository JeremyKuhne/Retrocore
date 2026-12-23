// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text;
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
    private const int SourceLength = 0x7E58;
    private const string SourceHash = "238E21CCF8F57D96257F72737A20E11E0C32F8C47FA3E2C515E6F9A584BC8101";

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

    /// <summary>
    ///  The File Manager's volumes do what the source says, on a flat and on a hierarchical disk: mounting puts right what
    ///  is wrong on a disk that wasn't unmounted, a disk that comes back keeps its volume, and the calls about volumes and
    ///  working directories tell what they should. The routines keep what the source says all the while.
    /// </summary>
    /// <param name="disk">The disk that the machine starts from.</param>
    /// <param name="name">The volume's name.</param>
    /// <param name="files">The files that the volume's information counts: in its root for a flat one.</param>
    [TestMethod]
    [DataRow("system-1.1.img", "System Disk", 10)]
    [DataRow("system-6.0.8-system-tools.img", "System Tools", 11)]
    public void VolumesKeepWhatTheirSourceSays(string disk, string name, int files)
    {
        const uint Program = 0x6_0000;
        const uint Block = 0x6_0100;
        const uint Name = 0x6_0200;
        const int HierarchicalCall = 0x0200;
        string[] names =
        [
            "FindInQueue", "FindVolume", "FindVolumeInDrive", "MarkVolumeChanged", "DateVolume",
            "MarkInformationChanged", "ForgetCacheBlocks", "FindDrive", "FlushCaches", "FlushVolume",
            "FlushVolumeFiles", "CheckOwnVolume", "FindCallVolume", "FindVolumeByNumber", "SetUpSearch",
            "AddSearchDirectory", "SplitVolumeName", "SetVolumeName", "CheckVolumeWritable",
            "CopyVolumeName", "SetDefaultDirectory", "SetWorkingDirectory"
        ];

        string[] flatNames = ["DisposeMap", "CheckFlatFork", "FlushFlatVolume", "RemoveVolume"];
        string[] hierarchicalNames =
        [
            "DivideUp", "FindVolumeOfDirectory", "WriteVolumeInformation", "CheckExtents", "TakeFileEntry",
            "OpenVolumeTree", "MakeWorkingDirectory", "FindWorkingDirectory", "ReportOwner",
            "ReportDirectory", "CheckDirectoryNumber"
        ];

        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacPlus);
        DiskCopyImage image = MacRoms.LoadDiskOrSkip(disk);
        byte[] data = image.Data.ToArray();
        Span<byte> information = data.AsSpan(1024, 162);
        bool isFlat = information[0] == 0xD2;
        int count = isFlat ? 12 : 86;
        BinaryPrimitives.ReadUInt16BigEndian(information[count..]).Should().Be((ushort)files);
        uint next = BinaryPrimitives.ReadUInt32BigEndian(information[30..]);

        // As a disk that was left mounted, with a wrong count and a next number that is taken.
        information[10] = 0;
        information[count + 1]++;
        BinaryPrimitives.WriteUInt32BigEndian(information[30..], 5);
        machine.Bus.Drives.Internal.Insert(DiskCopyImage.Create("", data, [], image.FormatByte));

        names = [.. names, .. isFlat ? flatNames : hierarchicalNames];
        MacRomContractChecker checker = new(machine, Assemble(), names.ToDictionary(name => name, _ => 7));
        while (machine.Clock < 45 * MacintoshMachine.ClocksPerSecond)
        {
            checker.Step();
        }

        checker.RunTo("GetOSEvent::Done");
        uint volume = Long(0x358);
        int kind = isFlat ? 0xD2D7 : 0x4244;
        Word(volume + 8).Should().Be((ushort)kind);
        Word(volume + 18).Should().Be(3, "the next number and a count were put right");
        (isFlat ? Word(volume + 20) : Long(volume + 114)).Should().Be((uint)files);
        Long(volume + 38).Should().Be(next);

        // What the calls tell about the volume: by its place in the queue, and as the default one.
        Bytes(Block + 28, 0, 1);
        Call(HierarchicalCall | 0xA007).Should().Be(0);
        Text(Name).Should().Be(name);
        Word(Block + 22).Should().Be(0xFFFF);
        Word(Block + 64).Should().Be((ushort)kind);
        Word(Block + 66).Should().Be(1);
        Long(Block + 82).Should().Be((uint)files);
        Bytes(Block + 22, 0, 1);
        Call(0xA015).Should().Be(0);
        Call(0xA014).Should().Be(0);
        Word(Block + 22).Should().Be(0xFFFF);

        if (!isFlat)
        {
            // A working directory with an owner, by its number and as the owner's first, and as the default directory.
            SetName("System Folder");
            Bytes(Block + 28, 1, 2, 3, 4);
            Bytes(Block + 48, 0, 0, 0, 0);
            Call(0xA260, selector: 1).Should().Be(0);
            ushort number = Word(Block + 22);
            number.Should().BeInRange(0x8021, 0x9000);
            Bytes(Block + 26, 0, 0, 0, 0, 0, 0);
            Call(0xA260, selector: 7).Should().Be(0);
            Text(Name).Should().Be(name);
            Long(Block + 28).Should().Be(0x0102_0304);
            Word(Block + 32).Should().Be(0xFFFF);
            uint directory = Long(Block + 48);
            directory.Should().BeInRange(16, next);
            Bytes(Block + 22, 0, 0, 0, 0, 0, 1);
            Bytes(Block + 48, 0, 0, 0, 0);
            Call(0xA260, selector: 7).Should().Be(0);
            Word(Block + 22).Should().Be(number);
            Long(Block + 48).Should().Be(directory);

            SetName("");
            Call(0xA015).Should().Be(0);
            Call(HierarchicalCall | 0xA014).Should().Be(0);
            Word(Block + 22).Should().Be(number);
            Long(Block + 48).Should().Be(directory);
            Call(0xA260, selector: 2).Should().Be(0);
            Bytes(Block + 26, 0, 0);
            Call(0xA260, selector: 7).Should().Be(-35, "the working directory is gone");
        }

        SetName(name + ":");
        Call(0xA015).Should().Be(0);
        Bytes(Block + 28, 0, 0);
        Bytes(Block + 22, 0, 1);
        Call(HierarchicalCall | 0xA007).Should().Be(0);
        SetName("Renamed:x");
        Call(0xA260, selector: 11).Should().Be(0);
        Text(volume + 44).Should().Be("Renamed");
        SetName("");
        Call(0xA013).Should().Be(0);

        // Offline, and back as the same volume. The volume's drive is 0 and the driver's number tells which it was.
        Bytes(Block + 22, 0, 1);
        Call(0xA00F).Should().Be(-55);
        Call(0xA035).Should().Be(0);
        Long(volume + 72).Should().Be(0x0000_FFFF);
        machine.Bus.Drives.Internal.Disk.Should().NotBeNull();
        Call(0xA00F).Should().Be(0);
        Long(0x358).Should().Be(volume);
        Long(volume + 72).Should().Be(0x0001_FFFB);

        // The same with the disk out, which has the name by then.
        Bytes(Block + 22, 0, 1);
        Call(0xA017).Should().Be(0);
        Long(volume + 72).Should().Be(1);
        machine.Bus.Drives.Internal.Disk.Should().BeNull();
        DiskCopyImage ejected = (DiskCopyImage)machine.Bus.Drives.Internal.TakeEjected().Single().Medium;
        Encoding.ASCII.GetString(ejected.Data.Slice(1024 + 37, 7)).Should().Be("Renamed");
        ejected.Data[1024 + 10].Should().Be(isFlat ? (byte)0 : (byte)1, "it was left well");
        machine.Bus.Drives.Internal.Insert(ejected);
        Call(0xA00F).Should().Be(0);
        Long(0x358).Should().Be(volume);
        Long(volume + 72).Should().Be(0x0001_FFFB);
        Word(volume + 18).Should().Be(0, "nothing had to be put right");

        // System 6.0.8 doesn't unmount the disk with its own file.
        Bytes(Block + 22, 0, 1);
        Call(0xA00E).Should().Be(isFlat ? 0 : -47);
        Long(0x358).Should().Be(isFlat ? 0 : volume);
        checker.Returned.Should().BeEquivalentTo(names);

        void Bytes(uint address, params ReadOnlySpan<byte> bytes) => bytes.CopyTo(machine.Bus.Ram[(int)address..]);

        void SetName(string text)
        {
            machine.Bus.Ram[(int)Name] = (byte)text.Length;
            Encoding.ASCII.GetBytes(text, machine.Bus.Ram[((int)Name + 1)..]);
        }

        uint Long(uint address) => BinaryPrimitives.ReadUInt32BigEndian(machine.Bus.Ram[(int)address..]);

        ushort Word(uint address) => BinaryPrimitives.ReadUInt16BigEndian(machine.Bus.Ram[(int)address..]);

        string Text(uint address) =>
            Encoding.ASCII.GetString(machine.Bus.Ram.Slice((int)address + 1, machine.Bus.Ram[(int)address]));

        // Makes a File Manager call with the parameter block, and gives its result.
        int Call(int trap, uint selector = 0)
        {
            Span<byte> program = machine.Bus.Ram.Slice((int)Program, 6);
            BinaryPrimitives.WriteUInt16BigEndian(program, (ushort)trap);
            BinaryPrimitives.WriteUInt16BigEndian(program[2..], 0x60FE);
            BinaryPrimitives.WriteUInt32BigEndian(machine.Bus.Ram[(int)(Block + 18)..], Name);
            machine.Processor.Registers = machine.Processor.Registers with
            {
                D0 = selector,
                A0 = Block,
                ProgramCounter = Program
            };

            checker.RunTo(Program + 2);
            return (short)machine.Processor.Registers.D0;
        }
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
