// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Debug;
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
    }

    /// <summary>
    ///  The compiler's errors are given at the lines of the files on the host, an included file's too, and no pack is
    ///  made.
    /// </summary>
    [TestMethod]
    [Timeout(600_000)]
    public void GivesTheCompilersErrors()
    {
        string tools = AltoDiskTests.MediaFile("tdisk4.dsk");
        string declarations = Write("defs.d", "manifest [ Size = 5; ]\nstructure FOO: [ a byte\n  b wrong 3 ]\n");
        string first = Write("first.bcpl", "external [ First ]\nget \"defs.d\"\nlet First() be return\n");
        string second = Write("second.bcpl", "external [ Second ]\nlet Second() be\n[\n  let v = 3\n  zork = v\n]\n");
        string made = Path.Join(_folder, "made.dsk");
        Run(1, tools, first, second, "--output", made).TrimEnd().Split('\n').Should().Equal(
            $"{declarations}(3): error: CLOSING  ]  EXPECTED",
            $"{second}(5): error: UNDEFINED NAME: zork");

        File.Exists(made).Should().BeFalse();
    }

    /// <summary>
    ///  The compiler's listing gives an error's line by the source lines before it, also when a line is there more than
    ///  once.
    /// </summary>
    [TestMethod]
    public void FindsAnErrorsLine()
    {
        string source = Write("twice.bcpl", "external [ Main ]\nlet Main() be\n[\n  x = 1\n  let y = 2\n  x = 1\n]\n");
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

        EmulatedBcplTools.CompilerErrors(Listing.ReplaceLineEndings("\n"), "twice.bcpl", sources).Should().Equal(
            new BcplError(source, Line: 4, "UNDEFINED NAME: x"),
            new BcplError(source, Line: 6, "UNDEFINED NAME: x"));

        // Lines that aren't in the source give no line.
        EmulatedBcplTools.CompilerErrors("BCPL\n  other\nERROR : ODD\n", "twice.bcpl", sources).Should().Equal(
            new BcplError(source, Line: null, "ODD"));
    }

    /// <summary>
    ///  The load map gives the names that two files define, and those that none does.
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

            Undefined names
                first referenced in hello.BR:
            	NoSuch		  1003	     0	UNDEF X
            two.BR
            """;

        Dictionary<string, string> sources = new(StringComparer.OrdinalIgnoreCase)
        {
            ["hello.bcpl"] = "/work/hello.bcpl"
        };

        EmulatedBcplTools.LoaderErrors(Map.ReplaceLineEndings("\n"), sources).Should().Equal(
            new BcplError("two.BR", Line: null, "The EXTERNAL name Main was also defined in hello.BR"),
            new BcplError("/work/hello.bcpl", Line: null, "NoSuch is not defined in the files or the operating system."));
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
        files.Add("BCPL.RUN", [0, 0]);
        files.Add("BLDR.RUN", [0, 0]);
        files.Add("Sys.Bk", [0, 0]);
        string pack = Path.Join(_folder, "pack.dsk");
        File.WriteAllBytes(pack, files.Image);
        string source = Write("hello.bcpl", "get \"gone.d\"\n// get \"comment.d\"\n");

        Run(2, pack).Should().StartWith("Usage: ");
        Run(2, pack, source, "--colour").Should().StartWith("Usage: ");
        Run(1, empty, source).Should().StartWith("The pack has no BCPL.RUN");
        Run(1, pack, source, "--output", pack, "--overwrite").Should().StartWith("The new pack can't replace");
        Run(1, pack, source, "--output", source).Should().Contain("--overwrite");
        Run(1, pack, source, "--name", "bldr", "--output", "none.dsk").Should().StartWith("A program can't be named bldr.");
        Run(1, pack, source, Path.Join(_folder, "hello.br"), "--output", "none.dsk").Should().StartWith("Two of the files");
        Run(1, pack, source, "--output", "none.dsk").Should()
            .Be($"{source}(1): error: gone.d is neither beside the source nor on the pack.\n");

        File.WriteAllText(source, "// caf\u00E9\n");
        Run(1, pack, source, "--output", "none.dsk").Should().StartWith($"{source}(1): error: ");
        File.Exists("none.dsk").Should().BeFalse();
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
