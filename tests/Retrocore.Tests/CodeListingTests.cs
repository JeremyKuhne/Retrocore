// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  Tests of files shown as instructions.
/// </summary>
[TestClass]
public sealed class CodeListingTests
{
    /// <summary>
    ///  Checks that each system's files show their processor's instructions, at the addresses the files say.
    /// </summary>
    /// <param name="system">The file system.</param>
    /// <param name="type">The file's type.</param>
    /// <param name="code">Its type's code.</param>
    /// <param name="address">Its address, or -1.</param>
    /// <param name="contents">Its contents, in hex.</param>
    /// <param name="expected">The listing.</param>
    /// <param name="name">The file's name.</param>
    [TestMethod]
    [DataRow("DOS 3.3", "B", 4, 0x2000, "A900 4C0320 80", "2000  A9 00           LDA #$00\n2002  4C 03 20        JMP $2003\n2005  80              .byte $80\n")]
    [DataRow("ProDOS", "BIN", 6, 0x0300, "80FE", "0300  80 FE           BRA $0300\n")]
    [DataRow("ProDOS", "SYS", 0xFF, 0, "60", "; Starts here\n2000  60              RTS\n")]
    [DataRow("SOS", "SYS", 0xFF, 0, "80FE", "; Starts here\n2000  80 FE           BRA $2000\n")]
    [DataRow("SOS", "SOS", 0x0C, -1, "534F53204E545250 0000 0030 0200 80 60", "; Starts here\n3000  80              .byte $80\n3001  60              RTS\n")]
    [DataRow("ProDOS", "SOS", 0x0C, -1, "534F53204E545250 0000 0030 0200 80 60", "; Starts here\n3000  80              .byte $80\n3001  60              RTS\n")]
    [DataRow("Commodore DOS 2", "PRG", 2, 0xC000, "00C0 60 20", "C000  60              RTS\nC001  20              .byte $20\n")]
    [DataRow("CP/M (Altair)", "COM", 0, -1, "C30001", "; Starts here\n0100  C3 00 01        JMP $0100\n")]
    [DataRow("CP/M (SoftCard)", "COM", 0, -1, "C30001 1801", "; Starts here\n0100  C3 00 01        JP $0100\n0103  18 01           JR $0106\n")]
    [DataRow("LDOS 5.1", "CMD", 0, -1, "0503414243 0104 0052 AFC9 0103 0060 C9 02020152", "5200  AF              XOR A\n; Starts here\n5201  C9              RET\n\n6000  C9              RET\n")]
    [DataRow("LDOS 5.1", "CMD", 0, -1, "01030052CD 01040152 3412 02020052", "; Starts here\n5200  CD 34 12        CALL $1234\n")]
    [DataRow("LDOS 5.1", "CMD", 0, -1, "01040052 3EC9 02020152", "5200  3E              .byte $3E\n; Starts here\n5201  C9              RET\n")]
    [DataRow("RS-DOS", "ML", 2, -1, "0000023000 1239 FF00003001", "3000  12              NOP\n; Starts here\n3001  39              RTS\n")]
    [DataRow("RS-DOS", "ML", 2, -1, "1239", "0000  12              NOP\n0001  39              RTS\n")]
    [DataRow("FAT12", "", 0, -1, "601A 00000006 00000002 00000000 00000000 00000000 00000000 0000 7001 FFFF 4E75 1234", "; Starts here\n000000  70 01                          MOVEQ #$01,D0\n000002  FF FF                          .word $FFFF\n000004  4E 75                          RTS\n")]
    [DataRow("FAT16", "", 0, -1, "4E71 13FC 0001 00FF 8260 60", "000000  4E 71                          NOP\n000002  13 FC 00 01 00 FF 82 60        MOVE.B #$01,[$FF8260]\n00000A  60                             .byte $60\n")]
    [DataRow("MSX-DOS", "", 0, -1, "C30001 1801", "0000  C3 00 01        JP $0100\n0003  18 01           JR $0006\n")]
    [DataRow("MSX-DOS", "", 0, -1, "C30001 1801", "; Starts here\n0100  C3 00 01        JP $0100\n0103  18 01           JR $0106\n", "A.COM")]
    public void InstructionsAreShown(string system, string type, int code, int address, string contents, string expected, string name = "A")
    {
        MediaFile file = new(name, name, type, Address: address < 0 ? null : address, TypeCode: code);
        FilePreview shown = CodeListing.Of(system, file, Convert.FromHexString(contents.Replace(" ", "")));
        shown.Text.Should().Be(expected);
        shown.Kind.Should().Be(FilePreviewKind.Code);
    }

