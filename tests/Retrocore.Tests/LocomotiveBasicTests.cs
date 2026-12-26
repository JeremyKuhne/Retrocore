// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;
using Retrocore.Basic;
using Retrocore.Machines.Cpc;

namespace Retrocore.Tests;

/// <summary>
///  Tests Locomotive BASIC's numbers and lines, against what the 464's and the 6128's own ROMs make of them.
/// </summary>
[TestClass]
public partial class LocomotiveBasicTests
{
    // What the expressions below can use.
    private static readonly string[] s_program =
    [
        "10 a=1.25:alpha=-2.5:b$=\"HELLO\":n%=7:k.9=3:x=100:l$=STRING$(200,\"x\")",
        "20 DIM c(2,3):c(1,2)=5:c(2,3)=6.5:DIM d$(3):d$(2)=\"two\"+\"!\":DIM e%(4):e%(4)=-9",
        "30 DEF FNs(x)=x*x+a:DEF FNt$(a$,b)=MID$(a$,b)",
        "40 DEF FNu=a:DEF FNi%(x%)=x%/2:DEF FNr(x)=FNs(x)+x:DEF FNb(x)=a$:DEF FNc(x)=x x",
        "50 DEFINT i-j:i=3.7:j!=1.5",
        "RUN"
    ];

