// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Acorn;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Cpc;
using Retrocore.Machines.JupiterAce;
using Retrocore.Machines.Msx;
using Retrocore.Machines.Osi;
using Retrocore.Machines.Spectrum;
using Retrocore.Machines.Ti99;
using Retrocore.Machines.Trs80;
using Retrocore.Machines.Trs80Model100;

namespace Retrocore.Tests;

/// <summary>
///  The ROMs of the machines that share the library's code for it (<see cref="LibraryRoms"/>), from Sinclair's to TI's.
/// </summary>
[TestClass]
public sealed class HomeComputerRomLibraryTests
{
    private const string Plus3 = """
        { "path": "<Roms/Spectrum/Plus3Editor.asm>" },
        { "path": "<Roms/Spectrum/Plus3Syntax.asm>", "place": "$4000" }
        """;

    private const string Cpc = """
        { "path": "<Roms/Cpc/Firmware/Firmware.asm>", "address": "$0000" },
        { "path": "<Roms/Cpc/Basic/Basic.asm>", "address": "$C000" }
        """;

    // SmartWriter's end is in the chip's second half, and EOS goes over the part before it.
    private const string Eos = """
        { "path": "<Roms/Coleco/SmartWriter.asm>", "place": "$A000" },
        { "path": "<Roms/Coleco/Eos.asm>", "address": "$E000" }
        """;

    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize() => _folder = Directory.CreateTempSubdirectory("retrocore-roms-").FullName;

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  Each machine has its own set when it chooses none, and so does what is connected to it.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="options">The launch's other options.</param>
    /// <param name="sets">The sets.</param>
    [TestMethod]
    [DataRow("zx81", "{}", "zx81-3")]
    [DataRow("zx81", """{ "model": "zx80" }""", "zx80")]
    [DataRow("zx81", """{ "model": "ts1000" }""", "ts1000")]
    [DataRow("zx81", """{ "model": "ts1500" }""", "ts1500")]
    [DataRow("zx81", """{ "roms": { "sets": { "zx81": "zx81-1" } } }""", "zx81-1")]
    [DataRow("spectrum", "{}", "spectrum-48")]
    [DataRow("spectrum", """{ "model": "16k", "interface1": true }""", "spectrum-48 zx-interface1-2")]
    [DataRow("spectrum", """{ "model": "128k", "interface1": true, "interface1Rom": 1 }""", "spectrum-128 zx-interface1-1")]
    [DataRow("spectrum", """{ "model": "plus2" }""", "spectrum-plus2")]
    [DataRow("spectrum", """{ "model": "plus2a" }""", "spectrum-plus3")]
    [DataRow("spectrum", """{ "model": "plus3" }""", "spectrum-plus3")]
    [DataRow("jupiterace", "{}", "jupiter-ace")]
    [DataRow("cpc", """{ "model": "464" }""", "cpc464")]
    [DataRow("cpc", """{ "model": "664" }""", "cpc664 cpc-amsdos")]
    [DataRow("cpc", """{ "model": "6128" }""", "cpc6128 cpc-amsdos")]
    [DataRow("coleco", "{}", "colecovision")]
    [DataRow("coleco", """{ "video": "pal" }""", "colecovision-pal")]
    [DataRow("adam", "{}", "adam-57")]
    [DataRow("trs80", "{}", "trs80-level2-13 trs80-characters-stock")]
    [DataRow("trs80", """{ "revision": "1.2", "lowercase": true }""", "trs80-level2-12 trs80-characters-kit")]
    [DataRow("trs80", """{ "rom": "level1" }""", "trs80-level1 trs80-characters-stock")]
    [DataRow("trs80-model3", "{}", "trs80-model3-c")]
    [DataRow("trs80-model3", """{ "rom": "level1" }""", "trs80-model3-level1")]
    [DataRow("trs80-model3", """{ "model": "4" }""", "trs80-model4")]
    [DataRow("trs80-model3", """{ "model": "4p" }""", "trs80-model4p")]
    [DataRow("trs80-model2", "{}", "trs80-model2-u54")]
    [DataRow("trs80-model2", """{ "model": "16", "roms": { "sets": { "trs80-model2": "trs80-model2-1" } } }""", "trs80-model2-1")]
    [DataRow("trs80-model100", "{}", "trs80-model100")]
    [DataRow("trs80-model100", """{ "model": "102" }""", "tandy102")]
    [DataRow("kaypro", "{}", "kaypro2")]
    [DataRow("kaypro", """{ "model": "4" }""", "kaypro4")]
    [DataRow("bbc", "{}", "bbc-mos-120 bbc-dnfs-120")]
    [DataRow("bbc", """{ "model": "bbca" }""", "bbc-mos-120")]
    [DataRow("msx", "{}", "svi728")]
    [DataRow("msx", """{ "model": "cx5m", "diskController": true }""", "cx5m msx-fscf351 msx-sfg05")]
    [DataRow("msx", """{ "model": "cx5m", "video": "ntsc", "fmUnit": false }""", "cx5mu")]
    [DataRow("msx", """{ "model": "nms8250" }""", "nms8250")]
    [DataRow("msx", """{ "model": "fsa1wx" }""", "fsa1wx")]
    [DataRow("msx", """{ "model": "fsa1st" }""", "fsa1st")]
    [DataRow("altair", """{ "diskController": true }""", "altair-dbl")]
    [DataRow("altair", """{ "proms": ["mdbl", "mbl", "hdbl"], "diskController": "northStar" }""", "altair-mdbl altair-mbl altair-hdbl north-star-mds-a")]
    [DataRow("sol20", "{}", "sol-solos")]
    [DataRow("sol20", """{ "diskController": "northStar" }""", "sol-solos north-star-mds-a")]
    [DataRow("sol20", """{ "diskController": "northStarDoubleDensity" }""", "sol-solos north-star-mds-a-d")]
    [DataRow("sol20", """{ "model": "sol10" }""", "sol-solos")]
    [DataRow("osi400", """{ "bootProm": true }""", "osi-65a osi-boot")]
    [DataRow("osi400", """{ "model": "6800" }""", "osi-68a")]
    [DataRow("osi400", """{ "model": "6800", "monitor": "68a2" }""", "osi-68a2")]
    [DataRow("ti99", """{ "diskController": true, "rs232Card": true, "pcodeCard": true, "speech": true }""", "ti99-4a ti99-disk ti99-rs232 ti99-pcode ti99-speech")]
    [DataRow("ti99", """{ "model": "99-4qi", "diskController": "corcomp" }""", "ti99-4qi ti99-corcomp-1989")]
    [DataRow("ti99", """{ "model": "99-4", "diskController": "myarc" }""", "ti99-4 ti99-myarc")]
    [DataRow("ti99", """{ "diskController": "myarc-hfdc" }""", "ti99-4a ti99-myarc-hfdc")]
    public void AMachineHasItsSets(string machine, string options, string sets)
    {
        JsonObject args = (JsonObject?)JsonNode.Parse(options) ?? [];
        DebugTargetBase target = Launch(machine, args);
        using IDisposable? made = target as IDisposable;
        string.Join(' ', target.RomSelections.Select(roms => roms.Set.Id)).Should().Be(sets);
        target.RomSelections.Where(roms => roms.Missing() is not null || roms.IsForOther).Should().BeEmpty();
        target.Hardware().Single(row => row.Id is "rom" or "proms" or "personality").Description.Should().Contain("ROM library");

        // The old way is as it was.
        args["roms"] = "sdk";
        DebugTargetBase old = Launch(machine, args);
        using IDisposable? oldMade = old as IDisposable;
        old.RomSelections.Should().BeEmpty();
    }

