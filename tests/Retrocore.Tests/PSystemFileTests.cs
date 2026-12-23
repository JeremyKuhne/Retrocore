// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Pascal;

namespace Retrocore.Tests;

/// <summary>
///  The p-System's version IV.0 volumes (<see cref="PSystemVolume"/>) and code files (<see cref="PSystemCodeFile"/>),
///  made here as its Internal Architecture guide says, in either order of a word's bytes.
/// </summary>
[TestClass]
public class PSystemFileTests
{
    private const int Block = 512;

    /// <summary>
    ///  A volume reads as its files, with each one's bytes and date.
    /// </summary>
    /// <param name="mostFirst">Whether its words have the most significant byte first.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void VolumeReadsItsFiles(bool mostFirst)
    {
        byte[] image = new byte[180 * Block];
        Span<byte> directory = image.AsSpan(2 * Block);
        Word(directory, 2, 6, mostFirst);
        Name(directory[6..], "WORK");
        Word(directory, 14, 180, mostFirst);
        Word(directory, 16, 1, mostFirst);
        Span<byte> entry = directory[26..];
        Word(entry, 0, 10, mostFirst);
        Word(entry, 2, 12, mostFirst);
        Word(entry, 4, (int)PascalFileKind.Code, mostFirst);
        Name(entry[6..], "HELLO.CODE");
        Word(entry, 22, 3, mostFirst);
        Word(entry, 24, 1 | (15 << 4) | (82 << 9), mostFirst);
        image[(10 * Block) + 7] = 0x42;
        image[(11 * Block) + 2] = 0x43;

        PSystemVolume.IsVolume(image).Should().BeTrue();
        PSystemVolume volume = PSystemVolume.Read(image);
        volume.Name.Should().Be("WORK");
        volume.Files.Should().Equal(
            new PascalFileEntry("HELLO.CODE", 10, 12, PascalFileKind.Code, 3, new DateOnly(1982, 1, 15)));

        byte[] data = volume.ReadFile(volume.Files[0]);
        data.Should().HaveCount(Block + 3);
        data[7].Should().Be(0x42);
        data[^1].Should().Be(0x43);

        Action outside = () => volume.ReadFile(volume.Files[0] with { NextBlock = 181 });
        outside.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  An image with no directory at block 2 is refused.
    /// </summary>
    [TestMethod]
    public void AnImageWithNoDirectoryIsRefused()
    {
        PSystemVolume.IsVolume(new byte[180 * Block]).Should().BeFalse();
        PSystemVolume.IsVolume(new byte[100]).Should().BeFalse();
        Action read = () => PSystemVolume.Read(new byte[180 * Block]);
        read.Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A code file reads as its segments, their procedures and the units they use, over two dictionaries.
    /// </summary>
    /// <param name="mostFirst">Whether its words have the most significant byte first.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void CodeFileReadsItsSegments(bool mostFirst)
    {
        byte[] data = CodeFile(mostFirst);
        PSystemCodeFile.IsCodeFile(data).Should().BeTrue();
        PSystemCodeFile file = PSystemCodeFile.Read(data);
        file.Segments.Select(segment => segment.Name).Should().Equal("MAIN", "HELPER", "AWAY");

        PSystemSegment main = file.Segments[0];
        main.Kind.Should().Be(PSystemSegmentKind.Program);
        main.Number.Should().Be(2);
        main.MachineType.Should().Be(PSystemMachineType.Tms9900);
        main.DataSize.Should().Be(40);
        main.References.Should().Equal(new Dictionary<int, string> { [5] = "PASCALIO", [6] = "FILEOPS" });
        main.Relocations.Should().BeEquivalentTo([0x36]);

        // Procedure 2 isn't linked.
        main.Procedures.Should().Equal(
            new PSystemProcedure(Number: 1, Entry: 0x1A, Exit: 0x2B, End: 0x2E, DataSize: 3, IsNative: false),
            new PSystemProcedure(Number: 3, Entry: 0x32, Exit: 0, End: 0x3A, DataSize: 0, IsNative: true));

        PSystemSegment helper = file.Segments[1];
        helper.Kind.Should().Be(PSystemSegmentKind.Procedure);
        helper.Owner.Should().Be("MAIN");
        helper.Procedures.Should().ContainSingle();
        file.Segments[2].Code.IsEmpty.Should().BeTrue();
    }

    /// <summary>
    ///  A procedure disassembles with the names of the segments it calls, its strings and its case tables, and a native
    ///  one as the TMS 9900's code.
    /// </summary>
    /// <param name="mostFirst">Whether the segment's words have the most significant byte first.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void ProceduresDisassemble(bool mostFirst)
    {
        PSystemCodeFile file = PSystemCodeFile.Read(CodeFile(mostFirst));
        PSystemSegment main = file.Segments[0];
        PSystemDisassembler disassembler = new(file);
        disassembler.Disassemble(main, main.Procedures[0]).Should().Equal(
            new PSystemLine(0x1A, "LCO 1", "'it''s'"),
            new PSystemLine(0x1C, "SCXG5 7", "PASCALIO.7"),
            new PSystemLine(0x1E, "CXG 3, 1", "HELPER.1"),
            new PSystemLine(0x21, "CXL 9, 1", ""),
            new PSystemLine(0x24, "XJP 4", "-1: $0029, 1: $002A"),
            new PSystemLine(0x26, "UJP $002B", ""),
            new PSystemLine(0x28, "NOP", ""),
            new PSystemLine(0x29, "NOP", ""),
            new PSystemLine(0x2A, "NOP", ""),
            new PSystemLine(0x2B, "RPU 3", ""));

        IReadOnlyList<PSystemLine> native = disassembler.Disassemble(main, main.Procedures[1]);
        native.Select(line => (line.Offset, line.Comment)).Should().Equal((0x32, ""), (0x34, "relocated"), (0x38, ""));
        native[1].Text.Should().Contain("$1234");

        PSystemSegment helper = file.Segments[1];
        disassembler.Disassemble(helper, helper.Procedures[0])[0]
            .Should().Be(new PSystemLine(0x1A, "SCXG2 1", "MAIN.1"));
    }

    /// <summary>
    ///  An <c>LCO</c>'s constant shows as a packed array, with no length byte, when the next p-code takes one, and else
    ///  as a string.
    /// </summary>
    /// <param name="constant">The constant's characters.</param>
    /// <param name="next">The p-code after the <c>LCO</c>, in hexadecimal.</param>
    /// <param name="comment">What the <c>LCO</c> shows.</param>
    [TestMethod]
    [DataRow("LDCBLDCI", "C50102", "'LDCB'")]
    [DataRow("LDCBLDCI", "B9010003", "'LDC'")]
    [DataRow("\u0002OKAY", "EB0001", "'OK'")]
    [DataRow("\u0002OKAY", "C50102", "")]
    public void AConstantShowsAsWhatTakesIt(string constant, string next, string comment)
    {
        byte[] data = CodeFile(mostFirst: true);
        Span<byte> main = data.AsSpan(Block);
        main[0x1A..0x2B].Fill(0x9C);
        Convert.FromHexString($"8201{next}").CopyTo(main[0x1A..]);
        Encoding.ASCII.GetBytes(constant, main[0x3C..]);
        PSystemCodeFile file = PSystemCodeFile.Read(data);
        PSystemSegment segment = file.Segments[0];
        new PSystemDisassembler(file).Disassemble(segment, segment.Procedures[0])[0]
            .Should().Be(new PSystemLine(0x1A, "LCO 1", comment));
    }

    /// <summary>
    ///  Data among native code shows as whole words, so that the instructions after it stay at even addresses.
    /// </summary>
    [TestMethod]
    public void DataInNativeCodeShowsAsWords()
    {
        byte[] data = CodeFile(mostFirst: true);
        Convert.FromHexString("0111000104C0045B").CopyTo(data.AsSpan(Block + 0x32));
        PSystemCodeFile file = PSystemCodeFile.Read(data);
        PSystemSegment segment = file.Segments[0];
        IReadOnlyList<PSystemLine> lines = new PSystemDisassembler(file).Disassemble(segment, segment.Procedures[1]);
        lines.Select(line => line.Offset).Should().Equal(0x32, 0x34, 0x36, 0x38);
        lines[0].Text.Should().Be(".byte $01, $11");
        lines[1].Text.Should().Be(".byte $00, $01");
    }

    /// <summary>
    ///  A native procedure the Assembler wrote, not linked yet, ends before the relocation list its Exit_IC points at.
    /// </summary>
    [TestMethod]
    public void AnUnlinkedProcedureEndsAtItsRelocations()
    {
        // In place of HELPER: MOV @>1234,R1 and B *R11, then the list from $20 to its last word, $28.
        byte[] data = CodeFile(mostFirst: true);
        const PSystemSegmentKind Separate = PSystemSegmentKind.Separate;
        Slot(data, 1, "HELPER", block: 2, words: 0x17, Separate, information: 0x8803, mostFirst: true);
        data.AsSpan(296, 8).Fill((byte)' ');
        Span<byte> helper = data.AsSpan(2 * Block);
        Header(helper, "HELPER", dictionary: 0x2C, relocations: 0, constants: 0, mostFirst: true);
        Words(helper, 0x16, mostFirst: true, 0x28 / 2, 0xFFFF);
        Convert.FromHexString("C0601234045B").CopyTo(helper[0x1A..]);
        Words(helper, 0x20, mostFirst: true, 0, 0, 0x1C, 1, 0x0400, 0x18 / 2, 1);

        PSystemCodeFile file = PSystemCodeFile.Read(data);
        PSystemSegment segment = file.Segments[1];
        segment.Owner.Should().BeEmpty();
        segment.Procedures.Should().Equal(
            new PSystemProcedure(Number: 1, Entry: 0x1A, Exit: 0, End: 0x20, DataSize: 0, IsNative: true));

        new PSystemDisassembler(file).Disassemble(segment, segment.Procedures[0])
            .Select(line => (line.Offset, line.Comment)).Should().Equal((0x1A, "relocated"), (0x1E, ""));

        Words(helper, 0x16, mostFirst: true, 0x7000);
        Action read = () => PSystemCodeFile.Read(data);
        read.Should().Throw<InvalidDataException>().WithMessage("Segment HELPER is damaged.");
    }

    /// <summary>
    ///  Damaged code files are refused, and Apple Pascal's reader says what a IV.0 code file is.
    /// </summary>
    [TestMethod]
    public void DamagedCodeFilesAreRefused()
    {
        byte[] good = CodeFile(mostFirst: true);
        Refused(good, "*version IV.0*", data => PascalCodeFile.Read(data));

        // No byte sex, a dictionary that names itself as the next, more procedures than fit, and code past the end.
        Refused(Changed(510, 0xA8), "*the word 1*", data => PSystemCodeFile.Read(data));
        Refused(Changed(417, 3, 3 * Block), "*not in the file*", data => PSystemCodeFile.Read(data));
        Refused(Changed(Block + 0x52, 0x77), "Segment MAIN is damaged.", data => PSystemCodeFile.Read(data));
        Refused(Changed(2, 0x70), "*MAIN runs past*", data => PSystemCodeFile.Read(data));

        byte[] Changed(int offset, byte value, int dictionary = 0)
        {
            byte[] data = [.. good];
            data[dictionary + offset] = value;
            return data;
        }

        static void Refused(byte[] data, string message, Action<byte[]> read)
        {
            Action action = () => read(data);
            action.Should().Throw<InvalidDataException>().WithMessage(message);
        }
    }

    /// <summary>
    ///  The debugger finds code files and listings on the disks in the drives, and reads them again once one is written.
    /// </summary>
    [TestMethod]
    public void TheLibraryReadsTheDisks()
    {
        const string Listing = """
                1   0    0:d    1  (*$L MAIN.LST.TEXT*)
                2   2    1:d    1  PROGRAM MAIN;
                3   2    1:0    0  BEGIN
                4   2    1:1    1    CASE X OF
                5   2     :0    0  END.
            """;

        byte[] image = new byte[180 * Block];
        Span<byte> directory = image.AsSpan(2 * Block);
        byte[] code = CodeFile(mostFirst: true);
        byte[] text = PascalTextFile.Write(Listing);
        byte[] notes = PascalTextFile.Write("Not a listing.");
        Word(directory, 2, 6, mostFirst: true);
        Name(directory[6..], "WORK");
        Word(directory, 14, 180, mostFirst: true);
        int block = 6;
        int count = 0;
        foreach ((string name, PascalFileKind kind, byte[] data) in
            ((string, PascalFileKind, byte[])[])
            [
                ("MAIN.CODE", PascalFileKind.Code, code),
                ("BAD.CODE", PascalFileKind.Code, code[..Block]),
                ("MAIN.LST.TEXT", PascalFileKind.Text, text),
                ("NOTES.TEXT", PascalFileKind.Text, notes)
            ])
        {
            Span<byte> entry = directory[(++count * 26)..];
            Word(entry, 0, block, mostFirst: true);
            data.CopyTo(image.AsSpan(block * Block));
            block += data.Length / Block;
            Word(entry, 2, block, mostFirst: true);
            Word(entry, 4, (int)kind, mostFirst: true);
            Name(entry[6..], name);
            Word(entry, 22, Block, mostFirst: true);
        }

        Word(directory, 16, count, mostFirst: true);
        FloppyDisk disk = Ti99DiskFormat.Read(image);
        List<FloppyDisk> drives = [disk];
        PSystemLibrary library = new(() => drives);
        library.Listings.Select(listing => listing.File).Should().Equal("WORK:MAIN.LST.TEXT");
        library.Generation.Should().Be(1);
        library.Refresh().Should().BeFalse();

        // The procedure's first p-code is two bytes, so code the listing places inside it starts after it.
        PascalListingLine statement = library.Listings[0].Listing.Statement(4) ?? throw new InvalidDataException();
        library.FirstPcode("MAIN", statement).Should().Be(2);
        library.FirstPcode("OTHER", statement).Should().Be(1);
        disk.Write(disk.Track(39, 0)[0], new byte[256], 0xFB);
        library.Refresh().Should().BeTrue();
        library.Generation.Should().Be(2);
        drives.Clear();
        library.Listings.Should().BeEmpty();
    }

    // Program MAIN, segment 2, with a segment procedure HELPER, segment 3, and a unit AWAY with no code, named by a
    // second dictionary in block 3.
    private static byte[] CodeFile(bool mostFirst)
    {
        byte[] data = new byte[4 * Block];
        Span<byte> first = data.AsSpan(0, Block);
        Slot(first, 0, "MAIN", block: 1, words: 0x2F, PSystemSegmentKind.Program, information: 0x8802, mostFirst);
        Word(first, 288, 40, mostFirst);
        Word(first, 290, 15, mostFirst);
        Slot(first, 1, "HELPER", block: 2, words: 0x11, PSystemSegmentKind.Procedure, information: 0x8003, mostFirst);
        "MAIN    "u8.CopyTo(first[296..]);
        Word(first, 416, 3, mostFirst);
        Word(first, 510, 1, mostFirst);
        Span<byte> second = data.AsSpan(3 * Block);
        Slot(second, 0, "AWAY", block: 0, words: 0, PSystemSegmentKind.Unit, information: 0x8002, mostFirst);
        Word(second, 510, 1, mostFirst);

        // Procedure 1: Exit_IC and Data_Size, then the code. The XJP's jumps are from $26.
        Span<byte> main = data.AsSpan(Block);
        Header(main, "MAIN", dictionary: 0x52, relocations: 0x5C, constants: 0x3A, mostFirst);
        Word(main, 0x16, 0x2B, mostFirst);
        Word(main, 0x18, 3, mostFirst);
        Convert.FromHexString("82017407940301930901D6048A039C9C9C9603").CopyTo(main[0x1A..]);

        // Procedure 3 is native: CLR R0, MOV @>1234,R1 and B *R11, whose words have the high byte first in any segment.
        Word(main, 0x30, 0xFFFF, mostFirst);
        Convert.FromHexString("04C0C0601234045B").CopyTo(main[0x32..]);

        // The constants: a word for the real ones, a string at word 1, and the case table for -1 to 1 at word 4.
        main[0x3C] = 4;
        "it's"u8.CopyTo(main[0x3D..]);
        Words(main, 0x42, mostFirst, 0xFFFF, 1, 3, 0, 4);

        // The procedure dictionary, down from the number of procedures, and the relocation list, down from its type.
        Words(main, 0x4C, mostFirst, 0x30 / 2, 0, 0x18 / 2, 3);
        Words(main, 0x54, mostFirst, 0, 0, 0x36, 1, 0x0100);
        "FILEOPS \x06\0PASCALIO\x05\0        "u8.CopyTo(main[0x5E..]);

        Span<byte> helper = data.AsSpan(2 * Block);
        Header(helper, "HELPER", dictionary: 0x20, relocations: 0, constants: 0, mostFirst);
        Word(helper, 0x16, 0x1C, mostFirst);
        Convert.FromHexString("71019600").CopyTo(helper[0x1A..]);
        Words(helper, 0x1E, mostFirst, 0x18 / 2, 1);
        return data;
    }

    private static void Slot(
        Span<byte> dictionary,
        int slot,
        string name,
        int block,
        int words,
        PSystemSegmentKind kind,
        int information,
        bool mostFirst)
    {
        Words(dictionary, slot * 4, mostFirst, block, words);
        Encoding.ASCII.GetBytes(name.PadRight(8), dictionary[(64 + (slot * 8))..]);
        Word(dictionary, 192 + (slot * 2), (int)kind, mostFirst);
        Word(dictionary, 256 + (slot * 2), information, mostFirst);
    }

    private static void Header(
        Span<byte> segment,
        string name,
        int dictionary,
        int relocations,
        int constants,
        bool mostFirst)
    {
        Words(segment, 0, mostFirst, dictionary / 2, relocations / 2);
        Encoding.ASCII.GetBytes(name.PadRight(8), segment[4..]);
        Words(segment, 12, mostFirst, 1, constants / 2);
    }

    private static void Words(Span<byte> data, int offset, bool mostFirst, params int[] values)
    {
        for (int index = 0; index < values.Length; index++)
        {
            Word(data, offset + (index * 2), values[index], mostFirst);
        }
    }

    private static void Word(Span<byte> data, int offset, int value, bool mostFirst)
    {
        if (mostFirst) { BinaryPrimitives.WriteUInt16BigEndian(data[offset..], (ushort)value); }
        else { BinaryPrimitives.WriteUInt16LittleEndian(data[offset..], (ushort)value); }
    }

    private static void Name(Span<byte> at, string name)
    {
        at[0] = (byte)name.Length;
        Encoding.ASCII.GetBytes(name, at[1..]);
    }
}
