// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Coleco;

namespace Retrocore.Tests;

/// <summary>
///  SmartBASIC, loaded from its data pack on the Adam, against the dialect: a broad program typed in, line by line,
///  stores the tokens and symbols the dialect gives, refuses the lines the dialect refuses with the same message at the
///  same character, lists as the dialect lists, and saves the file the dialect writes.
/// </summary>
[TestClass]
public sealed class SmartBasicMachineTests
{
    // The screen's text window: 31 columns from the second.
    private const int WindowStart = 1;
    private const int WindowWidth = 31;

    // Statements, operators, numbers, names and edge cases, with lines SmartBASIC refuses, replaces and deletes.
    private static readonly string[] s_program =
    [
        "10 REM  BROAD Test, of \"things\"",
        "20 DIM A(10),B$(5),C%(2,3),NAME$(3)",
        "30 FOR I=0 TO 10 STEP 2:A(I)=I*I+1.5E3-.25:NEXT I",
        "40 LET TOTAL=A(2)/3^2:X%=-7:Y=NOT X% AND 1 OR 0",
        "50 IF TOTAL>=1 THEN 70",
        "60 IF X%<>2 THEN PRINT \"NE\";:GOTO 80",
        "70 PRINT TAB(5);\"S=\";STR$(TOTAL);LEFT$(\"ABC\",2),MID$(\"HELLO\",2,3);RIGHT$(\"XY\",1)",
        "80 ON X%+8 GOSUB 200,210",
        "90 DATA 1,-2.5,\"Q\",ABC DEF,",
        "100 READ P,Q,R$,S$:RESTORE",
        "110 DEF FN SQ(Z)=Z*Z:PRINT FN SQ(4)",
        "120 GET K$:INPUT \"VAL\";V:INPUT W",
        "130 POKE 1000,PEEK(1001):CALL 64000",
        "140 HOME:GR:COLOR=3:PLOT 1,2:HLIN 1,10 AT 5:VLIN 2,8 AT 3",
        "150 HGR:HCOLOR=2:HPLOT 0,0 TO 10,10:TEXT",
        "160 HTAB 5:VTAB 10:INVERSE:NORMAL:FLASH:SPEED=200",
        "170 PR #1:IN #0:? ABS(-3),SGN(2),INT(2.7),SQR(16),RND(1)",
        "180 A=65535:B=65536:C=255:D=256:E=0:F=9:G=10:H=1E38:J=1.23456789",
        "190 ONERR GOTO 300:WAIT 1,2:END",
        "200 RETURN",
        "210 POP:RETURN",
        "300 RESUME",
        "401 A=0.1:B=.5:C=1E10:D=1.5E-5:E=123456789:F=1234567890:G=3.14159265:H=32767:I=32768:J=1E-38",
        "402 K=2.5:L=100:M=1E2:N=0001:O=.0001:P=1E+3:Q=12345.6789:R=1E38:S=99999999999",
        "403 PRINTA:FORI=1TO10:NEXTI",
        "404 print a;b:if a then print \"x\"",
        "405 PRINT \"A\"B\"C\"1;2,3",
        "406 REM COLON: IN REM",
        "407 DATA \"A:B\",C:PRINT 7",
        "408 & 1,2:? \"Q\"",
        "409 HPLOT TO 5,5:HPLOT 1,1 TO 2,2 TO 3,3",
        "410 LONGNAME=1:LONGER=2:LO$=\"A\":LO%=3:LO(1)=4",
        "411 IF A=1 THEN GOTO 20:IF B THEN 30:IF C GOTO 40",
        "412 A$ = \"SPACES  \" : B = -  - 5 + NOT 1",
        "413 PRINT SPC(3);LEN(\"AB\");ASC(\"A\");VAL(\"1\");CHR$(65);INT(1)",
        "414 X=ERRNUM(0)+FRE(0)+PEEK(0)+PDL(0)+POS(0)+VPOS(0)+SCRN(1,2)+USR(0)+ATN(1)+COS(1)+EXP(1)+LOG(1)+SIN(1)+TAN(1)",
        "415 GOSUB 100 : GOTO 65535",
        "416 LIST 10-20:RUN 5:DEL 1,2:LIST",
        "417 HIMEM:50000:LOMEM:30000",
        "418 ONERR GOTO 10:RESUME:CLRERR:BREAK:NOBREAK:STOP:CONT:CLEAR:TRACE:NOTRACE:NEW",
        "419 SHLOAD:DRAW 1 AT 2,3:XDRAW 1:ROT=2:SCALE=3:STORE A:RECALL A:WAIT 1,2,3",
        "420 A=1:B=2:A=3",
        "421 X=1E39",
        "422 Y=(1+2)*3-(4/2)^2",
        "423 IF A<B AND A=<B OR A=>B OR A><B THEN 1",
        "424 FN=1",
        "425 Z=1.0:W=10.0:V=0.0:U=1E0",
        "426 ::PRINT 1: :PRINT 2",
        "427 IF A THEN IF B THEN PRINT 1",
        "428 PRINT \"ABC",
        "429 x=1:Y=x+y",
        "430 STOP",
        "430",
        "431 HGR2:END",
        "432 GOTO 20",
        "432 GOTO 30",
        "433 FOR J=1 TO 2 3",
        "434 GOTO",
        "435 A$=()",
        "436 A=()",
        "437 PRINT 1+\"X\"+2",
        "438 A$=\"X\"+1*2",
        "439 X=3E38",
        "440 X=1.7014118E38",

        // 42 references to names not yet known are the most a line can make (L), and a 43rd is too many (M).
        "441 L=L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L+L",
        "442 M=M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M",
        "443 PRINT ()",
        "444 X=A(())",
        "445 HTAB ()",
        "446 ON () GOTO 1",
    ];

