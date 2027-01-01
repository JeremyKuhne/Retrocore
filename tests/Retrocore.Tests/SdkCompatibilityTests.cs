// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Language;
using Retrocore.Debug.Project;
using Retrocore.Hosting.Project;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Within a major version the SDK only adds: every value a target's build names, the tool's <c>RC_</c> defines and its
///  headers' equates and labels, historical names included, keeps its value, every macro a target's <c>.inc</c> headers
///  define keeps its parameters, and every memory map keeps its segment, load and high addresses and frees at least the memory
///  and zero page it did. <c>Baselines/Sdk1.txt</c> records SDK 1 so far; a change that adds updates it, and one that
///  changes a value or a macro's parameters, or takes memory back, is a fix listed in <c>sdk/1/CHANGELOG.md</c>.
/// </summary>
/// <remarks>
///  <para>
///   Set <c>RETROCORE_UPDATE_SDK_BASELINE=1</c> to rewrite the baseline from the SDK as it is; the run then fails, so
///   the variable cannot be left set unnoticed. Review the baseline's diff: a removed line is a broken promise unless
///   the change log says why.
///  </para>
/// </remarks>
[TestClass]
public sealed class SdkCompatibilityTests
{
    // Each environment but bare on every machine ProjectTarget pairs it with, but TRSDOS on the Model I and CP/M on the
    // Model 4P, which have no memory map, and bare only on each machine a machine.inc is for, with the headers it has
    // beside environment.inc: the Altair's and the IMSAI's 8080s have no cpu.inc; under CP/M the Kaypro, the Altair and
    // the IMSAI have no machine.inc, the Apple II's names its 6502 ROMs, and the TRS-80's refuses cpm, whose Model 4
    // system pages the ROM out.
    private static readonly (string Machine, string Environment, string? Headers)[] s_targets =
    [
        ("apple1", "bare", "cpu machine"),
        ("apple2-ii", "bare", "cpu machine"),
        ("apple2-iiplus", "bare", "cpu machine"),
        ("apple2-iie", "bare", "cpu machine"),
        ("apple2-iie-enhanced", "bare", "cpu machine"),
        ("apple3", "bare", "cpu machine"),
        ("pet2001-basic2", "bare", "cpu machine"),
        ("pet2001", "bare", "cpu machine"),
        ("pet4032", "bare", "cpu machine"),
        ("pet4032-business", "bare", "cpu machine"),
        ("c64", "bare", "cpu machine"),
        ("vic20", "bare", "cpu machine"),
        ("bbca", "bare", "cpu machine"),
        ("bbcb", "bare", "cpu machine"),
        ("trs80-model1-level2", "bare", "cpu machine"),
        ("trs80-model3", "bare", "cpu machine"),
        ("trs80-model4", "bare", "cpu machine"),
        ("coco1", "bare", "cpu machine"),
        ("coco2", "bare", "cpu machine"),
        ("coco3", "bare", "cpu machine"),
        ("ti99-4a", "bare", "cpu machine"),
        ("apple2gs", "bare", "cpu machine"),
        ("ibmpc", "bare", "cpu machine"),
        ("pcjr", "bare", "cpu machine"),
        ("tandy1000", "bare", "cpu machine"),
        ("apple1", "wozmon", "cpu machine"),
        ("apple2-ii", "dos33", "cpu machine"),
        ("apple2-iiplus", "dos33", "cpu machine"),
        ("apple2-iie", "dos33", "cpu machine"),
        ("apple2-iie-enhanced", "dos33", "cpu machine"),
        ("apple2-iiplus", "prodos", "cpu machine"),
        ("apple2-iie", "prodos", "cpu machine"),
        ("apple2-iie-enhanced", "prodos", "cpu machine"),
        ("apple3", "sos", "cpu machine"),
        ("pet2001-basic2", "basic", "cpu machine"),
        ("pet2001", "basic", "cpu machine"),
        ("pet4032", "basic", "cpu machine"),
        ("pet4032-business", "basic", "cpu machine"),
        ("c64", "basic", "cpu machine"),
        ("vic20", "basic", "cpu machine"),
        ("bbcb", "dfs", "cpu machine"),
        ("bbca", "dfs", "cpu machine"),
        ("apple2-ii", "cpm", "cpu"),
        ("apple2-iiplus", "cpm", "cpu"),
        ("apple2-iie", "cpm", "cpu"),
        ("apple2-iie-enhanced", "cpm", "cpu"),
        ("trs80-model4", "cpm", "cpu"),
        ("altair", "cpm", null),
        ("imsai", "cpm", null),
        ("sol20", "bare", "machine"),
        ("sol10", "bare", "machine"),
        ("sol20", "solos", "machine"),
        ("sol10", "solos", "machine"),
        ("kaypro2", "cpm", "cpu"),
        ("trs80-model1-level2", "level2", "cpu machine"),
        ("trs80-model3", "level2", "cpu machine"),
        ("trs80-model3", "trsdos", "cpu machine"),
        ("trs80-model4", "trsdos", "cpu machine"),
        ("trs80-model4p", "trsdos", "cpu"),
        ("coco1", "colorbasic", "cpu machine"),
        ("coco2", "colorbasic", "cpu machine"),
        ("coco3", "colorbasic", "cpu machine"),
        ("coco1", "diskbasic", "cpu machine"),
        ("coco2", "diskbasic", "cpu machine"),
        ("coco3", "diskbasic", "cpu machine"),
        ("ibmpc", "msdos", "cpu machine"),
        ("pcjr", "msdos", "cpu machine"),
        ("tandy1000", "msdos", "cpu machine"),
    ];