    // Expressions whose values and errors have to be the ROM's.
    private static readonly string[] s_expressions =
    [
        "1+2*3", "7/2", "4/2", "1/3", ".1+.2", ".1+.2=.3", "2+2=4", "-2+3", "-3*2", "10-20", "32767+1", "-32768-1", "200*200", "-32768",
        "1e38*10", "1/0", "0/5", "1.5*2", "(1+2)*3", "((4))", "-2^2", "2^-1", "2^10", "2^.5", "0^0", "0^2", "0^-1", "(-2)^2", "(-2)^3", "(-2)^.5",
        "7\\2", "-7\\2", "7.5\\2", "7 MOD 3", "-7 MOD 3", "7 MOD -3", "7\\0", "7 MOD 0", "-32768\\-1", "-32768 MOD -1", "40000\\2", "2^3\\4 MOD 5",
        "5 AND 3", "5 OR 3", "5 XOR 3", "NOT 5", "NOT 0", "NOT 1=2", "1 OR 2 AND 4", "1.5 OR 0", "-1.5 OR 0", "2.5 OR 0", "40000 OR 1", "NOT 1+1",
        "1=1", "1=2", "1<2", "2<=2", "1>=2", "1<>2", "3>2>1", "\"A\"<\"B\"", "\"AB\"=\"A\"", "\"AB\">\"A\"", "\"\"<\"A\"", "\"a\"<>\"a\"", "2=2.0", "1.5>1",
        "\"b\">=\"a\"", "\"a\"<=\"a\"", "1=\"a\"", "\"a\"=1", "\"a\"+1", "1+\"a\"", "\"a\"-\"b\"", "\"a\"*2", "-\"a\"", "NOT \"a\"", "\"a\"+\"b\"=\"ab\"",
        "+5", "--5", "2*-3", "-a", "-n%", "+\"a\"", "2+", "(2", ")", "2)", "1 2", "", "\"abc", "&FF", "&FFFF", "&8000", "-&8000", "&X101", "1e2", "65535",
        "a", "A", "alpha", "ALPHA!", "b$", "b$+\"X\"", "n%", "n", "k.9", "i", "i%", "j", "j!", "i!", "nothing", "nothing$", "nothing%", "l$+l$",
        "c(1,2)", "c(2,3)", "c(0,0)", "c(3,1)", "c(1,4)", "c(1)", "c(1,2,3)", "c(-1,1)", "c[1,2)", "c(1.4,2.4)", "d$(2)", "d$(1)", "d$(2)+\"x\"", "e%(4)", "e%(5)",
        "new(3)", "new(11)", "new$(1)", "c(\"a\")", "c(1", "c(40000)",
        "FNs(3)", "FNt$(\"abc\",2)", "FNu", "FNi%(7)", "FNi%(7.6)", "FNr(2)", "FNr(FNr(1))", "FNs(\"a\")", "FNs(1,2)", "FNs", "FNu(1)", "FNt$(b$)", "FNnone(1)", "FNb(1)",
        "FNc(1)", "FNs(1)+x", "FNs(1",
        "ABS(-3)", "ABS(-3.5)", "ABS(-32768)", "SGN(-3)", "SGN(0)", "SGN(2.5)", "INT(2.5)", "INT(-2.5)", "INT(-.1)", "INT(70000.5)", "INT(-3)", "FIX(-2.5)",
        "FIX(2.5)", "FIX(1e20)", "INT(1e20)", "CINT(2.5)", "CINT(-2.5)", "CINT(1.4)", "CINT(32767.4)", "CINT(32767.5)", "CREAL(3)", "UNT(65535)", "UNT(32768)", "UNT(-1)",
        "UNT(65536)", "UNT(-32769)", "UNT(1.5)", "ABS(\"a\")", "ABS 3", "ABS()", "INT(-32768.5)", "INT(32768)",
        "ROUND(2.5)", "ROUND(-2.5)", "ROUND(1.2345,2)", "ROUND(-1.235,2)", "ROUND(1234,-2)", "ROUND(1250,-2)", "ROUND(1234.5,-2)", "ROUND(1,40)", "ROUND(1,39)",
        "ROUND(1.5,-39)", "ROUND(1e9,5)", "ROUND(12345678.9,1)", "ROUND(1234567890.1,1)", "ROUND(32767,-1)", "ROUND(.5)", "ROUND(1/3,4)", "ROUND(123.456)", "ROUND(1e20)",
        "MIN(1,2)", "MAX(1,2,3.5)", "MIN(3,1.5,2)", "MAX(1)", "MAX(\"a\")", "MIN(1,\"a\")", "MAX(1,1.0)", "MAX(2.5,3)", "MIN(-1,-2,-3)", "MIN(2,1,2.5)",
        "PI", "SQR(9)", "SQR(2)", "SQR(-1)", "SIN(1)", "COS(1)", "TAN(1)", "ATN(1)", "EXP(1)", "EXP(100)", "LOG(10)", "LOG(0)", "LOG10(1000)", "LOG(-1)", "SIN(0)", "COS(PI)",
        "SIN(1e10)", "SIN(210000)", "TAN(-210000)", "EXP(-100)",
        "LEN(\"abc\")", "LEN(\"\")", "LEN(1)", "ASC(\"abc\")", "ASC(\"\")", "CHR$(65)", "CHR$(256)", "CHR$(-1)", "CHR$(65.5)", "SPACE$(3)", "SPACE$(0)", "SPACE$(256)",
        "STRING$(3,65)", "STRING$(3,\"ab\")", "STRING$(0,65)", "STRING$(3,\"\")", "STRING$(256,65)", "STR$(5)", "STR$(-5)", "STR$(1.5)", "STR$(1e10)", "STR$(.001)",
        "LOWER$(\"Az[1\")", "UPPER$(\"Az{{1\")", "UPPER$(1)", "HEX$(255)", "HEX$(255,4)", "HEX$(255,1)", "HEX$(-1)", "HEX$(65535)", "HEX$(1,17)", "HEX$(1,16)", "BIN$(5)",
        "BIN$(5,8)", "BIN$(-1)", "HEX$(0)", "HEX$(1,0)", "HEX$(65536)",
        "LEFT$(b$,2)", "LEFT$(b$,9)", "LEFT$(b$,0)", "RIGHT$(b$,2)", "RIGHT$(b$,9)", "RIGHT$(b$,0)", "MID$(b$,2)", "MID$(b$,2,3)", "MID$(b$,0)", "MID$(b$,6)", "MID$(b$,9,1)",
        "MID$(b$,5,9)", "MID$(b$,2,0)", "LEFT$(b$,-1)", "LEFT$(1,1)", "LEFT$(b$)", "MID$(b$)", "LEFT$(b$,256)",
        "INSTR(b$,\"L\")", "INSTR(4,b$,\"L\")", "INSTR(5,b$,\"L\")", "INSTR(b$,\"\")", "INSTR(3,b$,\"\")", "INSTR(\"\",\"\")", "INSTR(0,b$,\"L\")", "INSTR(6,b$,\"\")", "INSTR(b$,\"HELLOX\")",
        "INSTR(256,b$,\"L\")", "INSTR(b$,1)", "INSTR(b$,\"LLO\")",
        "VAL(\"12\")", "VAL(\"1.5E3\")", "VAL(\"\")", "VAL(\"abc\")", "VAL(\"12abc\")", "VAL(\"-5\")", "VAL(\" 5\")", "VAL(\"- 5\")", "VAL(\"+5\")", "VAL(\"--5\")", "VAL(\"&FF\")",
        "VAL(\"-&FF\")", "VAL(\"&X11\")", "VAL(\"&\")", "VAL(\"&Z\")", "VAL(\"&12345\")", "VAL(\".\")", "VAL(\".5\")", "VAL(\"1e99\")", "VAL(\"40000\")", "VAL(\"-\")", "VAL(\"5-\")", "VAL(\"-32768\")",
        "VAL(\"1 2\")", "VAL(\"-&8000\")", "VAL(\"5.\")", "VAL(\"   \")",
        "PEEK(&170)", "PEEK(368.4)", "PEEK(-1)", "PEEK(65535)", "PEEK(65536)", "ERR", "ERL", "HIMEM", "@a", "@b$", "@c(1,2)", "@none", "@b$+1", "@1", "ABS", "THEN", "\"a\" AND 1",
        "1,2", "1 AND", "* 2", "NOT NOT 1", "-2.5^2", "2^3^2", "2-3-4", "2*3/4*5", "2=2=2", "5-3+2", "8\\3*2", "10 MOD 4*3", "1<2 AND 2<3",
        "VAL(\"-32768.\")", "VAL(\"-32769\")", "VAL(\"-3 2768\")", "VAL(\"+&FF\")", "VAL(\"+\")", "VAL(\"+abc\")", "VAL(\"/5\")"
    ];

