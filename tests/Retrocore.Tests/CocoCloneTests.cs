// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using Retrocore.Media.Trs80;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Brazilian and Mexican clones of the Color Computer, against their ROM dumps: they sign on, their BASIC's words
///  are their ROMs' tables, and their BASIC debugs by the addresses of the version it was made from.
/// </summary>
[TestClass]
[TestCategory("Conformance")]
public sealed class CocoCloneTests
{
    /// <summary>
    ///  Makes a folder with blank ROMs in MAME's folder for each clone.
    /// </summary>
    /// <returns>The folder, for the caller to delete.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-clones-").FullName;
        foreach ((string file, int size) in ((string, int)[])
        [
            ("cp400/cp400bas.rom", 2 * CocoRoms.BasicSize),
            ("mx1600/mx1600bas.rom", CocoRoms.BasicSize),
            ("mx1600/mx1600extbas.rom", CocoRoms.BasicSize),
            ("lzcolor64/color_basic.ci24", CocoRoms.BasicSize),
            ("lzcolor64/extendido.ci23", CocoRoms.BasicSize),
            ("cd6809/cd6809bas84.rom", CocoRoms.BasicSize),
            ("cd6809/cd6809extbas84.rom", CocoRoms.BasicSize),
            ("ms1600/ms1600.rom", CocoRoms.Coco3Size),
            ("msm3/msm3.rom", CocoRoms.Coco3Size)
        ])
        {
            string path = Path.Join(folder, file);
            Directory.CreateDirectory(Path.GetDirectoryName(path) ?? folder);
            File.WriteAllBytes(path, new byte[size]);
        }

