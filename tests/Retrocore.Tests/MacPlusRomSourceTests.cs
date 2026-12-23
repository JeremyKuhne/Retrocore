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
///  Verifies the SDK's native source for the Macintosh Plus's ROM, <c>PlusRom.asm</c>, and the
///  debugger's use of it.
/// </summary>
/// <remarks>
///  <para>
///   A digest pins the source's bytes, so no ROM is needed. With MAME's <c>macplus</c> set in
///   <c>RETROCORE_MAC_ROMS</c>, the build also compares byte for byte, which names the first difference.
///  </para>
/// </remarks>
[TestClass]
public sealed class MacPlusRomSourceTests
{
    private const uint RomOrigin = 0x40_0000;

    private static string SourceFolder => Path.Join(AppContext.BaseDirectory, "Sdk", "Roms", "Macintosh");

    /// <summary>
    ///  The source assembles without diagnostics to each revision of the ROM.
    /// </summary>
    /// <param name="revision">The revision.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow(1, "C5D862605867381AF6200DD52F5004CC00304A36AB996531F15E0B1F8A80BC01")]
    [DataRow(2, "06F598FF0F64C944E7C347BA55AE60C792824C09C74F4A55A32C0141BF91B8B3")]
    [DataRow(3, "DD908E2B65772A6B1F0C859C24E9A0D3DCDE17B1C6A24F4ABD8955846D7895E7")]
    public void SourceMatchesItsDigest(int revision, string hash)
    {
        AssemblyResult result = Assemble(revision);
        result.Diagnostics.Should().BeEmpty();
        ReadOnlyMemory<byte> bytes = MacDebugTarget.RomBytes(result);
        bytes.Length.Should().Be(MacModel.MacPlus.RomSize);
        Convert.ToHexString(SHA256.HashData(bytes.Span)).Should().Be(hash);
    }

    /// <summary>
    ///  With the dump, the source compares byte for byte.
    /// </summary>
    /// <param name="revision">The ROM's revision.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void SourceMatchesTheDump(int revision)
    {
        ReadOnlySpan<byte> expected = MacRoms.LoadPlusDumpOrSkip(revision);
        ReadOnlySpan<byte> actual = MacDebugTarget.RomBytes(Assemble(revision)).Span;
        int first = actual.CommonPrefixLength(expected);
        first.Should().Be(actual.Length, $"the first difference is at ${RomOrigin + (uint)first:X6}");
    }

