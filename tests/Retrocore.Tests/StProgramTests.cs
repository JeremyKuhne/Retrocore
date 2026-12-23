// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Chips.Scsi;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using System.Buffers.Binary;
using System.Text;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Atari ST's programs under the debugger: GEMDOS's program files and their symbols, the disk a launch's
///  <c>executable</c> starts from, and the start itself with Atari's TOS (see <see cref="StRoms"/>).
/// </summary>
[TestClass]
public sealed class StProgramTests
{
    // A program that writes Hello, counts and ends, which HiSoft's GenST 2.08 assembled in the emulated machine with
    // OPT X+. Its source is these tests':
    //
    //         opt     x+
    // count   equ     5
    //         section TEXT
    // start:  move.l  #message,-(sp)
    //         move.w  #9,-(sp)
    //         trap    #1
    //         addq.l  #6,sp
    // a_rather_long_label:
    //         move.w  #count,counter
    //         move.l  #tablex,d0
    //         bsr     sub_routine_one
    //         clr.w   -(sp)
    //         trap    #1
    // sub_routine_one:
    //         addq.w  #1,counter
    // .local: rts
    //         section DATA
    // message: dc.b   'Hello',13,10,0
    //         even
    // tablex: dc.l    start,message,counter
    //         section BSS
    // buffer: ds.b    10
    // counter: ds.w   1
    // the_end_of_everything: ds.l 4
    private const string Hello =
        "YBoAAAAsAAAAFAAAABwAAACaAAAAAAAAAAAAAC88AAAALD88AAlOQVyPM/wABQAAAEogPAAAADRhAAAGQmdOQVJ5AAAASk51SGVsbG8NCgAA"
            + "AAAAAAAALAAAAEpzdGFydAAAAKIAAAAAAGJ1ZmZlcgAAoQAAAAAAdGFibGV4AACkAAAAAAhjb3VudGVyAKEAAAAACm1lc3NhZ2UApAAA"
            + "AAAAc3ViX3JvdXSiSAAAACRpbmVfb25lAAAAAAAAAGFfcmF0aGVyokgAAAAOX2xvbmdfbGFiZWwAAAB0aGVfZW5kX6FIAAAADG9mX2V2"
            + "ZXJ5dGhpbmcAAAAAAhAGDg4EBAA=";

    private const int SymbolTable = 0x1C + 0x2C + 0x14;

    /// <summary>
    ///  GenST's symbols count from their own segments, and its long names go on in a second entry.
    /// </summary>
    [TestMethod]
    public void ReadsGenStSymbols()
    {
        StProgram program = new(Convert.FromBase64String(Hello));
        program.TextLength.Should().Be(0x2C);
        program.DataLength.Should().Be(0x14);
        program.BssLength.Should().Be(0x1C);
        program.HasOtherSymbols.Should().BeFalse();
        StProgramSymbol[] expected =
        [
            new("start", 0, IsConstant: false),
            new("buffer", 0x40, IsConstant: false),
            new("tablex", 0x34, IsConstant: false),
            new("counter", 0x4A, IsConstant: false),
            new("message", 0x2C, IsConstant: false),
            new("sub_routine_one", 0x24, IsConstant: false),
            new("a_rather_long_label", 0x0E, IsConstant: false),
            new("the_end_of_everything", 0x4C, IsConstant: false)
        ];

        program.Symbols.Should().Equal(expected);
    }

    /// <summary>
    ///  Symbols that count from the start of the text, as a value past its segment's end tells, are left as they are;
    ///  an equate is a constant, and one from another file has no place.
    /// </summary>
    [TestMethod]
    public void ReadsSymbolsFromTheStartOfTheText()
    {
        byte[] file = Convert.FromBase64String(Hello);
        BinaryPrimitives.WriteUInt32BigEndian(file.AsSpan(0x0E), 4 * 14);
        Symbol(0, "main", 0xA200, 0x10);
        Symbol(1, "_table", 0xA400, 0x34);
        Symbol(2, "EIGHTCHR", 0xC000, 0x1234);
        Symbol(3, "elsewher", 0x8800, 0);
        StProgram program = new(file);
        StProgramSymbol[] expected =
        [
            new("main", 0x10, IsConstant: false),
            new("_table", 0x34, IsConstant: false),
            new("EIGHTCHR", 0x1234, IsConstant: true)
        ];

        program.Symbols.Should().Equal(expected);

        // The header's reserved word marks another compiler's table.
        file[0x12] = 1;
        new StProgram(file).Symbols.Should().BeEmpty();
        new StProgram(file).HasOtherSymbols.Should().BeTrue();

        void Symbol(int index, string name, int type, uint value)
        {
            Span<byte> entry = file.AsSpan(SymbolTable + (index * 14), 14);
            entry.Clear();
            Encoding.ASCII.GetBytes(name, entry);
            BinaryPrimitives.WriteUInt16BigEndian(entry[8..], (ushort)type);
            BinaryPrimitives.WriteUInt32BigEndian(entry[10..], value);
        }
    }

