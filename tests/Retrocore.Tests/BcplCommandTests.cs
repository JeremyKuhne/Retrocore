// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.Json.Nodes;
using Retrocore.Debug;
using Retrocore.Hosting;
using Retrocore.Machines.Alto;
using Retrocore.Media.Alto;

namespace Retrocore.Tests;

/// <summary>
///  <c>retrocore bcpl</c> builds BCPL programs with the Alto's own compiler and loader. The tests that run them need
///  Bitsavers' <c>tdisk4.dsk</c> in <c>RETROCORE_ALTO_MEDIA</c>.
/// </summary>
[TestClass]
public class BcplCommandTests
{
    private const string Main = """
        external [ Ws; Main; Add ]
        static [ Total = 0 ]
        get "size.d"

        let Main() be
        [
          for i = 1 to Size do Add(i, lv Total)
          Ws("Hello from BCPL*N")
          [ ] repeat
        ]
        """;

    // Add(n, lvSum) adds n to the sum: AC0 and AC1 have the arguments, AC2 the caller's frame, whose second word takes the
    // return address, and the return is past the count of the arguments.
    private const string Add = """
        ; Adds to a sum.
        .bext Add
        .srel
        Add: .Add
        .nrel
        .Add: sta 3,1,2
          mov 1,3
          lda 1,0,3
          add 0,1
          sta 1,0,3
          lda 3,1,2
          jmp 1,3
        .end
        """;

    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-bcpl-").FullName;

    /// <summary>
    ///  Deletes the test's files.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  Two sources, and a file that one gets, are compiled and loaded, and the pack made starts the program when it
    ///  boots. The pack with the tools is left as it was.
    /// </summary>
    [TestMethod]
    [Timeout(600_000)]
    public void BuildsAProgram()
    {
        string tools = AltoDiskTests.MediaFile("tdisk4.dsk");
        byte[] before = File.ReadAllBytes(tools);
        Write("size.d", "manifest [ Size = 10 ]\n");
        string made = Path.Join(_folder, "made.dsk");
        string output = Run(
            0,
            tools,
            Write("hello.bcpl", Main),
            Write("add.bcpl", "external [ Add ]\nlet Add(n, lvSum) be @lvSum = @lvSum + n\n"),
            "--output",
            made,
            "--start");

        output.Should().StartWith("Wrote hello.RUN, ");
        File.ReadAllBytes(tools).Should().Equal(before);
        AltoFileSystem files = AltoFileSystem.Open(File.ReadAllBytes(made)) ?? throw new InvalidDataException();
        string map = Encoding.ASCII.GetString(files.Read(files.Files.Single(file => Is(file, "hello.BS"))));
        files.Files.Should().Contain(file => Is(file, "hello.RUN")).And.Contain(file => Is(file, "hello.SYMS"));
        files.Files.Should().NotContain(file => Is(file, "hello.BR") || Is(file, "hello.bcpl"), "only the program goes on it");

        // The map gives the static's address in octal, and the program stays in its last loop.
        string total = map.Split('\r').Single(line => line.Contains("Total", StringComparison.Ordinal));
        int address = Convert.ToInt32(total.Split([' ', '\t'], StringSplitOptions.RemoveEmptyEntries)[1], fromBase: 8);
        AltoMachine alto = new();
        alto.Disk.Drives[0].Insert(DiabloPack.FromImage(files.Image), "made.dsk", DiabloPackCodec.Name);
        alto.Boot();
        AltoDisplayTests.RunFor(alto, 90_000_000);
        alto.Memory.Bank(0)[address].Should().Be(55);

        // In the debugger, with the map, the procedures have their names.
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new()
        {
            ["machine"] = "alto",
            ["disks"] = new JsonArray(made),
            ["debugFile"] = Write("hello.BS", map.Replace('\r', '\n')),
            ["stopOnEntry"] = false,
            ["speed"] = "max"
        });

