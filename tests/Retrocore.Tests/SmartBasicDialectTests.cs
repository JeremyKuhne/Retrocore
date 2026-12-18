// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Basic;
using Retrocore.Debug.Language;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The SmartBASIC dialect against the SDK's build of SmartBASIC, whose tables it follows, and against what SmartBASIC
///  stored and listed on the Adam for a typed program.
/// </summary>
[TestClass]
public sealed class SmartBasicDialectTests
{
    // A program typed into SmartBASIC on the emulated Adam straight after it started, with the tokens it stored for
    // each line and what LIST printed after the line's number; SmartBasicMachineTests checks the same on the Adam
    // when its data pack is present.
    private static readonly (string Line, string Tokens, string Listed)[] s_typed =
    [
        ("10 REM  BROAD Test, of \"things\"",
            "1C099019202042524F414420546573742C206F6620227468696E677322",
            " REM   BROAD Test, of \"things\""),
        ("20 DIM A(10),B$(5),C%(2,3),NAME$(3)",
            "210D8C1F00B78A0AB8B98C2000B785B8B98C2100B782B983B8B98C22026D65B783B8",
            " DIM a(10), b$(5), c%(2, 3), name$(3)"),
        ("30 FOR I=0 TO 10 STEP 2:A(I)=I*I+1.5E3-.25:NEXT I",
            "0B0A8C2300AA80B48A0AB0821C018C1F00B78C2300B8AA8C2300A28C2300A08BDC05A192FFFFFF7F7E04068C2300",
            " FOR i = 0 TO 10 STEP 2: a(i) = i*i+1500-.25: NEXT i"),
        ("40 LET TOTAL=A(2)/3^2:X%=-7:Y=NOT X% AND 1 OR 0",
            "12058C240374616CAA8C1F00B782B8A383A48207018C2500AAA1870D018C2600AAAD8C2500AB81AC80",
            " LET total = a(2)/3^2: x% = -7: y =  NOT x% AND 1 OR 0"),
        ("50 IF TOTAL>=1 THEN 70",
            "0C0B8C240374616CA881B38A46",
            " IF total >= 1 THEN 70"),
        ("60 IF X%<>2 THEN PRINT \"NE\";:GOTO 80",
            "0E0B8C2500A982B2060791024E45BA03038A50",
            " IF x% <> 2 THEN  PRINT \"NE\"; : GOTO 80"),
        ("70 PRINT TAB(5);\"S=\";STR$(TOTAL);LEFT$(\"ABC\",2),MID$(\"HELLO\",2,3);RIGHT$(\"XY\",1)",
            "42078C0100B785B8BA9102533DBA8C1800B78C240374616CB8BA8C0B00B79103414243B982B8B98C0E00B7910548454C4C4FB982B983B8BA8C1200B791025859B981B8",
            " PRINT TAB(5); \"S=\"; STR$(total); LEFT$(\"ABC\", 2), MID$(\"HELLO\", 2, 3); RIGHT$(\"XY\", 1)"),
        ("80 ON X%+8 GOSUB 200,210",
            "0C0E8C2500A088AF8AC8B98AD2",
            " ON x%+8 GOSUB 200, 210"),
        ("90 DATA 1,-2.5,\"Q\",ABC DEF,",
            "170C901420312C2D322E352C2251222C414243204445462C",
            " DATA  1,-2.5,\"Q\",ABC DEF,"),
        ("100 READ P,Q,R$,S$:RESTORE",
            "10088C2700B98C2800B98C2900B98C2A000122",
            " READ p, q, r$, s$: RESTORE"),
        ("110 DEF FN SQ(Z)=Z*Z:PRINT FN SQ(4)",
            "11138C2B00B78C2C00B8AA8C2C00A28C2C0007078C2B00B784B8",
            " DEF FN sq(z) = z*z: PRINT FN sq(4)"),
        ("120 GET K$:INPUT \"VAL\";V:INPUT W",
            "04208C2D000A04910356414CBA8C2E0004048C2F00",
            " GET k$: INPUT \"VAL\"; v: INPUT w"),
        ("130 POKE 1000,PEEK(1001):CALL 64000",
            "0D218BE803B98C1000B78BE903B8071D920000007A90",
            " POKE 1000, PEEK(1001): CALL 64000"),
        ("140 HOME:GR:COLOR=3:PLOT 1,2:HLIN 1,10 AT 5:VLIN 2,8 AT 3",
            "0123012A033AAA83043081B982072D81B98A0AB185062E82B988B183",
            " HOME: GR: COLOR  = 3: PLOT 1, 2: HLIN 1, 10 AT 5: VLIN 2, 8 AT 3"),
        ("150 HGR:HCOLOR=2:HPLOT 0,0 TO 10,10:TEXT",
            "012B033BAA820A2F80B980B48A0AB98A0A0129",
            " HGR: HCOLOR  = 2: HPLOT 0, 0 TO 10, 10: TEXT"),
        ("160 HTAB 5:VTAB 10:INVERSE:NORMAL:FLASH:SPEED=200",
            "02318503328A0A0127012801260437AA8AC8",
            " HTAB 5: VTAB 10: INVERSE: NORMAL: FLASH: SPEED  = 200"),
        ("170 PR #1:IN #0:? ABS(-3),SGN(2),INT(2.7),SQR(16),RND(1)",
            "033DB681033CB6802A078C0300B7A183B8B98C1500B782B8B98C0A00B792CDCCCC2C82B8B98C1700B78A10B8B98C1300B781B8",
            " PR #1: IN #0: PRINT ABS(-3), SGN(2), INT(2.7), SQR(16), RND(1)"),
        ("180 A=65535:B=65536:C=255:D=256:E=0:F=9:G=10:H=1E38:J=1.23456789",
            "0B018C3000AA920000FF7F900B018C3100AA92000000009107018C3200AA8AFF08018C3300AA8B000106018C3400AA8006018C3500AA8907018C3600AA8A0A0B018C3700AA9251997616FF0B018C3800AA921552061E81",
            " a = 65535: b = 65536: c = 255: d = 256: e = 0: f = 9: g = 10: h = 1E+38: j = 1.23456789"),
        ("190 ONERR GOTO 300:WAIT 1,2:END",
            "050FAE8B2C01043681B9820112",
            " ONERR  GOTO 300: WAIT 1, 2: END"),
        ("200 RETURN",
            "0111",
            " RETURN"),
        ("210 POP:RETURN",
            "01170111",
            " POP: RETURN"),
        ("300 RESUME",
            "0115",
            " RESUME"),
    ];