    // Angles so large that the ROM's results are only near the right ones.
    private static readonly string[] s_angles =
    [
        "SIN(1000)", "SIN(30000)", "SIN(100000)", "SIN(102900)", "SIN(110000)", "SIN(205800)", "COS(110000)", "TAN(102900)"
    ];

    private static readonly string[] s_lines =
    [
        "PRINT \"HELLO\":GOTO 10",
        "print a$;b,c!:?d%",
        "goto 10:go sub 20:GOSUB 30:Go   To 40:go to50",
        "FOR i=1 TO 10 STEP 2:NEXT i",
        "for i%=1to 10step 2:next",
        "IF a=1 THEN PRINT \"yes\":GOTO 100 ELSE 200",
        "if a=1then 10else 20",
        "IF a<=1 AND b>=2 OR c<>3 XOR d=<4 AND e=>5 THEN STOP",
        "a=b< =c:a=b> =c:a=b< >c:a=b= <c:a=b= >c:a=b>c:a=b<c",
        "LET total=score+fort:let printa=3:x.y=1:order=2:tone=5",
        "a=0:b=9:c=10:d=255:e=256:f=32767:g=32768:h=65535:i=65536",
        "a=.5:b=1.5:c=100000:d=0.1:e=1.0:f=3.:g=00012:h=0",
        "a=1 2 3:b=1 . 5:c=1.5 e - 3:d=1e:e=1 e x:f=2e+:g=1.e3",
        "a=&ff:b=&hFF:c=&Hff:d=&x101:e=&X11111111:f=&:g=&h:h=&x:i=& ff:j=& h ff:k=&xy:l=&x12:m=&ffg",
        "a=b1:a=b 1:a1=2:a 1=2:a$1=3",
        "GOTO 0:GOTO 1:GOTO 65535:GOTO 65536:GOTO 99999",
        "ON x GOTO 10,20,30:ON x GOSUB 10 , 20:RESTORE 10:RUN 10:LIST 10-20:DELETE 10-,5",
        "RENUM 10,20,30:AUTO 10,10:EDIT 10:RESUME 10:RESUME NEXT:IF ERL=100 THEN PRINT ERR",
        "ON ERROR GOTO 0:ON ERROR GO TO 100:onerrorgoto0:ON BREAK GOSUB 100:ON BREAK STOP:ON SQ(1) GOSUB 5:onsq(1)",
        "LIST 10,#8:LIST #8,10:PRINT #8,10",
        "DATA 1,two,\"three:four\",5:PRINT:DATA goto 10,'x",
        "DEFINT a-z:DEFSTR s:DEFREAL x-y:defint i:DEF FNa(x)=x*x:PRINT FNa(2):fn b=1:PRINT FN b",
        "REM GOTO 10 print 1.5 \"x",
        "PRINT 1'a comment : \"x",
        "'comment",
        "PRINT 'x':PRINT 1 'y",
        "PRINT \"unfinished:goto 10",
        "|CPM:|dir,\"*.bas\":|a:|b.c1,2:|:| x:|DISC.IN",
        "PRINT 2^3\\4 MOD 5/6*7-8+9:a=NOT b",
        "PRINT ABS(1);ASC(\"a\");ATN(1);BIN$(5);CHR$(65);CINT(1);COS(1);CREAL(1);DEC$(1,\"#\");EXP(1);FIX(1);FRE(0);HEX$(1)",
        "PRINT HIMEM;INKEY(1);INKEY$;INP(1);INSTR(a$,b$);INT(1);JOY(0);LEFT$(a$,1);LEN(a$);LOG(1);LOG10(1);LOWER$(a$);MAX(1,2);MID$(a$,1)",
        "PRINT MIN(1,2);PEEK(1);PI;POS(#0);REMAIN(0);RIGHT$(a$,1);RND;ROUND(1,2);SGN(1);SIN(1);SPACE$(1);SPC(1);SQ(1);SQR(1)",
        "PRINT STR$(1);STRING$(1,2);TAB(1);TAN(1);TEST(1,2);TESTR(1,2);TIME;UNT(1);UPPER$(a$);VAL(a$);VPOS(#0);XPOS;YPOS;ERR;EOF",
        "AFTER 50,1 GOSUB 10:BORDER 1:CALL &BB18:CAT:CHAIN \"a\":CHAIN MERGE \"a\":CLEAR:CLG:CLOSEIN:CLOSEOUT:CLS:CONT:DEG:DI:DIM a(1)",
        "DRAW 1,2:DRAWR 1,2:EI:END:ENT 1:ENV 1:ERASE a:ERROR 5:EVERY 50 GOSUB 1:INK 1,2:INPUT a:KEY 1,2:LINE INPUT a$:LOAD \"\":LOCATE 1,2",
        "MEMORY 1:MERGE \"\":MID$(a$,1,2)=\"x\":MODE 1:MOVE 1,2:MOVER 1,2:NEW:OPENIN \"\":OPENOUT \"\":ORIGIN 1,2:OUT 1,2:PAPER 1:PEN 1",
        "PLOT 1,2:PLOTR 1,2:POKE 1,2:RAD:RANDOMIZE:READ a:RELEASE 1:RETURN:SAVE \"\":SOUND 1,2:SPEED INK 1,2:STOP:SYMBOL AFTER 256",
        "TAG:TAGOFF:TROFF:TRON:WAIT 1,2:WEND:WHILE 1:WIDTH 80:WINDOW 1,2,3,4:WINDOW SWAP 1,2:WRITE 1:ZONE 13:PRINT USING \"#\";1",
        "CURSOR 1:GRAPHICS PEN 1:FRAME:FILL 1:MASK 1:a$=COPYCHR$(#0):a=DERR:CLEAR INPUT:ON BREAK CONT",
        "a[1]=2:DIM a[3]:a(1)=[2]:a=@b:PRINT @a$:a=b%*c!",
        "PRINT #1,\"x\";:PRINT USING \"&\";a$:PRINT 1;2,3;",
        "   PRINT   1   ",
        "PRINT 1:",
        ":::",
        "",
        "$%!#a{{}~_",
        "PRINT 1:ELSE:PRINT 2 ELSE",
        "IF a THEN GOTO 10 ELSE GOTO 20,x5:GOTO x,10",
        "a=1e40",
        "a=&12345",
        "GOTO .5",
        "PRINTfna:FNa:fn1",
        "THEN 10 THEN x 10",
        "GOTO 10:20",
        "GOTO 10 20 30",
        "ERL 10+20",
    ];

