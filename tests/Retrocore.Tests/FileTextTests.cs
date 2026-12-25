// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Files of disk images opened as text, changed and stored again.
/// </summary>
[TestClass]
public class FileTextTests
{
    /// <summary>
    ///  Text keeps the way most of the file has its characters and line ends, and shows what is not so.
    /// </summary>
    /// <param name="system">The file system.</param>
    /// <param name="type">The file's type.</param>
    /// <param name="code">The type's code, or -1 for none.</param>
    /// <param name="stored">The file, a byte to each character.</param>
    /// <param name="text">Its text.</param>
    /// <param name="changed">The file with the first letter made an X.</param>
    [TestMethod]
    [DataRow("DOS 3.3", "T", -1, "\u00C1\u00C2\u008D\u00C3\u008D", "AB\nC\n", "\u00D8\u00C2\u008D\u00C3\u008D")]
    [DataRow("DOS 3.3", "T", -1, "\u00C1\u00C2B\u00A0", @"AB\x42 ", "\u00D8\u00C2B\u00A0")]
    [DataRow("ProDOS", "TXT", 4, "AB\rC\u00C4\rD", "AB\nC\\xC4\nD", "XB\rC\u00C4\rD")]
    [DataRow("ProDOS", "TXT", 4, "AB\nC\nD\rE", "AB\nC\nD\\x0DE", "XB\nC\nD\rE")]
    [DataRow("ProDOS", "TXT", 4, "A\\x41\r", "A\\x5Cx41\n", "X\\x41\r")]
    [DataRow("Commodore DOS 2", "SEQ", 1, "AB\\\r\u0093THE QUICK BROWN FOX JUMPS OVER THE LAZY DOG 0123456789\r", "AB£\n\\x93THE QUICK BROWN FOX JUMPS OVER THE LAZY DOG 0123456789\n", "XB\\\r\u0093THE QUICK BROWN FOX JUMPS OVER THE LAZY DOG 0123456789\r")]
    [DataRow("Commodore DOS 2", "SEQ", 1, "\u00C1B^\rC", "Ab↑\nc", "\u00D8B^\rC")]
    [DataRow("Commodore DOS 2", "SEQ", 1, "\u00C1\u00C2_\r", "AB←\n", "\u00D8\u00C2_\r")]
    [DataRow("MSX-DOS", "", 0, "AB\r\nC\r\n\u001A", "AB\nC\n", "XB\r\nC\r\n\u001A")]
    [DataRow("MSX-DOS", "", 0, "A\u001A", "A", "X\u001A")]
    [DataRow("MSX-DOS", "", 0, "AB\r\nC", "AB\nC", "XB\r\nC")]
    [DataRow("SOS", "TXT", 4, "A\r\u0009B\r\0\0", "A\n\tB\n", "X\r\u0009B\r\0\0")]
    public void EveryByteIsThere(string system, string type, int code, string stored, string text, string changed)
    {
        byte[] contents = Encoding.Latin1.GetBytes(stored);
        FileText open = FileText.Open(system, new("A", "A", type) { TypeCode = code < 0 ? null : code }, contents);
        open.Text.Should().Be(text);
        open.Dialect.Should().BeNull();
        open.ToContents(text.ReplaceLineEndings("\r\n"), out _).Should().BeSameAs(contents);
        byte[]? again = open.ToContents($"X{text[1..]}", out IReadOnlyList<BasicDiagnostic> problems);
        problems.Should().BeEmpty();
        again.Should().Equal(Encoding.Latin1.GetBytes(changed));
    }

    /// <summary>
    ///  A CP/M file's last record is filled with end marks, and Pascal's text keeps its first page.
    /// </summary>
    [TestMethod]
    public void WhatIsAroundTheTextIsKept()
    {
        byte[] record = [.. "One\r\nTwo\r\n"u8, 0x1A, .. new byte[117]];
        FileText open = FileText.Open("CP/M 2.2", new("A.TXT", "A.TXT", "TXT"), record);
        open.Text.Should().Be("One\nTwo\n");
        open.ToContents("1\n", out _).Should().Equal([.. "1\r\n"u8, .. Enumerable.Repeat((byte)0x1A, 125)]);
        open.ToContents(new string('A', 128), out _).Should().HaveCount(128);

        // Text without a line's end takes the system's own.
        open = FileText.Open("MSX-DOS", new("A.TXT", "A.TXT", ""), [(byte)'A', 0x1A]);
        open.ToContents("A\nB", out _).Should().Equal([.. "A\r\nB"u8, 0x1A]);

        byte[] pages = PascalTextFile.Write("  begin\nend\n");
        pages[3] = 0x42;
        open = FileText.Open("Apple Pascal", new("A.TEXT", "A.TEXT", nameof(PascalFileKind.Text)), pages);
        open.Text.Should().Be("  begin\nend\n");
        byte[] changed = open.ToContents("  begin\n  x\nend\n", out _) ?? [];
        changed.Should().HaveCount(2048);
        changed[3].Should().Be(0x42);
        PascalTextFile.Read(changed).Should().Be("  begin\n  x\nend\n");
        open.ToContents($"A\n{new string('A', 1100)}\n", out IReadOnlyList<BasicDiagnostic> problems).Should().BeNull();
        problems.Should().ContainSingle().Which.Line.Should().Be(1);
        pages[1030] |= 0x80;
        Refuses("Apple Pascal", nameof(PascalFileKind.Text), code: null, pages);

        // Whole records after the end mark's are said.
        byte[] more = [.. record, .. new byte[128]];
        FileText.Open("CP/M 2.2", new("A.TXT", "A.TXT", "TXT"), more).Warning.Should().BeNull();
        more[200] = 0x41;
        FileText.Open("CP/M 2.2", new("A.TXT", "A.TXT", "TXT"), more).Warning.Should().NotBeNull();
    }