    // The variables SmartBASIC added for that program, after its 31 symbols at start-up: flags, then name.
    private const string TypedSymbols =
        "09a,29b,19c,2Ana,01i,02to,11x,01y,01p,01q,21r,21s,CAsq,01z,21k,01v,01w,01a,01b,01c,01d,01e,01f,01g,01h,01j";

    private static readonly Lazy<(byte[] Memory, IReadOnlyDictionary<string, long> Symbols)> s_program = new(() =>
    {
        string source = Path.Join(AppContext.BaseDirectory, "Inputs", "Coleco", ColecoSdkModules.SmartBasicSource);
        Retrocore.Assembler.AssemblyResult result = ColecoSdkModules.AssembleSmartBasic(source);
        byte[] memory = new byte[0x10000];
        result.Sections[0].Bytes.Span.CopyTo(memory.AsSpan(ColecoSdkModules.SmartBasicOrigin));
        return (memory, result.Symbols);
    });

    /// <summary>
    ///  The statements are STATEMENT_TABLE's, in its order, with the steps SYNTAX_TABLE gives each.
    /// </summary>
    [TestMethod]
    public void StatementsAreTheProgramsTable()
    {
        byte[] memory = s_program.Value.Memory;
        Dictionary<long, string> names = s_program.Value.Symbols
            .GroupBy(symbol => symbol.Value)
            .ToDictionary(
                group => group.Key,
                group => group.Select(symbol => symbol.Key).FirstOrDefault(name => name.StartsWith("SYNTAX_", StringComparison.Ordinal))
                    ?? group.First().Key);

        List<(byte, string, string)> table = [];
        int at = Symbol("STATEMENT_TABLE");
        while (memory[at] != 0)
        {
            byte token = memory[at];
            int steps = memory[at + 1] | (memory[at + 2] << 8);
            int length = memory[at + 3];
            string name = Encoding.ASCII.GetString(memory, at + 4, length);
            List<string> routines = [];
            for (int step = 0; step < memory[steps]; step++)
            {
                int routine = memory[steps + 1 + (2 * step)] | (memory[steps + 2 + (2 * step)] << 8);
                routines.Add(names[routine]);
            }

            table.Add((token, name, string.Join(",", routines)));
            at += 4 + length;
        }

        at.Should().Be(Symbol("OPERATOR_TABLE"));
        SmartBasicSyntax.Statements.Select(entry => (entry.Token, entry.Name, string.Join(",", entry.Steps.Select(Routine))))
            .Should().Equal(table);
    }