    // Lines whose numbers LIST shows with fewer digits, or whose text needs bytes: 1E5E5 is a number and a name.
    private static readonly string[] s_others =
    [
        "a=.:b=.x:c=. 5:d=1..2:e=1.2.3",
        "a=1e5:b=1E-5:c=1.5e+10:d=1e38:e=1e-38:f=123456789012345:g=1.23456789012345",
        "a=0.0000000000001234567890123:b=999999999999:c=1000000000000:d=4294967295:e=4294967296",
        "b=1TO2:c=1ELSE2:d=&FELSE",
        "a=1E5E5",
        "ON ERROR GOTO 01"
    ];

    /// <summary>
    ///  A line is stored as each version's ROM stores it when it is typed, and its text stores the same line again.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464)]
    [DataRow(CpcModel.Cpc6128)]
    public void LinesAreTheRoms(CpcModel model)
    {
        LocomotiveRomBasic rom = new(model);
        LocomotiveBasicDialect dialect = Dialect(model);
        List<string> wrong = [];
        foreach (string line in s_lines.Concat(s_others))
        {
            string expected = Hex(rom.Store(line.Replace("{{", "{", StringComparison.Ordinal)));
            string here;
            try
            {
                here = Hex(dialect.Tokenize(line));
            }
            catch (FormatException)
            {
                here = Hex(bytes: null);
            }

            if (here != expected)
            {
                wrong.Add($"{line}\n  here {here}\n  ROM  {expected}");
            }
            else if (here != Hex(bytes: null))
            {
                string text = dialect.Detokenize(dialect.Tokenize(line));
                if (text.Contains("{$", StringComparison.Ordinal) && !s_others.Contains(line))
                {
                    wrong.Add($"{line}\n  lists {text}");
                }

                Hex(dialect.Tokenize(text)).Should().Be(here, text);
            }
        }

        string.Join('\n', wrong).Should().BeEmpty();
    }