    /// <summary>
    ///  A program on a tape is edited as its listing, and the tape then has it.
    /// </summary>
    /// <param name="dialect">The BASIC's name.</param>
    [TestMethod]
    [DataRow("Level1")]
    [DataRow("Level2")]
    [DataRow("Color")]
    public void ATapesProgramIsEdited(string dialect)
    {
        BasicDialect basic = dialect switch
        {
            "Level1" => BasicDialect.Level1,
            "Level2" => BasicDialect.Level2,
            _ => BasicDialect.ColorBasicWith(extended: true, disk: 0)
        };

        BasicProgram program = BasicProgram.Parse("10 PRINT 1\n", basic).Program ?? throw new InvalidOperationException();
        byte[] tape = basic == BasicDialect.Level1 || basic == BasicDialect.Level2
            ? BasicTape.Write(program, 'A')
            : CocoTape.WriteBasic("A", program.ToImage());

        ITapeVolume volume = Volume(tape);
        MediaFile file = volume.List().Single();
        FileText open = FileText.Open(volume.FileSystem, file, volume.Read(file.Path));
        open.Text.Trim().Should().Be("10 PRINT 1");
        byte[] changed = open.ToContents("10 PRINT 1\n20 GOTO 10\n", out _) ?? [];
        ITapeVolume edited = Volume(volume.Write(file.Path, changed, overwrite: true));
        file = edited.List().Single();
        file.Problem.Should().BeNull();
        FileText.Open(edited.FileSystem, file, edited.Read(file.Path)).Text.Trim().Should().Be("10 PRINT 1\n20 GOTO 10");

        static ITapeVolume Volume(byte[] tape) => MediaRecognizer.Read(tape, "cas").Single().Volumes.OfType<ITapeVolume>().Single();
    }

    /// <summary>
    ///  Text that the system cannot keep is refused, with the line and the place.
    /// </summary>
    [TestMethod]
    public void WhatCannotBeKeptIsRefused()
    {
        FileText open = FileText.Open("ProDOS", new("A", "A", "TXT") { TypeCode = 4 }, "A\r"u8.ToArray());
        open.ToContents("A\nB\u00E9\U0001F600\n\\x00\n", out IReadOnlyList<BasicDiagnostic> problems).Should().BeNull();
        problems.Select(problem => (problem.Line, problem.Start, problem.End)).Should().Equal((1, 1, 2), (1, 2, 4), (2, 0, 4));

        // Records, and what is neither text nor a program.
        Refuses("ProDOS", "TXT", 4, [0x41, 0, 0, 0x41]);
        Refuses("DOS 3.3", "B", code: null, [1, 2, 3, 0]);
        Refuses("Macintosh HFS", "", code: null, "A"u8.ToArray());

        // A file with nothing in it is text only where its type can be text's.
        Refuses("DOS 3.3", "I", code: null, []);
        Refuses("ProDOS", "BIN", 6, []);
        FileText empty = FileText.Open("ProDOS", new("A", "A", "TXT") { TypeCode = 4 }, []);
        empty.ToContents("A\n", out _).Should().Equal("A\r"u8.ToArray());
    }

    /// <summary>
    ///  Text stored again and again has the form that the file had first, though most of what is left has another.
    /// </summary>
    [TestMethod]
    public void TheFormStays()
    {
        byte[] contents = [.. "ABC\rC\r"u8, 0xC4, 0xC5, 0xC6];
        FileText open = FileText.Open("ProDOS", new("A", "A", "TXT") { TypeCode = 4 }, contents);
        open.ToContents("C\n\\xC4\\xC5\\xC6", out _).Should().Equal([.. "C\r"u8, 0xC4, 0xC5, 0xC6]);
        open.ToContents("C\n\\xC4\\xC5\\xC6!", out _).Should().Equal([.. "C\r"u8, 0xC4, 0xC5, 0xC6, 0x21]);
    }

