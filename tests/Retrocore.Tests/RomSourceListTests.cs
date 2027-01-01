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

    private static readonly string s_root = RepositoryRoot();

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
            foreach (Match include in Include().Matches(File.ReadAllText(Path.Join(s_root, file))))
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

    private static string RepositoryRoot()
    {
        string? folder = AppContext.BaseDirectory;
        while (folder is not null && !File.Exists(Path.Join(folder, "Retrocore.slnx")))
        {
            folder = Path.GetDirectoryName(folder);
        }

        return folder ?? throw new DirectoryNotFoundException("The tests run outside the repository.");
    }

    // The sources that ship beside the hosts or could, with forward slashes from the repository's root.
    private static IEnumerable<string> Sources() =>
        Files("src", "*").Where(file => Source().IsMatch(file) && !file.Contains("/Symbols/", StringComparison.Ordinal));

    private static IEnumerable<string> Files(string folder, string pattern) => Directory
        .EnumerateFiles(Path.Join(s_root, folder), pattern, SearchOption.AllDirectories)
        .Select(path => Path.GetRelativePath(s_root, path).Replace('\\', '/'))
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
            string path = FromSdk(Path.GetRelativePath(s_root, Path.GetFullPath(Path.Join(s_root, folder, name))).Replace('\\', '/'));
            if (File.Exists(Path.Join(s_root, path))) { return path; }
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
        XElement project = XElement.Load(Path.Join(s_root, "sdk", "RomSources.props"));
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

    [GeneratedRegex("""^src/Retrocore\.Machines\.(\w+)/Roms/(.*)$""")]
    private static partial Regex Machine();

    [GeneratedRegex("""^[ \t]*\.?include[ \t]+[<"]([^>"]+)[>"]""", RegexOptions.IgnoreCase | RegexOptions.Multiline)]
    private static partial Regex Include();
}