    /// <summary>
    ///  Each line typed on the Adam is stored, refused or deleted as the dialect says; then the program and the
    ///  symbol table in memory are the dialect's, LIST shows each line as the dialect lists it, and SAVE writes the
    ///  dialect's file, which LOAD reads back as the dialect reads it.
    /// </summary>
    [TestMethod]
    public void TypedProgramMatchesTheDialect()
    {
        AdamMachine machine = Boot(out AdamDataPack pack);
        DelegateBasicMemory memory = new(address => machine.Bus.Peek((ushort)address), (_, _) => { });
        SmartBasicDialect.ReadSymbols(memory).Should().Equal(
            [.. SmartBasicDialect.Builtins, new(0x02, "jf"), new(0x02, "jl")],
            "SmartBASIC starts with its functions, then JF and JL");

        // Typing, line by line.
        SmartBasicDialect dialect = SmartBasicDialect.WithSymbols(SmartBasicDialect.ReadSymbols(memory));
        SortedDictionary<int, byte[]> expected = [];
        foreach (string line in s_program)
        {
            string text = dialect.SplitLineNumber(line, out int number);
            string? refusal = null;
            int column = 0;
            try
            {
                byte[] tokens = dialect.Tokenize(text);
                if (tokens.Length == 0) { expected.Remove(number); }
                else { expected[number] = tokens; }
            }
            catch (BasicSyntaxException exception)
            {
                refusal = exception.Message;
                column = line.Length - text.Length + exception.Column;
            }

            Type(machine, line + "\r");
            WaitForPrompt(machine, 30);
            if (refusal is not null && refusal.StartsWith('?'))
            {
                // A run-time error, such as an overflow reading a number: its message alone.
                string[] rows = Window(machine.Bus.Video);
                int typed = Array.FindLastIndex(rows, row => row.StartsWith("]" + line, StringComparison.Ordinal));
                typed.Should().BeGreaterThanOrEqualTo(0, $"'{line}' is echoed:\n{string.Join('\n', rows)}");
                rows[(typed + 1)..^1].Select(row => row.TrimEnd())
                    .Should().Contain(refusal, $"'{line}' stops with SmartBASIC's error:\n{string.Join('\n', rows)}");
            }
            else if (refusal is not null)
            {
                string[] rows = Window(machine.Bus.Video);
                int caret = Array.FindLastIndex(rows, row => row.TrimEnd().EndsWith('^') && row.Trim() == "^");
                caret.Should().BeGreaterThan(0, $"SmartBASIC refuses '{line}' ({refusal})");
                rows[caret].IndexOf('^').Should().Be(column % WindowWidth, $"the caret marks where '{line}' is wrong");
                string shown = string.Join("\r", rows[(caret + 1)..^1].Select(row => row.TrimEnd()));
                shown.Should().StartWith(refusal.Split('\r')[0], $"'{line}' is refused with the same message");
            }
        }

        // The program and symbols in memory.
        BasicProgram program = BasicProgram.Read(SmartBasicDialect.Instance, memory);
        program.Lines.Select(line => line.Number).Should().Equal(expected.Keys);
        foreach (BasicLine line in program.Lines)
        {
            string stored = Convert.ToHexString(line.Tokens.Span);
            stored.Should().Be(Convert.ToHexString(expected[line.Number]), $"line {line.Number}");
        }

        IReadOnlyList<SmartBasicSymbol> symbols = ((SmartBasicDialect)program.Dialect).Symbols;
        symbols.Should().Equal(dialect.Symbols);

        // LIST, a line at a time.
        foreach (BasicLine line in program.Lines)
        {
            Type(machine, $"LIST {line.Number}\r");
            WaitForPrompt(machine, 10);
            string[] rows = Window(machine.Bus.Video);
            int command = Array.FindLastIndex(rows, row => row.StartsWith($"]LIST {line.Number}", StringComparison.Ordinal));
            string listed = string.Concat(rows[(command + 1)..^1]).TrimEnd();
            listed.Should().Be(
                (SmartBasicListing.ListedLineNumber(line.Number) + SmartBasicListing.List(line.Tokens.Span, symbols)).TrimEnd(),
                $"LIST {line.Number}");
        }

        // SAVE, then LOAD after NEW.
        Type(machine, "SAVE PROBE\r");
        WaitForPrompt(machine, 240);
        byte[] file = SmartBasicDialect.Image(program);
        pack.ToImage().AsSpan().IndexOf(file).Should().BeGreaterThan(0, "the pack holds the file SAVE wrote");
        Type(machine, "NEW\r");
        WaitForPrompt(machine, 10);
        Type(machine, "LOAD PROBE\r");
        WaitForPrompt(machine, 240);
        BasicProgram loaded = BasicProgram.Read(SmartBasicDialect.Instance, memory);
        BasicProgram read = SmartBasicDialect.FromImage(file);
        loaded.Lines.Should().NotBeEmpty();
        loaded.Lines.Select(Hex).Should().Equal(read.Lines.Select(Hex));
        ((SmartBasicDialect)loaded.Dialect).Symbols.Should().Equal(((SmartBasicDialect)read.Dialect).Symbols);
    }