    /// <summary>
    ///  The operators are OPERATOR_TABLE's, in its order.
    /// </summary>
    [TestMethod]
    public void OperatorsAreTheProgramsTable()
    {
        byte[] memory = s_program.Value.Memory;
        List<(byte, string)> table = [];
        int at = Symbol("OPERATOR_TABLE") + 1;
        while (memory[at] != 0)
        {
            table.Add((memory[at], Encoding.ASCII.GetString(memory, at + 2, memory[at + 1])));
            at += 2 + memory[at + 1];
        }

        SmartBasicSyntax.Operators.Select(entry => (entry.Token, entry.Name)).Should().Equal(table);
    }

    /// <summary>
    ///  The built-in functions are FUNCTION_TABLE's first 29, which NEW keeps, with their kinds as flags.
    /// </summary>
    [TestMethod]
    public void BuiltinsAreTheProgramsFunctions()
    {
        byte[] memory = s_program.Value.Memory;
        List<SmartBasicSymbol> table = [];
        int at = Symbol("FUNCTION_TABLE");
        for (int entry = 0; entry < SmartBasicDialect.BuiltinCount; entry++)
        {
            int length = memory[at];
            table.Add(new(memory[at + 1 + length], Encoding.ASCII.GetString(memory, at + 1, length)));
            at += 4 + length;
        }

        SmartBasicDialect.Builtins.Should().Equal(table);
    }

    /// <summary>
    ///  The keywords of the Microsoft form start with the statements' names, in STATEMENT_TABLE's order, without the
    ///  implied LET and ?, and end with the built-in functions, a string's with its $.
    /// </summary>
    [TestMethod]
    public void KeywordsNameTheStatementsAndFunctions()
    {
        string[] statements = [.. SmartBasicSyntax.Statements.Select(entry => entry.Name).Where(name => name is not ("" or "?"))];
        SmartBasicDialect.Instance.Keywords.Take(statements.Length).Should().Equal(statements);
        SmartBasicDialect.Instance.Keywords.TakeLast(SmartBasicDialect.BuiltinCount).Should().Equal(
            SmartBasicDialect.Builtins.Select(symbol => (symbol.Flags & SmartBasicSymbol.String) != 0 ? symbol.Name + "$" : symbol.Name));
    }