    /// <summary>
    ///  A machine whose ROMs are missing doesn't start, and one that is off is there all the same.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="options">The launch's other options.</param>
    /// <param name="names">What the message has.</param>
    [TestMethod]
    [DataRow("zx81", "{}", "*ZX81*zx81-3*zx81b.rom*")]
    [DataRow("spectrum", """{ "interface1": true }""", "*ZX Spectrum*spectrum.rom*")]
    [DataRow("jupiterace", "{}", "*Jupiter Ace*2 ROMs*rom-a.z1*")]
    [DataRow("cpc", "{}", "*CPC 6128*cpc6128.rom*")]
    [DataRow("coleco", "{}", "*ColecoVision*313_10031-4005_73108a.u2*")]
    [DataRow("adam", "{}", "*Adam*10 ROMs*")]
    [DataRow("trs80", "{}", "*Model I*rom-a_alt.z1*")]
    [DataRow("trs80-model3", "{}", "*Model III*8041364.u104*")]
    [DataRow("trs80-model2", "{}", "*Model II*u54.u11*")]
    [DataRow("trs80-model100", "{}", "*Model 100*m100rom.m12*")]
    [DataRow("kaypro", "{}", "*Kaypro II*81-149c.u47*")]
    [DataRow("bbc", "{}", "*BBC Micro*os12.rom*")]
    [DataRow("msx", "{}", "*SVI-728*728bios.rom*")]
    [DataRow("altair", """{ "startProm": "dbl" }""", "*Altair DBL*dbl.bin*")]
    [DataRow("sol20", "{}", "*Sol-20*solos.bin*")]
    [DataRow("osi400", "{}", "*Model 400*65A_FE00.bin*")]
    [DataRow("ti99", "{}", "*TI-99/4A*994a_rom_hb.u610*")]
    public void MissingRomsAreNamed(string machine, string options, string names)
    {
        JsonObject args = (JsonObject?)JsonNode.Parse(options) ?? [];
        LaunchRoms.WithPlaces(args, [new(Path: null, IsOn: false)]);
        JsonObject asked = (JsonObject)args.DeepClone();
        FluentActions.Invoking(() => Target(machine, asked)).Should().Throw<MissingRomsException>().WithMessage(names);

        LaunchRoms.AllowMissing(args);
        DebugTargetBase target = Target(machine, args);
        using IDisposable? made = target as IDisposable;
        target.RomSelections.Select(roms => roms.Missing()).Should().NotContainNulls();
    }