    /// <summary>
    ///  A line's text is what LIST shows, but for the spaces that LIST adds, the point that keeps a whole number a real,
    ///  and <c>?</c> for a PRINT without a space.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464)]
    [DataRow(CpcModel.Cpc6128)]
    public void ListingsAreTheRoms(CpcModel model)
    {
        LocomotiveRomBasic rom = new(model);
        LocomotiveBasicDialect dialect = Dialect(model);
        List<string> wrong = [];
        foreach (string line in s_lines)
        {
            if (rom.Store(line.Replace("{{", "{", StringComparison.Ordinal)) is not { } tokens) { continue; }
            string listed = Bare(rom.List(tokens));
            string text = Bare(dialect.Detokenize(tokens).Replace("{{", "{", StringComparison.Ordinal));
            if (text != listed) { wrong.Add($"{line}\n  here {text}\n  ROM  {listed}"); }
        }

        string.Join('\n', wrong).Should().BeEmpty();
    }

    /// <summary>
    ///  Reals are written as PRINT writes them.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464)]
    [DataRow(CpcModel.Cpc6128)]
    public void NumbersAreWrittenAsTheRoms(CpcModel model)
    {
        LocomotiveRomBasic rom = new(model);
        Random random = new(464);
        List<string> wrong = [];
        for (int count = 0; count < 1500 && wrong.Count < 20; count++)
        {
            LocomotiveNumber number = Number(random);
            string expected = rom.Print(number.ToBytes());
            if (number.ToString() != expected) { wrong.Add($"{Hex(number.ToBytes())}: here {number}, ROM {expected}"); }
        }

        string.Join('\n', wrong).Should().BeEmpty();
    }