    /// <summary>
    ///  Checks that every byte of a file is listed where it is in the file, those of headers and records too, with its
    ///  instructions at the addresses they load at.
    /// </summary>
    /// <param name="system">The file system.</param>
    /// <param name="type">The file's type.</param>
    /// <param name="address">Its address, or -1.</param>
    /// <param name="contents">Its contents, in hex.</param>
    /// <param name="start">Where the caller says that an instruction starts, or -1.</param>
    /// <param name="expected">Each line's place, size and text.</param>
    [TestMethod]
    [DataRow("DOS 3.3", "B", 0x2000, "A900 4C0220", -1, "0+2 LDA #$00|2+3 JMP $2002")]
    [DataRow("DOS 3.3", "B", 0x2000, "A900 4C0220", 1, "0+1 .byte $A9|1+1 BRK|2+3 JMP $2002")]
    [DataRow("Commodore DOS 2", "PRG", 0xC000, "00C0 60", -1, "0+1 .byte $00|1+1 .byte $C0|2+1 RTS")]
    [DataRow("LDOS 5.1", "CMD", -1, "01030052CD 01040152 3412 02020052", -1, "0+1 .byte $01|1+1 .byte $03|2+1 .byte $00|3+1 .byte $52|4+1 CALL $1234|5+1 .byte $01|6+1 .byte $04|7+1 .byte $01|8+1 .byte $52|9+2 .byte $34,$12|11+1 .byte $02|12+1 .byte $02|13+1 .byte $00|14+1 .byte $52")]
    [DataRow("SOS", "SOS", -1, "534F53204E545250 0100AA 0030 0100 60", -1, "0+1 .byte $53|1+1 .byte $4F|2+1 .byte $53|3+1 .byte $20|4+1 .byte $4E|5+1 .byte $54|6+1 .byte $52|7+1 .byte $50|8+1 .byte $01|9+1 .byte $00|10+1 .byte $AA|11+1 .byte $00|12+1 .byte $30|13+1 .byte $01|14+1 .byte $00|15+1 RTS")]
    [DataRow("FAT16", "", -1, "4E71 FFFF 60", -1, "0+2 NOP|2+2 .word $FFFF|4+1 .byte $60")]
    public void EveryByteIsListed(string system, string type, int address, string contents, int start, string expected)
    {
        int code = type == "SOS" ? 0x0C : 0;
        MediaFile file = new("A", "A", type, Address: address < 0 ? null : address, TypeCode: code);
        HashSet<int> starts = start < 0 ? [] : [start];
        byte[] bytes = Convert.FromHexString(contents.Replace(" ", ""));
        (IEnumerable<CodeLine> lines, Func<int, int?> offsetOf) = CodeListing.Lines(system, file, bytes, starts);
        IEnumerable<string> shown = lines.Select(line => $"{line.Offset}+{line.Size} {line.Text}");
        string.Join('|', shown).Should().Be(expected);
        offsetOf(0xFFFF).Should().BeNull();
        if (system == "LDOS 5.1") { offsetOf(0x5202).Should().Be(10); }
    }

    /// <summary>
    ///  Checks what each line is taken for: code that the program gets to, data by its use or what it holds, or neither.
    /// </summary>
    /// <param name="system">The file system.</param>
    /// <param name="address">Its address.</param>
    /// <param name="contents">Its contents, in hex.</param>
    /// <param name="expected">Each line's place, kind and text.</param>
    [TestMethod]

    // A table that is read, and a routine that nothing calls.
    [DataRow("DOS 3.3", 0x2000, "BD 0720 20EDFD 60 01302824 203E", "0 Code LDA $2007,X|3 Code JSR $FDED|6 Code RTS|7 Data .byte $01,$30,$28,$24|11 Data .byte $20,$3E")]
    [DataRow("DOS 3.3", 0x2000, "60 A900 8D00C0 60", "0 Code RTS|1 Unsure LDA #$00|3 Unsure STA $C000|6 Unsure RTS")]