    /// <summary>
    ///  A machine that chooses a live ROM has its folder's source where the chip is, and the ROM differs from the SDK's
    ///  by what the folder changes.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="chip">The socket that the ROM is for.</param>
    /// <param name="sources">What it is built from.</param>
    /// <param name="defines">What the sources are given.</param>
    /// <param name="changed">The file that the folder changes.</param>
    /// <param name="old">What the file has, which <paramref name="text"/> takes the place of.</param>
    /// <param name="text">As many characters.</param>
    /// <param name="area">The memory area that the line is in, or null for any.</param>
    [TestMethod]
    [DataRow("spectrum", "spectrum-plus3/rom-01", Plus3, """{ "MODEL": 3 }""", "Roms/Spectrum/Plus3/Channels3.asm", "1987 Amstrad", "1987 Changed", SpectrumMemoryArea.Rom)]
    [DataRow("cpc", "cpc6128/system", Cpc, """{ "MODEL": 6128 }""", "Roms/Cpc/Firmware/Machine.asm", "128K Micro", "128K MICRO", CpcMemoryArea.Firmware)]
    [DataRow("coleco", "colecovision/os7", """{ "path": "<Roms/Coleco/Os7.asm>" }""", """{ "PAL": 0 }""", "Roms/Coleco/Os7.asm", "TURN GAME OFF", "TURN IT ALL O", ColecoMemoryArea.Rom)]
    [DataRow("adam", "adam/eos", Eos, "{}", "Roms/Coleco/Eos.asm", ".byte \"BLOCKS LEFT", ".byte \"BLOCKS FREE", null)]
    [DataRow("jupiterace", "jupiter-ace/low", """{ "path": "<Roms/JupiterAce/JupiterAce.asm>" }""", "{}", "Roms/JupiterAce/Keyboard.asm", "vhy65tgc", "vhy65tgC", JupiterAceMemoryArea.Rom)]
    [DataRow("trs80-model3", "trs80-model3/rom-a", """{ "path": "<Roms/Trs80/Model3.asm>" }""", "{}", "Roms/Trs80/Level2.asm", "Radio Shack Model III", "Radio Shack Model ???", Trs80Model3MemoryArea.Rom)]
    [DataRow("trs80-model100", "trs80-model100/rom", """{ "path": "<Roms/Trs80Model100/Model100.asm>", "cpu": "8085" }""", "{}", "Roms/Trs80Model100/Startup.asm", " 1983 Microsoft", " 1983 MICROSOFT", Trs80Model100MemoryArea.Rom)]
    [DataRow("kaypro", "kaypro2/monitor", """{ "path": "<Roms/Kaypro/Kaypro2.asm>" }""", "{}", "Roms/Kaypro/Kaypro2.asm", "I cannot read your diskette.", "I CANNOT read your diskette.", null)]
    [DataRow("bbc", "bbc-b/basic", """{ "path": "<Roms/Acorn/BbcBasic.asm>", "address": "$8000", "cpu": "6502" }""", "{}", "Roms/Acorn/Basic/Interpreter.asm", ".byte \"Missing ,\"", ".byte \"Missing .\"", BbcMemoryArea.PagedRom3)]
    [DataRow("msx", "svi728/bios", """{ "path": "<Roms/Msx/Msx.asm>" }""", """{ "MODEL": 0 }""", "Roms/Msx/Basic/Tables.asm", ".byte \"Syntax error", ".byte \"Syntax ERROR", MsxMemoryArea.Rom)]
    [DataRow("ti99", "ti99-4a/grom0", """{ "path": "<Roms/Ti99/Ti99Monitor.asm>", "cpu": "gpl" }""", "{}", "Roms/Ti99/Ti99Monitor.asm", "TEXAS INSTRUMENTS", "TEXAS INSTRUMENTs", Ti99GromArea.Grom)]
    [DataRow("ti99", "ti99-4a/grom1", """{ "path": "<Roms/Ti99/Ti99Basic.asm>", "cpu": "gpl", "address": "$2000" }""", "{}", "Roms/Ti99/Ti99Basic.asm", "TI BASIC READY", "TI BASIC ready", Ti99GromArea.Grom)]
    [DataRow("ti99", "ti99-4a/rom-even", """{ "path": "<Roms/Ti99/Ti99Console.asm>", "cpu": "tms9900" }""", "{}", "Roms/Ti99/Ti99Console.asm", ".byte \"az\"", ".byte \"AZ\"", Ti99MemoryArea.Rom)]
    [DataRow("altair", "altair-dbl/prom", """{ "path": "<Roms/Altair/Dbl.asm>", "cpu": "8080" }""", "{}", "Roms/Altair/Dbl.asm", "mvi a,PIA_STROBE", "mvi a,PIA_STROBE+1", null)]
    [DataRow("osi400", "osi400-6800-ff00/monitor", """{ "path": "<Roms/Osi/Monitor68A2.asm>", "cpu": "6800" }""", "{}", "Roms/Osi/Monitor68A2.asm", "cmpa #'F'", "cmpa #'E'", Osi400MemoryArea.Prom)]
    public void ALiveRomDebugsInItsOwnSource(
        string machine,
        string chip,
        string sources,
        string defines,
        string changed,
        string old,
        string text,
        Enum? area)
    {
        File.WriteAllText(Path.Join(_folder, RomProject.FileName), $$"""
            { "sdk": "1", "name": "mine", "cpu": "z80", "targets": { "rom": {
                "kind": "rom", "title": "Mine", "fits": ["{{chip}}"], "sources": [ {{sources}} ], "defines": {{defines}} } } }
            """);

        string path = Path.Join(_folder, changed);
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
        string[] lines = File.ReadAllLines(Path.Join(SdkModules.SdkDirectory, changed));
        int line = Array.FindIndex(lines, each => each.Contains(old, StringComparison.Ordinal));
        lines[line] = lines[line].Replace(old, text, StringComparison.Ordinal);
        File.WriteAllLines(path, lines);

        JsonObject Options() => machine switch
        {
            "spectrum" => new() { ["model"] = "plus3" },
            "altair" => new() { ["diskController"] = true },
            "osi400" => new() { ["model"] = "6800", ["monitor"] = "68a2" },
            _ => []
        };

        DebugTargetBase sdk = Launch(machine, Options());
        using IDisposable? usual = sdk as IDisposable;
        JsonObject args = Options();
        args["roms"] = JsonNode.Parse($$"""{ "chips": { "{{chip}}": { "sdk": "mine/rom" } } }""");
        DebugTargetBase target = Launch(machine, args);
        using IDisposable? made = target as IDisposable;

        string socket = chip[(chip.IndexOf('/') + 1)..];
        byte[] before = sdk.RomSelections[0].Read(socket);
        byte[] after = target.RomSelections[0].Read(socket);
        after.Zip(before).Count(pair => pair.First != pair.Second).Should().BeInRange(1, text.Length);

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        IEnumerable<Enum?> areas = debug.Modules
            .Where(module => module.Entries(Path.GetFullPath(path), line + 1).Any())
            .Select(module => module.Area);

        areas.Should().Equal(area);
        if (target is JupiterAceDebugTarget ace) { ace.Forth.Should().NotBeNull(); }
        sdk.AddSdkModules(new(), directory: null);
        (target.BasicRom?.Gone).Should().Be(sdk.BasicRom?.Gone);
        if (target is AdamDebugTarget)
        {
            // SmartWriter's source, for any area, has OS7's bytes at some of its addresses.
            List<Enum?> order = [.. debug.Modules.Select(module => module.Area)];
            order.IndexOf(AdamMemoryArea.Os7).Should().BeInRange(0, order.IndexOf(item: null));
        }
    }