    /// <summary>
    ///  The source beside the host maps the Macintosh Plus's and the 512K enhanced's running ROM when that has the
    ///  same bytes: the launch stops at the reset entry in <c>PlusRom.Start.asm</c>, the source's names evaluate,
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
        string folder = RomFolder(MacDebugTarget.RomBytes(assembled).Span);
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
    ///  A ROM of an earlier revision gets that revision's source, and starts up to its search for a disk.
    /// </summary>
    /// <param name="revision">The revision.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    public void EarlierRevisionsHaveTheirSource(int revision)
    {
        AssemblyResult assembled = Assemble(revision);
        string folder = RomFolder(MacDebugTarget.RomBytes(assembled).Span);
        try
        {
            MacDebugTarget target = MacDebugTarget.Launch(new() { ["machine"] = "macplus", ["romDirectory"] = folder });
            DebugInfo debug = new();
            target.AddSdkModules(debug, directory: null);
            debug.Resolve("FindStartupDisk").Should().Be((int)assembled.Symbols["FindStartupDisk"]);
            debug.Resolve("REVISION").Should().Be(revision);

            // They reset the SCSI bus in this routine.
            MacRomContractChecker checker = new(target.Machine, assembled, new() { ["StartScsiDisks"] = 7 });
            checker.RunTo("FindStartupDisk");
            checker.Returned.Should().Equal("StartScsiDisks");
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
        byte[] other = MacDebugTarget.RomBytes(Assemble()).ToArray();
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
    ///  doesn't see them. The ROM runs to its search for a startup disk; one with a wrong byte fails its checksum and
    ///  draws the sad Macintosh. The ROM is the source's own build, so CI needs no dump.
    /// </summary>
    /// <param name="isRight">Whether the ROM is as it should be.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void RoutinesKeepWhatTheirSourceSays(bool isRight)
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
        byte[] rom = MacDebugTarget.RomBytes(assembled).ToArray();
        if (isRight)
        {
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
            rom[^1] ^= 1;
            routines.Add("DrawIcon", 6);
            routines.Add("DrawFace", 6);
        }

        MacintoshMachine machine = new(MacModel.MacPlus, rom);
        MacRomContractChecker checker = new(machine, assembled, routines);
        checker.RunTo(isRight ? "FindStartupDisk" : "ShowFailure::Count");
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
    /// <param name="hasLargeRom">Whether it is the Macintosh Plus, or else the 512K.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void DriversAndEventsKeepWhatTheirSourceSays(bool hasLargeRom)
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(hasLargeRom ? MacModel.MacPlus : MacModel.Mac512K);
        string[] names =
        [
            "StopDriver", "UnlockDriver", "EndRequest", "CallDriver", "FindEntry", "DrvrInstall", "FindUnit",
            "AddDrive", "StartKeyboard", "SendToKeyboard", "ClearKeys", "PostEvent", "FillEvent", "OSEventAvail",
            "GetOSEvent", "RemoveEvent", "FlushEvents"
        ];

        AssemblyResult assembled = hasLargeRom ? Assemble() : Mac64KRomSourceTests.Assemble();
        MacRomContractChecker checker = new(machine, assembled, names.ToDictionary(name => name, _ => 7));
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
    /// <param name="hasLargeRom">Whether it is the Macintosh Plus, or else the 512K.</param>
    /// <param name="disk">The disk that the machine starts from.</param>
    /// <param name="name">The volume's name.</param>
    /// <param name="files">The files that the volume's information counts: in its root for a flat one.</param>
    [TestMethod]
    [DataRow(true, "system-1.1.img", "System Disk", 10)]
    [DataRow(true, "system-6.0.8-system-tools.img", "System Tools", 11)]
    [DataRow(false, "system-1.1.img", "System Disk", 10)]
    public void VolumesKeepWhatTheirSourceSays(bool hasLargeRom, string disk, string name, int files)
    {
        string[] names = !hasLargeRom
            ?
            [
                "InitQueue", "DisposeMap", "DisposeBuffer", "CheckFlatFork", "FindInQueue", "FindDrive", "CheckOwnVolume",
                "FindVolume", "FindVolumeInDrive", "FindNamedVolume", "CopyVolumeName"
            ]
            :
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

        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(hasLargeRom ? MacModel.MacPlus : MacModel.Mac512K);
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

        if (hasLargeRom) { names = [.. names, .. isFlat ? flatNames : hierarchicalNames]; }
        AssemblyResult assembled = hasLargeRom ? Assemble() : Mac64KRomSourceTests.Assemble();
        MacRomContractChecker checker = new(machine, assembled, names.ToDictionary(name => name, _ => 7));
        while (machine.Clock < 45 * MacintoshMachine.ClocksPerSecond)
        {
            checker.Step();
        }

        checker.RunTo("GetOSEvent::Done");
        MacFileCalls calls = new(machine, checker);
        uint volume = calls.Long(0x358);
        int kind = isFlat ? 0xD2D7 : 0x4244;
        calls.Word(volume + 8).Should().Be((ushort)kind);

        // The 64K ROM's GetVolInfo, which the Finder has called, also keeps there that files are open.
        int attributes = hasLargeRom ? 3 : 0x43;
        calls.Word(volume + 18).Should().Be((ushort)attributes, "the next number and a count were put right");
        (isFlat ? calls.Word(volume + 20) : calls.Long(volume + 114)).Should().Be((uint)files);
        calls.Long(volume + 38).Should().Be(next);

        // What the calls tell about the volume: by its place in the queue, and as the default one.
        calls.Bytes(MacFileCalls.Block + 28, 0, 1);
        calls.Call(MacFileCalls.Hierarchical | 0xA007).Should().Be(0);
        calls.Text(MacFileCalls.Name).Should().Be(name);
        calls.Word(MacFileCalls.Block + 22).Should().Be(0xFFFF);
        if (hasLargeRom)
        {
            calls.Word(MacFileCalls.Block + 64).Should().Be((ushort)kind);
            calls.Word(MacFileCalls.Block + 66).Should().Be(1);
            calls.Long(MacFileCalls.Block + 82).Should().Be((uint)files);
        }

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
        if (hasLargeRom)
        {
            calls.SetName("Renamed:x");
            calls.Call(0xA260, selector: 11).Should().Be(0);
            calls.Text(volume + 44).Should().Be("Renamed");
            calls.SetName("");
            name = "Renamed";
        }
        else
        {
            calls.Call(0xA016).Should().Be(0);
        }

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
        Encoding.ASCII.GetString(ejected.Data.Slice(1024 + 37, name.Length)).Should().Be(name);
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
    /// <param name="hasLargeRom">Whether it is the Macintosh Plus, or else the 512K.</param>
    /// <param name="disk">The disk that the machine starts from.</param>
    [TestMethod]
    [DataRow(true, "system-1.1.img")]
    [DataRow(true, "system-tools-2.0.img")]
    [DataRow(false, "system-1.1.img")]
    public void FilesKeepWhatTheirSourceSays(bool hasLargeRom, string disk)
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(hasLargeRom ? MacModel.MacPlus : MacModel.Mac512K);
        DiskCopyImage image = MacRoms.LoadDiskOrSkip(disk);
        bool isFlat = image.Data[1024] == 0xD2;
        string source = hasLargeRom ? "PlusRom" : "Rom64K";
        string[] modules = hasLargeRom
            ? ["Files", "FileData", "Space", "Catalog", "Trees", "Caches"]
            : ["Files", "FileData", "Space", "FileQueue", "Volumes"];

        // GetBlock first goes back into the routine that called it, so its return isn't where a call's is. Neither is that
        // of the 64K ROM's routines that read or write the disk: they return when an interrupt tells that it is done.
        Dictionary<string, int> routines = modules
            .SelectMany(module => RoutinesWithKeeps(source, module))
            .Except(hasLargeRom
                ? ["GetBlock"]
                : [
                    "FindListRoom", "FindFile", "FindFlatFile", "FirstListBlock", "NextListBlock", "ReadFileBlock",
                    "ReadVolumeBlock", "ReadBlocks", "WriteVolumeBlock", "WriteBlock", "WriteBlocks", "FlushOpenFile"
                ])
            .ToDictionary(name => name, _ => 7);

        AssemblyResult assembled = hasLargeRom ? Assemble() : Mac64KRomSourceTests.Assemble();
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

        // For the 64K ROM a name with no letters is a bad one, and Eject then takes the volume's number for a drive's, and
        // doesn't write the volume out. So this names the volume.
        calls.SetName(hasLargeRom ? "" : "System Disk:");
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

        if (!hasLargeRom)
        {
            others =
            [
                "InitQueue", "DisposeMap", "DisposeBuffer", "DisposeVolume", "CheckFlatFork", "FindDrive", "FindVolume",
                "CopyVolumeName"
            ];
        }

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

    /// <summary>
    ///  QuickDraw and the Font Manager do what the source says: shapes of all kinds, text, regions and images are drawn
    ///  in an image, and a picture of the same drawing gives the same image again. Each routine keeps what the source
    ///  says all the while.
    /// </summary>
    [TestMethod]
    public void DrawingKeepsWhatItsSourceSays()
    {
        MacintoshMachine machine = MacRoms.LoadMachineOrSkip(MacModel.MacPlus);
        DiskCopyImage image = MacRoms.LoadDiskOrSkip("system-tools-2.0.img");

        // Two leave something on the stack for their caller, and nothing calls the third.
        string[] names =
        [
            .. DrawingModules.SelectMany(RoutinesWithKeeps).Except(["PushVerbPattern", "StartRegionMask", "MaskAt"])
        ];

        MacRomContractChecker checker = new(machine, Assemble(), names.ToDictionary(name => name, _ => 7));
        machine.Bus.Drives.Internal.Insert(DiskCopyImage.Create("", image.Data.ToArray(), [], image.FormatByte));
        machine.Run(45 * MacintoshMachine.ClocksPerSecond);
        checker.RunTo("GetOSEvent::Done");
        MacDrawingCalls calls = new(machine, checker);

        // The System has routines of its own for a few: they are the ROM's again.
        (int Trap, string Routine)[] changed =
        [
            (0xA834, "SetFScaleDisable"), (0xA835, "FontMetrics"), (0xA837, "MeasureText"), (0xA8AA, "SectRect"),
            (0xA8EE, "StdGetPic"), (0xA8F6, "DrawPicture"), (0xA8FE, "InitFonts"), (0xA8FF, "GetFontName"),
            (0xA901, "FMSwapFont"), (0xA902, "RealFont"), (0xA903, "SetFontLock")
        ];

        AssemblyResult assembled = Assemble();
        foreach ((int trap, string routine) in changed)
        {
            uint vector = 0xC00 + 4 * ((uint)trap & 0x1FF);
            calls.LongAt(vector).Should().BeLessThan(0x400000);
            calls.SetLong(vector, (uint)assembled.Symbols[routine]);
        }

        Draw(calls, machine);
        checker.Running.Should().Be(0);
        names.Should().BeSubsetOf(checker.Returned);
    }

    /// <summary>
    ///  The modules of QuickDraw and the Font Manager, which both ROMs' sources have.
    /// </summary>
    internal static readonly string[] DrawingModules =
    [
        "Quickdraw", "Text", "Lines", "Rectangles", "Images", "Curves", "Angles", "Polygons", "Regions", "RegionEdges",
        "ImageCalls", "Stretch", "Pictures", "Playback", "Keeping", "Scaling", "Fonts", "FontSearch", "FontCalls"
    ];

    /// <summary>
    ///  Calls QuickDraw and the Font Manager in many ways, and checks what they draw. What the 64K ROM hasn't is left out
    ///  for it.
    /// </summary>
    /// <param name="calls">What makes the calls.</param>
    /// <param name="machine">The machine, on which a program runs.</param>
    internal static void Draw(MacDrawingCalls calls, MacintoshMachine machine)
    {
        bool hasLargeRom = machine.Model.RomSize == MacModel.MacPlus.RomSize;

        // The program that runs, the Finder, has QuickDraw's variables: they are set up again.
        calls.Call(0xA86E, calls.LongAt(machine.Processor.Registers.A5));
        calls.Call(0xA8FE);
        calls.Call(0xA86F, Port);
        calls.Call(0xA86D, Port);
        uint whole = calls.Words(0, 0, MacDrawingCalls.Lines, 8 * MacDrawingCalls.RowBytes);
        uint bits = calls.Words(6, 0x2000, MacDrawingCalls.RowBytes, 0, 0, MacDrawingCalls.Lines, 256);
        calls.Call(0xA875, bits);
        calls.Call(0xA876, 8 * MacDrawingCalls.RowBytes, MacDrawingCalls.Lines);
        calls.Call(0xA877, 0, 0);
        calls.Call(0xA87B, whole);

        // Shapes, each with the points that it blackens.
        calls.Clear();
        calls.Call(0xA8A2, calls.Words(3, 5, 13, 45));
        calls.Count().Should().Be(400);
        calls.IsBlack(3, 5).Should().BeTrue();
        calls.IsBlack(13, 5).Should().BeFalse();
        calls.Call(0xA8A4, calls.Words(4, 6, 12, 44));
        calls.Count().Should().Be(400 - 8 * 38);
        calls.Call(0xA8A3, whole);
        calls.Count().Should().Be(0);
        calls.Call(0xA8A1, calls.Words(3, 5, 13, 45));
        calls.Count().Should().Be(400 - 8 * 38, "a frame is one point wide");
        CallBits(calls);
        CallRectangles(calls);
        CallRegions(calls);
        CallImages(calls, hasLargeRom);
        CallFonts(calls, hasLargeRom);

        // Everything that a picture can keep is drawn, then kept in a picture, and drawn from it.
        calls.Clear();
        DrawEverything(calls);
        byte[] drawn = calls.Copy();
        calls.Count().Should().BeGreaterThan(2000);
        calls.Clear();
        uint picture = calls.Long(0xA8F3, whole);
        DrawEverything(calls);
        calls.Call(0xA8F4);
        calls.Count().Should().Be(0, "the pen is hidden while a picture is made");
        calls.Call(0xA8F6, picture, whole);
        calls.Copy().Should().Equal(drawn);
        calls.Call(0xA8F6, picture, calls.Words(0, 0, 32, 384));
        calls.Call(0xA8F5, picture);
        calls.Call(0xA87D, Port);
    }

    private const uint Port = 0x6_1000;

    // The bit routines, and those that change the port.
    private static void CallBits(MacDrawingCalls calls)
    {
        calls.Call(0xA836);
        calls.Long(0xA858, 0x12345678u, 0x0FF00FF0u).Should().Be(0x02300670);
        calls.Long(0xA859, 0x12345678u, 0x0FF00FF0u).Should().Be(0x1DC45988);
        calls.Long(0xA85A, 0x12345678u).Should().Be(0xEDCBA987);
        calls.Long(0xA85B, 0x12345678u, 0x0FF00FF0u).Should().Be(0x1FF45FF8);
        calls.Long(0xA85C, 0x12345678u, 4).Should().Be(0x23456780);
        calls.Long(0xA85C, 0x12345678u, -4).Should().Be(0x01234567);

        uint bytes = calls.Words(0x8001, 0);
        calls.Is(0xA85D, bytes, 0u).Should().BeTrue();
        calls.Is(0xA85D, bytes, 1u).Should().BeFalse();
        calls.Call(0xA85E, bytes, 17u);
        calls.LongAt(bytes).Should().Be(0x80014000);
        calls.Call(0xA85F, bytes, 15u);
        calls.LongAt(bytes).Should().Be(0x80004000);
        calls.Call(0xA866, bytes, calls.Text("12AbcD"));
        calls.LongAt(bytes).Should().Be(0x12ABCD00);
        calls.Word(0xA861).Should().Be(16807, "the first random number of the seed 1");

        // The point is there and back again.
        uint point = calls.Words(10, 20);
        calls.Call(0xA878, 5, 3);
        calls.Call(0xA870, point);
        calls.LongAt(point).Should().Be(0x0007000F);
        calls.Call(0xA871, point);
        calls.LongAt(point).Should().Be(0x000A0014);
        calls.Call(0xA878, 0, 0);
        calls.Call(0xA87E, 0x00010002u, point);
        calls.LongAt(point).Should().Be(0x000B0016);
        calls.Call(0xA87F, 0x00010002u, point);
        calls.LongAt(point).Should().Be(0x000A0014);
        calls.Call(0xA880, point, 7, 8);
        calls.LongAt(point).Should().Be(0x00080007);
        calls.Is(0xA881, 0x00080007u, 0x00080007u).Should().BeTrue();
        calls.Is(0xA881, 0x00080007u, 0x00080008u).Should().BeFalse();

        uint port = calls.Words(0, 0);
        calls.Call(0xA874, port);
        calls.Call(0xA873, calls.LongAt(port));
        calls.Call(0xA872, 0);
        calls.Call(0xA864, 0);

        // White on black is as black on white.
        calls.Clear();
        calls.Call(0xA863, 33u);
        calls.Call(0xA8A3, calls.Words(0, 0, 4, 10));
        calls.Count().Should().Be(40);
        calls.Call(0xA863, 30u);
        calls.Call(0xA862, 30u);
        calls.Call(0xA8A2, calls.Words(0, 0, 4, 5));
        calls.Count().Should().Be(20);
        calls.Call(0xA862, 33u);
        calls.Is(0xA865, 5, 0).Should().BeTrue();
        calls.Is(0xA865, 4, 0).Should().BeFalse();

        // A checkered background.
        calls.Call(0xA87C, calls.Bytes(0xAA, 0x55, 0xAA, 0x55, 0xAA, 0x55, 0xAA, 0x55));
        calls.Call(0xA8A3, calls.Words(0, 0, 8, 16));
        calls.Count().Should().Be(64);
        calls.Call(0xA87C, calls.Bytes(new byte[8]));

        // The routines that a port can have of its own: the standard ones.
        uint routines = calls.Bytes(new byte[13 * 4]);
        calls.Call(0xA8EA, routines);
        calls.LongAt(routines).Should().BeInRange(0x400000, 0x41FFFF);
    }

    private static void CallRectangles(MacDrawingCalls calls)
    {
        uint first = calls.Words(0, 0, 0, 0);
        uint both = calls.Words(0, 0, 0, 0);
        calls.Call(0xA8A7, first, 10, 20, 30, 40);
        Rectangle(calls, first).Should().Equal(20, 10, 40, 30);
        calls.Call(0xA8A8, first, 5, -5);
        Rectangle(calls, first).Should().Equal(15, 15, 35, 35);
        calls.Call(0xA8A9, first, 2, 3);
        Rectangle(calls, first).Should().Equal(18, 17, 32, 33);
        uint second = calls.Words(20, 0, 50, 25);
        calls.Is(0xA8AA, first, second, both).Should().BeTrue();
        Rectangle(calls, both).Should().Equal(20, 17, 32, 25);
        calls.Call(0xA8AB, first, second, both);
        Rectangle(calls, both).Should().Equal(18, 0, 50, 33);
        calls.Is(0xA8AA, first, calls.Words(40, 0, 50, 25), both).Should().BeFalse();
        Rectangle(calls, both).Should().Equal(0, 0, 0, 0);
        calls.Is(0xA8AE, both).Should().BeTrue();
        calls.Is(0xA8AE, first).Should().BeFalse();
        calls.Is(0xA8A6, first, first).Should().BeTrue();
        calls.Is(0xA8A6, first, second).Should().BeFalse();
        calls.Call(0xA8AC, 0x00090008u, 0x00010002u, both);
        Rectangle(calls, both).Should().Equal(1, 2, 9, 8);
        calls.Is(0xA8AD, 0x00010002u, both).Should().BeTrue();
        calls.Is(0xA8AD, 0x00090008u, both).Should().BeFalse();

        // Angles go clockwise from the top, and a slope is the columns for each line, a fixed-point number.
        ((int)calls.Long(0xA8BC, 45)).Should().Be(-0x10000);
        calls.Word(0xA8C4, 0xFFFF0000u).Should().Be(45);
        uint angle = calls.Words(0);
        calls.Call(0xA8C3, calls.Words(0, 0, 100, 100), 0x00320064u, angle);
        calls.At(angle).Should().Be(90);

        // From a 10 by 10 rectangle to one that is twice as wide and three times as high.
        uint from = calls.Words(0, 0, 10, 10);
        uint to = calls.Words(100, 50, 130, 70);
        uint point = calls.Words(5, 5);
        calls.Call(0xA8F9, point, from, to);
        calls.LongAt(point).Should().Be(0x0073003C);
        calls.Call(0xA880, point, 4, 5);
        calls.Call(0xA8F8, point, from, to);
        calls.LongAt(point).Should().Be(0x000F0008);
        uint rectangle = calls.Words(1, 2, 3, 4);
        calls.Call(0xA8FA, rectangle, from, to);
        Rectangle(calls, rectangle).Should().Equal(103, 54, 109, 58);
    }

    private static void CallRegions(MacDrawingCalls calls)
    {
        uint first = calls.Long(0xA8D8);
        uint second = calls.Long(0xA8D8);
        uint result = calls.Long(0xA8D8);
        calls.Is(0xA8E2, first).Should().BeTrue();
        calls.Call(0xA8DE, first, 10, 10, 30, 30);
        calls.Call(0xA8DF, second, calls.Words(20, 20, 40, 40));
        calls.Call(0xA8E4, first, second, result);
        Area(result).Should().Be(100);
        calls.Call(0xA8E5, first, second, result);
        Area(result).Should().Be(700);
        calls.Call(0xA8E6, first, second, result);
        Area(result).Should().Be(300);
        calls.Call(0xA8E7, first, second, result);
        Area(result).Should().Be(600);
        calls.Is(0xA8E8, 0x000C000Cu, result).Should().BeTrue();
        calls.Is(0xA8E8, 0x00190019u, result).Should().BeFalse();
        calls.Is(0xA8E9, calls.Words(21, 21, 29, 29), result).Should().BeFalse();
        calls.Is(0xA8E9, calls.Words(5, 5, 11, 11), result).Should().BeTrue();

        // Only a part of the port that is no rectangle can be seen: rectangles in it, half in it and outside.
        uint visible = calls.LongAt(Port + 24);
        calls.Call(0xA8DC, result, visible);
        foreach ((int left, int black) in ((int, int)[])[(12, 16), (18, 8), (22, 0)])
        {
            calls.Clear();
            calls.Call(0xA8A2, calls.Words(24, left, 28, left + 4));
            calls.Count().Should().Be(black);
            calls.Call(0xA893, left, 25);
            calls.Call(0xA891, left + 3, 25);
        }

        calls.Call(0xA8DF, visible, calls.Words(0, 0, MacDrawingCalls.Lines, 256));

        // The two again, now with shapes that are no rectangles.
        calls.Call(0xA8DC, result, first);
        calls.Is(0xA8E3, result, first).Should().BeTrue();
        calls.Call(0xA8E0, first, 5, 0);
        calls.Is(0xA8E3, result, first).Should().BeFalse();
        calls.Call(0xA8E5, first, result, second);
        Area(second).Should().BeGreaterThan(600);
        calls.Call(0xA8E4, first, result, second);
        Area(second).Should().BeInRange(100, 599);
        calls.Call(0xA8E1, result, 2, 2);
        Area(result).Should().Be(2 * (16 * 16 - 10 * 10));

        // A region from what is drawn, then twice as wide.
        calls.Call(0xA8DA);
        calls.Call(0xA8B7, calls.Words(0, 0, 20, 20));
        calls.Call(0xA8A1, calls.Words(0, 24, 20, 44));
        calls.Call(0xA8D2, first);
        calls.Call(0xA893, 50, 0);
        calls.Call(0xA891, 60, 0);
        calls.Call(0xA891, 60, 10);
        calls.Call(0xA891, 50, 0);
        calls.Call(0xA8DB, second);
        int area = Area(second);
        area.Should().BeGreaterThan(700);
        calls.Call(0xA8DC, second, result);
        calls.Call(0xA8FB, result, calls.Words(0, 0, 32, 64), calls.Words(0, 0, 32, 128));
        Area(result).Should().BeCloseTo(2 * area, 50);

        // A clip region of any shape: the routines that draw through a mask, in each of the modes.
        calls.Call(0xA87A, result);
        calls.Call(0xA879, second);
        uint image = ImageBits(calls);
        for (int mode = 8; mode < 16; mode++)
        {
            calls.Clear();
            calls.Call(0xA89C, mode);
            calls.Call(0xA8A2, calls.Words(0, 0, 64, 256));
            calls.Count().Should().Be(mode is 8 or 9 or 10 ? area : 0, $"of mode {mode}");
            calls.Call(0xA893, 0, 5);
            calls.Call(0xA891, 70, 12);
            for (int source = 0; source < 8; source++)
            {
                calls.Call(0xA8EC, image, image, calls.Words(0, 0, 20, 60), calls.Words(1, 3, 21, 63), source, 0u);
            }
        }

        calls.Call(0xA89E);
        calls.Call(0xA879, result);
        calls.Call(0xA8DD, first);
        calls.Is(0xA8E2, first).Should().BeTrue();
        calls.Call(0xA8D9, first);
        calls.Call(0xA8D9, second);
        calls.Call(0xA8D9, result);

        int Area(uint region)
        {
            calls.Clear();
            calls.Call(0xA8D3, region);
            int black = calls.Count();
            calls.Call(0xA8D5, region);
            calls.Count().Should().Be(0);
            calls.Call(0xA8D6, region, Gray(calls));
            calls.Call(0xA8D4, region);
            calls.Count().Should().Be(0);
            return black;
        }
    }

    private static void CallImages(MacDrawingCalls calls, bool hasLargeRom)
    {
        uint image = ImageBits(calls);
        uint from = calls.Words(0, 0, 8, 16);
        foreach (int factor in (int[])[1, 2, 3, 4, 5, 6, 8, 13])
        {
            DrawLetter();
            calls.Call(0xA8EC, image, image, from, calls.Words(10, 9, 10 + 8 * 3, 9 + 16 * factor), 0, 0u);
            for (int line = 0; line < 24; line++)
            {
                for (int column = 0; column < 16 * factor; column++)
                {
                    calls.IsBlack(10 + line, 9 + column).Should().Be(
                        calls.IsBlack(line / 3, column / factor), $"{factor} times, line {line}, column {column}");
                }
            }
        }

        // The letter's first columns, for more.
        foreach (int factor in (int[])[16, 24, 32])
        {
            DrawLetter();
            calls.Call(0xA8EC, image, image, calls.Words(0, 0, 8, 6), calls.Words(10, 7, 18, 7 + 6 * factor), 0, 0u);
            for (int column = 0; column < 6 * factor; column++)
            {
                calls.IsBlack(12, 7 + column).Should().Be(calls.IsBlack(2, column / factor), $"{factor} times, {column}");
            }
        }

        // Widths that are no multiples, and narrower ones.
        foreach (int width in (int[])[24, 12, 8, 4, 7, 21])
        {
            DrawLetter();
            calls.Call(0xA8EC, image, image, from, calls.Words(10, 100, 18, 100 + width), 0, 0u);
            calls.IsBlack(10, 100).Should().BeTrue();
            calls.IsBlack(10, 100 + width - 1).Should().BeTrue();
            calls.IsBlack(10, 100 + width).Should().BeFalse();
        }

        if (hasLargeRom) { CallMasks(); }
        uint update = calls.Long(0xA8D8);
        calls.Clear();
        calls.Call(0xA8A2, calls.Words(4, 8, 8, 16));
        calls.Call(0xA8EF, calls.Words(0, 0, 32, 64), 3, 2, update);
        calls.IsBlack(6, 11).Should().BeTrue();
        calls.IsBlack(4, 8).Should().BeFalse();
        calls.Count().Should().Be(32);
        calls.Is(0xA8E8, 0x00000000u, update).Should().BeTrue();
        calls.Is(0xA8E8, 0x00100010u, update).Should().BeFalse();
        calls.Call(0xA8D9, update);

        // Bytes packed and unpacked again.
        byte[] plain = [1, 2, 3, 4, 4, 4, 4, 4, 4, 5, 6, 6, 6, 0, 0, 0, 0, 0, 0, 9];
        uint source = calls.Bytes(plain);
        uint packed = calls.Bytes(new byte[40]);
        uint again = calls.Bytes(new byte[40]);
        uint sourceAt = calls.Words((int)(source >> 16), (int)source);
        uint packedAt = calls.Words((int)(packed >> 16), (int)packed);
        calls.Call(0xA8CF, sourceAt, packedAt, plain.Length);
        calls.LongAt(sourceAt).Should().Be(source + (uint)plain.Length);
        calls.LongAt(packedAt).Should().BeInRange(packed + 8, packed + 19);
        packedAt = calls.Words((int)(packed >> 16), (int)packed);
        uint againAt = calls.Words((int)(again >> 16), (int)again);
        calls.Call(0xA8D0, packedAt, againAt, plain.Length);
        calls.BytesAt(again, plain.Length).Should().Equal(plain);

        // The three calls that only the 128K ROM has.
        void CallMasks()
        {
            // Through a mask.
            DrawLetter();
            calls.Call(0xA8A2, calls.Words(20, 0, 28, 8));
            calls.Call(0xA817, image, image, image, from, calls.Words(20, 0, 28, 16), calls.Words(30, 32, 38, 48));
            calls.IsBlack(30, 32).Should().BeTrue();
            calls.IsBlack(30, 47).Should().BeFalse("the mask is white there");

            // The inside of a frame, by filling it from a point in it, and by filling around it.
            calls.Clear();
            calls.Call(0xA8A1, calls.Words(2, 34, 12, 60));
            const uint Second = MacDrawingCalls.Image + 32 * 32;
            calls.Call(0xA839, MacDrawingCalls.Image, Second, 32, 32, 16, 16, 40, 5);
            calls.IsBlack(32 + 5, 40).Should().BeTrue();
            calls.IsBlack(32 + 5, 62).Should().BeFalse();
            calls.Count().Should().Be(260 - 8 * 24 + 8 * 24);
            calls.Call(0xA838, MacDrawingCalls.Image, Second, 32, 32, 16, 16);
            calls.Count().Should().Be(260 - 8 * 24 + 260);
        }

        // A frame with a line across.
        void DrawLetter()
        {
            calls.Clear();
            calls.Call(0xA8A1, from);
            calls.Call(0xA893, 0, 0);
            calls.Call(0xA891, 15, 7);
        }
    }

    private static void CallFonts(MacDrawingCalls calls, bool hasLargeRom)
    {
        uint name = calls.Bytes(new byte[256]);
        calls.Call(0xA8FF, 3, name);
        calls.BytesAt(name, 7).Should().Equal(calls.BytesAt(calls.Text("Geneva"), 7));
        uint number = calls.Words(-1);
        calls.Call(0xA900, name, number);
        calls.At(number).Should().Be(3);
        calls.Call(0xA900, calls.Text("No such font"), number);
        calls.At(number).Should().Be(0);
        calls.Is(0xA902, 3, 9).Should().BeTrue();
        calls.Is(0xA902, 3, 77).Should().BeFalse();

        // Letters of a font of its own, of one that is enlarged, in all styles.
        uint measures = calls.Words(0, 0, 0, 0);
        uint fixedMeasures = calls.Bytes(new byte[20]);
        uint text = calls.Text("Retro");
        uint places = calls.Bytes(new byte[24]);
        foreach ((int font, int size) in ((int, int)[])[(0, 12), (3, 9), (3, 0), (4, 9), (3, 31), (3, 7), (200, 12)])
        {
            foreach (int style in (int[])[0, 1, 2, 4, 8, 16, 32, 64, 127])
            {
                calls.Clear();
                calls.Call(0xA887, font);
                calls.Call(0xA88A, size);
                calls.Call(0xA888, style);
                calls.Call(0xA88B, measures);
                int width = calls.Word(0xA88C, text);
                width.Should().BeGreaterThan(0);
                if (hasLargeRom) { Measure(font, size, style, width); }
                calls.Word(0xA886, text, 1, 5).Should().Be((short)width);
                calls.Call(0xA893, 20, 40);
                calls.Call(0xA884, text);
                calls.Count().Should().BeGreaterThan(20);
            }
        }

        if (hasLargeRom) { ScaleFonts(); }
        calls.Call(0xA88A, 12);
        calls.Call(0xA887, 0);
        calls.Word(0xA88D, (int)'W').Should().BeGreaterThan(5);
        calls.Call(0xA903, 0x100);
        calls.Call(0xA903, 0);

        // A font for text that is drawn three times as high and twice as wide.
        uint request = calls.Words(3, 12, 0x0001, 0, 3, 2, 1, 1);
        uint answer = calls.Long(0xA901, request);
        answer.Should().Be(0x998);
        // A device that has no driver leaves the screen's table, and then the screen's is asked for again.
        calls.Long(0xA901, calls.Words(3, 12, 0x0001, 0xF000, 1, 1, 1, 1)).Should().Be(answer);
        calls.Long(0xA901, request).Should().Be(answer);

        uint numerators = calls.Words(3, 2);
        uint denominators = calls.Words(1, 1);
        calls.Word(0xA8ED, 5, text + 1, numerators, denominators, measures).Should().BeGreaterThan(0);

        // The 128K ROM's own two ways to measure text.
        void Measure(int font, int size, int style, int width)
        {
            calls.Call(0xA835, fixedMeasures);

            // The ROM divides by the scale instead of enlarging: the font for 7 points has 14.
            if (size == 7 && style == 0) { calls.At(fixedMeasures).Should().Be(28); }
            if (size is not (7 or 31))
            {
                calls.At(fixedMeasures).Should().Be(calls.At(measures), $"of font {font}, size {size}, style {style}");
            }

            calls.Call(0xA837, 5, text + 1, places);
            calls.At(places + 10).Should().Be((short)width);
        }

        void ScaleFonts()
        {
            // Fonts that are scaled less than their widths, and fractional widths (FractEnable).
            calls.Call(0xA834, 0x100);
            calls.Word(0xA88C, text).Should().BeGreaterThan(0);
            const uint Fractional = 0xBF4;
            calls.SetLong(Fractional, calls.LongAt(Fractional) | 0x0100_0000);
            calls.Call(0xA888, 0);
            foreach (int font in (int[])[0, 3, 4, 20, 22])
            {
                calls.Call(0xA887, font);
                foreach (int size in (int[])[12, 31, 7])
                {
                    calls.Call(0xA88A, size);
                    calls.Word(0xA88C, text).Should().BeInRange((short)(size * 2), (short)(size * 4));
                }
            }

            calls.SetLong(Fractional, calls.LongAt(Fractional) & 0x00FF_FFFF);
            calls.Call(0xA834, 0);
        }
    }

    private static void DrawEverything(MacDrawingCalls calls)
    {
        calls.Call(0xA89E);
        calls.Call(0xA887, 0);
        calls.Call(0xA88A, 0);
        calls.Call(0xA888, 0);
        calls.Call(0xA889, 1);
        calls.Call(0xA88E, 0u);
        calls.Call(0xA863, 30u);
        calls.Call(0xA862, 33u);
        calls.Call(0xA8F2, 100, 4, calls.Long(0xA8D8));

        // Each kind of shape: framed, painted, inverted, erased in part and filled.
        uint box = calls.Words(2, 2, 14, 22);
        calls.Call(0xA89B, 2, 1);
        calls.Call(0xA8A1, box);
        calls.Call(0xA8B0, Next(), 6, 6);
        calls.Call(0xA8B7, Next());
        calls.Call(0xA8BE, Next(), 30, 200);
        calls.Call(0xA89D, Gray(calls));
        calls.Call(0xA8A2, Next());
        calls.Call(0xA8B1, Next(), 6, 6);
        calls.Call(0xA8B8, Next());
        calls.Call(0xA8BF, Next(), 300, 100);
        calls.Call(0xA8A9, box, 3, 2);
        calls.Call(0xA8A3, box);
        calls.Call(0xA8A9, box, -3, -2);
        calls.Call(0xA8A7, box, 2, 18, 22, 30);
        calls.Call(0xA8A4, box);
        calls.Call(0xA8B3, Next(), 8, 4);
        calls.Call(0xA8BA, Next());
        calls.Call(0xA8C1, Next(), 90, -45);
        calls.Call(0xA8A5, Next(), Gray(calls));
        calls.Call(0xA8B4, Next(), 8, 4, Gray(calls));
        calls.Call(0xA8BB, Next(), Gray(calls));
        calls.Call(0xA8C2, Next(), 0, 270, Gray(calls));
        calls.Call(0xA8A9, box, 5, 3);
        calls.Call(0xA8B2, box, 3, 3);
        calls.Call(0xA8B9, Next());
        calls.Call(0xA8C0, box, 0, 90);
        calls.Call(0xA89E);

        // Lines, with a wide pen too, and the pen's state there and back.
        uint state = calls.Bytes(new byte[18]);
        calls.Call(0xA898, state);
        calls.Call(0xA893, 5, 60);
        calls.Call(0xA891, 60, 34);
        calls.Call(0xA89B, 5, 3);
        calls.Call(0xA89C, 10);
        calls.Call(0xA892, 30, 20);
        calls.Call(0xA894, -20, -9);
        calls.Call(0xA892, -30, 3);
        calls.Call(0xA896);
        calls.Call(0xA892, 100, 1);
        calls.Call(0xA897);
        uint pen = calls.Words(0, 0);
        calls.Call(0xA89A, pen);
        calls.LongAt(pen).Should().Be(0x0031008C);
        calls.Call(0xA899, state);

        // A polygon, moved and mapped.
        uint polygon = calls.Long(0xA8CB);
        calls.Call(0xA893, 100, 34);
        calls.Call(0xA891, 130, 40);
        calls.Call(0xA891, 104, 60);
        calls.Call(0xA891, 100, 34);
        calls.Call(0xA8CC);
        calls.Call(0xA8C6, polygon);
        calls.Call(0xA8CE, polygon, 20, 0);
        calls.Call(0xA8C7, polygon);
        calls.Call(0xA8CE, polygon, 5, 5);
        calls.Call(0xA8C9, polygon);
        calls.Call(0xA8FC, polygon, calls.Words(0, 0, 64, 256), calls.Words(0, 10, 64, 200));
        calls.Call(0xA8C8, polygon);
        calls.Call(0xA8CE, polygon, 30, 0);
        calls.Call(0xA8CA, polygon, Gray(calls));
        calls.Call(0xA8CD, polygon);

        // A region that is no rectangle, in each way.
        uint region = calls.Long(0xA8D8);
        calls.Call(0xA8DA);
        calls.Call(0xA8B7, calls.Words(34, 170, 54, 200));
        calls.Call(0xA8DB, region);
        calls.Call(0xA8D2, region);
        calls.Call(0xA8E0, region, 12, 4);
        calls.Call(0xA8D3, region);
        calls.Call(0xA8E0, region, 12, 0);
        calls.Call(0xA8D5, region);
        calls.Call(0xA8E0, region, 5, 5);
        calls.Call(0xA8D4, region);
        calls.Call(0xA8E0, region, 12, 0);
        calls.Call(0xA8D6, region, Gray(calls));
        calls.Call(0xA8D9, region);

        // Text, whose places the picture keeps in a short form where it can.
        uint text = calls.Text("Retrocore 128");
        calls.Call(0xA893, 150, 12);
        calls.Call(0xA884, text);
        calls.Call(0xA893, 150, 24);
        calls.Call(0xA88E, 0x18000u);
        calls.Call(0xA888, 1);
        calls.Call(0xA885, text, 1, 6);
        calls.Call(0xA883, (int)'x');
        calls.Call(0xA887, 3);
        calls.Call(0xA88A, 18);
        calls.Call(0xA888, 6);
        calls.Call(0xA889, 2);
        calls.Call(0xA893, 10, 50);
        calls.Call(0xA884, text);

        // An image, narrow and wide.
        uint image = ImageBits(calls);
        calls.Call(0xA8EC, SmallBits(calls), image, calls.Words(0, 0, 8, 16), calls.Words(40, 60, 56, 92), 1, 0u);
        calls.Call(0xA8EC, WideBits(calls), image, calls.Words(0, 0, 2, 96), calls.Words(62, 100, 64, 196), 0, 0u);

        // The box to the right.
        uint Next()
        {
            calls.Call(0xA8A8, box, 23, 0);
            return box;
        }
    }

    private static uint ImageBits(MacDrawingCalls calls) =>
        calls.Words(6, 0x2000, MacDrawingCalls.RowBytes, 0, 0, MacDrawingCalls.Lines, 256);

    private static uint SmallBits(MacDrawingCalls calls)
    {
        uint image = calls.Words(0xFFFF, 0x8001, 0xBFFD, 0xA005, 0xA005, 0xBFFD, 0x8001, 0xFFFF);
        return calls.Words((int)(image >> 16), (int)image, 2, 0, 0, 8, 16);
    }

    private static uint WideBits(MacDrawingCalls calls)
    {
        uint image = calls.Bytes(Convert.FromHexString("FFFFFFFFFFFF123400000000555500000000FFFFFFFFFFFF"));
        return calls.Words((int)(image >> 16), (int)image, 12, 0, 0, 2, 96);
    }

    private static uint Gray(MacDrawingCalls calls) => calls.Bytes(Convert.FromHexString("AA55AA55AA55AA55"));

    private static short[] Rectangle(MacDrawingCalls calls, uint address) =>
        [calls.At(address), calls.At(address + 2), calls.At(address + 4), calls.At(address + 6)];

    /// <summary>
    ///  Gets the routines of a module whose documentation has a <c>Keeps:</c> section.
    /// </summary>
    /// <param name="module">The module's name in <c>PlusRom.*.asm</c>.</param>
    /// <returns>Their names.</returns>
    internal static IEnumerable<string> RoutinesWithKeeps(string module) => RoutinesWithKeeps("PlusRom", module);

    /// <summary>
    ///  Gets the routines of a source's module whose documentation has a <c>Keeps:</c> section.
    /// </summary>
    /// <param name="source">What the names of the source's files start with.</param>
    /// <param name="module">The module's name.</param>
    /// <returns>Their names.</returns>
    internal static IEnumerable<string> RoutinesWithKeeps(string source, string module) =>
        EntriesWithKeeps(source, module).Where(name => !name.Contains(':'));

    /// <summary>
    ///  Gets the routines of a source's module, and the entries inside of them, whose documentation has a <c>Keeps:</c>
    ///  section.
    /// </summary>
    /// <param name="source">What the names of the source's files start with.</param>
    /// <param name="module">The module's name.</param>
    /// <returns>Their names, with the routine's before an entry's.</returns>
    internal static IEnumerable<string> EntriesWithKeeps(string source, string module)
    {
        bool keeps = false;
        string routine = "";
        foreach (string text in File.ReadLines(Path.Join(SourceFolder, $"{source}.{module}.asm")))
        {
            string line = text.Trim();
            if (line.StartsWith(";; Keeps:", StringComparison.Ordinal))
            {
                keeps = true;
            }
            else if (line == ".endproc")
            {
                routine = "";
            }
            else if (line.StartsWith(".proc ", StringComparison.Ordinal))
            {
                routine = line[6..];
                if (keeps) { yield return routine; }
                keeps = false;
            }
            else if (line.EndsWith(':') && line[0] != ';')
            {
                // Some routines go on into the next one, and are only a label.
                if (keeps) { yield return routine.Length == 0 ? line[..^1] : $"{routine}::{line[..^1]}"; }
                keeps = false;
            }
        }
    }

    /// <summary>
    ///  Assembles the source.
    /// </summary>
    /// <param name="revision">The ROM's revision, 1 to 3.</param>
    /// <returns>The result.</returns>
    internal static AssemblyResult Assemble(int revision = 3) =>
        MacDebugTarget.AssemblePlusRom(Path.Join(SourceFolder, "PlusRom.asm"), revision);

    // The top frame's source file and line.
    private static (string? Path, int? Line) Top(DapTestClient client)
    {
        JsonNode? top = client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"]?[0];
        return ((string?)top?["source"]?["path"], (int?)top?["line"]);
    }

    // Writes a ROM as the Macintosh Plus's two chips, which the 512K enhanced's launch takes too. The caller deletes the
    // folder.
    private static string RomFolder(ReadOnlySpan<byte> rom)
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-mac-plus-").FullName;
        MacRoms.WritePlusChips(rom, folder);
        return folder;
    }
}