    // One after code that calls what is known, and one that branches within itself.
    [DataRow("DOS 3.3", 0x2000, "200420 60 60 A900 A200 200420 60", "0 Code JSR $2004|3 Code RTS|4 Code RTS|5 Code LDA #$00|7 Code LDX #$00|9 Code JSR $2004|12 Code RTS")]
    [DataRow("DOS 3.3", 0x2000, "60 A205 CA D0FD 88 D0F8 60", "0 Code RTS|1 Code LDX #$05|3 Code DEX|4 Code BNE $2003|6 Code DEY|7 Code BNE $2001|9 Code RTS")]

    // A routine that nothing calls stays one when a call goes into what is after its end.
    [DataRow("DOS 3.3", 0x2000, "201020 4C0F20 A205CAD0FD88D0F860 2CA90160", "0 Code JSR $2010|3 Code JMP $200F|6 Code LDX #$05|8 Code DEX|9 Code BNE $2008|11 Code DEY|12 Code BNE $2006|14 Code RTS|15 Code BIT $01A9|18 Code RTS")]

    // A table of the addresses of routines, text and one byte over and over.
    [DataRow("CP/M (Kaypro)", 0x0100, "C9 0901 0B01 0D01 0F01 AFC9 3CC9 3DC9 2FC9", "0 Code RET|1 Data .byte $09,$01,$0B,$01|5 Data .byte $0D,$01,$0F,$01|9 Code XOR A|10 Code RET|11 Code INC A|12 Code RET|13 Code DEC A|14 Code RET|15 Code CPL|16 Code RET")]
    [DataRow("DOS 3.3", 0x2000, "60 48454C4C4F20 00", "0 Code RTS|1 Data .byte $48,$45,$4C,$4C|5 Data .byte $4F,$20|7 Unsure BRK")]
    [DataRow("DOS 3.3", 0x2000, "60 000000000000", "0 Code RTS|1 Data .byte $00,$00,$00,$00|5 Data .byte $00,$00")]

    // What reads as a routine doesn't take the bytes of what the program jumps to: a BIT that skips an instruction.
    [DataRow("DOS 3.3", 0x2000, "4C0D20 A900 A200 201320 A8 EA 2C A901 201320 60 60", "0 Code JMP $200D|3 Code LDA #$00|5 Code LDX #$00|7 Code JSR $2013|10 Code TAY|11 Code NOP|12 Unsure .byte $2C|13 Code LDA #$01|15 Code JSR $2013|18 Code RTS|19 Code RTS")]
    public void CodeAndDataAreToldApart(string system, int address, string contents, string expected)
    {
        byte[] bytes = Convert.FromHexString(contents.Replace(" ", ""));
        MediaFile file = new("A", "A", system.StartsWith("CP/M", StringComparison.Ordinal) ? "COM" : "B", Address: address);
        (IEnumerable<CodeLine> lines, _) = CodeListing.Lines(system, file, bytes, new HashSet<int>());
        string.Join('|', lines.Select(line => $"{line.Offset} {line.Kind} {line.Text}")).Should().Be(expected);
    }

    /// <summary>
    ///  Checks that the TMS 9900's and the 68000's instructions are read a word at a time, after what is none and after data.
    /// </summary>
    [TestMethod]
    public void WordsStayInStep()
    {
        // A word that is no instruction, whose second byte would be one with the next, then RT.
        Last("TI-99/4A disk", "PROGRAM", "0045045B").Should().Be("2 B *R11");
        Last("TI-99/4A disk", "PROGRAM", "045B 48454C4C4F2057 10 045B").Should().Be("10 B *R11");

        // Data that the program reads, whose odd places read as a routine.
        Last("TI-99/4A disk", "PROGRAM", "C0200006 045B 00C000C000C000045B00").Should().Be("14 .byte $5B,$00");

        // A branch to an odd address, where the processor reads the word that it is in.
        Last("TI-99/4A disk", "PROGRAM", "04600007 0000 00045B00").Should().Be("8 .byte $5B,$00");
        Last("FAT12", "", "4E75 41424344454647 00 2000 4E75").Should().Be("12 RTS");

        static string Last(string system, string type, string contents)
        {
            byte[] bytes = Convert.FromHexString(contents.Replace(" ", ""));
            HashSet<int> starts = [];
            CodeLine line = CodeListing.Lines(system, new("A", "A", type), bytes, starts).Lines.Last();
            return $"{line.Offset} {line.Text}";
        }
    }