    /// <summary>
    ///  The ZX Interface 1 has the set that the person made its default, unless the launch names a version, and a ROM of
    ///  another machine's that isn't there is named as missing.
    /// </summary>
    [TestMethod]
    public void TheInterfaceHasThePersonsDefault()
    {
        RetrocorePlaces places = DesktopUser.In(_folder).Places;
        RomCatalog.BuiltIn.TryGetSet("zx-interface1-1", out RomSet? first).Should().BeTrue();
        new RomSetFile(RomSetFile.For(places)).MakeDefault(first ?? throw new AssertFailedException("No set."), RomCatalog.BuiltIn);

        Interface1([]).Should().Be("zx-interface1-1");
        Interface1(new() { ["interface1Rom"] = 2 }).Should().Be("zx-interface1-2");

        JsonObject other = new() { ["roms"] = JsonNode.Parse("""{ "chips": { "spectrum/rom": "342-0303-A" } }""") };
        FluentActions.Invoking(() => Interface1(other)).Should().Throw<MissingRomsException>().WithMessage("*342-0303-A*");

        string Interface1(JsonObject args)
        {
            args["interface1"] = true;
            LaunchRoms.WithLibrary(args, places);
            using SpectrumDebugTarget target = SpectrumDebugTarget.Launch(args);
            return target.RomSelections[1].Set.Id;
        }
    }