    /// <summary>
    ///  A program is its listing. A line that is not changed keeps its tokens, though its BASIC would make others of it.
    /// </summary>
    [TestMethod]
    public void AProgramKeepsTheLinesNotChanged()
    {
        // Line 10's PRINT is spelled in letters, which AppleSoft would make a token.
        byte[] end = [0x80];
        BasicProgram program = new(BasicDialect.AppleSoft, [new(10, "PRINT"u8.ToArray()), new(20, end)]);
        byte[] contents = [.. program.ToImage(), 1, 2, 3, 4];
        FileText open = FileText.Open("DOS 3.3", new("HELLO", "HELLO", "A"), contents);
        open.Dialect.Should().Be(BasicDialect.AppleSoft.DisplayName);
        open.Warning.Should().NotBeNull();
        open.ToContents(open.Text, out _).Should().BeSameAs(contents);

        byte[]? changed = open.ToContents(open.Text + "30 HOME\n", out IReadOnlyList<BasicDiagnostic> problems);
        problems.Should().BeEmpty();
        BasicProgram again = BasicProgram.FromImage(BasicDialect.AppleSoft, changed);
        again.Lines.Select(line => line.Number).Should().Equal(10, 20, 30);
        again.Lines[0].Tokens.ToArray().Should().Equal("PRINT"u8.ToArray());

        open.ToContents("", out problems).Should().BeNull();
        problems.Should().ContainSingle().Which.Line.Should().Be(-1);

        // A line put there twice is no longer the one it was.
        open.ToContents(open.Text + "10 PRINT\n", out problems).Should().BeNull();
        problems.Should().ContainSingle().Which.Line.Should().Be(2);

        open.ToContents("REM retrocore integer\n10 PRINT\n", out problems).Should().BeNull();
        problems.Should().ContainSingle();
        open.ToContents("10 PRINT \"\u00E9\"\n", out problems).Should().BeNull();
        problems.Should().ContainSingle().Which.Line.Should().Be(0);
    }

    /// <summary>
    ///  Lines that a program's BASIC does not take typed, as Apple's own programs have, stay when others change; ones out
    ///  of order cannot.
    /// </summary>
    [TestMethod]
    public void LinesThatCannotBeTypedStay()
    {
        BasicLine[] lines = [new(10, "\"HI\""u8.ToArray()), new(65534, "\u007F"u8.ToArray())];
        FileText open = FileText.Open("DOS 3.3", new("A", "A", "A"), new BasicProgram(BasicDialect.AppleSoft, lines).ToImage());
        byte[]? changed = open.ToContents(open.Text.Replace("HI", "HO", StringComparison.Ordinal), out _);
        BasicProgram again = BasicProgram.FromImage(BasicDialect.AppleSoft, changed);
        again.Lines[1].Number.Should().Be(65534);
        again.Lines[1].Tokens.ToArray().Should().Equal("\u007F"u8.ToArray());

        byte[] disordered = new BasicProgram(BasicDialect.AppleSoft, lines.Reverse()).ToImage();
        ((Action)(() => FileText.Open("DOS 3.3", new("A", "A", "A"), disordered))).Should().Throw<NotSupportedException>();
    }

    /// <summary>
    ///  Checks that a ProDOS program's links are for the address its type has, from which BASIC.SYSTEM moves them, and
    ///  that a pragma's step past any line number is said rather than thrown.
    /// </summary>
    [TestMethod]
    public void AProgramStaysWhereItWas()
    {
        BasicProgram program = new(BasicDialect.AppleSoft, [new(10, new byte[] { 0x97 })]);
        MediaFile file = new("A", "A", "BAS", Address: 0x4001, TypeCode: 0xFC);
        FileText open = FileText.Open("ProDOS", file, program.ToImage(0x4001));
        byte[] changed = open.ToContents("10 HOME\n20 END\n", out _) ?? [];
        changed.Should().Equal(0x07, 0x40, 10, 0, 0x97, 0, 0x0D, 0x40, 20, 0, 0x80, 0, 0, 0);

        open.ToContents("REM retrocore applesoft step 99999999999\nHOME\n", out var problems).Should().BeNull();
        problems.Should().ContainSingle().Which.Message.Should().Be("99999999999 is not a step between line numbers.");
    }

    private static void Refuses(string system, string type, int? code, byte[] contents)
    {
        Action open = () => FileText.Open(system, new("A", "A", type) { TypeCode = code }, contents);
        open.Should().Throw<NotSupportedException>();
    }
}