    private static readonly string[] s_running =
    [
        "10 DIM D(3):DEF FN SQ(X)=X*X",
        "20 FOR I=1 TO 3:D(I)=FN SQ(I):NEXT I",
        "30 READ A$,N:PRINT A$;N;D(3)",
        "40 GOSUB 100:PRINT T%",
        "50 END",
        "100 T%=D(1)+D(2):RETURN",
        "110 DATA HI,7"
    ];

    /// <summary>
    ///  A program the dialect writes into memory after a NEW is laid out as typing its lines in order leaves it:
    ///  the same line index, lines, symbols and pointers; and it runs as the typed program does.
    /// </summary>
    [TestMethod]
    public void WrittenProgramIsTheTypedOne()
    {
        AdamMachine machine = Boot(out _);
        DelegateBasicMemory memory = new(address => machine.Bus.Peek((ushort)address), (address, value) => machine.Bus.Write((ushort)address, value));

        // After a NEW, which leaves the 29 built-in functions without the JF and JL that SmartBASIC starts with.
        Type(machine, "NEW\r");
        WaitForPrompt(machine, 10);
        foreach (string line in s_running)
        {
            Type(machine, line + "\r");
            WaitForPrompt(machine, 10);
        }

        byte[] typed = Snapshot(machine);
        string typedRun = RunProgram(machine);

        Type(machine, "NEW\r");
        WaitForPrompt(machine, 10);
        BasicProgram program = BasicProgram.Parse("REM retrocore smartbasic\n" + string.Join('\n', s_running) + "\n").Program
            ?? throw new InvalidOperationException("No program.");

        program.Write(memory);
        byte[] written = Snapshot(machine);

        // The pointers from LINE_INDEX to STRINGS_START, the symbol table's flags and values, the built-in functions'
        // names, and the program; the second byte of a one-letter name is whatever followed it as it was typed.
        int[] pointers =
        [
            SmartBasicDialect.LineIndex, SmartBasicDialect.LineCount, SmartBasicDialect.LineIndexSize,
            SmartBasicDialect.SymbolTable, SmartBasicDialect.ArraysStart, SmartBasicDialect.ArraysEnd,
            SmartBasicDialect.SymbolCount, SmartBasicDialect.VariablesBottom, SmartBasicDialect.StringsTop,
            SmartBasicDialect.StringsStart
        ];

        foreach (int pointer in pointers)
        {
            Word(written, pointer).Should().Be(Word(typed, pointer), $"the word at ${pointer:X4}");
        }

        int table = Word(typed, SmartBasicDialect.SymbolTable);
        int count = Word(typed, SmartBasicDialect.SymbolCount);
        for (int number = 0; number < count; number++)
        {
            int entry = table + (number * SmartBasicDialect.SymbolSize);
            // A one-letter name's second byte is whatever was there before; the dialect writes 0.
            bool shortName = (typed[entry] & SmartBasicSymbol.NameLength) == 1;
            int compared = shortName ? 4 : 5;
            Convert.ToHexString(written, entry, compared).Should().Be(Convert.ToHexString(typed, entry, compared), $"symbol {number}");
        }

        int arrays = Word(typed, SmartBasicDialect.ArraysStart);
        int end = Word(typed, SmartBasicDialect.ArraysEnd);
        Convert.ToHexString(written, arrays, end - arrays).Should().Be(Convert.ToHexString(typed, arrays, end - arrays));
        int index = Word(typed, SmartBasicDialect.LineIndex);
        Convert.ToHexString(written, index, SmartBasicDialect.ProgramTop - index)
            .Should().Be(Convert.ToHexString(typed, index, SmartBasicDialect.ProgramTop - index));

        RunProgram(machine).Should().Be(typedRun);
        typedRun.Should().Be("HI79\n5", "PRINT A$;N;D(3) and PRINT T%");
    }

