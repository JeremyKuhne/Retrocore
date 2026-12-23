// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Basic;
using Retrocore.Machines.Ti99;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

// The TI Extended BASIC dialect against the cartridge on the console.
public partial class Ti99RomTests
{
    private static readonly string[] s_extendedCartridge =
        ["cartridges/TIEXTC.BIN", "cartridges/TIEXTD.BIN", "cartridges/TIEXTG.BIN"];

    // Lines Extended BASIC takes: each part of its tokens, and what is odd in them.
    private static readonly string[] s_extendedLines =
    [
        "10 REM  Remark, \"of\" things:  xyz  ",
        "20 !",
        "30 PRINT \"A\" \"B\";1 2::PRINT 2 ! two  ",
        "40 IF A=1 THEN 50 ELSE PRINT \"NO\"::GOTO 60",
        "50 if a>b and not c or d xor e then x=1 else y=2",
        "60 DATA 1, two words ,\"q,\"\"q\"\" \",,a!b :: c  ",
        "70 CALL  SCREEN (3):: call clear",
        "80 ACCEPT AT(3,4)VALIDATE(DIGIT,\"AB\")SIZE(5)BEEP:Z",
        "90 DISPLAY AT(1,1)ERASE ALL:\"HI\"",
        "100 IMAGE   ###.## and, more  ",
        "110 IMAGE \"a \"  ",
        "120 PRINT #1,USING 100:X::PRINT USING \"##\":X",
        "130 ON ERROR 200 300",
        "140 ON WARNING NEXT::ON BREAK STOP",
        "150 SUB  A B",
        "160 RETURN NEXT::RETURN 12::RUN 100::RUN \"DSK1.X\"",
        "170 X$=RPT$(\"AB\",3)&SEG$(\"X\",1,1)",
        "180 PRINT:::1:::: ::A: :B",
        "190 GO TO 10,20 30::GO SUB 10",
        "200 GOTO 10.20",
        "210 GOTO A,20::GOTO \"A\"20",
        "220 A!=1",
        "230 X12=3X::GOTO00010",
        "240 PRINT 5E*3;5E;1E -5;0E+5E-3",
        "250 DIM A(3)::RANDOMIZE::USING=1",
        "260 {=1",
        "270 GOTO 65537",
        "280 NUMERIC=UALPHA+MAX(1,PI)"
    ];

    // Lines it refuses.
    private static readonly string[] s_extendedRefusedLines =
    [
        "10 A=B  C",
        "10 A 1 B",
        "10 PRINT 5EE",
        "10 X=1::DATA 1",
        "10 IMAGE \"A\",B",
        "10 CALL 1",
        "10 PRINT \"OPEN",
        "10 X=LIST",
        "10 ABCDEFGHIJKLMNO$=\"A\"",
        "10 GOTO 0",
        "10 GOTO 32768",
        "10 X=1%2"
    ];

    /// <summary>
    ///  The dialect makes the tokens Extended BASIC stores for a typed line, and lists a line as LIST does.
    /// </summary>
    [TestMethod]
    public void DialectMakesExtendedBasicsTokens()
    {
        Ti99Machine machine = StartExtendedBasic(new JsonObject { ["rs232Card"] = true });
        List<byte> sent = [];
        machine.Rs232Cards[0].Ports[0].Transmitted = sent.Add;
        IBasicMemory memory = Memory(machine);
        BasicDialect dialect = BasicDialect.TiExtendedBasic;
        List<string> expected = [];
        List<string> differences = [];
        foreach (string line in s_extendedLines)
        {
            Type(machine, line + "\r");
            machine.Run(Second);
            (int number, string text) = Split(line);
            string made = Convert.ToHexString(dialect.Tokenize(text.Replace("{", "{{", StringComparison.Ordinal)));
            BasicLine[] lines = [.. BasicProgram.Read(dialect, memory).Lines.Where(stored => stored.Number == number)];
            string kept = lines is [BasicLine stored] ? Convert.ToHexString(stored.Tokens.Span) : Message(machine);
            if (made != kept) { differences.Add($"{line}: Extended BASIC {kept}, the dialect {made}"); }
            if (lines.Length == 0) { continue; }
            byte[] tokens = lines[0].Tokens.ToArray();
            expected.Add($"{number}{Encoding.ASCII.GetString(TiExtendedBasicListing.List(tokens) ?? [])}");
            string source = dialect.Detokenize(tokens);
            if (!dialect.Tokenize(source).AsSpan().SequenceEqual(tokens))
            {
                differences.Add($"{line}: {kept} comes back as {source}");
            }
        }

        differences.Should().BeEmpty();
        Type(machine, "LIST \"RS232\"\r");

        // At 300 baud
        for (int before = -1; before < sent.Count; machine.Run(3 * Second)) { before = sent.Count; }

        // A line longer than the printer's goes on in the next.
        string listing = Encoding.ASCII.GetString([.. sent.Select(value => (byte)(value & 0x7F))]);
        listing.Replace("\r\n", "", StringComparison.Ordinal).Should().Be(string.Concat(expected));
    }