    /// <summary>
    ///  The pointers' addresses are the program's, and the line index starts at HIMEM.
    /// </summary>
    [TestMethod]
    public void PointersAreTheProgramsVariables()
    {
        Symbol("LINE_INDEX").Should().Be(SmartBasicDialect.LineIndex);
        Symbol("LINE_COUNT").Should().Be(SmartBasicDialect.LineCount);
        Symbol("LINE_INDEX_SIZE").Should().Be(SmartBasicDialect.LineIndexSize);
        Symbol("SYMBOL_TABLE").Should().Be(SmartBasicDialect.SymbolTable);
        Symbol("ARRAYS_START").Should().Be(SmartBasicDialect.ArraysStart);
        Symbol("ARRAYS_END").Should().Be(SmartBasicDialect.ArraysEnd);
        Symbol("SYMBOL_COUNT").Should().Be(SmartBasicDialect.SymbolCount);
        Symbol("VARIABLES_BOTTOM").Should().Be(SmartBasicDialect.VariablesBottom);
        Symbol("STRINGS_TOP").Should().Be(SmartBasicDialect.StringsTop);
        Symbol("STRINGS_START").Should().Be(SmartBasicDialect.StringsStart);
        Symbol("DATA_POINTER").Should().Be(SmartBasicDialect.DataPointer);
        Symbol("CONTINUE_POINTER").Should().Be(SmartBasicDialect.ContinuePointer);
        Symbol("CONTINUE_LINE").Should().Be(SmartBasicDialect.ContinueLine);
        byte[] memory = s_program.Value.Memory;
        (memory[SmartBasicDialect.LineIndex] | (memory[SmartBasicDialect.LineIndex + 1] << 8))
            .Should().Be(SmartBasicDialect.ProgramTop);
    }

    /// <summary>
    ///  Typed in order from SmartBASIC's start-up symbols, each line gives the tokens SmartBASIC stored, lists as LIST
    ///  printed it, reads back from its source form, and adds the variables SmartBASIC added.
    /// </summary>
    [TestMethod]
    public void TypedLinesAreWhatTheAdamStored()
    {
        SmartBasicDialect dialect = SmartBasicDialect.WithSymbols([.. SmartBasicDialect.Builtins, new(0x02, "jf"), new(0x02, "jl")]);
        foreach ((string line, string tokens, string listed) in s_typed)
        {
            string text = dialect.SplitLineNumber(line, out int number);
            byte[] stored = dialect.Tokenize(text);
            Convert.ToHexString(stored).Should().Be(tokens, line);
            SmartBasicListing.List(stored, dialect.Symbols).Should().Be(listed, $"LIST {number}");
            string source = dialect.Detokenize(stored);
            Convert.ToHexString(dialect.Tokenize(source)).Should().Be(tokens, $"'{source}' reads back");
        }

        string.Join(",", dialect.Symbols.Skip(31).Select(symbol => $"{symbol.Flags:X2}{symbol.Name}")).Should().Be(TypedSymbols);
    }

    /// <summary>
    ///  Lines SmartBASIC refuses are refused with its message, at the character its caret marks.
    /// </summary>
    /// <param name="line">The typed line.</param>
    /// <param name="message">SmartBASIC's message.</param>
    /// <param name="column">Where the caret is in the line.</param>
    [TestMethod]
    [DataRow("403 PRINTA:FORI=1TO10:NEXTI", "Illegal Command", 10)]
    [DataRow("421 X=1E39", "Number Too Big", 10)]
    [DataRow("424 FN=1", "Variable Expected", 6)]
    [DataRow("436 A=()", "Numeric Equation Expected", 8)]
    [DataRow("437 PRINT 1+\"X\"+2", "Type Mismatch", 15)]
    [DataRow("438 A$=\"X\"+1*2", "Type Mismatch", 12)]
    [DataRow("442 M=M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M+M", "Statement Too Complex", 88)]
    [DataRow("445 HTAB ()", "Numeric Equation Expected", 11)]
    [DataRow("446 ON () GOTO 1", "Numeric Equation Expected", 10)]
    public void RefusedLinesAreRefused(string line, string message, int column)
    {
        SmartBasicDialect dialect = SmartBasicDialect.Fresh();
        string text = dialect.SplitLineNumber(line, out _);
        BasicSyntaxException exception = Assert.ThrowsExactly<BasicSyntaxException>(() => dialect.Tokenize(text));
        exception.Message.Should().Be(message);
        (line.Length - text.Length + exception.Column).Should().Be(column);
    }

    /// <summary>
    ///  The language server reads a <c>retrocore-smartbasic</c> document as SmartBASIC.
    /// </summary>
    [TestMethod]
    public void LanguageIdNamesSmartBasic()
    {
        LanguageHost.SmartBasicId.Should().Be("retrocore-smartbasic");
        LanguageHost.IsBasic(LanguageHost.SmartBasicId).Should().BeTrue();
        BasicDocuments.DialectOf(LanguageHost.SmartBasicId).Should().BeSameAs(SmartBasicDialect.Instance);
    }