    // The 64K the Z80 sees.
    private static byte[] Snapshot(AdamMachine machine)
    {
        byte[] bytes = new byte[0x10000];
        for (int address = 0; address < bytes.Length; address++) { bytes[address] = machine.Bus.Peek((ushort)address); }
        return bytes;
    }

    private static int Word(byte[] bytes, int address) => bytes[address] | (bytes[address + 1] << 8);

    // Clears the screen, runs the program, and gives the window's rows after RUN.
    private static string RunProgram(AdamMachine machine)
    {
        Type(machine, "HOME\r");
        WaitForPrompt(machine, 10);
        Type(machine, "RUN\r");
        WaitForPrompt(machine, 30);
        string[] rows = Window(machine.Bus.Video);
        int run = Array.FindLastIndex(rows, row => row.StartsWith("]RUN", StringComparison.Ordinal));
        return string.Join('\n', rows[(run + 1)..^1].Select(row => row.TrimEnd())).TrimEnd();
    }

    private static string Hex(BasicLine line) => $"{line.Number}: {Convert.ToHexString(line.Tokens.Span)}";

    /// <summary>
    ///  Boots SmartBASIC from its data pack, to its prompt, or ends the test inconclusive without the pack.
    /// </summary>
    /// <param name="pack">The pack, which is in the first drive.</param>
    /// <param name="disk">Whether the machine has disk drives.</param>
    /// <returns>The machine.</returns>
    internal static AdamMachine Boot(out AdamDataPack pack, bool disk = false)
    {
        AdamRoms roms = AdamMameTraces.LoadAdamRoms(dataPack: true, disk: disk);
        string file = AdamMameTraces.ExtractDataPackOrSkip("smartbas", "smartbasic v1.0 (1983) (coleco).ddp");
        byte[] image;
        try
        {
            image = File.ReadAllBytes(file);
        }
        finally
        {
            File.Delete(file);
        }

        AdamMachine machine = new(roms);
        pack = new AdamDataPack(image);
        (machine.Bus.DataPack ?? throw new InvalidOperationException("No drive.")).Drives[0].Insert(pack);
        WaitForPrompt(machine, 200);
        return machine;
    }

    /// <summary>
    ///  Types text, and waits for the last key to go up.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="text">The text.</param>
    internal static void Type(AdamMachine machine, string text)
    {
        foreach (char c in text)
        {
            machine.Bus.Typing.Type(c).Should().BeTrue();
        }

        while (machine.Bus.Typing.IsActive)
        {
            Run(machine, 0.1);
        }
    }

    /// <summary>
    ///  Runs until SmartBASIC's prompt is the window's last line.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="seconds">The most seconds to run for.</param>
    internal static void WaitForPrompt(AdamMachine machine, double seconds)
    {
        for (double waited = 0; waited < seconds; waited += 0.25)
        {
            Run(machine, 0.25);
            if (Array.FindLast(Window(machine.Bus.Video), row => row.Trim().Length > 0)?.Trim() is "]" or "].")
            {
                return;
            }
        }

        Assert.Fail("No prompt:\n" + string.Join('\n', Window(machine.Bus.Video)));
    }

    private static void Run(AdamMachine machine, double seconds) =>
        machine.Run((ulong)(seconds * ColecoTiming.ClockHertz));

    /// <summary>
    ///  Gets the text window's rows from the name table, up to the last that isn't blank. Codes that aren't printable
    ///  ASCII show as dots.
    /// </summary>
    /// <param name="video">The video chip.</param>
    /// <returns>The rows.</returns>
    internal static string[] Window(Tms9918 video)
    {
        int names = (video.Registers[2] & 0x0F) * 0x400;
        List<string> rows = [];
        char[] row = new char[WindowWidth];
        for (int line = 0; line < 24; line++)
        {
            for (int column = 0; column < WindowWidth; column++)
            {
                byte code = video.Memory[names + (line * 32) + WindowStart + column];
                row[column] = code is >= 0x20 and < 0x7F ? (char)code : '.';
            }

            rows.Add(new string(row));
        }

        int last = rows.FindLastIndex(text => text.Trim().Length > 0);
        return [.. rows.Take(last + 1)];
    }
}