    /// <summary>
    ///  An SDK folder's Jupiter Ace ROM runs without a name that the FORTH thread goes by, and compiling a program says which.
    /// </summary>
    [TestMethod]
    public void AnAceRomWithoutTheThreadsNamesRuns()
    {
        File.WriteAllText(Path.Join(_folder, RomProject.FileName), """
            { "sdk": "1", "name": "mine", "cpu": "z80", "targets": { "rom": {
                "kind": "rom", "title": "Mine", "fits": ["jupiter-ace/low"],
                "sources": [ { "path": "<Roms/JupiterAce/JupiterAce.asm>" } ] } } }
            """);

        // With another byte too, as the SDK's own names go with its bytes.
        string changed = Path.Join("Roms", "JupiterAce");
        Directory.CreateDirectory(Path.Join(_folder, changed));
        foreach (string file in Directory.GetFiles(Path.Join(SdkModules.SdkDirectory, changed), "*.asm"))
        {
            File.WriteAllText(
                Path.Join(_folder, changed, Path.GetFileName(file)),
                File.ReadAllText(file)
                    .Replace("AtAddress", "AtTheAddress", StringComparison.Ordinal)
                    .Replace("InputLineEnd", "InputEnd", StringComparison.Ordinal)
                    .Replace("vhy65tgc", "vhy65tgC", StringComparison.Ordinal));
        }

        using JupiterAceDebugTarget target = (JupiterAceDebugTarget)Launch("jupiterace", new()
        {
            ["roms"] = JsonNode.Parse("""{ "chips": { "jupiter-ace/low": { "sdk": "mine/rom" } } }""")
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);

        target.Forth.Should().BeNull();
        debug.Modules.Should().NotBeEmpty();
        string program = Path.Join(_folder, "program.fs");
        File.WriteAllText(program, ": hello 1 . ;\n");
        target.Invoking(each => each.Compile(program, directory: null, () => { }))
            .Should().Throw<ArgumentException>().WithMessage("*InputLineEnd*");
    }

    /// <summary>
    ///  A dump that a launch names by its option goes before the sets and chips that it chooses.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="option">The option.</param>
    /// <param name="size">The dump's size.</param>
    [TestMethod]
    [DataRow("kaypro", "rom", 2048)]
    [DataRow("trs80-model100", "rom", 32768)]
    [DataRow("sol20", "rom", 2048)]
    public void ANamedDumpGoesBeforeTheSets(string machine, string option, int size)
    {
        string dump = Path.Join(_folder, "mine.bin");
        File.WriteAllBytes(dump, new byte[size]);
        DebugTargetBase target = Launch(machine, new() { [option] = dump, ["roms"] = new JsonObject() });
        using IDisposable? made = target as IDisposable;
        target.RomSelections.Should().BeEmpty();
    }

    /// <summary>
    ///  A live ROM of the P-Code card's has the interpreter's source, also for the part that runs in the memory expansion.
    /// </summary>
    [TestMethod]
    public void ALivePcodeRomHasTheSourceInTheMemoryExpansion()
    {
        const string Interpreter = "Roms/Ti99/Ti99PcodeInterpreter.asm";
        File.WriteAllText(Path.Join(_folder, RomProject.FileName), $$"""
            { "sdk": "1", "name": "mine", "cpu": "tms9900", "targets": { "rom": {
                "kind": "rom", "title": "Mine", "fits": ["ti99-pcode/rom0"], "sources": [ { "path": "<{{Interpreter}}>" } ] } } }
            """);

        string path = Path.Join(_folder, Interpreter);
        Directory.CreateDirectory(Path.GetDirectoryName(path) ?? "");
        string text = File.ReadAllText(Path.Join(SdkModules.SdkDirectory, Interpreter));
        text.Should().Contain("\"NOGO\"");
        File.WriteAllText(path, text.Replace("\"NOGO\"", "\"NOPE\"", StringComparison.Ordinal));
        JsonObject args = new()
        {
            ["pcodeCard"] = true,
            ["roms"] = JsonNode.Parse("""{ "chips": { "ti99-pcode/rom0": { "sdk": "mine/rom" } } }""")
        };

        using Ti99DebugTarget target = (Ti99DebugTarget)Launch("ti99", args);

        DebugInfo debug = new();
        target.AddSdkModules(debug, directory: null);
        AreasOf(".byte \"NOPE\"").Should().Equal(Ti99MemoryArea.PcodeDsr);
        AreasOf("mov  R11, @StartReturn").Should().Equal(Ti99MemoryArea.LowExpansion);

        IEnumerable<Enum?> AreasOf(string code)
        {
            int line = Array.FindIndex(File.ReadAllLines(path), each => each.Contains(code, StringComparison.Ordinal));
            return debug.Modules
                .Where(module => module.Entries(Path.GetFullPath(path), line + 1).Any())
                .Select(module => module.Area);
        }
    }

    /// <summary>
    ///  A launch without a model, whose ROM is the Tandy 102's, is a Tandy 102, as it is when <c>rom</c> names that ROM.
    /// </summary>
    [TestMethod]
    public void TheRomTellsTheModel100sModel()
    {
        JsonObject args = new() { ["roms"] = JsonNode.Parse("""{ "chips": { "trs80-model100/rom": "m102rom" } }""") };
        using Trs80Model100DebugTarget target = (Trs80Model100DebugTarget)Launch("trs80-model100", args);
        target.Hardware().Single(row => row.Id == "model").Name.Should().Be("Tandy 102");
    }

    /// <summary>
    ///  A Sol with a dump of another personality module still has its disk controller's PROM from the library.
    /// </summary>
    [TestMethod]
    public void ASolsDumpLeavesItsControllerTheLibrarys()
    {
        string dump = Path.Join(_folder, "mine.bin");
        File.WriteAllBytes(dump, new byte[2048]);
        using SolDebugTarget target = (SolDebugTarget)Launch(
            "sol20",
            new() { ["rom"] = dump, ["diskController"] = "northStar", ["roms"] = new JsonObject() });

        target.RomSelections.Should().ContainSingle().Which.Set.Id.Should().Be("north-star-mds-a");
        target.Hardware().Single(row => row.Id == "personality").Value.Should().NotContain("MDS-A");
    }

    /// <summary>
    ///  A machine whose ROMs don't come from the library refuses its sets and chips.
    /// </summary>
    [TestMethod]
    public void AMachineWithoutTheLibraryRefusesSets() =>
        FluentActions.Invoking(() => PetDebugTarget.Launch(new() { ["roms"] = new JsonObject() }))
            .Should().Throw<ArgumentException>().WithMessage("roms must be*");

    /// <summary>
    ///  The Panasonic MSXs start their built-in programs only from a ROM that has them, which the person chooses.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="size">The ROM's size.</param>
    [TestMethod]
    [DataRow("fsa1wx", 0x20_0000)]
    [DataRow("fsa1st", 0x40_0000)]
    public void TheProgramSwitchNeedsTheirRom(string model, int size)
    {
        JsonObject args = new() { ["model"] = model, ["programSwitch"] = true };
        FluentActions.Invoking(() => Launch("msx", args)).Should().Throw<MissingRomsException>().WithMessage("*firmware socket*");

        JsonObject mayMiss = (JsonObject)args.DeepClone();
        LaunchRoms.AllowMissing(mayMiss);
        using (Launch("msx", mayMiss) as IDisposable) { }

        string dump = Path.Join(_folder, "firmware.rom");
        File.WriteAllBytes(dump, new byte[size]);
        args["roms"] = JsonNode.Parse($$"""{ "chips": { "{{model}}/firmware": { "file": {{JsonValue.Create(dump).ToJsonString()}} } } }""");
        using MsxDebugTarget target = (MsxDebugTarget)Launch("msx", args);
        target.HasPrograms.Should().BeTrue();
    }

    private DebugTargetBase Launch(string machine, JsonObject args)
    {
        LaunchRoms.WithPlaces(args, [new(_folder), new(Path: null)]);
        return Target(machine, args);
    }

    private static DebugTargetBase Target(string machine, JsonObject args) => machine switch
    {
        "zx81" => Zx81DebugTarget.Launch(args),
        "spectrum" => SpectrumDebugTarget.Launch(args),
        "jupiterace" => JupiterAceDebugTarget.Launch(args),
        "cpc" => CpcDebugTarget.Launch(args),
        "coleco" => ColecoDebugTarget.Launch(args),
        "trs80" => Trs80DebugTarget.Launch(args),
        "trs80-model3" => Trs80Model3DebugTarget.Launch(args),
        "trs80-model2" => Trs80Model2DebugTarget.Launch(args),
        "trs80-model100" => Trs80Model100DebugTarget.Launch(args),
        "kaypro" => KayproDebugTarget.Launch(args),
        "bbc" => BbcDebugTarget.Launch(args),
        "msx" => MsxDebugTarget.Launch(args),
        "altair" => AltairDebugTarget.Launch(args),
        "sol20" => SolDebugTarget.Launch(args),
        "osi400" => (DebugTargetBase)Osi400Launch.Launch(args),
        "ti99" => Ti99DebugTarget.Launch(args),
        _ => AdamDebugTarget.Launch(args)
    };
}
