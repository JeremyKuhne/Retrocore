// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Debug.Language;
using Retrocore.Hosting;
using Retrocore.Machines.Altair;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

// Extended BASIC 4.0 and 4.1, and Disk BASIC 4.0 to 5.0.
public sealed partial class AltairBasicDebuggingTests
{
    private const string Extended40 = "exbas.bin";
    private const string Extended41 = "tapes/EXTBAS41.TAP";
    private const string Disk40 = "Disk BASIC 4.0.dsk";
    private const string Disk41 = "Disk BASIC 4.1.dsk";
    private const string Disk50 = "Disk BASIC 5.0.dsk";
    private const string Disk300C = "Disk BASIC 300-5-C.dsk";
    private const string Disk300F = "Disk BASIC 300-5-F.dsk";
    private const string DiskFolder = "deramp/downloads/altair/software/8_inch_floppy/BASIC";

    /// <summary>
    ///  Lines each Extended and Disk BASIC is typed are stored byte for byte as the dialect stores them, and listed as
    ///  it lists them.
    /// </summary>
    /// <param name="image">The BASIC.</param>
    [TestMethod]
    [DataRow(Extended40)]
    [DataRow(Extended41)]
    [DataRow(Disk40)]
    [DataRow(Disk41)]
    [DataRow(Disk50)]
    [DataRow(Disk300C)]
    [DataRow(Disk300F)]
    public void ExtendedLinesAreStoredAsTheDialectStoresThem(string image)
    {
        (AltairBasicSession session, AltairExtendedDialect dialect) = BootExtended(image);
        session.Machine.Terminal.UpperCase = false;
        string[] lines =
        [
            "10 SCORE=1:TOTAL=2:GO SUB 10:GO TO20:GO  TO 5",
            "20 A12BC=5:AB!=1:A%=300:C#=1.5D2:X=1E5:A.B=1",
            "30 DATA FOR,1,2:PRINT 1:DATA\"A:B\",C",
            "40 PRINT 1.23456;1.2345678;123456789;1E10;.1;1%;1!;5#",
            "50 IF A THEN10ELSE20:ELSE 5",
            "60 PRINT &HFFFF;&777;&O17",
            "70 PRINT 32767;32768;255;256;9;10;65535;65536",
            "80 ON ERROR GOTO 100:RESUME 10:RESUME NEXT:IF ERL=10 THEN 5",
            "90 A=B1:B10=2:PRINT A1;FNA(1);FN B(1);USR0(1);USR(2);TAB(5);SPC(3)",
            "100 DELETE 10-20:LIST 10-20:RENUM 10,20,30:AUTO 10,5:EDIT 10:RUN 10:RESTORE 10",
            "110 REM FOR 'X",
            "120 A=1'FOR X",
            "130 A=PEEK(1)ANDB:B=A MOD2:C=A\\2:IF AXORB THENEND",
            "140 GOTO 1 0:GOTO 65529:ONAGOSUB1,2,3",
            "150 A$=\"FOR:X\":B$=\"OPEN",
            "160 ?A;:?#1,B:PRINT USING \"##\";A",
            "170 FORI=1TO10STEP.5:NEXTI,J",
            "180 LINEINPUTA$:LINE INPUT A$:DEFFNA(X)=X:DEFINTA-Z",
            "190 CLOAD\"A\":CSAVE\"A\":CONSOLE 1,2:STRING$(3,65)=1",
            "200 OPEN\"I\",1,\"A\",0:FIELD 1,2ASA$:MOUNT 0:PRINT DSKF(0);DSKI$(1);LOF(1):DSKO$ A$,1",
            "210 print a:goto 10:rem Small",
            "215 RETURN 100:RUN \"P\",1:RUN 10:A=&hff",
            "220 A=1.234567890123:B#=.1D-3:C=5309.91657762:D=2.5E-3",
            "65529 STOP"
        ];

        foreach (string line in lines) { session.Type(line, 1); }
        BasicProgram typed = BasicProgram.Read(dialect, Memory(session));
        typed.Lines.Select(line => line.Number).Should().HaveCount(lines.Length, session.Output);
        BasicProgram.Word(Memory(session), dialect.Pointers.ProgramStart).Should().Be(dialect.DefaultLoadAddress);
        for (int index = 0; index < lines.Length; index++)
        {
            int number = lines[index].IndexOf(' ', StringComparison.Ordinal);
            byte[] stored = dialect.Tokenize(dialect.AfterLineNumber(lines[index], number));
            Convert.ToHexString(typed.Lines[index].Tokens.Span).Should().Be(Convert.ToHexString(stored), lines[index]);
        }

        // The longest line BASIC takes is the dialect's limit: it stores nothing typed past it.
        string longest = "300 REM".PadRight(dialect.InputLimit, 'X');
        session.Type(longest + "YZ", 2);
        BasicProgram.Read(dialect, Memory(session)).ToText().Should().Contain(longest + "\n");
        session.Type("300");

        // LIST prints what the dialect lists, but for the numbers it prints with fewer digits than they were typed with.
        session.Type("WIDTH 255");
        session.Clear();
        session.Type("LIST", 20);
        string[] listed = [.. session.Output.Split('\n').Select(line => line.Trim()).Where(line => line.Length > 0 && char.IsAsciiDigit(line[0]))];
        string[] text = [.. typed.ToText().Split('\n', StringSplitOptions.RemoveEmptyEntries).Select(line => line.Trim())];
        listed.Should().HaveCount(text.Length);
        listed.Where((_, index) => index != 22).Should().Equal(text.Where((_, index) => index != 22));

        // What the dialect lists is stored as the line it was.
        for (int index = 0; index < text.Length; index++)
        {
            string line = text[index];
            dialect.Tokenize(dialect.AfterLineNumber(line, line.IndexOf(' ', StringComparison.Ordinal)))
                .Should().Equal(typed.Lines[index].Tokens.ToArray(), line);
        }
    }