        JsonObject add = new() { ["name"] = "Add" };
        client.Request("setFunctionBreakpoints", new() { ["breakpoints"] = new JsonArray(add) });
        client.Request("configurationDone", []);
        client.Event("stopped", TimeSpan.FromMinutes(2)).String("reason").Should().Be("function breakpoint");
        JsonArray frames = client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"] as JsonArray ?? [];
        frames.Select(frame => frame?["name"]?.GetValue<string>()).Take(2).Should().Equal("Add", "Main");
    }

    /// <summary>
    ///  A launch builds the program, a procedure of it in assembly, and stops where it starts, with its procedures'
    ///  names.
    /// </summary>
    [TestMethod]
    [Timeout(600_000)]
    public void ALaunchBuildsAProgram()
    {
        JsonArray files = [Write("hello.bcpl", Main), Write("add.asm", Add)];
        Write("size.d", "manifest [ Size = 10 ]\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new()
        {
            ["machine"] = "alto",
            ["disks"] = new JsonArray(AltoDiskTests.MediaFile("tdisk4.dsk")),
            ["bcpl"] = files
        });

        JsonObject add = new() { ["name"] = "Add" };
        client.Request("setFunctionBreakpoints", new() { ["breakpoints"] = new JsonArray(add) });
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        Names().Should().Equal("Main");
        client.Request("continue", new() { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("function breakpoint");
        Names().Should().Equal("Add", "Main");
        client.Request("next", new() { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("step");
        Names().Should().Equal(["Add", "Main"], "its name stands for the code after it too");

        string? assembly = files[1]?.GetValue<string>();
        Place().Should().Be((assembly, 7));
        Break(new JsonObject { ["line"] = 10 });
        client.Request("continue", new() { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("breakpoint");
        Place().Should().Be((assembly, 10));
        Break();

        // The next call of it finds 1 in the sum, a word whose address the map's static gives.
        client.Request("continue", new() { ["threadId"] = 1 });
        client.Event("stopped").String("reason").Should().Be("function breakpoint");
        client.Request("evaluate", new() { ["expression"] = "[Total] * 256 + [Total + 1]" }).String("result")
            .Should().Be("$1 (1)");

        void Break(params JsonNode[] breakpoints)
        {
            JsonObject arguments = new()
            {
                ["source"] = new JsonObject { ["path"] = assembly },
                ["breakpoints"] = new JsonArray(breakpoints)
            };

            client.Request("setBreakpoints", arguments);
        }

        (string? Path, int? Line) Place()
        {
            JsonNode? frame = client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"]?[0];
            return (frame?["source"]?["path"]?.GetValue<string>(), frame?["line"]?.GetValue<int>());
        }

        IEnumerable<string?> Names() =>
            (client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"] as JsonArray ?? [])
                .Select(frame => frame?["name"]?.GetValue<string>());
    }

    /// <summary>
    ///  A launch stops at the lines of the sources and steps through them, into a file that one gets too.
    /// </summary>
    [TestMethod]
    public void ALaunchStepsThroughTheSources()
    {
        string main = Write("lines.bcpl", """
            // What it adds is in the file it gets.
            external [ Main; Ws; Add ]

            let Main() be
            [
              let sum = 0
              // The same line is here twice.
              sum = Add(sum, 5)
              sum = Add(sum, 5)

              test sum eq 10
                ifso Ws("ten")
                ifnot Ws("no")
              [ ] repeat
            ]

            get "adds.d"
            """);

        string adds = Write("adds.d", "// Adds.\nand Add(a, b) = valof\n[\n  let c = a + b\n  resultis c\n]\n");
        using DapTestClient client = new();
        client.Request("initialize", []);
        client.Request("launch", new()
        {
            ["machine"] = "alto",
            ["disks"] = new JsonArray(AltoDiskTests.MediaFile("tdisk4.dsk")),
            ["bcpl"] = new JsonArray(main)
        });

        Break(main, 9, "sum == 5");
        Break(adds, 4, "a == 5 && b == 6");
        client.Request("configurationDone", []);
        client.Event("stopped").String("reason").Should().Be("entry");
        Place().Should().Be((main, 4));
        Go("continue", "breakpoint");
        Place().Should().Be((main, 9));
        Go("stepIn", "step");
        Place().Path.Should().Be(adds);
        Go("next", "step");
        Place().Should().Be((adds, 4));
        Go("next", "step");
        Place().Should().Be((adds, 5));
        int[] frames = [.. Frames().Select(frame => frame.Int("id") ?? 0)];
        Locals(frames[0]).Should().Equal("a = $0005 (5)", "b = $0005 (5)", "c = $000A (10)");
        Locals(frames[1]).Should().Equal("sum = $0005 (5)");
        Value("sum", frames[1]).Should().Be("$0005 (5)");
        Value("c + a", frames[0]).Should().Be("$F (15)");
        Value("a - 6 & $FFFF", frames[0]).Should().Be("$FFFF (65535)");
        Watched("sum", frames[1]).Should().EndWith(":2");
        Watched("[sum * 2].w", frames[1]).Should().Be("mem:000A:2");
        Watched("[$0400]", 40000).Should().Be("mem:0400:1", "a frame that isn't a CPU's has no variables");
        Go("stepOut", "step");
        Place().Should().Be((main, 9));
        Go("next", "step");
        Place().Should().Be((main, 11));
        Go("next", "step");
        Place().Should().Be((main, 12));

        void Break(string path, int line, string condition)
        {
            JsonObject source = new() { ["path"] = path };
            JsonObject breakpoint = new() { ["line"] = line, ["condition"] = condition };
            client.Request("setBreakpoints", new() { ["source"] = source, ["breakpoints"] = new JsonArray(breakpoint) })
                .ToJsonString().Should().Contain("\"verified\":true");
        }

        void Go(string how, string reason)
        {
            client.Request(how, new() { ["threadId"] = 1 });
            client.Event("stopped").String("reason").Should().Be(reason);
        }

        (string? Path, int? Line) Place()
        {
            JsonObject frame = Frames().First();
            return (frame["source"]?["path"]?.GetValue<string>(), frame["line"]?.GetValue<int>());
        }

        IEnumerable<JsonObject> Frames()
        {
            JsonObject trace = client.Request("stackTrace", new() { ["threadId"] = 1 });
            return Items(trace, "stackFrames");
        }

        IEnumerable<string> Locals(int frame)
        {
            JsonObject scope = Items(client.Request("scopes", new() { ["frameId"] = frame }), "scopes").First();
            scope.String("name").Should().Be("Locals");
            JsonObject variables = client.Request(
                "variables",
                new() { ["variablesReference"] = scope.Int("variablesReference") });

            return Items(variables, "variables").Select(variable => $"{variable.String("name")} = {variable.String("value")}");
        }

        string? Watched(string name, int frame)
        {
            JsonObject arguments = new()
            {
                ["name"] = name,
                ["frameId"] = frame
            };

            return client.Request("dataBreakpointInfo", arguments).String("dataId");
        }

        string? Value(string expression, int frame) =>
            client.Request("evaluate", new() { ["expression"] = expression, ["frameId"] = frame }).String("result");

        static IEnumerable<JsonObject> Items(JsonObject reply, string name) =>
            (reply[name] as JsonArray ?? []).OfType<JsonObject>();
    }

    /// <summary>
    ///  A launch that can't be built says why.
    /// </summary>
    [TestMethod]
    public void ALaunchRefusesWhatItCannotBuild()
    {
        string source = Write("hello.bcpl", Main);
        Launch([]).Should().BeNull();
        Fails(new() { ["machine"] = "alto", ["bcpl"] = new JsonArray() }, "*list of the program's files*");
        Fails(new() { ["machine"] = "c64", ["bcpl"] = new JsonArray(source) }, "*for the alto*");
        Fails(new() { ["machine"] = "alto", ["bcpl"] = new JsonArray(source) }, "*needs a pack*");
        Fails(
            new() { ["machine"] = "alto", ["bcpl"] = new JsonArray(source), ["debugFile"] = "hello.BS" },
            "*can't give debugFile too*");

        Fails(
            new() { ["machine"] = "alto", ["bcpl"] = new JsonArray(source), ["bootKeys"] = "BS" },
            "*can't give bootKeys too*");

        static BcplLaunch? Launch(JsonObject args) => BcplLaunch.Build(args, _ => { }, () => { });

        static void Fails(JsonObject args, string message) =>
            ((Action)(() => Launch(args))).Should().Throw<ArgumentException>().WithMessage(message);
    }

    /// <summary>
    ///  The compiler's and the assembler's errors are given at the lines of the files on the host, an included file's
    ///  too, and no pack is made.
    /// </summary>
    [TestMethod]
    [Timeout(600_000)]
    public void GivesTheCompilersErrors()
    {
        string tools = AltoDiskTests.MediaFile("tdisk4.dsk");
        string declarations = Write("defs.d", "manifest [ Size = 5; ]\nstructure FOO: [ a byte\n  b wrong 3 ]\n");
        Write("size.d", "manifest [ Size = 10 ]\n");
        string first = Write("first.bcpl", "external [ First ]\nget \"defs.d\"\nlet First() be return\n");
        string second = Write("second.bcpl", "external [ Second ]\nget \"size.d\"\nlet Second() be\n[\n  zork(Size, foo)\n]\n");
        string third = Write("third.asm", ".GET \"names.d\"\n.nrel\n.Third: lda 0,zork ; .get \"gone.d\"\n  jmp 1,3\n.end\n");
        string names = Write("names.d", ".bext Third\n.srel\nThird: .Third 1\n");
        string made = Path.Join(_folder, "made.dsk");
        Run(1, tools, first, third, second, "--output", made).TrimEnd().Split('\n').Should().Equal(
            $"{declarations}(3): error: CLOSING  ]  EXPECTED",
            $"{names}(3): error: UNUSED CHARACTERS IN LINE TAIL",
            $"{third}(3): error: BAD ADDRESS FIELD",
            $"{second}(5): error: UNDEFINED NAME: zork",
            $"{second}(5): error: UNDEFINED NAME: foo");

        File.Exists(made).Should().BeFalse();
    }

    /// <summary>
    ///  A tool that stops without a word is the only source blamed: those after it are still compiled, with their errors.
    /// </summary>
    [TestMethod]
    [Timeout(600_000)]
    public void AToolThatStopsHidesNoOthersErrors()
    {
        string first = Write("first.bcpl", "external [ First; Ws ]\nlet First() be Ws(\"Hi\")\n");
        string deep = Write("deep.asm", ".get \"d1.d\"\n.end\n");
        Write("d1.d", ".get \"d2.d\"\n");
        Write("d2.d", ".get \"d3.d\"\n");
        Write("d3.d", ".get \"d4.d\"\n");
        Write("d4.d", "a4=4\n");
        string wrong = Write("wrong.asm", ".nrel\n  zork\n.end\n");
        string made = Path.Join(_folder, "made.dsk");
        Run(1, AltoDiskTests.MediaFile("tdisk4.dsk"), first, deep, wrong, "--output", made).TrimEnd().Split('\n').Should().Equal(
            $"{deep}: error: The assembler stopped without saying why. It does with more than three levels of .GET.",
            $"{wrong}(2): error: BAD VALUE");
    }

    /// <summary>
    ///  A source that the compiler goes round on for good is given up, with what to do about it.
    /// </summary>
    [TestMethod]
    [Timeout(600_000)]
    public void GivesUpWhenTheCompilerNeverFinishes()
    {
        string source = Write("loop.bcpl", "external [ Ws ]\nlet Main() be Ws(\"Hi\")\n");
        Run(1, AltoDiskTests.MediaFile("tdisk4.dsk"), source, "--output", Path.Join(_folder, "loop.dsk")).Should()
            .Contain("never finished").And.Contain("An external procedure counts as used.");
    }

    /// <summary>
    ///  The assembler gives an error's file and line itself, and an error of both its passes is given once.
    /// </summary>
    [TestMethod]
    public void ReadsTheAssemblersErrors()
    {
        const string Messages = """
            IN LINE 12 OF FILE add.asm, UNUSED CHARACTERS IN LINE TAIL:

                   frob 1,2


            IN LINE 2 OF FILE NAMES.D, BAD VALUE:

                 bogus


            IN LINE 12 OF FILE add.asm, UNUSED CHARACTERS IN LINE TAIL:

                   frob 1,2


            4 CODE WORDS, 1 EXTERNAL STATICS,

            1 NORMAL STATICS, 0 PAGE 0 STATICS

            """;

        Dictionary<string, string> sources = [with(StringComparer.OrdinalIgnoreCase)];
        sources["add.asm"] = "/work/add.asm";
        EmulatedBcplTools.AssemblerErrors(Messages, sources).Select(error => error.ToString()).Should().Equal(
            "/work/add.asm(12): error: UNUSED CHARACTERS IN LINE TAIL",
            "NAMES.D(2): error: BAD VALUE");
    }

    /// <summary>
    ///  The compiler's listing gives an error's line by the source lines before it, which are found past blank lines.
    ///  Where a line is there more than once, the error has its text.
    /// </summary>
    [TestMethod]
    public void FindsAnErrorsLine()
    {
        string source = Write("twice.bcpl", "external [ Main ]\nlet Main() be\n[\n  x = 1\n  let y = 2\n\n  x = 1\n]\n");
        Dictionary<string, string> sources = new(StringComparer.OrdinalIgnoreCase) { ["twice.bcpl"] = source };
        const string Listing = """
            BCPL.RUN 2.2 -- twice.BT , twice.BR = twice.bcpl

              x = 1
            ERROR : UNDEFINED NAME
                   " x "

              let y = 2
              x = 1
            ERROR : UNDEFINED NAME
                   " x "

            1 UNDEFINED NAMES
             x 	2
            """;

        EmulatedBcplTools.CompilerErrors(Listing.ReplaceLineEndings("\n"), "twice.bcpl", sources, Lines).Should().Equal(
            new BcplError(source, Line: null, "UNDEFINED NAME: x, at: x = 1"),
            new BcplError(source, Line: 7, "UNDEFINED NAME: x"));

        EmulatedBcplTools.CompilerErrors("BCPL\n  other\nERROR : ODD\n", "twice.bcpl", sources, Lines).Should().Equal(
            new BcplError(source, Line: null, "ODD, at: other"));

        // A file that the pack has is searched too, and nothing says when the compiler is back from it.
        EmulatedBcplTools.CompilerErrors("BCPL\n SYSDEFS.D\n  y = 1\n]\nERROR : ODD\n[\nERROR : ODD\n", "twice.bcpl", sources, Lines)
            .Should().Equal(new BcplError("SYSDEFS.D", Line: 3, "ODD"), new BcplError(source, Line: 3, "ODD"));

        string[] Lines(string name) => name == "SYSDEFS.D" ? ["structure S:", "  y = 1", "]"] : File.ReadAllLines(source);
    }

    /// <summary>
    ///  The load map gives the names that two files define, those that none does, and a lack of room for statics.
    /// </summary>
    [TestMethod]
    public void ReadsTheLoadersErrors()
    {
        const string Map = """
            hello.RUN
               STATICS			  1000	  1377
               hello.BR			  1400
            	Main		  1001	  1401	P     X
               two.BR			  1423
            The EXTERNAL name Main was also defined in hello.BR
            	Main		  1001	  1401	P     X
               SYS.BK
            	Ws		  1002	     4	P     X
            WARNING -- the static Ws at   1455 is outside a static area
            \fWARNING -- Not enough static space was reserved

            \fUndefined names
                first referenced in hello.BR:
            	NoSuch		  1003	     0	UNDEF X
            \ftwo.BR
            """;

        Dictionary<string, string> compiled = new() { ["hello.BR"] = "/work/hello.3" };
        string map = Map.ReplaceLineEndings("\n").Replace("\\f", "\f", StringComparison.Ordinal);
        EmulatedBcplTools.LoaderErrors(map, compiled).Should().Equal(
            new BcplError("two.BR", Line: null, "The EXTERNAL name Main was also defined in hello.BR"),
            new BcplError(File: null, Line: null, "Not enough static space was reserved."),
            new BcplError("/work/hello.3", Line: null, "NoSuch is not defined in the files or the operating system."));

        const string Outside = "the static v at   1455 is outside a static area";
        const string Common = "Not enough COMMON space";
        EmulatedBcplTools.LoaderErrors($"WARNING -- {Outside}\nWARNING -- {Common}\n", compiled).Should().Equal(
            new BcplError(File: null, Line: null, $"{Outside}."),
            new BcplError(File: null, Line: null, $"{Common}."));
    }

    /// <summary>
    ///  A fatal error of the loader's, here for a file that isn't compiled code, makes no program, though it leaves
    ///  part of one; nor do more statics than there is room for.
    /// </summary>
    [TestMethod]
    [Timeout(600_000)]
    public void GivesTheLoadersErrors()
    {
        string tools = AltoDiskTests.MediaFile("tdisk4.dsk");
        string statics = string.Join(" ]\nstatic [ ", Enumerable.Range(0, 257).Select(index => $"v{index} = 0"));
        string many = Write("many.bcpl", $"external [ Ws; Main ]\nstatic [ {statics} ]\nlet Main() be Ws(\"Hi\")\n");
        string odd = Path.Join(_folder, "odd.br");
        File.WriteAllBytes(odd, new byte[600]);
        string made = Path.Join(_folder, "made.dsk");
        string[] outputs = new string[2];
        Parallel.Invoke(
            () => outputs[0] = Run(1, tools, many, "--output", made),
            () => outputs[1] = Run(1, tools, odd, "--output", made));

        outputs[0].Should().Be("error: Not enough static space was reserved.\n");
        outputs[1].Should().StartWith("error: The loader made no program.");
        File.Exists(made).Should().BeFalse();
    }

    /// <summary>
    ///  A static's place is counted from the base above it, and only the top statics have one here.
    /// </summary>
    [TestMethod]
    public void FindsAStaticsPlace()
    {
        const string Statics = "// Statics\r\t0\t// Main\r\tWs\t4\tP\r\t100000\t// Top\r//\tOsBuffer\t14\tV\r\tOsBuffer\t15\tV\r";
        EmulatedAltoExecutive.StaticPlace(Statics, "OsBuffer").Should().Be(0xD);
        ((Action)(() => EmulatedAltoExecutive.StaticPlace(Statics, "Ws"))).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  What a build can't use is refused before anything runs.
    /// </summary>
    [TestMethod]
    public void RefusesWhatItCannotBuild()
    {
        AltoFileSystem files = AltoFileSystem.Open(AltoFileSystem.Format(cylinders: 203)) ?? throw new InvalidDataException();
        string empty = Path.Join(_folder, "empty.dsk");
        File.WriteAllBytes(empty, files.Image);
        files.Add("Sys.Boot", [0, 0]);
        files.Add("Executive.Run", [0, 0]);
        files.Add("BCPL.RUN", [0, 0]);
        files.Add("BLDR.RUN", [0, 0]);
        files.Add("Sys.Bk", [0, 0]);
        string pack = Path.Join(_folder, "pack.dsk");
        File.WriteAllBytes(pack, files.Image);
        string none = Path.Join(_folder, "none.dsk");
        string source = Write("hello.bcpl", "get \"gone.d\"\n// get \"comment.d\"\n");

        Run(2, pack).Should().StartWith("Usage: ");
        Run(2, pack, source, "--colour").Should().StartWith("Usage: ");
        Run(1, empty, source, "--output", none).Should().StartWith("The pack has no Sys.Boot");
        Run(1, pack, source, "--output", pack, "--overwrite").Should().StartWith("The new pack can't replace");
        Run(1, pack, source, "--output", source).Should().Contain("--overwrite");
        Run(1, pack, source, "--name", "bldr", "--output", none).Should().StartWith("A program can't be named 'bldr', as");
        Run(1, pack, source, "--name", "my prog", "--output", none).Should().StartWith("A program can't be named 'my prog'.");
        Run(1, pack, source, Write("two.v2.bcpl", ""), "--output", none).Should().Contain("two.v2.bcpl can't go on the Alto.");
        string assembly = Write("add.asm", Add);
        Run(1, pack, assembly, source, "--output", none).Should().StartWith("The program starts in its first file");
        Run(1, pack, source, assembly, "--output", none).Should().StartWith("The pack has no ASM.RUN");
        Run(1, pack, source, Path.Join(_folder, "hello.br"), "--output", none).Should().StartWith("Two of the files");
        Run(1, pack, source, "--output", none).Should()
            .Be($"{source}(1): error: gone.d is neither beside the source nor on the pack.\n");

        // Sources in two folders each have their own defs.d, whose name the pack can have once.
        string other = Path.Join(Directory.CreateDirectory(Path.Join(_folder, "other")).FullName, "two.bcpl");
        string own = Write("Defs.d", "");
        File.WriteAllText(source, "get \"defs.d\"\n");
        File.WriteAllText(other, "\nget \"defs.d\"\n");
        File.WriteAllText(Path.Join(_folder, "other", "defs.d"), "");
        Run(1, pack, source, other, "--output", none).Should().StartWith($"{other}(2): error: defs.d is ").And.Contain(own);

        File.WriteAllText(source, "// caf\u00E9\n");
        Run(1, pack, source, "--output", none).Should().StartWith($"{source}(1): error: ");
        File.Exists(none).Should().BeFalse();
    }

    private static bool Is(AltoFile file, string name) => file.Name.Equals(name, StringComparison.OrdinalIgnoreCase);

    private string Write(string name, string text)
    {
        string path = Path.Join(_folder, name);
        File.WriteAllText(path, text);
        return path;
    }

    // Runs the command, and gives what it wrote and reported.
    private static string Run(int code, params string[] args)
    {
        using StringWriter output = new() { NewLine = "\n" };
        BcplCommand.Run(args, output, output).Should().Be(code, output.ToString());
        return output.ToString();
    }
}
