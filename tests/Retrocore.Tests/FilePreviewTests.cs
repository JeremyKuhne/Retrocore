// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Media;

namespace Retrocore.Tests;

/// <summary>
///  A file of a disk image shows as a listing, text or bytes, by its type and what it holds.
/// </summary>
[TestClass]
public class FilePreviewTests
{
    /// <summary>
    ///  A program lists in the BASIC that its file system, type or load address gives.
    /// </summary>
    /// <param name="fileSystem">The file system.</param>
    /// <param name="type">The file's type.</param>
    /// <param name="dialect">The BASIC's name.</param>
    /// <param name="prefix">What the file has before the program, in hex.</param>
    /// <param name="address">The file's address, or 0 for none.</param>
    /// <param name="code">The file's ProDOS type.</param>
    [TestMethod]
    [DataRow("DOS 3.3", "A", "applesoft", "", 0)]
    [DataRow("DOS 3.2", "I", "integer", "", 0)]
    [DataRow("ProDOS", "BAS", "applesoft", "", 0x801, 0xFC)]
    [DataRow("ProDOS", "INT", "integer", "", 0, 0xFA)]
    [DataRow("SOS", "BASIC", "business", "", 0, 0x09)]
    [DataRow("SOS", "$FC", "applesoft", "", 0x801, 0xFC)]
    [DataRow("RS-DOS", "BASIC", "colorbasic", "FF0010", 0)]
    [DataRow("LDOS 5.3", "BAS", "level2", "FF", 0)]
    [DataRow("TRS-80 DOS", "BAS", "level2", "FF", 0)]
    [DataRow("CP/M (SoftCard)", "BAS", "mbasic", "FF", 0)]
    [DataRow("Acorn DFS", "", "bbcbasic", "", 0)]
    [DataRow("Commodore DOS 2", "PRG", "cbmbasic", "0104", 0x401)]
    [DataRow("Commodore DOS 2", "PRG", "basic7", "011C", 0x1C01)]
    public void ProgramsList(string fileSystem, string type, string dialect, string prefix, int address, int code = 0)
    {
        byte[] contents = [.. Convert.FromHexString(prefix), .. Program(dialect).ToImage()];
        FilePreview preview = FilePreview.Of(fileSystem, new("HELLO", "HELLO", type, Address: address == 0 ? null : address, TypeCode: code), contents);
        preview.Kind.Should().Be(FilePreviewKind.Listing);
        preview.Text.Should().Contain("PRINT").And.Contain("\"HELLO\"").And.Contain("GOTO");
        preview.Dialect.Should().NotBeNullOrEmpty();
    }

    /// <summary>
    ///  A program that starts machine code can have a last link to its line's own zero, before the zero link.
    /// </summary>
    [TestMethod]
    public void ShortLastLinksList()
    {
        byte[] program = [0x01, 0x08, 0x0B, 0x08, 0xE0, 0x07, 0x9E, 0x30, 0x32, 0x30, 0x36, 0x32, 0, 0, 0, 0xA9, 0];
        FilePreview.Of("Commodore DOS 2", new("A", "A", "PRG", Address: 0x801), program).Text.Should().Be("2016 SYS02062\n");
    }

    /// <summary>
    ///  A Model 100's file ends at its last line, without the zero link that ends a program in memory.
    /// </summary>
    [TestMethod]
    public void PortableDiskDriveProgramsList()
    {
        FilePreview preview = FilePreview.Of("Portable Disk Drive", new("A.BA", "A.BA", ""), Program("model100").ToImage()[..^2]);
        preview.Kind.Should().Be(FilePreviewKind.Listing);
        preview.Text.Should().EndWith("GOTO 10\n");
    }

    /// <summary>
    ///  A program of one line lists from the byte after the file's $FF, with its number over 255.
    /// </summary>
    [TestMethod]
    public void OneLineProgramsList()
    {
        byte[] program = [0xFF, 0x12, 0x60, 0xE8, 0x03, 0x91, 0x20, 0x22, 0x48, 0x49, 0x22, 0x00, 0x00, 0x00];
        FilePreview.Of("CP/M (SoftCard)", new("A.BAS", "A.BAS", "BAS"), program).Text.Should().Be("1000 PRINT \"HI\"\n");
    }

    /// <summary>
    ///  Something of a program's type that is not one shows as its bytes, or as text on a system whose files do not say.
    /// </summary>
    [TestMethod]
    public void BrokenProgramsDoNotList()
    {
        FilePreview.Of("DOS 3.3", new("A", "A", "A"), [1, 2, 3, 4, 5]).Kind.Should().Be(FilePreviewKind.Bytes);
        FilePreview.Of("DOS 3.3", new("A", "A", "A"), []).Kind.Should().Be(FilePreviewKind.Bytes);
        byte[] code = [0x01, 0x08, 0xA9, 0x00, 0x60, 0xFF];
        FilePreview.Of("Commodore DOS 2", new("A", "A", "PRG", Address: 0x801), code).Kind.Should().Be(FilePreviewKind.Bytes);

        // Code whose first bytes read as one line of a program, with a link to nowhere.
        code = [0x01, 0x08, 0xA9, 0x05, 0x8D, 0x20, 0xD0, 0x60, 0x00, 0x00, 0x00];
        FilePreview.Of("Commodore DOS 2", new("A", "A", "PRG", Address: 0x801), code).Kind.Should().Be(FilePreviewKind.Bytes);
        FilePreview.Of("LDOS 5.3", new("A/CMD", "A/CMD", "CMD"), [0xFF, 1, 2, 3, 4, 5, 0, 0, 0]).Kind.Should().Be(FilePreviewKind.Bytes);

        // A damaged DOS file has its length before its program, so one that would list is not one.
        MediaFile damaged = new("A", "A", "A", Problem: "Its length does not fit.");
        FilePreview.Of("DOS 3.3", damaged, Program("applesoft").ToImage()).Kind.Should().Be(FilePreviewKind.Bytes);
        FilePreview.Of("CP/M (Altair)", new("A.BAS", "A.BAS", "BAS"), "10 END\r\n\x1A"u8).Text.Should().Be("10 END\n");
    }

