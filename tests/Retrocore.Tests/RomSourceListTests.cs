// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;
using System.Xml.Linq;

namespace Retrocore.Tests;

/// <summary>
///  Checks <c>sdk/RomSources.props</c>, which says of each ROM whether its source ships or only its symbols.
/// </summary>
[TestClass]
public partial class RomSourceListTests
{
    private const string Shared = "RomShared";

    private static readonly Lazy<string> s_root = new(() =>
        FindRoot() ?? throw new DirectoryNotFoundException("The tests run outside the repository."));

    /// <summary>
    ///  Every source of a ROM or a program is listed, and once.
    /// </summary>
    [TestMethod]
    public void EverySourceIsListedOnce()
    {
        (string Name, string Ships, Regex Files)[] list = Read();
        string[] problems = [.. from file in Sources()
            let names = list.Where(entry => entry.Files.IsMatch(file)).Select(entry => entry.Name).Distinct().ToArray()

            // A shared file is under a ROM's folder in some cases, and is taken from the ROM's files.
            let count = names.Contains(Shared) ? 1 : names.Length
            where count != 1
            select count == 0 ? $"{file} isn't listed." : $"{file} is listed for {string.Join(" and ", names)}."];

        string.Join("\n", problems.Distinct()).Should().BeEmpty();
    }

    /// <summary>
    ///  Every entry that ships as source has files, and every one is set to <c>source</c> or <c>symbols</c>.
    /// </summary>
    [TestMethod]
    public void EveryEntryHasFiles()
    {
        string[] sources = [.. Sources()];
        Read().Select(entry => entry.Ships).Distinct().Should().BeSubsetOf(["always", "source", "symbols"]);
        Read().Where(entry => entry.Ships == "source" && !sources.Any(entry.Files.IsMatch)).Select(entry => entry.Name).Should().BeEmpty();
    }

    /// <summary>
    ///  What ships never includes a file that doesn't: not the SDK's headers and the symbol files, which always ship, nor the
    ///  source of a ROM that is listed to ship.
    /// </summary>
    [TestMethod]
    public void WhatShipsIncludesOnlyWhatShips()
    {
        (string Name, string Ships, Regex Files)[] list = Read();
        Dictionary<string, (string Name, string Ships)> owners = Sources().ToDictionary(
            file => file,
            file => list.Where(entry => entry.Files.IsMatch(file)).OrderBy(entry => entry.Name != Shared).Select(entry => (entry.Name, entry.Ships)).FirstOrDefault(("", "")));

        // The headers and the symbol files ship whatever a ROM is listed as, so they can only include what is shared.
        IEnumerable<string> always = Files("sdk", "*.inc").Concat(Files("src", "*.asm").Where(file => file.Contains("/Symbols/", StringComparison.Ordinal)));
        List<string> problems = [];
        foreach (string file in always.Concat(owners.Keys))
        {
            (string Name, string Ships) from = owners.GetValueOrDefault(file, (Shared, "always"));
            if (from.Ships == "symbols") { continue; }
            foreach (Match include in Include().Matches(File.ReadAllText(Path.Join(s_root.Value, file))))
            {
                if (Resolve(file, include.Groups[1].Value) is not { } target
                    || !owners.TryGetValue(target, out (string Name, string Ships) to)
                    || to.Name == from.Name
                    || to.Name == Shared)
                {
                    continue;
                }

                if (from.Name == Shared)
                {
                    problems.Add($"{file} always ships, and includes {target} of {to.Name}.");
                }
                else if (to.Ships == "symbols")
                {
                    problems.Add($"{from.Name} has to be symbols too: {file} includes {target} of {to.Name}.");
                }
            }
        }

        string.Join("\n", problems.Distinct()).Should().BeEmpty();
    }

    /// <summary>
    ///  A ROM's source is out when the list has it as <c>symbols</c> and its files aren't in the repository.
    /// </summary>
    [TestMethod]
    public void OnlyASymbolsEntryWithoutFilesIsOut()
    {
        IsOut("symbols", "src/A.asm", ["src/B.asm"]).Should().BeTrue();
        IsOut("symbols", "src/B.asm", ["src/B.asm"]).Should().BeFalse();
        IsOut("source", "src/A.asm", ["src/B.asm"]).Should().BeFalse();
    }

    /// <summary>
    ///  Gets whether the repository has no source of some ROM in the list.
    /// </summary>
    /// <returns>Whether it has none; false outside the repository.</returns>
    internal static bool LacksSources()
    {
        if (FindRoot() is null) { return false; }
        string[] sources = [.. Sources()];
        return Read().Any(entry => IsOut(entry.Ships, entry.Files, sources));
    }

    /// <summary>
    ///  Gets whether the repository has every source that a message names. One named without its family's folder counts as
    ///  there when any family has a file of the name, so the test fails rather than hides a fault.
    /// </summary>
    /// <param name="message">The message.</param>
    /// <returns>Whether it has them; false for a message that names none.</returns>
    internal static bool HasNamed(string message)
    {
        // By the path in the SDK or the repository where the message has one, as families have files of the same name.
        string[] named = [.. SourceName().Matches(message).Select(match => $"/{match.Value.Replace('\\', '/')}")];
        string[] there = [.. Sources().SelectMany(file => new[] { $"/{file}", $"/{ToSdk(file)}" })];
        return named.Length != 0 && named.All(name => there.Any(file => file.EndsWith(name, StringComparison.Ordinal)));
    }

