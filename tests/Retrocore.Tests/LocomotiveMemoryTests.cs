// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Basic;
using Retrocore.Machines.Cpc;

namespace Retrocore.Tests;

/// <summary>
///  Tests Locomotive BASIC's programs, variables, arrays and loops in a CPC's memory, and what the editor finds in a
///  program's text.
/// </summary>
[TestClass]
public class LocomotiveMemoryTests
{
    private const string Program =
        """
        10 DEFINT i-j:a=1.25:b$="HELLO":n%=7:k.9=3:FOR i=1 TO 3
        20 DIM c(2,3):c(1,2)=5:d$(2)="two"+"!":e%(4)=-9:DEF FNs(x)=x*x+a:i!=.5
        30 FOR y=1.5 TO 3 STEP .5:GOSUB 100:NEXT:WHILE a=0:WEND
        40 ON n% GOTO 10,20:RESTORE 100:NEXT i
        100 WHILE n%=7:FOR j=5 TO 1 STEP -2:STOP
        110 NEXT:WEND:RETURN

        """;

    /// <summary>
    ///  The program in memory comes back as it was typed, also once it has run and has the places of its variables and
    ///  lines in it, and the bytes are the ones that the editor makes. Another program can take its place.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464)]
    [DataRow(CpcModel.Cpc6128)]
    public void ProgramsAreReadAndWritten(CpcModel model)
    {
        CpcMachine machine = CpcSoftwareTests.Start(model);
        BasicDialect dialect = Dialect(model);
        DelegateBasicMemory memory = Memory(machine);
        CpcSoftwareTests.Type(machine, Program.Replace("\n", "\r"), seconds: 1);
        BasicProgram expected = Parse(Program, dialect);
        Check();
        CpcSoftwareTests.Type(machine, "RUN\r", seconds: 1);
        CpcSoftwareTests.Screen(machine).Should().Contain("Break in 100");
        Check();

        BasicProgram other = Parse("10 a=a+1:b$=b$+\"x\"\n20 IF a<5 THEN 10\n30 PRINT a;b$;FRE(0)>30000\n", dialect);
        other.Write(memory);
        CpcSoftwareTests.Type(machine, "RUN\r", seconds: 1);
        CpcSoftwareTests.Screen(machine).Should().Contain(" 5 xxxxx-1");
        BasicProgram.Read(dialect, memory).ToImage().Should().Equal(other.ToImage());

        void Check()
        {
            BasicProgram here = BasicProgram.Read(dialect, memory);
            here.ToText().Should().Be(expected.ToText());
            here.ToImage().Should().Equal(expected.ToImage());
            BasicProgram.FromImage(dialect, here.ToImage()).ToText().Should().Be(expected.ToText());
        }
    }

    /// <summary>
    ///  The variables, arrays and loops of a program that has stopped are found, and the ROM takes the values that are
    ///  written and the variables that are made here as its own, also after it has collected the strings.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464)]
    [DataRow(CpcModel.Cpc6128)]
    public void VariablesAreReadAndWritten(CpcModel model)
    {
        LocomotiveRomBasic rom = new(model, [.. Program.TrimEnd().Split('\n'), "RUN"]);
        BasicDialect dialect = Dialect(model);
        BasicVariables variables = new(dialect, rom.Memory);
        variables.Simple().Select(Shown)
            .Should().Equal("A=1.25 B$=HELLO N%=7 K.9=3 I%=1 FNS=0 I!=0.5 Y=1.5 J%=5".Split(' '));

        variables.Arrays().Select(array => $"{array.Name}({string.Join(',', array.Dimensions)})")
            .Should().Equal("C(3,4)", "D$(11)", "E%(11)");

        variables.Loops(0, 0, 0)
            .Select(loop => $"{Named(loop.VariableAddress)} TO {loop.Limit} STEP {loop.Step} IN {loop.Line}")
            .Should().Equal("I% TO 3 STEP 1 IN 10", "Y TO 3 STEP 0.5 IN 30", "J% TO 1 STEP -2 IN 100");

        // Every sort of place: a variable, an element, and a string in the program and in the strings' area.
        Set("a", new(-2.75));
        Set("I", new(12));
        Set("i!", new(1.5));
        Set("k.9", new(4));
        Set("b$", Text("changed"));
        Set("b$", Text("twice changed"));
        BasicArray names = variables.FindArray("d$") ?? throw new AssertFailedException();
        variables.Write(names.Kind, names.ElementAddress([2]), Text("two"));
        variables.Write(names.Kind, names.ElementAddress([3]), Text("three"));
        variables.Create("made").Name.Should().Be("MADE");
        Set("made", new(99));
        Set("jet$", Text("new"));
        Set("jet", new(-5));
        for (int pass = 0; pass < 2; pass++)
        {
            Value("a").Should().Be("-2.75");
            Value("i%").Should().Be("12");
            Value("i!").Should().Be("1.5");
            Value("k.9").Should().Be("4");
            Value("b$").Should().Be("twice changed");
            Value("d$(2)+d$(3)").Should().Be("twothree");
            Value("made").Should().Be("99");
            Value("jet$").Should().Be("new");
            Value("jet%").Should().Be("-5");
            Value("c(1,2)").Should().Be("5");
            Value("e%(4)").Should().Be("-9");
            variables.Simple().Select(Shown).Should().Contain(["B$=twice changed", "JET$=new", "MADE=99"]);

            // This collects the strings.
            rom.Evaluate(dialect.Tokenize("FRE(\"\")")).Should().NotBeNull();
        }

        FluentActions.Invoking(() => Set("n%", new(32768))).Should().Throw<OverflowException>();
        FluentActions.Invoking(() => variables.Find("1a")).Should().Throw<ArgumentException>();

        string Named(int address) => variables.Simple().First(variable => variable.ValueAddress == address).Name;

        void Set(string name, BasicValue value)
        {
            BasicVariable variable = variables.Find(name) ?? variables.Create(name);
            variables.Write(variable.Kind, variable.ValueAddress, value);
        }

        string Shown(BasicVariable variable)
        {
            BasicValue value = variables.Read(variable.Kind, variable.ValueAddress);
            return $"{variable.Name}={(value.Text is { } text ? Encoding.ASCII.GetString(text) : value.Number)}";
        }

        string Value(string expression) => rom.Evaluate(dialect.Tokenize(expression)) switch
        {
            null => $"error {rom.Error}",
            (2, byte[] value) => $"{(short)(value[0] | (value[1] << 8))}",
            (3, byte[] value) => Encoding.ASCII.GetString(value),
            (_, byte[] value) => LocomotiveNumber.Read(value).ToString()
        };

        static BasicValue Text(string text) => BasicValue.Of(Encoding.ASCII.GetBytes(text));
    }