    /// <summary>
    ///  The FOR frame's mark and the stack's top are the program's: FOR_FRAME, and the SP that RESET_STACK sets.
    /// </summary>
    [TestMethod]
    public void StackAddressesAreTheProgramsAddresses()
    {
        Symbol("FOR_FRAME").Should().Be(SmartBasicDialect.ForFrame);
        byte[] memory = s_program.Value.Memory;
        int reset = Symbol("RESET_STACK");
        memory[reset + 1].Should().Be(0x31, "RESET_STACK's POP HL is followed by LD SP,nn");
        (memory[reset + 2] | (memory[reset + 3] << 8)).Should().Be(SmartBasicDialect.StackTop);
    }

    /// <summary>
    ///  Strings written from the debugger fill string space, and a write that finds none collects the garbage first,
    ///  as CHECK_MEMORY does: the replaced strings go, the live one moves down with its word. An integer takes
    ///  -32767 to 32767, as FAC_TO_INTEGER does.
    /// </summary>
    [TestMethod]
    public void WritesCollectGarbageAndKeepIntegersInRange()
    {
        // The 29 built-in functions, each named by the counted "x" at ARRAYS_START, then S$ and N%.
        byte[] memory = new byte[0x10000];
        const int table = 0x1000;
        int count = SmartBasicDialect.BuiltinCount + 2;
        int names = table + (count * SmartBasicDialect.SymbolSize);
        for (int number = 0; number < SmartBasicDialect.BuiltinCount; number++)
        {
            memory[table + (number * SmartBasicDialect.SymbolSize)] = 0x88;
        }

        int text = table + (SmartBasicDialect.BuiltinCount * SmartBasicDialect.SymbolSize);
        memory[text] = 0x21;
        memory[text + 3] = (byte)'s';
        int integer = text + SmartBasicDialect.SymbolSize;
        memory[integer] = 0x11;
        memory[integer + 3] = (byte)'n';
        memory[names] = 1;
        memory[names + 1] = (byte)'x';
        Word(memory, SmartBasicDialect.SymbolTable, table);
        Word(memory, SmartBasicDialect.SymbolCount, count);
        Word(memory, SmartBasicDialect.ArraysStart, names);
        Word(memory, SmartBasicDialect.ArraysEnd, names + 2);
        Word(memory, SmartBasicDialect.StringsStart, names + 2);
        Word(memory, SmartBasicDialect.StringsTop, names + 2);
        Word(memory, SmartBasicDialect.VariablesBottom, names + 2 + 40);

        BasicVariables variables = new(SmartBasicDialect.Instance, DelegateBasicMemory.Of(memory));
        BasicVariable s = variables.Find("S$") ?? throw new AssertFailedException("S$");
        for (int round = 0; round < 10; round++)
        {
            variables.Write(s.Kind, s.ValueAddress, BasicValue.Of(Encoding.ASCII.GetBytes($"TEXT{round}")));
        }

        variables.Read(s.Kind, s.ValueAddress).Text.Should().Equal(Encoding.ASCII.GetBytes("TEXT9"));
        (memory[SmartBasicDialect.StringsTop] | (memory[SmartBasicDialect.StringsTop + 1] << 8))
            .Should().BeLessThan(names + 2 + 40);

        FluentActions.Invoking(() => variables.Write(s.Kind, s.ValueAddress, BasicValue.Of(new byte[40])))
            .Should().Throw<InvalidOperationException>();

        BasicVariable n = variables.Find("N%") ?? throw new AssertFailedException("N%");
        variables.Write(n.Kind, n.ValueAddress, new(-32767.9));
        variables.Read(n.Kind, n.ValueAddress).Number.Should().Be(-32767);
        FluentActions.Invoking(() => variables.Write(n.Kind, n.ValueAddress, new(-32768)))
            .Should().Throw<OverflowException>();
    }

