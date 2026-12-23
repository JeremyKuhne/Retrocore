// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using Retrocore.Media.Volumes;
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
        string[] names =
        [
            "FindInQueue", "FindVolume", "FindVolumeInDrive", "MarkVolumeChanged", "DateVolume",
            "MarkInformationChanged", "ForgetCacheBlocks", "FindDrive", "FlushCaches", "FlushVolume",
            "FlushVolumeFiles", "MakeCache", "CheckOwnVolume", "FindCallVolume", "FindVolumeByNumber", "SetUpSearch",
            "AddSearchDirectory", "SplitVolumeName", "SetVolumeName", "CheckVolumeWritable",
            "CopyVolumeName", "SetDefaultDirectory", "SetWorkingDirectory"
        ];

        string[] flatNames = ["DisposeMap", "CheckFlatFork", "FlushFlatVolume", "RemoveVolume"];
        string[] hierarchicalNames =
        [
            "OpenTree", "MarkExtents", "CountFreeBlocks", "DivideUp", "FindVolumeOfDirectory", "WriteVolumeInformation", "CheckExtents", "TakeFileEntry",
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
        MacFileCalls calls = new(machine, checker);
        uint volume = calls.Long(0x358);
        int kind = isFlat ? 0xD2D7 : 0x4244;
        calls.Word(volume + 8).Should().Be((ushort)kind);
        calls.Word(volume + 18).Should().Be(3, "the next number and a count were put right");
        (isFlat ? calls.Word(volume + 20) : calls.Long(volume + 114)).Should().Be((uint)files);
        calls.Long(volume + 38).Should().Be(next);

        // What the calls tell about the volume: by its place in the queue, and as the default one.
        calls.Bytes(MacFileCalls.Block + 28, 0, 1);
        calls.Call(MacFileCalls.Hierarchical | 0xA007).Should().Be(0);
        calls.Text(MacFileCalls.Name).Should().Be(name);
        calls.Word(MacFileCalls.Block + 22).Should().Be(0xFFFF);
        calls.Word(MacFileCalls.Block + 64).Should().Be((ushort)kind);
        calls.Word(MacFileCalls.Block + 66).Should().Be(1);
        calls.Long(MacFileCalls.Block + 82).Should().Be((uint)files);
        calls.Bytes(MacFileCalls.Block + 22, 0, 1);
        calls.Call(0xA015).Should().Be(0);
        calls.Call(0xA014).Should().Be(0);
        calls.Word(MacFileCalls.Block + 22).Should().Be(0xFFFF);

        if (!isFlat)
        {
            // A working directory with an owner, by its number and as the owner's first, and as the default directory.
            calls.SetName("System Folder");
            calls.Bytes(MacFileCalls.Block + 28, 1, 2, 3, 4);
            calls.Bytes(MacFileCalls.Block + 48, 0, 0, 0, 0);
            calls.Call(0xA260, selector: 1).Should().Be(0);
            ushort number = calls.Word(MacFileCalls.Block + 22);
            number.Should().BeInRange(0x8021, 0x9000);
            calls.Bytes(MacFileCalls.Block + 26, 0, 0, 0, 0, 0, 0);
            calls.Call(0xA260, selector: 7).Should().Be(0);
            calls.Text(MacFileCalls.Name).Should().Be(name);
            calls.Long(MacFileCalls.Block + 28).Should().Be(0x0102_0304);
            calls.Word(MacFileCalls.Block + 32).Should().Be(0xFFFF);
            uint directory = calls.Long(MacFileCalls.Block + 48);
            directory.Should().BeInRange(16, next);
            calls.Bytes(MacFileCalls.Block + 22, 0, 0, 0, 0, 0, 1);
            calls.Bytes(MacFileCalls.Block + 48, 0, 0, 0, 0);
            calls.Call(0xA260, selector: 7).Should().Be(0);
            calls.Word(MacFileCalls.Block + 22).Should().Be(number);
            calls.Long(MacFileCalls.Block + 48).Should().Be(directory);

            calls.SetName("");
            calls.Call(0xA015).Should().Be(0);
            calls.Call(MacFileCalls.Hierarchical | 0xA014).Should().Be(0);
            calls.Word(MacFileCalls.Block + 22).Should().Be(number);
            calls.Long(MacFileCalls.Block + 48).Should().Be(directory);
            calls.Call(0xA260, selector: 2).Should().Be(0);
            calls.Bytes(MacFileCalls.Block + 26, 0, 0);
            calls.Call(0xA260, selector: 7).Should().Be(-35, "the working directory is gone");
        }

        calls.SetName(name + ":");
        calls.Call(0xA015).Should().Be(0);
        calls.Bytes(MacFileCalls.Block + 28, 0, 0);
        calls.Bytes(MacFileCalls.Block + 22, 0, 1);
        calls.Call(MacFileCalls.Hierarchical | 0xA007).Should().Be(0);
        calls.SetName("Renamed:x");
        calls.Call(0xA260, selector: 11).Should().Be(0);
        calls.Text(volume + 44).Should().Be("Renamed");
        calls.SetName("");
        calls.Call(0xA013).Should().Be(0);

        // Offline, and back as the same volume. The volume's drive is 0 and the driver's number tells which it was.
        calls.Bytes(MacFileCalls.Block + 22, 0, 1);
        calls.Call(0xA00F).Should().Be(-55);
        calls.Call(0xA035).Should().Be(0);
        calls.Long(volume + 72).Should().Be(0x0000_FFFF);
        machine.Bus.Drives.Internal.Disk.Should().NotBeNull();
        calls.Call(0xA00F).Should().Be(0);
        calls.Long(0x358).Should().Be(volume);
        calls.Long(volume + 72).Should().Be(0x0001_FFFB);

        // The same with the disk out, which has the name by then.
        calls.Bytes(MacFileCalls.Block + 22, 0, 1);
        calls.Call(0xA017).Should().Be(0);
        calls.Long(volume + 72).Should().Be(1);
        machine.Bus.Drives.Internal.Disk.Should().BeNull();
        DiskCopyImage ejected = (DiskCopyImage)machine.Bus.Drives.Internal.TakeEjected().Single().Medium;
        Encoding.ASCII.GetString(ejected.Data.Slice(1024 + 37, 7)).Should().Be("Renamed");
        ejected.Data[1024 + 10].Should().Be(isFlat ? (byte)0 : (byte)1, "it was left well");
        machine.Bus.Drives.Internal.Insert(ejected);
        calls.Call(0xA00F).Should().Be(0);
        calls.Long(0x358).Should().Be(volume);
        calls.Long(volume + 72).Should().Be(0x0001_FFFB);
        calls.Word(volume + 18).Should().Be(0, "nothing had to be put right");

        // System 6.0.8 doesn't unmount the disk with its own file.
        calls.Bytes(MacFileCalls.Block + 22, 0, 1);
        calls.Call(0xA00E).Should().Be(isFlat ? 0 : -47);
        calls.Long(0x358).Should().Be(isFlat ? 0 : volume);
        checker.Returned.Should().BeEquivalentTo(names);
    }

    /// <summary>
    ///  The File Manager's files do what the source says, on a flat and on a hierarchical disk: files are made, written,
    ///  read, renamed, moved and deleted, many at once and in many pieces, and their blocks are free again at the end.
    ///  Each routine keeps what the source says all the while.
    /// </summary>
    /// <param name="disk">The disk that the machine starts from.</param>
    [TestMethod]
    [DataRow("system-1.1.img")]
    [DataRow("system-tools-2.0.img")]
    public void FilesKeepWhatTheirSourceSays(string disk)
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacPlus);
        DiskCopyImage image = MacRoms.LoadDiskOrSkip(disk);
        bool isFlat = image.Data[1024] == 0xD2;
        string[] modules = ["Files", "FileData", "Space", "Catalog", "Trees", "Caches"];

        // GetBlock first goes back into the routine that called it, so its return isn't where a call's is.
        Dictionary<string, int> routines = modules.SelectMany(RoutinesWithKeeps).Except(["GetBlock"]).ToDictionary(name => name, _ => 7);
        AssemblyResult assembled = Assemble();
        MacRomContractChecker checker = new(machine, assembled, routines);
        machine.Bus.Drives.Internal.Insert(DiskCopyImage.Create("", image.Data.ToArray(), [], image.FormatByte));
        machine.Run(45 * MacintoshMachine.ClocksPerSecond);
        checker.RunTo("GetOSEvent::Done");
        MacFileCalls calls = new(machine, checker);
        uint volume = calls.Long(0x358);

        // The System has its own versions of these two.
        if (!isFlat)
        {
            foreach (string name in (string[])["FindBlocks", "TakeCatalogWork"])
            {
                uint vector = (uint)assembled.Symbols[$"{name}Vector"];
                uint routine = (uint)assembled.Symbols[$"{name}::Routine"];
                calls.Long(vector).Should().NotBe(routine);
                calls.SetLong(vector, routine);
            }
        }

        // The hierarchical disk has little room, so one of its own files goes.
        if (!isFlat) { Delete("TeachText").Should().Be(0); }

        ushort free = calls.Word(volume + 42);
        ushort catalog = calls.Word(volume + 162);
        const uint Text = 0x6_1000;
        const uint Copy = 0x6_4000;
        byte[] text = new byte[3000];
        for (int index = 0; index < text.Length; index++) { text[index] = (byte)(index * 7 + index / 256); }

        text.CopyTo(machine.Bus.Ram[(int)Text..]);

        // A file that is made, opened and written.
        Create("First file").Should().Be(0);
        Create("First file").Should().Be(-48, "there is one");
        calls.SetName("No such file");
        calls.Call(0xA000).Should().Be(-43);
        ushort file = Open("First file", 3);
        Transfer(0xA003, Text, 3000, 0, 0).Should().Be(0);
        calls.Long(MacFileCalls.Block + 40).Should().Be(3000);
        calls.Call(0xA018).Should().Be(0);
        calls.Long(MacFileCalls.Block + 46).Should().Be(3000);

        // Reading from the start, comparing, up to a character, and at the end.
        Transfer(0xA002, Copy, 2000, 1, 100).Should().Be(0);
        machine.Bus.Ram.Slice((int)Copy, 2000).SequenceEqual(text.AsSpan(100, 2000)).Should().BeTrue();
        Transfer(0xA002, Copy, 2000, 0x41, 100).Should().Be(0);
        machine.Bus.Ram[(int)Copy + 1999]++;
        Transfer(0xA002, Copy, 2000, 0x41, 100).Should().Be(-36);
        Transfer(0xA002, Copy, 2000, (text[20] << 8) | 0x81, 5).Should().Be(0);
        calls.Long(MacFileCalls.Block + 40).Should().Be(16);
        Transfer(0xA002, Copy, 100, 2, -10).Should().Be(-39);
        calls.Long(MacFileCalls.Block + 40).Should().Be(10);
        Transfer(0xA044, 0, 0, 1, -1).Should().Be(-40);

        // Shorter, and with more room.
        calls.SetLong(MacFileCalls.Block + 28, 1200);
        calls.Call(0xA012).Should().Be(0);
        calls.SetLong(MacFileCalls.Block + 28, 0);
        calls.Call(0xA011).Should().Be(0);
        calls.Long(MacFileCalls.Block + 28).Should().Be(1200);
        calls.SetLong(MacFileCalls.Block + 36, 5000);
        calls.Call(0xA010).Should().Be(0);
        calls.Long(MacFileCalls.Block + 40).Should().BeGreaterThanOrEqualTo(5000);
        calls.Call(0xA045).Should().Be(0);

        // Opened again only to be read, and its resource fork.
        calls.Bytes(MacFileCalls.Block + 26, 0, 3);
        calls.SetName("First file");
        calls.Call(0xA000).Should().Be(-49);
        ushort reader = Open("First file", 1);
        Transfer(0xA003, Text, 10, 1, 0).Should().Be(-61);
        Transfer(0xA002, Copy, 1200, 1, 0).Should().Be(0);
        Close(reader).Should().Be(0);
        ushort resources = Open("First file", 3, 0xA00A);
        Transfer(0xA003, Text, 700, 0, 0).Should().Be(0);
        Close(resources).Should().Be(0);
        Close(file).Should().Be(0);
        Close(file).Should().Be(-38);

        // What the disk has about it, and its lock.
        FileInformation("First file").Should().Be(0);
        calls.Long(MacFileCalls.Block + 54).Should().Be(1200);
        calls.Long(MacFileCalls.Block + 64).Should().Be(700);
        calls.Bytes(MacFileCalls.Block + 32, "TESTretr"u8);
        calls.Call(0xA00D).Should().Be(0);
        FileInformation("First file").Should().Be(0);
        calls.Long(MacFileCalls.Block + 32).Should().Be(0x5445_5354);
        calls.Call(0xA041).Should().Be(0);
        calls.Call(0xA009).Should().Be(-45);
        calls.Call(0xA042).Should().Be(0);
        Rename("First file", "first File").Should().Be(0);
        Rename("First file", "Another").Should().Be(0);
        FileInformation("First file").Should().Be(-43);
        FileInformation("Another").Should().Be(0);

        if (!isFlat) { UseDirectories(); }

        // Two files that grow in turns, so that they are in many pieces.
        foreach (string name in (string[])["Left", "Right"])
        {
            Create(name).Should().Be(0);
        }

        ushort left = Open("Left", 3), right = Open("Right", 3);
        for (int round = 0; round < 8; round++)
        {
            foreach (ushort growing in (ushort[])[left, right])
            {
                calls.SetWord(MacFileCalls.Block + 24, growing);
                Transfer(0xA003, Text + (uint)round, 2048, 2, 0).Should().Be(0);
            }
        }

        calls.SetWord(MacFileCalls.Block + 24, left);
        for (int round = 0; round < 8; round++)
        {
            Transfer(0xA002, Copy, 2048, 1, round * 2048).Should().Be(0);
            machine.Bus.Ram.Slice((int)Copy, 2048).SequenceEqual(text.AsSpan(round, 2048)).Should().BeTrue();
        }

        calls.SetLong(MacFileCalls.Block + 28, 9 * 1024);
        calls.Call(0xA012).Should().Be(0);
        Close(left).Should().Be(0);
        Close(right).Should().Be(0);

        Delete("Left").Should().Be(0);
        Delete("Right").Should().Be(0);

        // More files than a few nodes of the catalog have room for, and the volume's directory after them.
        int many = isFlat ? 12 : 45;
        for (int index = 0; index < many; index++)
        {
            Create($"One of many files {index * 37 % many:D2}").Should().Be(0);
        }

        List<string> listed = [];
        for (int index = 1; ; index++)
        {
            calls.SetWord(MacFileCalls.Block + 28, index);
            if (calls.Call(0xA00C) != 0) { break; }
            listed.Add(calls.Text(MacFileCalls.Name));
        }

        listed.Count(name => name.StartsWith("One of many files ", StringComparison.Ordinal)).Should().Be(many);
        for (int index = 0; index < many; index++)
        {
            Delete($"One of many files {index * 23 % many:D2}").Should().Be(0);
        }

        Delete("Another").Should().Be(0);

        // All blocks are free again, but for those that the catalog has grown by.
        int grown = isFlat ? 0 : calls.Word(volume + 162) - catalog;
        calls.Word(volume + 42).Should().Be((ushort)(free - grown));
        checker.Running.Should().Be(0);

        // One more file, with a buffer of its own, on the disk as this project's own reader sees it.
        Create("Last").Should().Be(0);
        file = Open("Last", 3, buffer: 0x6_0400);
        Transfer(0xA003, Text, 3000, 0, 0).Should().Be(0);
        Close(file).Should().Be(0);
        calls.Bytes(MacFileCalls.Block + 22, 0, 1);
        calls.SetName("");
        calls.Call(0xA017).Should().Be(0);
        DiskCopyImage ejected = (DiskCopyImage)machine.Bus.Drives.Internal.TakeEjected().Single().Medium;
        IMediaVolume read = MediaRecognizer.Read(ejected.Data.ToArray(), "img").Single().Volumes.Single();
        read.Problems.Should().BeEmpty();
        read.Read("Last").Should().Equal(text);
        // What only the other kind of volume uses, and what only the start does.
        string[] others = isFlat
            ?
            [
                .. RoutinesWithKeeps("Catalog"), .. RoutinesWithKeeps("Trees"), "PushName", "PopName", "FirstDirectoryEntry",
                "NextDirectoryEntry", "FirstVolumeDirectory", "NextVolumeDirectory", "CheckDirectoryUnused",
                "GetVolumeBlock", "FindIndexedFile", "GrowFileInOne", "AllocateBits", "FreeBits", "MarkExtents",
                "CountFreeBlocks", "GetBits", "GetNextBit", "SkipUsedBits", "GetNextLong", "GetMapBlock",
                "FreeFileExtents", "AddExtents", "CompareExtentKeys", "FindExtentBlocks", "SetFileSpace",
                "TakeExtentWork", "FlushExtents", "FindExtent", "FindInExtents", "StoreExtents", "MakeCache",
                "ReleaseCacheBlock"
            ]
            :
            [
                "FlushVolumeCatalog", "FindListRoom", "NextFlatEntry", "GetFlatEntryBytes", "RemoveFlatEntry",
                "SetListBlock", "FindFlatFile", "FirstDirectoryBlock", "NextDirectoryBlock", "GetDirectoryBlock",
                "GetVolumeBlock", "GetVolumeBlockToWrite", "GetNextAllocationBlock", "GrowFlatFile", "FindFreeRun",
                "SetNextAllocationBlock", "FreeBlockChain", "MarkExtents", "CountFreeBlocks", "OpenTree", "MakeCache"
            ];

        routines.Keys.Except(checker.Returned).Should().BeEquivalentTo(others);

        void UseDirectories()
        {
            calls.SetName("Folder");
            calls.SetLong(MacFileCalls.Block + 48, 0);
            calls.Call(0xA260, selector: 6).Should().Be(0);
            uint folder = calls.Long(MacFileCalls.Block + 48);
            calls.SetText(0x6_0300, "Folder");
            Move("Another", 0).Should().Be(0);
            FileInformation("Another").Should().Be(-43);
            FileInformation(":Folder:Another").Should().Be(0);
            Delete("Folder").Should().Be(-47);
            Move("Folder", folder).Should().Be(-122);

            // What the catalog has about the directory, by its number and by the place in it.
            calls.SetName("");
            calls.SetLong(MacFileCalls.Block + 48, folder);
            calls.Bytes(MacFileCalls.Block + 28, 0xFF, 0xFF);
            calls.Call(0xA260, selector: 9).Should().Be(0);
            calls.Text(MacFileCalls.Name).Should().Be("Folder");
            calls.Word(MacFileCalls.Block + 52).Should().Be(1);
            calls.Long(MacFileCalls.Block + 100).Should().Be(2);
            calls.SetLong(MacFileCalls.Block + 48, 0);
            calls.Call(0xA260, selector: 10).Should().Be(0);
            calls.SetLong(MacFileCalls.Block + 48, folder);
            calls.Bytes(MacFileCalls.Block + 28, 0, 1);
            calls.Call(0xA260, selector: 9).Should().Be(0);
            calls.Text(MacFileCalls.Name).Should().Be("Another");

            // An open file's information, in one piece, and a range that isn't locked on a disk of the ROM's own.
            ushort opened = Open(":Folder:Another", 3);
            calls.Bytes(MacFileCalls.Block + 28, 0, 0);
            calls.Call(0xA260, selector: 8).Should().Be(0);
            calls.Text(MacFileCalls.Name).Should().Be("Another");
            calls.Long(MacFileCalls.Block + 58).Should().Be(folder);
            calls.Bytes(MacFileCalls.Block + 28, 0, 1);
            calls.Call(0xA260, selector: 8).Should().Be(0);
            calls.SetLong(MacFileCalls.Block + 36, 4096);
            calls.SetWord(MacFileCalls.Block + 24, opened);
            calls.Call(MacFileCalls.Hierarchical | 0xA010).Should().Be(0);
            calls.Call(0xA260, selector: 16).Should().Be(0);
            Close(opened).Should().Be(0);

            // Back, and the directory goes.
            calls.SetLong(MacFileCalls.Block + 36, 2);
            calls.SetLong(MacFileCalls.Block + 28, 0);
            calls.SetName(":Folder:Another");
            calls.SetLong(MacFileCalls.Block + 48, 0);
            calls.Call(0xA260, selector: 5).Should().Be(0);
            FileInformation("Another").Should().Be(0);
            Rename("Folder", "New folder").Should().Be(0);
            Delete("New folder").Should().Be(0);
        }

        // Moves something from the root to the directory with the number that is given, or for 0 to the one whose name is
        // at $60300.
        int Move(string name, uint directory)
        {
            calls.SetName(name);
            calls.SetLong(MacFileCalls.Block + 28, directory == 0 ? 0x6_0300u : 0);
            calls.SetLong(MacFileCalls.Block + 36, directory);
            calls.SetLong(MacFileCalls.Block + 48, 0);
            return calls.Call(0xA260, selector: 5);
        }

        int Transfer(int trap, uint buffer, int count, int mode, int position)
        {
            calls.SetLong(MacFileCalls.Block + 32, buffer);
            calls.SetLong(MacFileCalls.Block + 36, (uint)count);
            calls.SetWord(MacFileCalls.Block + 44, mode);
            calls.SetLong(MacFileCalls.Block + 46, (uint)position);
            return calls.Call(trap);
        }

        ushort Open(string name, byte permission, int trap = 0xA000, uint buffer = 0)
        {
            calls.SetName(name);
            calls.Bytes(MacFileCalls.Block + 22, 0, 1, 0, 0, 0, permission);
            calls.SetLong(MacFileCalls.Block + 28, buffer);
            calls.Call(trap).Should().Be(0);
            return calls.Word(MacFileCalls.Block + 24);
        }

        int Create(string name)
        {
            calls.SetName(name);
            calls.Bytes(MacFileCalls.Block + 22, 0, 1, 0, 0, 0, 0);
            return calls.Call(0xA008);
        }

        int Close(ushort reference)
        {
            calls.SetWord(MacFileCalls.Block + 24, reference);
            return calls.Call(0xA001);
        }

        int FileInformation(string name)
        {
            calls.SetName(name);
            calls.Bytes(MacFileCalls.Block + 22, 0, 1, 0, 0, 0, 0, 0, 0);
            return calls.Call(0xA00C);
        }

        int Rename(string name, string newName)
        {
            calls.SetName(name);
            calls.SetText(0x6_0300, newName);
            calls.SetLong(MacFileCalls.Block + 28, 0x6_0300);
            return calls.Call(0xA00B);
        }

        int Delete(string name)
        {
            calls.SetName(name);
            calls.Bytes(MacFileCalls.Block + 22, 0, 1, 0, 0, 0, 0);
            return calls.Call(0xA009);
        }

    }

    // The routines of a module whose documentation has a Keeps section.
    private static IEnumerable<string> RoutinesWithKeeps(string module)
    {
        bool keeps = false;
        foreach (string line in File.ReadLines(Path.Join(SourceFolder, $"PlusRom.{module}.asm")))
        {
            if (line.StartsWith(";; Keeps:", StringComparison.Ordinal))
            {
                keeps = true;
            }
            else if (line.StartsWith(".proc ", StringComparison.Ordinal))
            {
                if (keeps) { yield return line[6..]; }
                keeps = false;
            }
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