    /// <summary>
    ///  A file that isn't a program, or is shorter than its header says, is refused.
    /// </summary>
    [TestMethod]
    public void RefusesABadProgram()
    {
        byte[] file = Convert.FromBase64String(Hello);
        Action cut = () => _ = new StProgram(file[..^30]);
        cut.Should().Throw<InvalidDataException>().WithMessage("*246 bytes*");
        file[0] = 0;
        Action other = () => _ = new StProgram(file);
        other.Should().Throw<InvalidDataException>().WithMessage("*$601A*");
    }

    /// <summary>
    ///  A built disk has the files' clusters in order in both tables, and their entries in the root directory.
    /// </summary>
    [TestMethod]
    public void BuildsADiskOfFiles()
    {
        byte[] large = new byte[2500];
        new Random(1).NextBytes(large);
        byte[] disk = StFileDisk.Build([("LARGE.PRG", large), ("EMPTY", []), ("SMALL.X", [1, 2, 3])]);
        disk.Should().HaveCount(720 * 1024);
        StDiskFormat.IsImage(disk).Should().BeTrue();
        disk[0x15].Should().Be(0xF9);

        // Clusters 2 to 4, then 5: 003, 004, FFF, FFF after the table's own F9, FF, FF.
        disk[0x200..0x20A].Should().Equal(0xF9, 0xFF, 0xFF, 0x03, 0x40, 0x00, 0xFF, 0xFF, 0xFF, 0x00);
        disk[0xC00..0xC0A].Should().Equal(disk[0x200..0x20A]);
        Encoding.ASCII.GetString(disk, 0x1600, 11).Should().Be("LARGE   PRG");
        disk[0x161A..0x1620].Should().Equal(2, 0, 0xC4, 0x09, 0, 0);
        disk[0x163A..0x1640].Should().Equal(0, 0, 0, 0, 0, 0);
        disk[0x165A..0x1660].Should().Equal(5, 0, 3, 0, 0, 0);
        disk.AsSpan(0x2400, large.Length).SequenceEqual(large).Should().BeTrue();
        disk[0x3000..0x3004].Should().Equal(1, 2, 3, 0);

        StFileDisk.Clusters.Should().Be(711);
        StFileDisk.Name("program.rsc").Should().Be("PROGRAM.RSC");
        StFileDisk.Name("a name.txt").Should().BeNull();
        StFileDisk.Name("toolongname").Should().BeNull();
        Action twice = () => StFileDisk.Build([("A", []), ("A", [])]);
        twice.Should().Throw<ArgumentException>();
        Action full = () => StFileDisk.Build([("A", new byte[712 * 1024])]);
        full.Should().Throw<ArgumentException>().WithMessage("*712 KB*711*");
    }

    /// <summary>
    ///  A launch refuses a program with an older TOS, with a disk in drive A or a hard disk, and other options that
    ///  don't go with one.
    /// </summary>
    [TestMethod]
    public void LaunchRefusesWhatCannotStart()
    {
        string folder = StDebugTargetTests.RomFolder();
        try
        {
            string path = Path.Join(folder, "hello.prg");
            File.WriteAllBytes(path, Convert.FromBase64String(Hello));
            Refused("*tos 1.04*", ("executable", path), ("tos", "1.02"));
            Refused("*drive A*", ("executable", path), ("disks", new JsonArray("a.st")));
            Refused("*drive A*", ("executable", path), ("hardDisks", new JsonArray("a.img")));
            Refused("*one of*", ("executable", path), ("source", "a.s"));
            Refused("*125*", ("executable", path), ("commandLine", new string('x', 126)));
            Refused("*bootSeconds*", ("executable", path), ("bootSeconds", 5));
            Refused("*list of files*", ("executable", path), ("programFiles", "a.txt"));
            Refused("*8 characters*", ("executable", path), ("programFiles", new JsonArray("a file.txt")));

            // The disk is in the drive from the start, for a host that only runs the machine. A null stands for a file
            // that is gone, and the options do nothing without a program.
            JsonObject given = new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false,
                ["programFiles"] = new JsonArray((JsonNode?)null)
            };

            StDebugTarget.Launch(given).Machine.Drives[0].Disk.Should().BeNull();
            given["executable"] = path;
            StDebugTarget.Launch(given).Machine.Drives[0].Disk.Should().NotBeNull();
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }

