// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Roms;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Cpc;
using Retrocore.Machines.JupiterAce;
using Retrocore.Machines.Spectrum;

namespace Retrocore.Tests;

/// <summary>
///  The ROMs of Sinclair's machines, the Jupiter Ace, the Amstrad CPC, the ColecoVision and the Adam from the ROM library
///  (<see cref="LibraryRoms"/>).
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
    public void AMachineHasItsSets(string machine, string options, string sets)
    {
        JsonObject args = (JsonObject?)JsonNode.Parse(options) ?? [];
        DebugTargetBase target = Launch(machine, args);
        using IDisposable? made = target as IDisposable;
        string.Join(' ', target.RomSelections.Select(roms => roms.Set.Id)).Should().Be(sets);
        target.RomSelections.Where(roms => roms.Missing() is not null || roms.IsForOther).Should().BeEmpty();
        target.Hardware().Single(row => row.Id == "rom").Description.Should().Contain("ROM library");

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

        JsonObject Options() => machine == "spectrum" ? new() { ["model"] = "plus3" } : [];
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
        _ => AdamDebugTarget.Launch(args)
    };
}