    // The constants the test adds to each target's source to ask which of the SDK's macros its headers define.
    private const string MacroProbe = "__RC_MACRO_";

    private const string Promise = "within SDK 1 a name keeps its value, a macro its parameters, and a map keeps its "
        + "segment, load and high addresses and frees at least the memory and zero page it did; a fix that changes one is "
        + "listed in sdk/1/CHANGELOG.md and the baseline updated (RETROCORE_UPDATE_SDK_BASELINE=1)";

    private string _folder = "";

    /// <summary>
    ///  Gets each test a folder of its own.
    /// </summary>
    [TestInitialize]
    public void Initialize()
    {
        _folder = Path.Join(Path.GetTempPath(), "retrocore-sdk-baseline-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(_folder);
    }

    /// <summary>
    ///  Removes the test's folder.
    /// </summary>
    [TestCleanup]
    public void Cleanup()
    {
        if (Directory.Exists(_folder)) { Directory.Delete(_folder, recursive: true); }
    }

    /// <summary>
    ///  Every name, macro and map the baseline records is still there with the same value, and the baseline lists what
    ///  the SDK has now, so an addition is recorded as it is made.
    /// </summary>
    [TestMethod]
    public void SdkOneOnlyAdds()
    {
        string root = RepositoryRoot();
        string path = Path.Join(root, "tests", "Retrocore.Tests", "Baselines", "Sdk1.txt");
        Dictionary<string, string> current = Current(root);
        if (Environment.GetEnvironmentVariable("RETROCORE_UPDATE_SDK_BASELINE") == "1")
        {
            IEnumerable<string> lines = current.OrderBy(pair => pair.Key, StringComparer.Ordinal).Select(pair => $"{pair.Key} = {pair.Value}");
            File.WriteAllLines(path, ["# SDK 1's names, macros and maps, which a change within the major keeps. See SdkCompatibilityTests.", .. lines]);
            Assert.Fail($"Rewrote {path}: review its diff, then run again without RETROCORE_UPDATE_SDK_BASELINE.");
        }

        Dictionary<string, string> baseline = [];
        foreach (string line in File.ReadAllLines(path))
        {
            if (line.Length == 0 || line.StartsWith('#')) { continue; }
            int equals = line.IndexOf(" = ", StringComparison.Ordinal);
            equals.Should().BePositive($"each line of {path} is a key, \" = \" and its value: {line}");
            baseline[line[..equals]] = line[(equals + 3)..];
        }

        List<string> broken = [];
        foreach ((string key, string value) in baseline)
        {
            if (!current.TryGetValue(key, out string? now))
            {
                broken.Add($"{key} is gone (was {value})");
            }
            else if (now != value && !(key.StartsWith("map ", StringComparison.Ordinal) && Grew(value, now)))
            {
                broken.Add($"{key} changed from {value} to {now}");
            }
        }

        string.Join(Environment.NewLine, broken).Should().BeEmpty(Promise);

        List<string> unrecorded = [];
        foreach ((string key, string value) in current)
        {
            if (!baseline.TryGetValue(key, out string? recorded) || recorded != value)
            {
                unrecorded.Add($"{key} = {value}");
            }
        }

        string.Join(Environment.NewLine, unrecorded).Should().BeEmpty("what the SDK adds is recorded in Baselines/Sdk1.txt (RETROCORE_UPDATE_SDK_BASELINE=1)");
    }

    /// <summary>
    ///  A map's baseline value is kept when the map is the same or only frees more: the same segment, load and high addresses,
    ///  and each free range and zero-page range the baseline lists within one of its ranges now.
    /// </summary>
    [TestMethod]
    public void MapsMayOnlyGrow()
    {
        const string Was = "load $0800 high - free $0800-$95FF zeroPage $06-$09 $FA";
        Grew(Was, Was).Should().BeTrue();
        Grew(Was, "load $0800 high - free $0300-$3FF $0800-$BFFF zeroPage $00-$0F $FA-$FD").Should().BeTrue();
        Grew(Was, "load $0800 high - free $0800-$8FFF zeroPage $06-$09 $FA").Should().BeFalse();
        Grew(Was, "load $0900 high - free $0800-$95FF zeroPage $06-$09 $FA").Should().BeFalse();
        Grew(Was, "load $0800 high $95FF free $0800-$95FF zeroPage $06-$09 $FA").Should().BeFalse();
        Grew(Was, "load $0800 high - free $0800-$95FF zeroPage $06-$08 $FA").Should().BeFalse();
        Grew(Was, "load $0800 high - free $0800-$95FF").Should().BeFalse();
        Grew("load $0800 high - free $0800-$95FF", Was).Should().BeTrue();
        Grew("segment $1000 load $0100 high - free $0100-$FDFF", "segment $0800 load $0100 high - free $0100-$FDFF").Should().BeFalse();
    }

    // What the SDK gives each target, and its maps, as "kind key = value" entries.
    private Dictionary<string, string> Current(string root)
    {
        Dictionary<string, string> entries = [];
        Dictionary<string, string> macros = Macros(root);
        string probes = string.Concat(macros.Keys.Select(macro => $"{MacroProbe}{macro} = .definedmacro({macro})\n"));
        foreach ((string machine, string environment, string? headers) in s_targets)
        {
            // CP/M runs on a Z80, a SoftCard's on the Apple II, and the Altair's 8080 is its catalog CPU.
            string cpu = environment == "cpm" && machine is not ("altair" or "imsai") ? "z80" : CatalogMachine.Find(machine)?.Cpu?.Name ?? "6502";
            string folder = Path.Join(_folder, $"{machine}-{environment}");
            Directory.CreateDirectory(folder);
            File.WriteAllText(Path.Join(folder, "retrocore.json"), $$"""
                { "sdk": "1", "cpu": "{{cpu}}", "sources": ["main.s"], "targets": { "t": { "machine": "{{machine}}", "environment": "{{environment}}" } } }
                """);

            string includes = string.Concat((headers ?? "").Split(' ', StringSplitOptions.RemoveEmptyEntries).Select(header => $".include <{header}.inc>\n"));
            File.WriteAllText(Path.Join(folder, "main.s"), $"{includes}.include <environment.inc>\n{probes}");
            AssemblyResult result = SourceAnalysis.Assemble(ProjectSources.RootFor(RetrocoreProject.Load(folder).Target("t")), _ => null).Result;
            result.Success.Should().BeTrue($"{machine}/{environment}'s headers assemble: {string.Join("; ", result.Diagnostics.Select(error => error.Message))}");
            // The linker's __BSS_ names say where the headers' output goes, and they emit none; they are not the SDK's.
            foreach ((string name, long value) in result.SymbolsWithHistoricalNames.Where(pair => !pair.Key.StartsWith("__BSS_", StringComparison.Ordinal)))
            {
                if (!name.StartsWith(MacroProbe, StringComparison.Ordinal))
                {
                    entries[$"name {machine}/{environment} {name}"] = "$" + value.ToString("X", CultureInfo.InvariantCulture);
                }
                else if (value != 0)
                {
                    string macro = name[MacroProbe.Length..];
                    entries[$"macro {machine}/{environment} {macro}"] = $"({macros[macro]})";
                }
            }
        }

        string environments = Path.Join(root, "sdk", "1", "environments");
        foreach (string map in Directory.EnumerateFiles(environments, "*.map.json", SearchOption.AllDirectories))
        {
            JsonNode node = JsonNode.Parse(File.ReadAllText(map)) ?? throw new InvalidDataException(map);
            string free = string.Join(' ', (node["free"]?.AsArray() ?? []).Select(range => $"{range?["start"]}-{range?["end"]}"));
            string zeroPage = string.Join(' ', (node["zeroPage"]?.AsArray() ?? []).Select(range => $"{range}"));
            string key = Path.GetRelativePath(environments, map).Replace('\\', '/');
            string segment = node["segment"] is { } given ? $"segment {given} " : "";
            entries[$"map {key}"] = $"{segment}load {node["load"] ?? "-"} high {node["high"] ?? "-"} free {free} zeroPage {zeroPage}".TrimEnd();
        }

        return entries;
    }

    // Each macro the SDK's .inc headers define, by its name, with its parameters as "a, b", whatever the spacing, a
    // comma after the name or a comment on the line. The name is read as .macro reads it; the parameters are only split
    // at their commas, as .macro checks them when a target includes the header. A name two headers define must take the
    // same parameters in each, which a target that includes either is promised.
    private static Dictionary<string, string> Macros(string root)
    {
        const string Directive = ".macro";
        Dictionary<string, string> macros = [];
        string sdk = Path.Join(root, "sdk", "1");
        foreach (string header in Directory.EnumerateFiles(sdk, "*.inc", SearchOption.AllDirectories))
        {
            foreach (string line in File.ReadLines(header))
            {
                string text = line.Split(';', 2)[0].Trim();
                if (!text.StartsWith(Directive, StringComparison.OrdinalIgnoreCase)
                    || (text.Length > Directive.Length && AssemblySyntax.IsWord(text[Directive.Length])))
                {
                    continue;
                }

                string rest = text[Directive.Length..].Trim();
                int length = AssemblySyntax.IdentifierSegmentLength(rest);
                length.Should().BePositive($"a .macro line names its macro: {header}: {line}");
                string name = rest[..length];
                string list = rest[length..].Trim();
                if (list.StartsWith(',')) { list = list[1..]; }
                string parameters = list.Trim().Length == 0 ? "" : string.Join(", ", list.Split(',').Select(parameter => parameter.Trim()));
                if (!macros.TryAdd(name, parameters))
                {
                    macros[name].Should().Be(parameters, $"each header that defines {name} gives it the same parameters ({header})");
                }
            }
        }

        return macros;
    }

    // Whether a map's value now keeps the baseline's segment, load and high addresses and frees at least the memory and zero
    // page it did: each range it had within one range it has now.
    private static bool Grew(string was, string now)
    {
        Dictionary<string, List<string>> before = ParseMap(was);
        Dictionary<string, List<string>> after = ParseMap(now);
        return before["segment"].SequenceEqual(after["segment"])
            && before["load"].SequenceEqual(after["load"])
            && before["high"].SequenceEqual(after["high"])
            && Within(before["free"], after["free"])
            && Within(before["zeroPage"], after["zeroPage"]);
    }

    // Each of a map's fields, "segment", "load", "high", "free" and "zeroPage", and the words after it.
    private static Dictionary<string, List<string>> ParseMap(string value)
    {
        Dictionary<string, List<string>> fields = new()
        {
            ["segment"] = [],
            ["load"] = [],
            ["high"] = [],
            ["free"] = [],
            ["zeroPage"] = []
        };

        List<string>? field = null;
        foreach (string word in value.Split(' ', StringSplitOptions.RemoveEmptyEntries))
        {
            if (fields.TryGetValue(word, out List<string>? named)) { field = named; }
            else { field?.Add(word); }
        }

        return fields;
    }

    // Whether each range in the first list is within one range of the second.
    private static bool Within(List<string> ranges, List<string> within)
    {
        List<(int Start, int End)> outer = [.. within.Select(ParseRange)];
        return ranges.Select(ParseRange).All(range => outer.Any(free => free.Start <= range.Start && range.End <= free.End));
    }

    // A "$start-$end" range, or a single "$address".
    private static (int Start, int End) ParseRange(string text)
    {
        string[] ends = text.Split('-');
        return (Address(ends[0]), Address(ends[^1]));
    }

    private static int Address(string text) =>
        int.Parse(text.TrimStart('$'), NumberStyles.HexNumber, CultureInfo.InvariantCulture);

    private static string RepositoryRoot()
    {
        string? root = AppContext.BaseDirectory;
        while (root is not null && !File.Exists(Path.Join(root, "Retrocore.slnx")))
        {
            root = Path.GetDirectoryName(root);
        }

        return root ?? throw new InvalidOperationException("The repository's root was not found.");
    }
}