    /// <summary>
    ///  The debugger works out an expression as Extended BASIC prints it.
    /// </summary>
    /// <param name="image">The BASIC.</param>
    [TestMethod]
    [DataRow(Extended40)]
    [DataRow(Disk50)]
    [DataRow(Disk300F)]
    public void ExtendedExpressionsAreWorkedOutAsBasicDoes(string image)
    {
        (AltairBasicSession session, AltairExtendedDialect dialect) = BootExtended(image);
        TypeAll(session, "A=3", "B1=1.25", "DIM Q%(5)", "Q%(3)=42", "D#=1/3#", "I%=-7", "N$=\"ABC\"");
        BasicEvaluator evaluator = new(dialect, Memory(session));
        string[] expressions =
        [
            "1/3", "1/3#", "D#", "A*2+B1", "A=3", "A<3", "NOT 5", "-1.5 AND 3", "2.6 OR 0", "5 XOR 3", "5 IMP 3",
            "I%\\2", "I% MOD 3", "7.9\\2", "2^10", "Q%(3)", "Q%(3.9)", "CINT(2.5)", "CINT(-2.5)", "FIX(-2.5)", "&HFF",
            "&17", ".01", ".001", "1E10", "1234567", "LEN(N$)", "N$+\"X\"", "MID$(N$,2,1)", "100000*3",
            "I%*2", "30000+30000", "1.5D3", "ASC(N$)", "VAL(\"12\")", "STR$(1.5)", "SGN(I%)", "INT(-2.5)", "ABS(I%)"
        ];

        foreach (string expression in expressions)
        {
            session.Clear();
            session.Type("PRINT " + expression, 1);
            string printed = session.Output.Split('\n')[1].Trim();
            evaluator.Format(evaluator.Evaluate(expression)).Trim().Trim('"').Trim().Should().Be(printed, expression);
        }
    }

    /// <summary>
    ///  Variables and arrays of every type are read where BASIC keeps them, and one the debugger sets, or makes, BASIC
    ///  prints.
    /// </summary>
    /// <param name="image">The BASIC.</param>
    [TestMethod]
    [DataRow(Extended40)]
    [DataRow(Extended41)]
    [DataRow(Disk40)]
    [DataRow(Disk41)]
    [DataRow(Disk50)]
    [DataRow(Disk300C)]
    [DataRow(Disk300F)]
    public void ExtendedVariablesAreSharedWithBasic(string image)
    {
        (AltairBasicSession session, AltairExtendedDialect dialect) = BootExtended(image);
        TypeAll(session, "A=-3.5", "B2%=1000", "C#=1.5D20", "S$=\"X\"+\"Y\"", "DEFINT K", "K=7.9", "DIM R$(1,2)", "R$(1,2)=\"END\"");
        BasicVariables variables = new(dialect, Memory(session));
        BasicVariable[] simple = [.. variables.Simple()];
        simple.Select(variable => variable.Name).Should().Equal("A", "B2%", "C#", "S$", "K");
        variables.Read(simple[0].Kind, simple[0].ValueAddress).Number.Should().Be(-3.5);
        variables.Read(simple[1].Kind, simple[1].ValueAddress).Number.Should().Be(1000);
        variables.Read(simple[2].Kind, simple[2].ValueAddress).Number.Should().Be(1.5e20);
        variables.Read(simple[4].Kind, simple[4].ValueAddress).Number.Should().Be(7);
        BasicArray array = variables.Arrays().Should().ContainSingle().Subject;
        array.Name.Should().Be("R$");
        array.Dimensions.Should().Equal(2, 3);
        new BasicEvaluator(dialect, Memory(session)).Evaluate("R$(1,2)+S$").Value.Text.Should().Equal("ENDXY"u8.ToArray());

        variables.Write(simple[0].Kind, simple[0].ValueAddress, new(12.25));
        variables.Write(simple[2].Kind, simple[2].ValueAddress, new(0.1));
        foreach ((string name, double value) in ((string, double)[])[("Z9", 77), ("Z8%", -5), ("Z7#", 0.5)])
        {
            BasicVariable made = variables.Create(name);
            variables.Write(made.Kind, made.ValueAddress, new(value));
        }

        BasicVariable text = variables.Create("T$");
        variables.Write(text.Kind, text.ValueAddress, BasicValue.Of("MADE"u8.ToArray()));
        session.Clear();
        session.Type("PRINT A;C#;Z9;Z8%;Z7#;T$+S$;R$(1,2)", 1);
        session.Output.Split('\n')[1].Trim().Should().Be("12.25  .1  77 -5  .5 MADEXYEND");

        // A DEF FN has an entry among the variables, and is listed as a function.
        TypeAll(session, "10 DEF FNA(X)=X+1:A=5", "RUN");
        variables.Simple().Select(variable => $"{variable.Name} {variable.Kind}").Should().Equal("A Function", "X Single", "A Single");
    }