    /// <summary>
    ///  Checks that the preview has a kind for each of its lines.
    /// </summary>
    [TestMethod]
    public void EachLineHasAKind()
    {
        byte[] program = Convert.FromHexString("0104005200C9" + "0104006000C9" + "02020052");
        FilePreview shown = CodeListing.Of("LDOS 5.1", new("A", "A", "CMD"), program);
        shown.Text.Should().StartWith("; Starts here\n5200").And.Contain("\n\n6000");
        shown.CodeKinds.Should().HaveCount(shown.Text.TrimEnd('\n').Split('\n').Length);
    }

    /// <summary>
    ///  Checks that where a caller says an instruction starts, a line does, whatever the program gets to.
    /// </summary>
    /// <param name="entry">The address that the program starts at, or 0 when nothing says.</param>
    /// <param name="marks">Where the caller says that instructions start.</param>
    /// <param name="contents">Its contents, in hex, which load at $2000.</param>
    /// <param name="expected">Each line's place, kind and text.</param>
    [TestMethod]

    // In an instruction that the program gets to, and in what reads as data.
    [DataRow(0x2000, "2", "4C0020", "0 Code .byte $4C|1 Code BRK|2 Code .byte $20")]
    [DataRow(0, "3", "0202020202020202", "0 Data .byte $02,$02,$02|3 Unsure .byte $02|4 Unsure .byte $02|5 Unsure .byte $02|6 Unsure .byte $02|7 Unsure .byte $02")]

    // One that the program jumps into, and one in a program that nothing says the start of, which is its first byte.
    [DataRow(0x2004, "0", "2CA900604C0120", "0 Code BIT $00A9|3 Code RTS|4 Code JMP $2001")]
    [DataRow(0, "6", "BD072020EDFD6001302824", "0 Code LDA $2007,X|3 Code JSR $FDED|6 Code RTS|7 Data .byte $01,$30,$28,$24")]

    // The program's start is followed first, also when a table has it and a routine that jumps before it.
    [DataRow(0x2001, "1", "2C4C10204C0020600120042007200120A90060", "0 Unsure .byte $2C|1 Code JMP $2010|4 Code JMP $2000|7 Code RTS|8 Data .byte $01,$20,$04,$20|12 Data .byte $07,$20,$01,$20|16 Code LDA #$00|18 Code RTS")]

    // One in the pointer of a jump.
    [DataRow(0, "1 4", "606C0420062060", "0 Code RTS|1 Code JMP ($2004)|4 Unsure ASL $20|6 Code RTS")]
    public void MarkedInstructionsStartLines(int entry, string marks, string contents, string expected)
    {
        MediaFile file = new("A", "A", "B", Address: 0x2000, ExecutionAddress: entry == 0 ? null : entry);
        HashSet<int> starts = [.. marks.Split(' ').Select(int.Parse)];
        (IEnumerable<CodeLine> lines, _) = CodeListing.Lines("DOS 3.3", file, Convert.FromHexString(contents), starts);
        string.Join('|', lines.Select(line => $"{line.Offset} {line.Kind} {line.Text}")).Should().Be(expected);
    }

    /// <summary>
    ///  Checks that a program can start past the end of memory, where its addresses go on at 0.
    /// </summary>
    [TestMethod]
    public void StartPastTheEndOfMemoryIsShown()
    {
        MediaFile file = new("A", "A", "B", Address: 0xFFFE, ExecutionAddress: 1);
        CodeListing.Of("DOS 3.3", file, Convert.FromHexString("EAEAAD60EA")).Text.Should().Contain("; Starts here\n0001  60");
    }

    /// <summary>
    ///  Checks that a 68000 program is followed past its calls of the system, which are traps.
    /// </summary>
    [TestMethod]
    public void TrapsReturn()
    {
        byte[] bytes = Convert.FromHexString("3F3C00094E415C8F42674E414E75");
        (IEnumerable<CodeLine> lines, _) = CodeListing.Lines("FAT12", new("A", "A", ""), bytes, new HashSet<int>());
        lines.Select(line => $"{line.Offset} {line.Kind}").Should().Equal("0 Code", "4 Code", "6 Code", "8 Code", "10 Code", "12 Code");
    }

    /// <summary>
    ///  Checks that many zeros in a file that loads at 0, whose first byte they are then the address of, take no time.
    /// </summary>
    [TestMethod]
    [Timeout(5000)]
    public void ZerosTakeNoTime()
    {
        byte[] bytes = new byte[0x1_0000];
        bytes[0] = 0xC9;
        CodeListing.Of("CP/M (Kaypro)", new("A", "A", "OVR"), bytes).Text.Should().StartWith("0000  C9");
    }