    /// <summary>
    ///  A label stands for its line's number after each word that takes one, and a name that is no label is a variable.
    /// </summary>
    [TestMethod]
    public void LabelsStandForLineNumbers()
    {
        BasicParseResult result = BasicProgram.Parse(
            """
            start:
            x=20:there=1
            IF x=1 THEN start ELSE GOTO start
            gosub start:RESTORE start:RUN start:ON x GOTO start,start
            ON ERROR GOTO start:RESUME start:PRINT "GOTO start"
            AFTER 50 GOSUB start:start=5:REM GOTO start
            """,
            BasicDialect.Locomotive);

        result.Diagnostics.Should().BeEmpty();
        (result.Program?.ToText()).Should().Be(
            """
            10 x=20:there=1
            20 IF x=1 THEN 10 ELSE GOTO 10
            30 GOSUB 10:RESTORE 10:RUN 10:ON x GOTO 10,10
            40 ON ERROR GOTO 10:RESUME 10:PRINT "GOTO start"
            50 AFTER 50 GOSUB 10:start=5:REM GOTO start

            """.ReplaceLineEndings("\n"));
    }

    /// <summary>
    ///  The editor finds the variables and functions, the lines that words lead to, and the statements, and no name in
    ///  data or a remark.
    /// </summary>
    [TestMethod]
    public void TheEditorFindsNamesAndLines()
    {
        BasicSource source = BasicSource.Analyze(
            """
            10 DATA a,b:GOTO 20:'c
            20 Total%=1:x.1=2:n$(1)=FNq(x):RENUM 10,30:LIST 20-40
            30 ::PRINT 1: :IF a THEN 40 ELSE STOP
            40 |DISC:a!=1:PRINT "b":DEFINT z:ERASE c,d$
            """,
            BasicDialect.Locomotive);

        source.Diagnostics.Should().BeEmpty();
        source.Sites.Where(site => site.Kind == BasicSiteKind.LineReference).Select(site => site.Number)
            .Should().Equal(20, 30, 20, 40, 40);

        source.Sites.Where(site => site.Kind == BasicSiteKind.Variable).Select(site => site.Text)
            .Should().Equal("Total%", "x.1", "n$", "x", "a", "a!", "c", "d$");

        source.Sites.Where(site => site.Subscripted).Select(site => site.Text).Should().Equal("n$", "c", "d$");

        source.Sites.Where(site => site.Kind == BasicSiteKind.Function).Select(site => site.Text).Should().Equal("q");
        source.NumberedLines[2].Statements.Select(statement => statement.Column).Should().Equal(5, 15);
    }

    private static BasicDialect Dialect(CpcModel model) =>
        model == CpcModel.Cpc464 ? BasicDialect.Locomotive10 : BasicDialect.Locomotive;

    private static DelegateBasicMemory Memory(CpcMachine machine) => new(
        address => machine.Bus.Ram[address & 0xFFFF],
        (address, value) => machine.Bus.Write((ushort)address, value));

    private static BasicProgram Parse(string text, BasicDialect dialect) =>
        BasicProgram.Parse(text, dialect).Program ?? throw new AssertFailedException();
}