    /// <summary>
    ///  A program launches in each, its Disk BASIC booted from its disk, and stops at breakpoints, steps, errors and
    ///  STOP, with its GOSUBs, loops and variables.
    /// </summary>
    /// <param name="image">The BASIC.</param>
    [TestMethod]
    [DataRow(Extended40)]
    [DataRow(Extended41)]
    [DataRow(Disk40)]
    [DataRow(Disk41)]
    [DataRow(Disk50)]
    [DataRow(Disk300C)]
    [DataRow(Disk300F)]
    public void ExtendedProgramsDebugByTheLine(string image)
    {
        using DapTestClient client = Launch(
            image,
            """
            10 A=1:B%=2
            20 FOR I%=1 TO 3:GOSUB 100:NEXT I%
            30 ON ERROR GOTO 200
            40 X=1/0
            50 ON ERROR GOTO 0
            60 STOP
            70 OPEN
            100 A=A+I%
            110 RETURN
            200 RESUME NEXT

            """);

        client.Request("configurationDone", []);
        Stop(client, "entry");
        Frames(client).Should().Equal("10: A=1");
        Step(client, "next");
        Frames(client).Should().Equal("10: B%=2");

        SetBreakpoint(client, 8);
        client.Request("continue", new() { ["threadId"] = BasicThread });
        Stop(client, "breakpoint");
        Frames(client).Should().Equal("100: A=A+I%", "20: GOSUB 100 (GOSUB)");
        Evaluate(client, "A*10+B%").Should().Be("12");
        Scopes(client).Should().Contain(scope => scope.StartsWith("I%=1", StringComparison.Ordinal));

        SetBreakpoint(client);
        Step(client, "stepOut");
        Frames(client).Should().Equal("20: NEXT I%");
        Step(client, "next");
        Step(client, "next");
        Frames(client).Should().Equal("20: NEXT I%");
        Evaluate(client, "A").Should().Be("4");

        // The error ON ERROR GOTO takes goes to its line, and STOP stops.
        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors", "basicStop") });
        client.Request("continue", new() { ["threadId"] = BasicThread });
        (Stop(client, "exception").String("description") ?? "").Should().StartWith("STOP");
        Frames(client)[0].Should().Be("60: STOP");
        Evaluate(client, "A").Should().Be("7");
    }

    /// <summary>
    ///  An error with nothing to take it stops at its statement with its message.
    /// </summary>
    /// <param name="image">The BASIC.</param>
    /// <param name="statement">A statement that fails.</param>
    /// <param name="message">The error's message.</param>
    [TestMethod]
    [DataRow(Extended40, "PRINT FNA(1)", "Undefined user function")]
    [DataRow(Extended41, "GOTO 999", "Undefined line number")]
    [DataRow(Disk40, "RESUME", "RESUME without error")]
    [DataRow(Disk41, "PRINT 1+", "Missing operand")]
    [DataRow(Disk50, "KILL \"A\"", "Disk not mounted")]
    [DataRow(Disk300C, "ERROR 200", "Unprintable error")]
    [DataRow(Extended40, "ERROR 53", "Unprintable error")]
    [DataRow(Disk300F, "PRINT CVI(\"A\")", "Illegal function call")]
    public void ExtendedErrorsStopAtTheirStatement(string image, string statement, string message)
    {
        using DapTestClient client = Launch(image, $"10 A=1\n20 {statement}\n");
        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors") });
        client.Request("configurationDone", []);
        Stop(client, "entry");
        client.Request("continue", new() { ["threadId"] = BasicThread });
        Stop(client, "exception").String("description").Should().Contain(message);
        Frames(client).Should().Equal($"20: {statement}");
    }

