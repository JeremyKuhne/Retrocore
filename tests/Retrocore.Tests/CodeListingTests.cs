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
    public void InstructionsAreShown(string system, string type, int code, int address, string contents, string expected)
    {
        MediaFile file = new("A", "A", type, Address: address < 0 ? null : address, TypeCode: code);
        FilePreview shown = CodeListing.Of(system, file, Convert.FromHexString(contents.Replace(" ", "")));
        shown.Text.Should().Be(expected);
        shown.Kind.Should().Be(FilePreviewKind.Code);
    }

    /// <summary>
    ///  Checks that a system that says nothing of its processor is refused.
    /// </summary>
    [TestMethod]
    public void OtherSystemsAreRefused()
    {
        Action show = () => CodeListing.Of("HFS", new("A", "A", ""), [0]);
        show.Should().Throw<NotSupportedException>();
    }
}