        return folder;
    }

    /// <summary>
    ///  Each launches by its model with its own ROMs, signs on, and says what it is.
    /// </summary>
    /// <param name="model">The launch's model.</param>
    /// <param name="disk">Whether the disk controller is fitted.</param>
    /// <param name="signOn">What the screen says.</param>
    /// <param name="name">The machine's name.</param>
    /// <param name="video">The hardware's video row.</param>
    [TestMethod]
    [DataRow("cp400", false, "PROLOGICA 1984", "CP 400", "MC6847 VDG, PAL-M")]
    [DataRow("cp400", true, "PROLOGICA BASIC DISCO", "CP 400", "MC6847 VDG, PAL-M")]
    [DataRow("mx1600", false, "EXTENDED", "MX-1600", "MC6847 VDG, PAL-M")]
    [DataRow("color64", true, "DISK EXTENDED COLOR BASIC 1.1", "Color 64", "MC6847 VDG, PAL-M")]
    [DataRow("cd6809", true, "codimex (C) 1986", "CD-6809", "MC6847 VDG, PAL-M")]
    [DataRow("microsep1600", false, "BASICO CINVESTAV-IPN 1.0", "Micro-SEP 1600", "MC6847 VDG")]
    [DataRow("microsep3", false, "PROGRAMA MICROSEP", "Micro-SEP Model 3", "1986 GIME, composite monitor")]
    public void LaunchesByItsModel(string model, bool disk, string signOn, string name, string video)
    {
        if (disk) { _ = CocoTestRoms.CloneDiskBasic(Model(model)); }
        using CocoDebugTarget target = Launch(model, ("diskController", disk));
        target.Boot(4);
        string.Join('\n', Rows(target)).Should().Contain(signOn);
        target.MachineState().String("model").Should().Be(name);
        IReadOnlyList<HardwareRow> hardware = target.Hardware();
        hardware.Single(row => row.Id == "model").Value.Should().Be(name);
        hardware.Single(row => row.Id == "rom").Value.Should().StartWith($"{name} BASIC");
        hardware.Single(row => row.Id == "video").Value.Should().Be(video);
    }

    /// <summary>
    ///  A PAL-M machine's two-color graphics have no artifact colors unless the launch asks for them, and a Micro-SEP's
    ///  have a CoCo's.
    /// </summary>
    [TestMethod]
    public void PalMHasNoArtifactColorsByDefault()
    {
        Colors("cp400").Should().Be(CocoArtifactColors.None);
        Colors("cp400", ("artifacts", "blue-red")).Should().Be(CocoArtifactColors.BlueRed);
        Colors("microsep1600").Should().Be(CocoArtifactColors.BlueRed);
    }

    /// <summary>
    ///  SO08 copies the Z80's program to address 0 and hands the machine over. With no Z80 there to take it, BASIC starts
    ///  again.
    /// </summary>
    [TestMethod]
    public void So08CopiesTheZ80sProgram()
    {
        (CocoMachine machine, _) = Boot(CocoModel.Cp400, disk: true);
        foreach (char character in "SO08\r") { machine.Bus.Keyboard.Type((byte)character); }
        Until(machine, () => machine.Processor.Registers.PC == 0xDF00 - 3);
        ReadOnlySpan<byte> rom = CocoTestRoms.CloneDiskBasic(CocoModel.Cp400).AsSpan(0x1DB2, 0x136);
        Enumerable.Range(0, rom.Length).Select(address => machine.Bus.Peek((ushort)address)).Should().Equal(rom.ToArray());
        machine.Run(4 * (ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).Should().StartWith("PROLOGICA BASIC DISCO");
    }

    /// <summary>
    ///  <c>diskBasic</c> gives a clone Tandy's Disk BASIC in place of its maker's.
    /// </summary>
    [TestMethod]
    public void DiskBasicPicksTandys()
    {
        using CocoDebugTarget own = Launch("cp400", ("diskController", true));
        own.Hardware().Single(row => row.Id == "disk").Value.Should().Be("WD1793, the CP 450's Disk BASIC");
        using CocoDebugTarget built = Launch("cp400", ("diskController", true), ("roms", "sdk"));
        built.Hardware().Single(row => row.Id == "disk").Value.Should().Be("WD1793, the CP 450's Disk BASIC");
        using CocoDebugTarget tandy = Launch("cp400", ("diskController", true), ("diskBasic", "1.1"));
        tandy.Hardware().Single(row => row.Id == "disk").Value.Should().Be("WD1793, Disk Extended Color BASIC 1.1");
        tandy.Basic.Should().BeSameAs(BasicDialect.ColorBasicWith(extended: true, disk: 11));
    }

    /// <summary>
    ///  What a clone lacks is refused by its name.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="name">The option.</param>
    /// <param name="value">Its value, as JSON.</param>
    /// <param name="message">What the refusal says.</param>
    [TestMethod]
    [TestCategory("Unit")]
    [DataRow("cp400", "colorBasic", "\"1.1\"", "A CP 400 has its own BASIC*")]
    [DataRow("microsep3", "extendedBasic", "\"1.1\"", "A Micro-SEP Model 3 has its own BASIC*")]
    [DataRow("cp400", "ramKilobytes", "32", "A CP 400 has 16 or 64 KB of RAM.")]
    [DataRow("mx1600", "ramKilobytes", "16", "An MX-1600 has 64 KB of RAM.")]
    [DataRow("microsep3", "ramKilobytes", "64", "A Micro-SEP Model 3 has 128 or 512 KB of RAM.")]
    [DataRow("cd6809", "lowercase", "true", "A CD-6809 has the MC6847, without lowercase.")]
    [DataRow("color64", "gime", "\"1987\"", "gime is a CoCo 3 option.")]
    public void RefusesWhatACloneLacks(string model, string name, string value, string message)
    {
        string folder = RomFolder();
        JsonObject args = new()
        {
            ["machine"] = "coco",
            ["model"] = model,
            ["romDirectory"] = folder,
            [name] = JsonNode.Parse(value)
        };

        Action launch = () =>
        {
            using CocoDebugTarget target = CocoDebugTarget.Launch(args);
        };

        try
        {
            launch.Should().Throw<ArgumentException>().WithMessage(message);
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The reserved words are the ROMs' tables in token order, a clone maker's Disk BASIC's among them.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="disk">Whether the disk controller is fitted.</param>
    [TestMethod]
    [DataRow(CocoModel.Cp400, false)]
    [DataRow(CocoModel.Cp400, true)]
    [DataRow(CocoModel.Mx1600, true)]
    [DataRow(CocoModel.Color64, true)]
    [DataRow(CocoModel.Cd6809, true)]
    [DataRow(CocoModel.Microsep1600, false)]
    [DataRow(CocoModel.Microsep1600, true)]
    public void WordsMatchTheRoms(CocoModel model, bool disk)
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot(model, disk);
        BasicDialect dialect = target.Basic ?? throw new AssertFailedException("the clone has a dialect");

        // Each set of words has an entry from $0120, ten bytes apart: Color, Extended and Disk BASIC's, and one the
        // Micro-SEP 1600 fills. The third is set by Disk BASIC and that machine alone.
        ushort[] entries = disk || model == CocoModel.Microsep1600 ? [0x0120, 0x012A, 0x0134, 0x013E] : [0x0120, 0x012A];
        dialect.Keywords.Should().Equal(entries.SelectMany(entry => Table(machine, entry)));
        dialect.Functions.Should().Equal(entries.SelectMany(entry => Table(machine, (ushort)(entry + 5))));
    }

    /// <summary>
    ///  The MX-1600's MEM shows 32,512 more than a Color Computer's, never as a negative number.
    /// </summary>
    [TestMethod]
    public void Mx1600sMemCountsTheUpperRam()
    {
        CocoMachine coco = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        coco.Run(3 * (ulong)CocoTiming.ClockHertz);
        (CocoMachine machine, _) = Boot(CocoModel.Mx1600);
        Free(machine).Should().Be(Free(coco) + 0x7F00);

        static int Free(CocoMachine machine)
        {
            CocoMachineTests.Type(machine, "CLS:PRINT MEM\r");
            return int.Parse(CocoMachineTests.Screen(machine).Split('\n')[0].Trim(), CultureInfo.InvariantCulture);
        }
    }

    /// <summary>
    ///  A line typed to the Micro-SEP 1600 is stored as its dialect stores it, with Color BASIC's tokens, and is listed
    ///  the same.
    /// </summary>
    /// <param name="line">The line.</param>
    [TestMethod]
    [DataRow("10 DESDE I=1 AL 10 INC 2:IMPRIM I;:SGTE")]
    [DataRow("10 SI A=1 LUEGO 20 OSINO IMPRIM \"NO:OSINO\":IR SUB 30")]
    [DataRow("10 DATOS UNO,IMPRIM,DOS:LEER A$'IMPRIM")]
    [DataRow("10 MIENTRAS A<3:A=A+1:MFIN:COM IMPRIM")]
    [DataRow("10 REPETIR:A=EVAL(\"2+3\"):HASTA BOTON(0)=1")]
    public void SpanishLinesAreStoredAsTheDialectStoresThem(string line)
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot(CocoModel.Microsep1600);
        BasicDialect dialect = target.Basic ?? throw new AssertFailedException("the machine has a dialect");
        dialect.Should().BeSameAs(BasicDialect.MicrosepBasic);
        CocoMachineTests.Type(machine, line + "\r");
        BasicProgram typed = BasicProgram.Read(dialect, target.BasicMemory);
        BasicProgram parsed = BasicProgram.Parse(line, dialect).Program ?? throw new AssertFailedException(line);
        typed.Lines.Should().HaveCount(1);
        Convert.ToHexString(typed.Lines[0].Tokens.Span).Should().Be(Convert.ToHexString(parsed.Lines[0].Tokens.Span));
        CocoMachineTests.Type(machine, "BPANT:LISTAR\r");
        machine.Run((ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).ReplaceLineEndings("").Should().Contain(line);
    }

    /// <summary>
    ///  With a disk controller the Micro-SEP 1600 starts in English, and <c>EXEC &amp;HF000</c> puts it into Spanish.
    /// </summary>
    [TestMethod]
    public void ExecBringsSpanishBackWithADisk()
    {
        (CocoMachine machine, _) = Boot(CocoModel.Microsep1600, disk: true);
        CocoMachineTests.Type(machine, "PRINT 1+2:EXEC&HF000\r");
        CocoMachineTests.Screen(machine).Should().StartWith("BASICO CINVESTAV-IPN 1.0");
        CocoMachineTests.Type(machine, "IMPRIM 3+4\r");
        CocoMachineTests.Screen(machine).ReplaceLineEndings("\n").Split('\n').Should().Contain(row => row.TrimEnd() == " 7");
        CocoMachineTests.Type(machine, "IMPRIM 1/0\r");
        CocoMachineTests.Screen(machine).Should().Contain("?DIVISION ENTRE CERO");
    }

    /// <summary>
    ///  After an ESC the Micro-SEP 1600 draws the text it prints on the graphics page, up to the line's end.
    /// </summary>
    [TestMethod]
    public void EscDrawsTextOnTheGraphicsPage()
    {
        (CocoMachine machine, _) = Boot(CocoModel.Microsep1600);
        CocoMachineTests.Type(machine, "10 MODO 4,1:PANTALLA 1:PBPANT:IMPRIM CAR$(27);\"A\"\r20 IR AL 20\r");
        CocoMachineTests.Type(machine, "CORRER\r");
        int page = machine.Bus.Peek(0xBA) << 8;
        int at = Enumerable.Range(page, 0x1800).First(address => machine.Bus.Peek((ushort)address) != 0);
        byte[] rows = [.. Enumerable.Range(0, 7).Select(row => machine.Bus.Peek((ushort)(at + (row * 32))))];
        Convert.ToHexString(rows).Should().Be("182442427E4242", "it is the ROM's A");
    }

    /// <summary>
    ///  Each statement is found at its start with its line, an error is seen at its routine, and the prompt follows it:
    ///  in the ROM, and in the copy in RAM the Micro-SEP Model 3 runs.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="disk">Whether the disk controller is fitted.</param>
    /// <param name="ram">Whether BASIC runs from RAM.</param>
    [TestMethod]
    [DataRow(CocoModel.Cp400, true, false)]
    [DataRow(CocoModel.Mx1600, false, false)]
    [DataRow(CocoModel.Color64, false, false)]
    [DataRow(CocoModel.Cd6809, true, false)]
    [DataRow(CocoModel.Microsep1600, false, false)]
    [DataRow(CocoModel.Microsep3, false, true)]
    public void StatementsAndErrorsAreSeen(CocoModel model, bool disk, bool ram)
    {
        (CocoMachine machine, CocoDebugTarget target) = Boot(model, disk);
        BasicRom rom = target.BasicRom ?? throw new AssertFailedException("the clone's BASIC has its hooks");
        (machine.Bus.Area(rom.Gone) == CocoMemoryArea.Ram).Should().Be(ram);
        target.InRom(rom.Gone).Should().BeTrue();
        target.InRom(0x3000).Should().BeFalse();

        CocoMachineTests.Type(machine, "10 A=5:B=1\r20 A=A/0\r");
        foreach (char character in model == CocoModel.Microsep1600 ? "CORRER\r" : "RUN\r")
        {
            machine.Bus.Keyboard.Type((byte)character);
        }

        List<int> lines = [];
        Until(machine, () =>
        {
            if (target.BasicStatementStart(machine.Processor.Registers.PC) is { } start) { lines.Add(start.Line); }
            return machine.Processor.Registers.PC == rom.Error;
        });

        lines.Should().Equal(10, 10, 20);
        target.BasicError().Should().Be((20, "?/0 ERROR", false));
        target.BasicCurrentLine.Should().Be(20);
        Until(machine, () => machine.Processor.Registers.PC == rom.Prompt);
    }

    /// <summary>
    ///  A program CSAVE wrote on a CoCo 2 loads and runs on each clone, in its own words on the Micro-SEP 1600, as the
    ///  tokens are the same.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(CocoModel.Cp400)]
    [DataRow(CocoModel.Mx1600)]
    [DataRow(CocoModel.Color64)]
    [DataRow(CocoModel.Cd6809)]
    [DataRow(CocoModel.Microsep1600)]
    [DataRow(CocoModel.Microsep3)]
    public void LoadsAColorComputersTape(CocoModel model)
    {
        CocoMachine coco = CocoMachineTests.Create(CocoModel.Coco2, 12, 11, 64);
        coco.Run(3 * (ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Type(coco, "10 FOR I=1 TO 3:PRINT I*7;:NEXT\r");
        CassetteImage tape = new();
        coco.Cassette.Record(tape, "tape.cas");
        CocoMachineTests.Type(coco, "CSAVE \"T\"\r");
        coco.Run(12 * (ulong)CocoTiming.ClockHertz);

        bool spanish = model == CocoModel.Microsep1600;
        (CocoMachine machine, _) = Boot(model);
        machine.Cassette.Play(tape, "tape.cas");
        CocoMachineTests.Type(machine, spanish ? "CCARGAR\r" : "CLOAD\r");
        machine.Run(12 * (ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Type(machine, spanish ? "LISTAR\r" : "LIST\r");
        CocoMachineTests.Type(machine, spanish ? "CORRER\r" : "RUN\r");
        machine.Run((ulong)CocoTiming.ClockHertz);
        CocoMachineTests.Screen(machine).Should()
            .Contain(spanish ? "10 DESDE I=1 AL 3:IMPRIM I*7" : "10 FOR I=1 TO 3:PRINT I*7")
            .And.Contain(" 7  14  21");
    }

    /// <summary>
    ///  The Micro-SEP 1600's own ROM is at <c>$F000-$FEFF</c> over a cartridge's, which has the rest of its space.
    /// </summary>
    [TestMethod]
    public void Microsep1600HasItsRomOverTheCartridge()
    {
        CocoRoms roms = CocoTestRoms.Load(CocoModel.Microsep1600);
        CocoMachine machine = new(new() { Model = CocoModel.Microsep1600 }, roms);
        CocoBus bus = machine.Bus;
        bus.Area(0xC000).Should().Be(CocoMemoryArea.None);
        bus.Area(0xF000).Should().Be(CocoMemoryArea.HighRom);
        byte[] pack = new byte[0x4000];
        pack.AsSpan().Fill(0x5A);
        bus.Cartridge = new(pack, autostart: false);
        bus.Area(0xEFFF).Should().Be(CocoMemoryArea.Cartridge);
        bus.Peek(0xEFFF).Should().Be(0x5A);
        bus.Peek(0xF000).Should().Be(roms.HighRom.Span[0]);
        bus.Peek(0xFEFF).Should().Be(roms.HighRom.Span[^1]);
        bus.Area(0xFF00).Should().Be(CocoMemoryArea.Io);
    }

    /// <summary>
    ///  A clone's ROMs do not go in a Color Computer, nor a CoCo 2's in the Micro-SEP 1600.
    /// </summary>
    [TestMethod]
    [TestCategory("Unit")]
    public void RomsMustSuitTheModel()
    {
        CocoRoms plain = CocoRoms.ForCoco12(new byte[0x2000], new byte[0x2000]);
        Action build = () => _ = new CocoMachine(new() { Model = CocoModel.Microsep1600 }, plain);
        build.Should().Throw<ArgumentException>().WithMessage("The ROMs are not this model's.*");
        CocoRoms high = CocoRoms.ForMicrosep1600(new byte[0x8000]);
        build = () => _ = new CocoMachine(new() { Model = CocoModel.Coco2 }, high);
        build.Should().Throw<ArgumentException>().WithMessage("The ROMs are not this model's.*");
        build = () => CocoRoms.ForMicrosep1600(new byte[0x4000]);
        build.Should().Throw<ArgumentException>().WithMessage("*32 KB*");
    }

    /// <summary>
    ///  A <c>basic</c> launch runs a program file: a breakpoint stops in a GOSUB with its frames, and an error stops.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="spanish">Whether BASIC's words are Spanish.</param>
    [TestMethod]
    [DataRow("cp400", false)]
    [DataRow("microsep1600", true)]
    [DataRow("microsep3", false)]
    public void LaunchesABasicProgram(string model, bool spanish)
    {
        string program = Path.Join(Path.GetTempPath(), $"retrocore-{Environment.ProcessId}-{Guid.NewGuid():N}.colorbasic.bas");
        File.WriteAllText(program, spanish
            ? "10 A=1:B$=\"HOLA\"\n20 DESDE I=1 AL 3:IR SUB 100:SGTE\n30 A=A/0\n100 A=A+I\n110 RETORNO\n"
            : "10 A=1:B$=\"OLA\"\n20 FOR I=1 TO 3:GOSUB 100:NEXT\n30 A=A/0\n100 A=A+I\n110 RETURN\n");

        try
        {
            using DapTestClient client = new();
            StartProgram(client, model, program, new JsonObject { ["line"] = 5 });
            client.Event("stopped").String("reason").Should().Be("breakpoint");
            JsonArray frames = client.Request("stackTrace", new() { ["threadId"] = 2 })["stackFrames"]?.AsArray()
                ?? throw new AssertFailedException("the BASIC thread has frames");

            frames.Should().HaveCount(2);
            frames[0]?["name"]?.ToString().Should().Be(spanish ? "110: RETORNO" : "110: RETURN");
            client.Request("evaluate", new()
            {
                ["expression"] = "A*10+I",
                ["frameId"] = frames[0]?["id"]?.GetValue<int>(),
                ["context"] = "watch"
            }).String("result").Should().Be("21");

            client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = program },
                ["breakpoints"] = new JsonArray()
            });

            client.Request("continue", new() { ["threadId"] = 2 });
            JsonObject stop = client.Event("stopped");
            stop.String("reason").Should().Be("exception");
            stop.String("description").Should().Contain("?/0 ERROR");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  The Micro-SEP 1600's words do what their tokens do for the debugger: a breakpoint's condition uses its
    ///  functions and operators, a loop started in a subroutine leaves the caller's frame in place, Step Out leaves the
    ///  subroutine, and <c>ALTO</c> is a STOP.
    /// </summary>
    [TestMethod]
    public void SpanishWordsDebugAsEnglishOnes()
    {
        string program = Path.Join(Path.GetTempPath(), $"retrocore-{Environment.ProcessId}-{Guid.NewGuid():N}.colorbasic.bas");
        File.WriteAllText(
            program,
            "10 B$=\"HOLA\"\n20 IR SUB 100\n30 ALTO\n100 DESDE I=1 AL 3\n110 A=A+I\n120 SGTE:RETORNO\n");

        try
        {
            using DapTestClient client = new();
            StartProgram(client, "microsep1600", program, new JsonObject
            {
                ["line"] = 5,
                ["condition"] = "LONG(B$)=4 \\Y NO I=1"
            });

            client.Event("stopped").String("reason").Should().Be("breakpoint");
            JsonArray frames = client.Request("stackTrace", new() { ["threadId"] = 2 })["stackFrames"]?.AsArray()
                ?? throw new AssertFailedException("the BASIC thread has frames");

            frames.Should().HaveCount(2);
            int? frame = frames[0]?["id"]?.GetValue<int>();
            string? Watch(string expression) => client.Request("evaluate", new()
            {
                ["expression"] = expression,
                ["frameId"] = frame,
                ["context"] = "watch"
            }).String("result");

            Watch("I").Should().Be("2");
            Watch("PENT(RAIZ(17))+EXAM(25)-EXAM(25)").Should().Be("4");
            Watch("IZQ$(B$,2)+DER$(B$,1)").Should().Contain("HOA");
            client.Request("setBreakpoints", new()
            {
                ["source"] = new JsonObject { ["path"] = program },
                ["breakpoints"] = new JsonArray()
            });

            client.Request("stepOut", new() { ["threadId"] = 2 });
            client.Event("stopped").String("reason").Should().Be("step");
            Watch("A").Should().Be("6");
            client.Request("continue", new() { ["threadId"] = 2 });
            client.Event("stopped").String("description").Should().Be("STOP in 30.");
        }
        finally
        {
            File.Delete(program);
        }
    }

    /// <summary>
    ///  The scan of a line in Spanish words finds its jumps, reads <c>DATOS</c> as text, and lists its own words.
    /// </summary>
    [TestMethod]
    [TestCategory("Unit")]
    public void SpanishLinesScanAsEnglishOnes()
    {
        const string Text = "10 SI A=1 LUEGO 20 OSINO IR AL 30\n20 DATOS UNO,DOS\n30 IR SUB 10\n";
        BasicSource source = BasicSource.Analyze(Text, BasicDialect.MicrosepBasic);
        source.Sites.Where(site => site.Kind == BasicSiteKind.LineReference).Select(site => (site.Via, site.Number))
            .Should().Equal(("THEN", 20), ("GOTO", 30), ("GOSUB", 10));

        source.Sites.Where(site => site.Kind == BasicSiteKind.Variable).Should().ContainSingle();
        BasicProgram program = BasicProgram.Parse(Text, BasicDialect.MicrosepBasic).Program
            ?? throw new AssertFailedException("the lines are BASIC's");

        program.ToText().ReplaceLineEndings("\n").Should().Be(Text);

        // GOSUB and GOTO are no words of its, so what follows them in a remark or data is no label; and a backslash ends
        // a name before its AND.
        const string Unread = "10 COM VER GOSUB INICIO\n20 DATOS GOTO MENU\n";
        BasicProgram.Parse(Unread, BasicDialect.MicrosepBasic).Diagnostics.Should().BeEmpty();
        BasicSource.Analyze("10 SI AA\\YBB LUEGO 10\n", BasicDialect.MicrosepBasic).Diagnostics.Should().BeEmpty();
    }

    /// <summary>
    ///  The Memory view's regions name the Micro-SEP 1600's own ROM where it is, and nothing below it.
    /// </summary>
    [TestMethod]
    public void RegionsNameTheMicrosepsRom()
    {
        (_, CocoDebugTarget target) = Boot(CocoModel.Microsep1600);
        target.Regions.Where(region => region.Start is >= 0xE000 and < 0xFF00)
            .Select(region => (region.Name, region.Start, region.Length))
            .Should().Equal(("No ROM mapped here", 0xE000, 0x1000), ("Spanish BASIC ROM", 0xF000, 0xF00));
    }

    // Launches a BASIC program with a breakpoint in it, stopping at errors and at STOP.
    private static void StartProgram(DapTestClient client, string model, string program, JsonObject breakpoint)
    {
        client.Request("initialize", []);
        JsonObject launch = Arguments(model);
        launch["basic"] = program;
        launch["stopOnEntry"] = false;
        launch["speed"] = "max";
        launch["sound"] = "off";
        client.Request("launch", launch);
        client.Request("setBreakpoints", new()
        {
            ["source"] = new JsonObject { ["path"] = program },
            ["breakpoints"] = new JsonArray(breakpoint)
        });

        client.Request("setExceptionBreakpoints", new() { ["filters"] = new JsonArray("basicErrors", "basicStop") });
        client.Request("configurationDone", []);
    }

    private static JsonObject Arguments(string model)
    {
        string? directory = CocoTestRoms.CloneDirectory(Model(model));
        return new()
        {
            ["machine"] = "coco",
            ["model"] = model,
            ["romDirectory"] = directory,
            ["roms"] = directory is null ? "sdk" : "auto"
        };
    }

    private static CocoModel Model(string model) => model switch
    {
        "cp400" => CocoModel.Cp400,
        "mx1600" => CocoModel.Mx1600,
        "color64" => CocoModel.Color64,
        "cd6809" => CocoModel.Cd6809,
        "microsep1600" => CocoModel.Microsep1600,
        _ => CocoModel.Microsep3
    };

    private static CocoDebugTarget Launch(string model, params (string Name, JsonNode Value)[] options)
    {
        JsonObject args = Arguments(model);
        foreach ((string name, JsonNode value) in options) { args[name] = value; }
        return CocoDebugTarget.Launch(args);
    }

    private static CocoArtifactColors Colors(string model, params (string Name, JsonNode Value)[] options)
    {
        using CocoDebugTarget target = Launch(model, options);
        return target.Machine.Configuration.ArtifactColors;
    }

    private static string[] Rows(CocoDebugTarget target) => target.Machine.Bus.TextRows();

    private static List<string> Table(CocoMachine machine, ushort entry)
    {
        List<string> words = [];
        string word = "";
        int address = (machine.Bus.Peek((ushort)(entry + 1)) << 8) | machine.Bus.Peek((ushort)(entry + 2));
        for (; words.Count < machine.Bus.Peek(entry); address++)
        {
            byte value = machine.Bus.Peek((ushort)address);
            word += (char)(value & 0x7F);
            if (value < 0x80) { continue; }
            words.Add(word);
            word = "";
        }

        return words;
    }

    private static (CocoMachine Machine, CocoDebugTarget Target) Boot(CocoModel model, bool disk = false)
    {
        CocoMachine machine = new(
            new() { Model = model },
            CocoTestRoms.Load(model),
            disk ? new CocoDiskController(CocoTestRoms.CloneDiskBasic(model)) : null);

        CocoDebugTarget target = new(machine);
        target.AddSdkModules(new DebugInfo(), Path.Join(AppContext.BaseDirectory, "Inputs", "Coco"));
        machine.Run(4 * (ulong)CocoTiming.ClockHertz);
        return (machine, target);
    }

    // Runs instruction by instruction, up to a minute of emulated time, until the condition holds between instructions.
    private static void Until(CocoMachine machine, Func<bool> condition)
    {
        ulong limit = machine.Processor.CycleCount + (60 * (ulong)CocoTiming.ClockHertz);
        while (machine.Processor.CycleCount < limit)
        {
            machine.StepCycle();
            if (machine.Processor.IsInstructionBoundary && condition()) { return; }
        }

        throw new AssertFailedException("The condition never held.");
    }
}