    /// <summary>
    ///  The dialect refuses the lines Extended BASIC refuses, with its message.
    /// </summary>
    [TestMethod]
    public void DialectRefusesWhatExtendedBasicRefuses()
    {
        Ti99Machine machine = StartExtendedBasic([]);
        List<string> differences = [];
        foreach (string line in s_extendedRefusedLines)
        {
            Type(machine, line + "\r");
            machine.Run(Second);
            string made = "nothing";
            try
            {
                made = Convert.ToHexString(BasicDialect.TiExtendedBasic.Tokenize(Split(line).Text));
            }
            catch (BasicSyntaxException exception)
            {
                made = exception.Message["TI Extended BASIC says ".Length..].TrimEnd('.');
            }

            string said = Message(machine);
            if (made != said) { differences.Add($"{line}: Extended BASIC {said}, the dialect {made}"); }
        }

        differences.Should().BeEmpty();
    }

    /// <summary>
    ///  A program the dialect writes into the machine's memory runs and changes, is the same as typed, and the file
    ///  SAVE writes is the dialect's, with the 32K memory expansion and without it.
    /// </summary>
    /// <param name="expansion">Whether the 32K memory expansion is fitted.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void DialectsExtendedProgramRunsAndSaves(bool expansion)
    {
        Ti99Machine machine = StartExtendedBasic(new JsonObject
        {
            ["diskController"] = true,
            ["memoryExpansion"] = expansion
        });

        FloppyDisk disk = Ti99DiskFormat.Read(FormattedDisk());
        machine.DiskController.Should().NotBeNull();
        machine.DiskController.Insert(0, disk);
        IBasicMemory memory = Memory(machine);
        const string Source = "10 A$=\"WRIT\" :: CALL MORE(A$)\n20 PRINT A$;I ! shown\n30 STOP\n"
            + "40 SUB MORE(X$):: FOR I=1 TO 2 :: X$=X$&\"E\" :: NEXT I :: SUBEND\n";

        BasicProgram program = BasicProgram.Parse(Source, BasicDialect.TiExtendedBasic).Program
            ?? throw new AssertFailedException(Source);

        // The variables, the subprogram and the breakpoint of the program before must be gone.
        Type(machine, "10 I=5 :: CALL OLD\r20 STOP\r30 SUB OLD\r40 SUBEND\rBREAK 20\rRUN\r");
        machine.Run(Second);
        program.Write(memory);
        // TRACE's flag is beside the one that says a program runs.
        Type(machine, "TRACE\r");
        machine.Run(Second);
        BasicDialect.TiExtendedBasic.InDirectMode(memory).Should().BeTrue();
        Type(machine, "UNTRACE\rCON\r");
        machine.Run(Second);
        Message(machine).Should().Be("CAN'T CONTINUE");
        Type(machine, "RUN\r35 PRINT \"MORE\"\rRUN 35\r");
        machine.Run(Second);
        Screen(machine).Should().Contain("WRITEE 0").And.Contain(" MORE");
        BasicProgram read = BasicProgram.Read(BasicDialect.TiExtendedBasic, memory);
        read.ToText().Should().Be(Source.Replace("40 SUB", "35 PRINT \"MORE\"\n40 SUB", StringComparison.Ordinal));

        Type(machine, "NEW\r" + read.ToText().Replace('\n', '\r'));
        machine.Run(Second);
        (int start, int end) = BasicDialect.TiExtendedBasic.ProgramBounds(memory);
        end.Should().Be(expansion ? 0xFFE8 : 0x37D8);
        byte[] typed = [.. Enumerable.Range(start, end - start).Select(memory.Read)];
        byte[] image = read.ToImage(0x37D7);
        if (!expansion) { image[8..].Should().Equal(typed); }

        Type(machine, "SAVE DSK1.WRITTEN\r");
        machine.Run(10 * Second);
        byte[] saved = Ti99DiskFormat.Encode(disk).Bytes;
        saved.AsSpan().IndexOf(image).Should().BeGreaterThan(0, "the file is on the disk");
        BasicProgram.FromImage(BasicDialect.TiExtendedBasic, image).ToText().Should().Be(read.ToText());

        Type(machine, "5 GOTO 5\rRUN\r");
        machine.Run(Second);
        BasicDialect.TiExtendedBasic.InDirectMode(memory).Should().BeFalse();
    }

    private static Ti99Machine StartExtendedBasic(JsonObject args) =>
        Start(s_extendedCartridge, args, chips => new Ti99Cartridge(chips[0], chips[1], chips[2]));
}
