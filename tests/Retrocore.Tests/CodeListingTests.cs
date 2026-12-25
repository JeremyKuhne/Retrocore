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