    /// <summary>
    ///  A message about a source that the repository has is told from one about a source that it hasn't.
    /// </summary>
    [TestMethod]
    public void TheSourceAMessageNamesIsLookedFor()
    {
        // These ship whatever a ROM is listed as.
        HasNamed("has no source of it (Roms/Osi/Hardware.asm). Put").Should().BeTrue();
        HasNamed(@"Could not find file 'C:\App\Sdk\Roms\Osi\Hardware.asm'").Should().BeTrue();
        HasNamed("Include source 'Apple3Equates.asm' was not found").Should().BeTrue();
        HasNamed("has no source of it (Roms/Osi/Apple3Equates.asm). Put").Should().BeFalse();
        HasNamed("The Apple IIe is missing 3 ROMs.").Should().BeFalse();
    }

    private static bool IsOut(string ships, string files, string[] sources) => IsOut(ships, Pattern(files, exclude: null), sources);

    private static bool IsOut(string ships, Regex files, string[] sources) => ships == "symbols" && !sources.Any(files.IsMatch);

    private static string? FindRoot()
    {
        string? folder = AppContext.BaseDirectory;
        while (folder is not null && !File.Exists(Path.Join(folder, "Retrocore.slnx")))
        {
            folder = Path.GetDirectoryName(folder);
        }

        return folder;
    }

    // The sources that ship beside the hosts or could, with forward slashes from the repository's root.
    private static IEnumerable<string> Sources() =>
        Files("src", "*").Where(file => Source().IsMatch(file) && !file.Contains("/Symbols/", StringComparison.Ordinal));

    private static IEnumerable<string> Files(string folder, string pattern) => Directory
        .EnumerateFiles(Path.Join(s_root.Value, folder), pattern, SearchOption.AllDirectories)
        .Select(path => Path.GetRelativePath(s_root.Value, path).Replace('\\', '/'))
        .Where(path => !path.Contains("/obj/", StringComparison.Ordinal));

    // A file that an include names: from the including file's folder, or one over it, or from the SDK's folder.
    private static string? Resolve(string from, string name)
    {
        if (name.StartsWith("Roms/", StringComparison.Ordinal))
        {
            string[] parts = name.Split('/', 3);
            return $"src/Retrocore.Machines.{parts[1]}/Roms/{parts[^1]}";
        }

        // In the SDK's folder, each family's sources are beside the others'.
        string layout = ToSdk(from);
        for (string? folder = Path.GetDirectoryName(layout); !string.IsNullOrEmpty(folder); folder = Path.GetDirectoryName(folder))
        {
            string path = FromSdk(Path.GetRelativePath(s_root.Value, Path.GetFullPath(Path.Join(s_root.Value, folder, name))).Replace('\\', '/'));
            if (File.Exists(Path.Join(s_root.Value, path))) { return path; }
        }

        return null;
    }

    private static string ToSdk(string path)
    {
        path = path.Replace("src/Retrocore.Basic/Roms/", "Roms/", StringComparison.Ordinal);
        return Machine().Replace(path, "Roms/$1/$2");
    }

    private static string FromSdk(string path)
    {
        if (path.StartsWith("Roms/Microsoft6502Basic/", StringComparison.Ordinal))
        {
            return $"src/Retrocore.Basic/{path}";
        }

        string[] parts = path.Split('/', 3);
        return parts is ["Roms", _, _] ? $"src/Retrocore.Machines.{parts[1]}/Roms/{parts[2]}" : path;
    }

    private static (string Name, string Ships, Regex Files)[] Read()
    {
        XElement project = XElement.Load(Path.Join(s_root.Value, "sdk", "RomSources.props"));
        return
        [
            .. from item in project.Descendants()
                where item.Name.LocalName is Shared or "RomSource" && item.Attribute("Include") is not null
                let name = item.Name.LocalName == Shared ? Shared : (string?)item.Attribute("Rom") ?? ""
                let ships = item.Name.LocalName == Shared ? "always" : (string?)item.Attribute("Ships") ?? ""
                select (name, ships, Pattern((string?)item.Attribute("Include") ?? "", (string?)item.Attribute("Exclude")))
        ];
    }

    private static Regex Pattern(string include, string? exclude)
    {
        return new($"^{(exclude is null ? "" : $"(?!{All(exclude)}$)")}{All(include)}$");

        static string All(string globs) => $"(?:{string.Join('|', globs.Split(';').Select(One))})";

        static string One(string glob)
        {
            string path = glob.Replace("$(RetrocoreMachines)", "src/Retrocore.Machines.", StringComparison.Ordinal);
            path = path.Replace("$(RetrocoreSources)", "src/", StringComparison.Ordinal);
            string pattern = Regex.Escape(path).Replace(@"\*\*", ".*", StringComparison.Ordinal);
            return pattern.Replace(@"\*", "[^/]*", StringComparison.Ordinal);
        }
    }

    [GeneratedRegex("""^src/(Retrocore\.(Machines\.\w+|Basic)/Roms/.*\.(asm|mac|cfg)|Retrocore\.Basic/Roms/.*|Retrocore\.Pascal/(Pcode\.asm|Sdk/.*))$""")]
    private static partial Regex Source();

    [GeneratedRegex("""(Roms[/\\]([\w.-]+[/\\])+)?[\w.-]+\.(asm|mac|cfg)\b""")]
    private static partial Regex SourceName();

    [GeneratedRegex("""^src/Retrocore\.Machines\.(\w+)/Roms/(.*)$""")]
    private static partial Regex Machine();

    [GeneratedRegex("""^[ \t]*\.?include[ \t]+[<"]([^>"]+)[>"]""", RegexOptions.IgnoreCase | RegexOptions.Multiline)]
    private static partial Regex Include();
}
