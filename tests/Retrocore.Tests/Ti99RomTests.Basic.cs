// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Basic;
using Retrocore.Machines.Ti99;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

// The TI BASIC dialect against TI BASIC on the console.
public partial class Ti99RomTests
{
    // Lines TI BASIC takes: each part of its tokens, and what is odd in them.
    private static readonly string[] s_typedLines =
    [
        "10 REM  Remark, \"of\" things:  xyz",
        "20 REM",
        "30 remark=1",
        "40 rem lower case",
        "50 DIM A(10),B$(5,2),NAME_@[\\]$(3)",
        "60 FOR I=-0.5 TO 1.5E3 STEP .25",
        "70 LET TOTAL=A(2)/3^2+1E-5-.5E+3*(4<>5)",
        "80 IF A>=1 THEN 70 ELSE 90",
        "90 GO TO 100",
        "100 GOTO 110",
        "110 GO SUB 120::",
        "120 ON X+8 GOSUB 200,210 , 220",
        "130 DATA 1, two words ,\"q,\"\"q\"\" \",,last  ",
        "140 DATA",
        "150 DATA ,",
        "160 PRINT TAB(5);\"S=\"&STR$(A);SEG$(\"ABC\",1,2):::A$,",
        "170 CALL SCREEN(3)",
        "180 CALL CLEAR",
        "190 call key(0,K,S)",
        "200 OPEN #1:\"DSK1.F\",INTERNAL,VARIABLE 80,OUTPUT,SEQUENTIAL",
        "210 PRINT #1,REC 5:X;Y",
        "220 RESTORE 130",
        "230 RESTORE #1",
        "240 BREAK 10,20",
        "250 DEF F(X)=X*X",
        "260 OPTION BASE 1",
        "270 INPUT \"VAL? \":V",
        "280 PRINT \"\";\"\"\"\"",
        "290 PRINT 1 2",
        "300 X=1.2.3",
        "310 GOTO X",
        "320 X12=3X",
        "330 THENCE=1",
        "340 X$=\"A\"B",
        "350 RETURN 12",
        "360 IF EOF(1)THEN 10",
        "370 PRINT 5E",
        "380 PRINT USING",
        "390 A=B  C",
        "400 GO  20",
        "32767 END"
    ];

    // Lines it refuses, as numbered lines.
    private static readonly string[] s_refusedLines =
    [
        "10 PRINT \"OPEN",
        "10 RUN",
        "10 X=LIST",
        "10 ABCDEFGHIJKLMNOP=1",
        "10 GOTO 0",
        "10 GOTO 32768",
        "10 A!=1",
        "10 X=1%2",
        "10 A?"
    ];

    /// <summary>
    ///  The dialect makes the tokens TI BASIC stores for a typed line, or refuses it with TI BASIC's message, and
    ///  lists a line as LIST does.
    /// </summary>
    [TestMethod]
    public void DialectMakesTiBasicsTokens()
    {
        Ti99Machine machine = Start(args: new JsonObject { ["rs232Card"] = true });
        List<byte> sent = [];
        machine.Rs232Cards[0].Ports[0].Transmitted = sent.Add;
        IBasicMemory memory = Memory(machine);
        TiBasicDialect dialect = TiBasicDialect.Instance;
        List<string> expected = [];
        List<string> differences = [];
        foreach (string line in s_typedLines)
        {
            Type(machine, line + "\r");
            machine.Run(Second);
            (int number, string text) = Split(line);
            string made = Tokens(dialect, text);
            BasicLine[] lines = [.. BasicProgram.Read(dialect, memory).Lines.Where(stored => stored.Number == number)];
            string kept = lines is [BasicLine stored] ? Convert.ToHexString(stored.Tokens.Span) : Message(machine);
            if (made != kept) { differences.Add($"{line}: TI BASIC {kept}, the dialect {made}"); }
            if (lines.Length == 0) { continue; }
            byte[] tokens = lines[0].Tokens.ToArray();
            expected.Add($"{number}{Encoding.ASCII.GetString(TiBasicListing.List(tokens) ?? [])}");
            string source = dialect.Detokenize(tokens);
            if (Tokens(dialect, source) != kept) { differences.Add($"{line}: {kept} comes back as {source}"); }
        }

        differences.Should().BeEmpty();

        // The line just fills its row, and the next row has none of it: TI BASIC reads five blanks there.
        Type(machine, "10 REM 890123456789012345678\r");
        machine.Run(Second);
        byte[] remark = BasicProgram.Read(dialect, memory).Lines[0].Tokens.ToArray();
        Encoding.ASCII.GetString(remark.AsSpan(1)).Should().Be(" 890123456789012345678     ");
        dialect.Tokenize(dialect.Detokenize(remark)).Should().Equal(remark);
        expected[0] = $"10{Encoding.ASCII.GetString(TiBasicListing.List(remark) ?? [])}";
        Type(machine, "LIST \"RS232\"\r");

        // At 300 baud
        for (int before = -1; before < sent.Count; machine.Run(3 * Second)) { before = sent.Count; }

        // A line longer than the printer's goes on in the next.
        string listing = Encoding.ASCII.GetString([.. sent.Select(value => (byte)(value & 0x7F))]);
        listing.Replace("\r\n", "", StringComparison.Ordinal).Should().Be(string.Concat(expected));
    }