    /// <summary>
    ///  Checks that bytes of any kind list, each once, on every processor.
    /// </summary>
    /// <param name="system">The file system.</param>
    [TestMethod]
    [DataRow("DOS 3.3")]
    [DataRow("ProDOS")]
    [DataRow("CP/M (Kaypro)")]
    [DataRow("CP/M (Altair)")]
    [DataRow("Portable Disk Drive")]
    [DataRow("RS-DOS")]
    [DataRow("TI-99/4A disk")]
    [DataRow("FAT12")]
    public void AnyBytesList(string system)
    {
        Random random = new(99);
        for (int round = 0; round < 40; round++)
        {
            byte[] bytes = new byte[random.Next(1, 3000)];
            random.NextBytes(bytes);
            HashSet<int> starts = [random.Next(bytes.Length)];
            (IEnumerable<CodeLine> lines, _) = CodeListing.Lines(system, new("A", "A", ""), bytes, starts);
            int next = 0;
            foreach (CodeLine line in lines)
            {
                line.Offset.Should().Be(next);
                next += line.Size;
            }

            next.Should().Be(bytes.Length);
        }
    }

    /// <summary>
    ///  Checks that an instruction is found from a place on, before it, and around the ends, and the line of a byte.
    /// </summary>
    [TestMethod]
    public void AnInstructionIsFound()
    {
        // LDA #$00, JSR $FDED, NOP, JSR $FDF0
        byte[] bytes = Convert.FromHexString("A90020EDFDEA20F0FD");
        (IEnumerable<CodeLine> all, _) = CodeListing.Lines("DOS 3.3", new("A", "A", "B", Address: 0x2000), bytes, new HashSet<int>());
        List<CodeLine> lines = [.. all];
        FoundAt("JSR $FD??", from: 0).Should().Be(2);
        FoundAt("jsr $fd??", from: 3).Should().Be(6);
        FoundAt("JSR *", from: 7).Should().Be(2);
        FoundAt("JSR *", from: 1, backward: true).Should().Be(6);
        FoundAt("RTS", from: 0).Should().BeNull();
        lines.Select(line => line.Address).Should().Equal(0x2000, 0x2002, 0x2005, 0x2006);
        CodeListing.LineAt(lines, 0).Should().Be(0);
        CodeListing.LineAt(lines, 4).Should().Be(1);
        CodeListing.LineAt(lines, 9).Should().Be(3);
        CodeListing.LineAt([], 0).Should().Be(-1);

        int? FoundAt(string pattern, int from, bool backward = false) =>
            CodeListing.Find(lines, bytes.Length, new InstructionPattern(pattern), from, backward)?.Offset;
    }

    /// <summary>
    ///  Checks that the instructions are at the address that the contents have since they were edited.
    /// </summary>
    /// <param name="system">The file system.</param>
    /// <param name="type">The file's type.</param>
    /// <param name="contents">The contents, in hex.</param>
    /// <param name="code">Where its code is in them.</param>
    [TestMethod]
    [DataRow("Commodore DOS 2", "PRG", "00C0 60", 2)]
    [DataRow("Adam EOS", "H", "01000200C0 C9", 5)]
    [DataRow("TI-99/4A disk", "PROGRAM", "00000008C000 045B", 6)]
    public void AnEditedAddressIsFollowed(string system, string type, string contents, int code)
    {
        byte[] bytes = Convert.FromHexString(contents.Replace(" ", ""));
        MediaFile file = new("A", "A", type, Address: 0x2000);
        (IEnumerable<CodeLine> lines, Func<int, int?> offsetOf) = CodeListing.Lines(system, file, bytes, new HashSet<int>());
        lines.Last().Address.Should().Be(0xC000);
        offsetOf(0xC000).Should().Be(code);
        FilePreview.FirstAddress(system, FilePreview.AsEdited(system, file, bytes)).Should().Be(0xC000 - code);
    }

    /// <summary>
    ///  Checks that a system that says nothing of its processor is refused.
    /// </summary>
    [TestMethod]
    public void OtherSystemsAreRefused()
    {
        Action show = () => CodeListing.Of("HFS", new("A", "A", ""), [0]);
        show.Should().Throw<NotSupportedException>();
        CodeListing.Knows("HFS", new("A", "A", "")).Should().BeFalse();
        CodeListing.Knows("DOS 3.3", new("A", "A", "B")).Should().BeTrue();
    }
}