    /// <summary>
    ///  Text has its line ends made line feeds and its character set made Unicode, and shows other bytes as escapes.
    /// </summary>
    [TestMethod]
    public void TextReads()
    {
        Text("DOS 3.3", "T", [0xC8, 0xC9, 0x8D, 0xC1, 0x84]).Should().Be("HI\nA\\x04");
        Text("ProDOS", "TXT", "HI\rA"u8).Should().Be("HI\nA");
        Text("CP/M (SoftCard)", "TXT", "HI\r\nA\x1AJUNK\0"u8).Should().Be("HI\nA");
        Text("MSX-DOS", "", "HI\r\nA\x1A"u8).Should().Be("HI\nA");
        Text("LDOS 5.3", "TXT", "HI\r\rA"u8).Should().Be("HI\n\nA");
        Text("Acorn DFS", "", "HI\n\rA"u8).Should().Be("HI\nA");
        Text("RS-DOS", "BASIC ASCII", "\r10 END\r"u8).Should().Be("\n10 END\n");
        Text("LDOS 5.3", "TXT", [.. Enumerable.Repeat((byte)'A', 60), 0x0E]).Should().EndWith("A\\x0E");
        FilePreview.Of("CP/M (SoftCard)", new("F", "F", "COM"), [0x41, 0x1A, .. new byte[1024]]).Kind.Should().Be(FilePreviewKind.Bytes);
        Text("Commodore DOS 2", "SEQ", "HI 5\r"u8).Should().Be("HI 5\n");
        Text("Commodore DOS 2", "SEQ", [0xC8, 0x49, 0x5C, 0x0D]).Should().Be("Hi£\n");
        Text("Apple Pascal", "Text", PascalTextFile.Write("  HI\nA\x1B\n")).Should().Be("  HI\nA\\x1B\n");
        Text("SOS", "PASTXT", PascalTextFile.Write("  HI\n")).Should().Be("  HI\n");
    }

    /// <summary>
    ///  Bytes show with the addresses they load at, a Commodore program's after the two that give it.
    /// </summary>
    [TestMethod]
    public void BytesShowTheirAddresses()
    {
        string[] lines = FilePreview.Of("DOS 3.3", new("M", "M", "B", Address: 0x2000), [.. Enumerable.Range(0x38, 18).Select(value => (byte)value)])
            .Text.TrimEnd('\n').Split('\n');

        lines.Should().Equal(
            "2000  38 39 3A 3B 3C 3D 3E 3F 40 41 42 43 44 45 46 47  89:;<=>?@ABCDEFG",
            "2010  48 49                                            HI");

        FilePreview.Of("Commodore DOS 2", new("M", "M", "PRG", Address: 0xC000), [0x00, 0xC0, 0x60]).Text.Should().StartWith("BFFE  00 C0 60 ");
        FilePreview.Bytes("CP/M", new("M", "M", ""), new byte[0x10001]).Text.Should().StartWith("00000000  00");

        // An auxiliary type that is not an address is not shown as one, and an Acorn's addresses end at 32 bits.
        FilePreview.Bytes("ProDOS", new("R", "R", "TXT", Address: 128, TypeCode: 4), [1]).Text.Should().StartWith("0000  01");
        FilePreview.Bytes("ProDOS", new("R", "R", "BIN", Address: 128, TypeCode: 6), [1]).Text.Should().StartWith("0080  01");
        FilePreview.Bytes("SOS", new("R", "R", "BINARY", Address: 0x2000, TypeCode: 6), [1]).Text.Should().StartWith("2000  01");
        FilePreview.Bytes("Acorn DFS", new("R", "R", "", Address: 0xFFFFFFFF), new byte[17]).Text.Should().Contain("\n0000000F  00");
    }

    private static BasicProgram Program(string dialect) =>
        BasicProgram.Parse("10 PRINT \"HELLO\"\n20 GOTO 10\n", BasicDialect.FromName(dialect) ?? throw new InvalidOperationException(dialect)).Program
            ?? throw new InvalidOperationException("The program does not parse.");

    private static string Text(string fileSystem, string type, ReadOnlySpan<byte> contents)
    {
        int? code = type switch
        {
            "TXT" => 4,
            "PASTXT" => 3,
            _ => null
        };

        FilePreview preview = FilePreview.Of(fileSystem, new("T", "T", type, TypeCode: code), contents);
        preview.Kind.Should().Be(FilePreviewKind.Text);
        return preview.Text;
    }
}