    /// <summary>
    ///  A program written while another waits at INPUT leaves BASIC at its prompt, with the new one, which runs, and an
    ///  error in it goes back to the prompt too.
    /// </summary>
    /// <param name="image">The BASIC.</param>
    [TestMethod]
    [DataRow(Extended40)]
    [DataRow(Extended41)]
    [DataRow(Disk40)]
    [DataRow(Disk41)]
    [DataRow(Disk50)]
    [DataRow(Disk300C)]
    [DataRow(Disk300F)]
    public void AnExtendedProgramAtInputIsReplaced(string image)
    {
        using DapTestClient client = Launch(image, "10 PRINT \"WAITING\":INPUT A\n", stopOnEntry: false);
        client.Request("configurationDone", []);
        WaitFor(client, "WAITING");
        const string Next = "10 A=6*7\n20 PRINT \"=\";A\n30 ERROR 5\n";
        JsonObject written = client.Request("retro/basic/write", new() { ["text"] = Next });
        written.Bool("success").Should().BeTrue();
        written.Bool("returnedToPrompt").Should().BeTrue();
        foreach (char key in "RUN\r") { client.Request("retro/key", new() { ["code"] = (int)key }); }
        WaitFor(client, "= 42");
        WaitFor(client, "ILLEGAL FUNCTION CALL IN 30");
        foreach (char key in "PRINT A+1\r") { client.Request("retro/key", new() { ["code"] = (int)key }); }
        WaitFor(client, " 43");
    }

    /// <summary>
    ///  Extended BASIC has none of Disk BASIC's words, so a program with them is refused there.
    /// </summary>
    [TestMethod]
    public void ExtendedBasicHasNoFileWords()
    {
        BasicDialect.AltairExtended.Keywords.Should().NotContain("MOUNT").And.Contain("CONSOLE");
        BasicDialect.AltairDisk.Keywords.Should().Contain("MOUNT").And.Contain("CONSOLE");
        BasicDialect.AltairExtended.Tokenize("MOUNT 0").Should().NotEqual(BasicDialect.AltairDisk.Tokenize("MOUNT 0"));
        BasicDialect.AltairDisk.Tokenize("MOUNT 0").Should().StartWith([0xBE]);
        BasicDialect.AltairDisk.Tokenize("SCORE").Should().Equal(0x53, 0x43, 0xF8, 0x45);
    }

    /// <summary>
    ///  A tokenized Disk BASIC file keeps the $FF its LOAD knows it by.
    /// </summary>
    [TestMethod]
    public void DiskBasicFilesStartWithTheirMark()
    {
        File.WriteAllBytes(_image, [0xFF, .. BasicProgram.Parse("10 END\n", BasicDialect.AltairDisk).Program?.ToImage() ?? []]);
        JsonObject file = new() { ["path"] = _image, ["dialect"] = "altairdisk" };
        BasicFiles.List(file).String("text").Should().Be("10 END\n");
        file["text"] = "20 MOUNT 0\n";
        BasicFiles.Store(file).Bool("success").Should().BeTrue();
        File.ReadAllBytes(_image)[0].Should().Be(0xFF);
        file.Remove("text");
        BasicFiles.List(file).String("text").Should().Be("20 MOUNT 0\n");
    }

    // An Extended or Disk BASIC at its prompt, with every function kept, and its dialect.
    private static (AltairBasicSession Session, AltairExtendedDialect Dialect) BootExtended(string image)
    {
        AltairBasicSession session = image.EndsWith(".dsk", StringComparison.Ordinal)
            ? AltairBasicSession.FromDisk(DiskImage(image), image)
            : new(Bytes(image), AltairConsole.Serial2Sio, 0);

        // How much memory; from 4.1 on, which printer; then the functions to keep, or how many drives and files.
        string[] answers = image switch
        {
            Extended40 => ["", "Y"],
            Extended41 => ["", "C", "Y"],
            Disk40 => ["", "", "", ""],
            _ => ["", "C", "", "", ""]
        };

        session.Start(answers);

        session.Output.Should().Contain("OK");
        return (session, image switch
        {
            Extended40 => AltairExtendedDialect.Extended40,
            Extended41 => AltairExtendedDialect.Extended41,
            Disk40 => AltairExtendedDialect.Disk40,
            Disk41 => AltairExtendedDialect.Disk41,
            Disk50 => AltairExtendedDialect.Disk50,
            Disk300C => AltairExtendedDialect.Disk300C,
            _ => AltairExtendedDialect.Disk300F
        });
    }

    private static byte[] DiskImage(string image) => AltairDiskTests.Fixture($"{DiskFolder}/{image}");
}