    /// <summary>
    ///  A value made into a number reads back as itself, and the bytes SmartBASIC reads a number's text into make the
    ///  same bytes again; a value SmartBASIC reads exactly, such as 1.5, has the bytes it reads.
    /// </summary>
    /// <param name="text">The number's text.</param>
    /// <param name="value">Its value.</param>
    [TestMethod]
    [DataRow("1.5", 1.5)]
    [DataRow("-2", -2.0)]
    [DataRow(".25", 0.25)]
    [DataRow("1000", 1000.0)]
    [DataRow("-32767.5", -32767.5)]
    [DataRow("1E-30", 1E-30)]
    [DataRow("1.7014118E38", 1.7014118E38)]
    public void NumbersAreMadeAsSmartBasicReadsThem(string text, double value)
    {
        byte[] number = SmartBasicNumbers.FromDouble(value);
        SmartBasicNumbers.ToDouble(number).Should().BeApproximately(value, Math.Abs(value) * 1E-9);
        byte[] parsed = new byte[SmartBasicNumbers.Size];
        int index = text.StartsWith('-') ? 1 : 0;
        SmartBasicNumbers.Parse(Encoding.ASCII.GetBytes(text), ref index, parsed).Should().BeTrue();
        if (text.StartsWith('-')) { parsed[3] |= 0x80; }
        SmartBasicNumbers.FromDouble(SmartBasicNumbers.ToDouble(parsed)).Should().Equal(parsed);
        // SmartBASIC reads whole numbers and halves exactly; .25 it reads a unit low (FF FF FF 7F 7E).
        if (Math.Abs(value) is 1.5 or 2 or 1000 or 32767.5) { number.Should().Equal(parsed); }
        SmartBasicNumbers.FromDouble(0).Should().Equal(0, 0, 0, 0, 0);
    }

    /// <summary>
    ///  A statement calls machine code with CALL, <c>&amp;</c> or USR, after THEN too, and not where the words are text.
    /// </summary>
    /// <param name="text">The statement.</param>
    /// <param name="calls">Whether it calls machine code.</param>
    [TestMethod]
    [DataRow("CALL 768", true)]
    [DataRow("CALL -151", true)]
    [DataRow("& HELLO", true)]
    [DataRow("IF A THEN CALL 768", true)]
    [DataRow("X=USR(1)+2", true)]
    [DataRow("PRINT 1.5;\"USR\";USR(A$)", true)]
    [DataRow("PRINT \"CALL\";USR(0)", true)]
    [DataRow("REM CALL USR", false)]
    [DataRow("PRINT \"USR(1)\";A$", false)]
    [DataRow("IF A THEN PRINT 300", false)]
    [DataRow("X=1.5E3+LEN(A$)", false)]
    public void MachineCallsAreFound(string text, bool calls)
    {
        SmartBasicDialect.Builtins[SmartBasicDialect.UsrSymbol].Name.Should().Be("USR");
        byte[] memory = new byte[0x100];
        SmartBasicDialect.Fresh().Tokenize(text).CopyTo(memory, 0x10);
        SmartBasicDialect.CallsMachine(DelegateBasicMemory.Of(memory), 0x10).Should().Be(calls, text);
    }

    /// <summary>
    ///  Empty parentheses are a string, as TOKENIZE_PARENTHESES leaves them, and a number too big to scale stops the
    ///  line with SmartBASIC's Overflow error, as the Adam showed.
    /// </summary>
    [TestMethod]
    public void EdgesAreTheAdams()
    {
        SmartBasicDialect dialect = SmartBasicDialect.Fresh();
        dialect.Tokenize("A$=()").Should().NotBeEmpty();
        Assert.ThrowsExactly<BasicSyntaxException>(() => dialect.Tokenize("X=3E38")).Message.Should().Be("?Overflow Error");
        dialect.Tokenize("X=1.7014118E38").Should().NotBeEmpty();
        dialect.Tokenize("PRINT ()").Should().NotBeEmpty();
        dialect.Tokenize("X=A(())").Should().NotBeEmpty();
        dialect.Tokenize("L=" + string.Join("+", Enumerable.Repeat("L", 41))).Should().NotBeEmpty();
    }