    /// <summary>
    ///  Arithmetic on reals gives the ROM's, bit for bit, and its errors.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464)]
    [DataRow(CpcModel.Cpc6128)]
    public void ArithmeticIsTheRoms(CpcModel model)
    {
        LocomotiveRomBasic rom = new(model);
        Random random = new(6128);
        List<string> wrong = [];
        for (int count = 0; count < 1500 && wrong.Count < 20; count++)
        {
            LocomotiveNumber left = Number(random);
            LocomotiveNumber right = Number(random);

            // Numbers close to each other, whose difference loses its first bits.
            if (count % 5 == 0) { right = left with { Mantissa = left.Mantissa ^ (1U << random.Next(32)) }; }
            Compare(0xF4, "+", () => left + right);
            Compare(0xF5, "-", () => left - right);
            Compare(0xF6, "*", () => left * right);
            Compare(0xF7, "/", () => left / right);

            void Compare(byte operation, string name, Func<LocomotiveNumber> work)
            {
                (byte Type, byte[] Value)? expected = rom.Evaluate([0x1F, .. left.ToBytes(), operation, 0x1F, .. right.ToBytes()]);
                byte[]? here;
                try
                {
                    here = work().ToBytes();
                }
                catch (Exception exception) when (exception is OverflowException or DivideByZeroException)
                {
                    here = null;
                }

                // Any number with the exponent 0 is 0.
                bool same = expected?.Value is { } value
                    ? here is not null && ((value[4] == 0 && here[4] == 0) || value.AsSpan().SequenceEqual(here))
                    : here is null;

                if (same) { return; }
                string sum = $"{Hex(left.ToBytes())} {name} {Hex(right.ToBytes())}";
                wrong.Add($"{sum}: here {Hex(here)}, ROM {Hex(expected?.Value)}");
            }
        }

        string.Join('\n', wrong).Should().BeEmpty();
    }

    /// <summary>
    ///  Expressions have the values and the types the ROM gives them, and its errors, with the machine's variables, arrays
    ///  and functions.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464)]
    [DataRow(CpcModel.Cpc6128)]
    public void ExpressionsAreTheRoms(CpcModel model)
    {
        LocomotiveRomBasic rom = new(model, s_program);
        LocomotiveBasicDialect dialect = Dialect(model);
        BasicEvaluator evaluator = new(dialect, rom.Memory);
        List<string> wrong = [];
        foreach (string expression in s_expressions)
        {
            byte[] tokens;
            string here;
            try
            {
                tokens = dialect.Tokenize(expression);
                BasicResult result = evaluator.Evaluate(expression);
                here = $"{evaluator.Format(result)}{(result.Integer ? "%" : "")}";
            }
            catch (FormatException exception)
            {
                tokens = dialect.Tokenize(expression);
                here = $"error {exception.Message.Split(' ')[0]}";
            }

            string expected = rom.Evaluate(tokens) switch
            {
                null => $"error {rom.Error}",
                (2, byte[] value) => $"{(short)(value[0] | (value[1] << 8))}%",
                (3, byte[] value) => evaluator.Format(new(BasicValue.Of(value))),
                (_, byte[] value) => LocomotiveNumber.Read(value).ToString()
            };

            if (expected != here) { wrong.Add($"{expression}: here {here}, ROM {expected}"); }
        }

        string.Join('\n', wrong).Should().BeEmpty();
        foreach (string expression in s_angles)
        {
            (byte, byte[] Value) near = rom.Evaluate(dialect.Tokenize(expression)) ?? throw new AssertFailedException(expression);
            evaluator.Evaluate(expression).Value.Number
                .Should().BeApproximately(LocomotiveNumber.Read(near.Value).Value, 2e-5, expression);
        }
    }

    private static string Bare(string line) =>
        PointAfterNumber().Replace(line, "$1").Replace("?", "PRINT", StringComparison.Ordinal).Replace(" ", "", StringComparison.Ordinal);

    [GeneratedRegex(@"(\d)\.(?!\d)")]
    private static partial Regex PointAfterNumber();

    private static LocomotiveBasicDialect Dialect(CpcModel model) =>
        model == CpcModel.Cpc464 ? LocomotiveBasicDialect.Version10 : LocomotiveBasicDialect.Version11;

    // Mostly numbers a program has, and some of any size.
    private static LocomotiveNumber Number(Random random) => random.Next(4) switch
    {
        0 => new((uint)random.NextInt64(1L << 32), (byte)random.Next(1, 256)),
        1 => new((uint)random.NextInt64(1L << 32), (byte)random.Next(0x70, 0xA8)),
        2 => LocomotiveNumber.FromInteger(random.Next(-100000, 100000)),
        _ => LocomotiveNumber.FromInteger(random.Next(-100000, 100000)) / LocomotiveNumber.FromInteger(random.Next(1, 1000))
    };

    private static string Hex(byte[]? bytes) => bytes is null ? "error" : Convert.ToHexString(bytes);
}