        void Refused(string message, params (string Name, JsonNode Value)[] options)
        {
            JsonObject args = new() { ["romDirectory"] = folder, ["controllers"] = false };
            foreach ((string name, JsonNode value) in options) { args[name] = value; }
            Action launch = () => StDebugTarget.Launch(args);
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  With Atari's ROM, a program starts though a hard disk that starts by itself is back on the port, as a saved
    ///  machine's is: the disk comes out, and its changes are kept.
    /// </summary>
    [TestMethod]
    public void StartTakesOutAHardDisk()
    {
        StRoms.LoadOrSkip("st/tos104.bin");
        MemoryBlockDevice disk = new(StRoms.LoadHardDiskOrSkip(), isReadOnly: false);
        disk.MarkChanged();
        string path = Path.GetTempFileName();
        try
        {
            File.WriteAllBytes(path, Convert.FromBase64String(Hello));
            StDebugTarget target = StDebugTarget.Launch(
                new() { ["romDirectory"] = StRoms.Directory, ["executable"] = path });

            ScsiHardDiskSlot slot = target.Machine.Bus.HardDisks[0];
            slot.Insert(disk, "saved.img", "IMG");
            StProgramModule module = target.StartProgram(() => { });
            module.TryResolve("START", out long start).Should().BeTrue();
            start.Should().Be(target.ProgramCounter);
            slot.Disk.Should().BeNull();
            MediaActions.Ejected(slot).Should().ContainSingle();
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  With Atari's ROM, TOS starts the launch's program from its disk and the machine stops at its first
    ///  instruction, with the command line in its basepage; breakpoints take its symbols' names, the call stack names
    ///  its routines, and it ends at the desktop.
    /// </summary>
    /// <param name="name">The program's file name.</param>
    /// <param name="model">The machine's model.</param>
    /// <param name="tos">The version of TOS.</param>
    /// <param name="monitor">The monitor.</param>
    /// <param name="rom">One of its ROMs.</param>
    [TestMethod]
    [DataRow("hello.prg", "st", "1.04", "color", "st/tos104.bin")]
    [DataRow("a long name.ttp", "megast", "1.04", "monochrome", "st/tos104.bin")]
    [DataRow("hello.prg", "stacy", "1.04", "monochrome", "st/tos104.bin")]
    [DataRow("hello.prg", "ste", "1.62", "color", "ste/tos162.bin")]
    [DataRow("hello.prg", "megaste", "2.05", "monochrome", "megaste/atari mega ste 205 018 tms27c010.bin")]
    [DataRow("a long name.ttp", "megaste", "2.06", "color", "megaste/tos206.bin")]
    public void StartsAProgramWithItsSymbols(string name, string model, string tos, string monitor, string rom)
    {
        StRoms.LoadOrSkip(rom);
        if (tos == "2.05") { StRoms.LoadOrSkip(rom.Replace("018", "019")); }
        string folder = Directory.CreateTempSubdirectory("retrocore-st-").FullName;
        try
        {
            string path = Path.Join(folder, name);
            File.WriteAllBytes(path, Convert.FromBase64String(Hello));
            File.WriteAllText(Path.ChangeExtension(path, ".rsc"), "Beside");
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new()
            {
                ["machine"] = "atarist",
                ["romDirectory"] = StRoms.Directory,
                ["model"] = model,
                ["tos"] = tos,
                ["monitor"] = monitor,
                ["executable"] = path,
                ["commandLine"] = "one two",
                ["stopOnEntry"] = true
            });

            client.Request("setFunctionBreakpoints", new()
            {
                ["breakpoints"] = new JsonArray(new JsonObject { ["name"] = "sub_routine_one" })
            });

            client.Request("configurationDone", []);
            client.Event("stopped").String("reason").Should().Be("entry");
            StDebugTarget target = StDebugTargetTests.Target(client);
            uint text = target.ProgramCounter;
            Peek(text - 0x80, 9).Should().Equal([7, .. "one two"u8, 0]);
            FrameNames()[0].Should().Be("start");
            Disassembled(text + 0x0E).Should().Be("a_rather_long_label");

            client.Request("continue", new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be("function breakpoint");
            target.ProgramCounter.Should().Be(text + 0x24);
            Peek(text + 0x4A, 2).Should().Equal(0, 5);
            FrameNames()[..2].Should().Equal("sub_routine_one", "a_rather_long_label");
            client.Request("evaluate", new() { ["expression"] = "counter" }).String("result")
                .Should().Contain($"{text + 0x4A:X}");

            client.Request("next", new() { ["threadId"] = 1 });
            client.Event("stopped");
            Peek(text + 0x4A, 2).Should().Equal(0, 6);

            byte[] Peek(uint address, int length) =>
                [.. Enumerable.Range(0, length).Select(offset => target.Peek(address + (uint)offset))];

            string? Disassembled(uint address) => client.Request("disassemble", new()
            {
                ["memoryReference"] = $"0x{address:X6}",
                ["instructionCount"] = 1
            })["instructions"]?[0].String("symbol");

            string[] FrameNames() =>
            [
                .. client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"]?.AsArray()
                    .Select(frame => frame.String("name") ?? "") ?? []
            ];
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