    /// <summary>
    ///  The Microsoft form separates the statements with colons, at the colon typed before each.
    /// </summary>
    [TestMethod]
    public void CrunchSeparatesStatements()
    {
        CrunchOutput output = SmartBasicDialect.Fresh().Crunch(BasicText.Parse("X=1 : E=2"));
        byte[] bytes = output.ToArray();
        int colon = Array.IndexOf(bytes, (byte)':');
        Convert.ToHexString(bytes).Should().Be("58CD313A45CD32", "X, =, 1, the colon, E, =, 2");
        output.Positions[colon].Should().Be(4);
    }

    /// <summary>
    ///  A source file with the dialect's pragma tokenizes its lines in order, as typing them would.
    /// </summary>
    [TestMethod]
    public void SourceTextTokenizesInOrder()
    {
        BasicParseResult result = BasicProgram.Parse("REM retrocore smartbasic\n10 total=1\n20 PRINT total;tally\n");
        result.Diagnostics.Should().BeEmpty();
        BasicProgram program = result.Program ?? throw new InvalidOperationException("No program.");
        program.Lines.Select(line => line.Number).Should().Equal(10, 20);
        SmartBasicDialect dialect = (SmartBasicDialect)program.Dialect;
        dialect.Symbols.Skip(SmartBasicDialect.BuiltinCount).Should().Equal(new SmartBasicSymbol(0x02, "to"), new SmartBasicSymbol(0x02, "ta"));
        program.ToText().Should().Be("10 total = 1\n20 PRINT total; tally\n");
    }

    /// <summary>
    ///  SAVE's file is each line as LIST_PROGRAM prints it, with no spaces before the statements' words and ? for
    ///  PRINT; LOAD types it back after a NEW, so a REM's text gains LIST's space.
    /// </summary>
    [TestMethod]
    public void SavedFileIsTheCompactListing()
    {
        BasicProgram program = BasicProgram.Parse("REM retrocore smartbasic\n10 REM HI\n20 PRINT \"A\";B:IF B>=1 THEN PRINT 2\n").Program
            ?? throw new InvalidOperationException("No program.");

        byte[] file = program.ToImage();
        Encoding.ASCII.GetString(file).Should().Be("10REM  HI\r20? \"A\"; b:IF b>=1 THEN ? 2\r");
        BasicProgram loaded = BasicProgram.FromImage(SmartBasicDialect.Instance, file);
        loaded.Lines.Select(line => line.Number).Should().Equal(10, 20);
        loaded.Dialect.FormatLine(loaded.Lines[0]).Should().Be("10 REM  HI");
        Convert.ToHexString(loaded.Lines[1].Tokens.Span).Should().Be(Convert.ToHexString(program.Lines[1].Tokens.Span));
    }

    /// <summary>
    ///  Characters up to $20 before a line's number are skipped, as SKIP_SPACES skips them: a line feed after each
    ///  carriage return and zeros after the last line make no lines, and a tab after the number is a space.
    /// </summary>
    [TestMethod]
    public void LoadSkipsControlCharactersBeforeALine()
    {
        byte[] file = [.. Encoding.ASCII.GetBytes("10? 1\r\n20\t:? 2\r\n"), 0, 0, 0];
        BasicProgram loaded = BasicProgram.FromImage(SmartBasicDialect.Instance, file);
        loaded.Lines.Select(line => line.Number).Should().Equal(10, 20);
        loaded.Dialect.FormatLine(loaded.Lines[1]).Should().Be("20 PRINT 2");
    }