    /// <summary>
    ///  The dialect refuses the lines TI BASIC refuses, with its message.
    /// </summary>
    [TestMethod]
    public void DialectRefusesWhatTiBasicRefuses()
    {
        Ti99Machine machine = Start();
        List<string> differences = [];
        foreach (string line in s_refusedLines)
        {
            Type(machine, line + "\r");
            machine.Run(Second);
            string made = Tokens(TiBasicDialect.Instance, Split(line).Text);
            string said = Message(machine);
            if (made != said) { differences.Add($"{line}: TI BASIC {said}, the dialect {made}"); }
        }

        differences.Should().BeEmpty();
    }

    /// <summary>
    ///  A program the dialect writes into the machine's memory runs, lists and changes, is the same as typed, and
    ///  the file SAVE writes is the dialect's.
    /// </summary>
    [TestMethod]
    public void DialectsProgramRunsAndSaves()
    {
        Ti99Machine machine = Start(args: new JsonObject { ["diskController"] = true });
        FloppyDisk disk = Ti99DiskFormat.Read(FormattedDisk());
        machine.DiskController.Should().NotBeNull();
        machine.DiskController.Insert(0, disk);
        IBasicMemory memory = Memory(machine);
        const string Source = "10 A$=\"WRIT\"\n20 FOR I=1 TO 2\n30 A$=A$&\"E\"\n40 NEXT I\n50 PRINT A$;I\n";
        BasicProgram program = BasicProgram.Parse(Source, BasicDialect.TiBasic).Program
            ?? throw new AssertFailedException(Source);

        Type(machine, "OLD=5\r");
        program.Write(memory);
        Type(machine, "RUN\rPRINT OLD\r60 PRINT \"MORE\"\rRUN\r");
        machine.Run(Second);
        Screen(machine).Should().Contain("WRITEE 3").And.Contain("MORE");
        BasicDialect.TiBasic.InDirectMode(memory).Should().BeTrue();
        BasicProgram read = BasicProgram.Read(BasicDialect.TiBasic, memory);
        read.ToText().Should().Be(Source + "60 PRINT \"MORE\"\n");

        Type(machine, "NEW\r" + read.ToText().Replace('\n', '\r'));
        machine.Run(Second);
        (int start, int end) = BasicDialect.TiBasic.ProgramBounds(memory);
        byte[] typed = [.. Enumerable.Range(start, end - start).Select(memory.Read)];
        byte[] image = read.ToImage(end - 1);
        image[8..].Should().Equal(typed);

        Type(machine, "SAVE DSK1.WRITTEN\r");
        machine.Run(10 * Second);
        byte[] saved = Ti99DiskFormat.Encode(disk).Bytes;
        saved.AsSpan().IndexOf(image).Should().BeGreaterThan(0, "the file is on the disk");
        BasicProgram.FromImage(BasicDialect.TiBasic, image).ToText().Should().Be(read.ToText());
    }

    private static (int Number, string Text) Split(string line)
    {
        int space = line.IndexOf(' ', StringComparison.Ordinal);
        return space < 0
            ? (int.Parse(line, System.Globalization.CultureInfo.InvariantCulture), "")
            : (int.Parse(line[..space], System.Globalization.CultureInfo.InvariantCulture), line[(space + 1)..]);
    }

    // A line's tokens, or what TI BASIC says of it.
    private static string Tokens(TiBasicDialect dialect, string text)
    {
        try
        {
            return Convert.ToHexString(dialect.Tokenize(text));
        }
        catch (BasicSyntaxException exception)
        {
            return exception.Message["TI BASIC says ".Length..].TrimEnd('.');
        }
    }

    // The last message on the screen, which has an asterisk before it.
    private static string Message(Ti99Machine machine)
    {
        string screen = Screen(machine);
        int at = screen.LastIndexOf("* ", StringComparison.Ordinal);
        return at < 0 ? "nothing" : screen[(at + 2)..((at / 32 * 32) + 32)].TrimEnd();
    }

    private static DelegateBasicMemory Memory(Ti99Machine machine) => new(
        address => address < 0x4000
            ? machine.Console.Bus.Video.Memory[address]
            : machine.Console.Bus.Peek((ushort)address),
        (address, value) =>
        {
            if (address < 0x4000) { machine.Console.Bus.Video.Memory[address] = value; }
            else if ((address & 0xFC00) == 0x8000) { machine.Console.Bus.Ram[address & 0xFF] = value; }
            else { machine.ExpansionBox?.MemoryExpansion?.WriteMemory((ushort)address, value); }
        },
        bigEndian: true);
}