    /// <summary>
    ///  A program in memory reads from the line index and the symbol table.
    /// </summary>
    [TestMethod]
    public void ProgramReadsFromMemory()
    {
        byte[] memory = new byte[0x10000];
        SmartBasicDialect dialect = SmartBasicDialect.Fresh();
        byte[] first = dialect.Tokenize("A=1");
        byte[] second = dialect.Tokenize("PRINT A");

        // The symbols at LOMEM, the built-ins' names after them, and two lines below HIMEM.
        int table = 0x6B0F;
        int arrays = table + (dialect.Symbols.Count * SmartBasicDialect.SymbolSize);
        int name = 0;
        for (int number = 0; number < dialect.Symbols.Count; number++)
        {
            SmartBasicSymbol symbol = dialect.Symbols[number];
            int entry = table + (number * SmartBasicDialect.SymbolSize);
            memory[entry] = symbol.Flags;
            if (symbol.HasShortName)
            {
                Encoding.ASCII.GetBytes(symbol.Name).CopyTo(memory, entry + 3);
                continue;
            }

            memory[entry + 3] = (byte)name;
            memory[arrays + name] = (byte)symbol.Name.Length;
            Encoding.ASCII.GetBytes(symbol.Name).CopyTo(memory, arrays + name + 1);
            name += 1 + symbol.Name.Length;
        }

        int index = SmartBasicDialect.ProgramTop - (2 * SmartBasicDialect.IndexEntrySize) - first.Length - second.Length - 2;
        int text = index + (2 * SmartBasicDialect.IndexEntrySize);
        foreach ((int number, byte[] tokens, int entry) in new[] { (10, first, 0), (20, second, 1) })
        {
            Word(memory, index + (entry * SmartBasicDialect.IndexEntrySize), number);
            Word(memory, index + (entry * SmartBasicDialect.IndexEntrySize) + 2, text);
            tokens.CopyTo(memory, text);
            text += tokens.Length + 1;
        }

        Word(memory, SmartBasicDialect.LineIndex, index);
        Word(memory, SmartBasicDialect.LineCount, 2);
        Word(memory, SmartBasicDialect.LineIndexSize, 2 * SmartBasicDialect.IndexEntrySize);
        Word(memory, SmartBasicDialect.SymbolTable, table);
        Word(memory, SmartBasicDialect.SymbolCount, dialect.Symbols.Count);
        Word(memory, SmartBasicDialect.ArraysStart, arrays);

        BasicProgram program = BasicProgram.Read(SmartBasicDialect.Instance, DelegateBasicMemory.Of(memory));
        program.ToText().Should().Be("10 a = 1\n20 PRINT a\n");
        ((SmartBasicDialect)program.Dialect).Symbols.Should().Equal(dialect.Symbols);
        SmartBasicDialect.Instance.ProgramBounds(DelegateBasicMemory.Of(memory)).Should().Be((index, SmartBasicDialect.ProgramTop));

        Word(memory, SmartBasicDialect.LineIndexSize, 4);
        FluentActions.Invoking(() => BasicProgram.Read(SmartBasicDialect.Instance, DelegateBasicMemory.Of(memory)))
            .Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A number with a fraction that LIST's nine digits would change is written in the digits it takes.
    /// </summary>
    [TestMethod]
    public void SourceKeepsEveryDigitANumberNeeds()
    {
        SmartBasicDialect dialect = SmartBasicDialect.Fresh();
        byte[] tokens = dialect.Tokenize("A=1.234567891");
        SmartBasicListing.List(tokens, dialect.Symbols).Should().Be(" a = 1.23456789");
        string source = dialect.Detokenize(tokens);
        source.Should().Be("a = 1.234567891");
        dialect.Tokenize(source).Should().Equal(tokens);
    }

    // A step's SYNTAX_ routine.
    private static string Routine(SmartBasicStep step) => step switch
    {
        SmartBasicStep.StepNumber => "SYNTAX_STEP",
        SmartBasicStep.GoTo => "SYNTAX_GOTO",
        _ => "SYNTAX_" + string.Concat(step.ToString().Select((c, i) => i > 0 && char.IsUpper(c) ? "_" + c : char.ToUpperInvariant(c).ToString()))
    };

    private static int Symbol(string name) => (int)s_program.Value.Symbols[name];

    private static void Word(byte[] memory, int address, int value)
    {
        memory[address] = (byte)value;
        memory[address + 1] = (byte)(value >> 8);
    }
}
