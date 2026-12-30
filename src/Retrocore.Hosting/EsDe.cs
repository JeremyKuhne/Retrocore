// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Catalog;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Xml;
using System.Xml.Linq;

namespace Retrocore.Hosting;

/// <summary>
///  ES-DE, a program that lists games and starts each in its emulator, as it is on this PC, and Retrocore's place among
///  its emulators.
/// </summary>
/// <remarks>
///  <para>
///   ES-DE's own list of systems comes with it, and is never changed here. A person's own list, in the
///   <c>custom_systems</c> folder of ES-DE's data, takes the place of each system it names, with all its emulators. So
///   Retrocore's command goes into a copy of the system there, or into the person's own entry when there is one, and a
///   system's first command is its default emulator. (ES-DE's INSTALL.md, "es_systems.xml".)
///  </para>
///  <para>
///   A copy starts with a comment that has a hash of it, so removing Retrocore takes away what it added and leaves what
///   the person changed since.
///  </para>
/// </remarks>
internal sealed partial class EsDe
{
    /// <summary>
    ///  The name Retrocore has among a system's emulators.
    /// </summary>
    internal const string Label = "Retrocore";

    // Its files are written as UTF-8, whatever they were.
    private const string Declaration = "<?xml version=\"1.0\"?>";

    private const string Marker = "Copied by Retrocore from ES-DE's own list, to add Retrocore to its emulators: ";

    // What a person's own single command, which needs no name until there is a second, is called beside Retrocore's.
    private const string OtherLabel = "Other Emulator";

    // The systems, by ES-DE's names, and the machines their games start in: the first unless a file says it is for
    // another of them.
    private static readonly (string System, string Models)[] s_systems =
    [
        ("adam", "adam"),
        ("amstradcpc", "cpc6128,cpc464"),
        ("apple2", "apple2-iie-enhanced"),
        ("apple2gs", "apple2gs"),
        ("atari800", "atari800xl"),
        ("atarist", "atarist"),
        ("atarixe", "atari130xe"),
        ("bbcmicro", "bbcb"),
        ("c64", "c64"),
        ("coco", "coco2"),
        ("colecovision", "colecovision"),
        ("dragon32", "dragon32"),
        ("macintosh", "macplus,macsefdhd"),
        ("msx", "msx"),
        ("msx1", "msx"),
        ("msx2", "nms8250"),
        ("msxturbor", "fsa1st"),
        ("pc", "ibmpc"),
        ("tanodragon", "tano64"),
        ("ti99", "ti99-4a"),
        ("trs-80", "trs80-model1-level2,trs80-model3"),
        ("vic20", "vic20"),
        ("zx81", "zx81"),
        ("zxspectrum", "spectrum,spectrum128,spectrumplus3"),
    ];

    private readonly string _bundled;
    private readonly string _data;
    private readonly string _defaultGames;

    // The folder its program itself is in, and the person's home folder, as ES-DE's %ESPATH% and ~ are.
    private readonly string _program;
    private readonly string _home;

    private EsDe(string folder, string program, string home, string bundled, string data, string defaultGames)
    {
        Folder = folder;
        _program = program;
        _home = home;
        _bundled = bundled;
        _data = data;
        _defaultGames = defaultGames;
    }

    /// <summary>
    ///  Gets the folder ES-DE is in: its program's, or on a Mac the app, and on Linux its shared files'.
    /// </summary>
    internal string Folder { get; }

    /// <summary>
    ///  Gets the person's own list of systems, which need not exist.
    /// </summary>
    internal string CustomFile => Path.Join(_data, "custom_systems", "es_systems.xml");

    /// <summary>
    ///  Finds ES-DE where its installer puts it.
    /// </summary>
    /// <returns>It, or null when it is not there.</returns>
    internal static EsDe? Find()
    {
        string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        string[] places = OperatingSystem.IsWindows()
            ? [Path.Join(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "ES-DE")]
            : OperatingSystem.IsMacOS()
                ? ["/Applications/ES-DE.app", Path.Join(home, "Applications", "ES-DE.app")]
                : ["/usr/share/es-de", "/usr/local/share/es-de"];

        return places.Select(place => At(place, home)).FirstOrDefault(found => found is not null);
    }

    /// <summary>
    ///  Gets the ES-DE in a folder.
    /// </summary>
    /// <param name="folder">The folder it is in, as <see cref="Folder"/>.</param>
    /// <param name="home">The person's home folder, which has ES-DE's data unless it is a portable one.</param>
    /// <returns>It, or null when the folder has none.</returns>
    internal static EsDe? At(string folder, string home)
    {
        bool isMacApp = folder.EndsWith(".app", StringComparison.OrdinalIgnoreCase);
        string resources = isMacApp ? Path.Join(folder, "Contents", "Resources", "resources") : Path.Join(folder, "resources");
        string program = isMacApp
            ? Path.Join(folder, "Contents", "MacOS")
            : folder.EndsWith("/share/es-de", StringComparison.Ordinal) ? Path.GetFullPath("../../bin", folder) : folder;

        string system = OperatingSystem.IsWindows() ? "windows" : OperatingSystem.IsMacOS() ? "macos" : "linux";
        string bundled = Path.Join(resources, "systems", system, "es_systems.xml");
        if (!File.Exists(bundled)) { return null; }

        // A portable one's data is beside it, or where the file that says it is portable points.
        string portable = Path.Join(program, "portable.txt");
        if (!File.Exists(portable))
        {
            return new(folder, program, home, bundled, Path.Join(home, "ES-DE"), Path.Join(home, "ROMs"));
        }

        string place = "";
        try
        {
            place = File.ReadLines(portable).FirstOrDefault()?.Trim() ?? "";
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
        }

        string root = Path.GetFullPath(place, program);
        return new(folder, program, root, bundled, Path.Join(root, "ES-DE"), Path.Join(root, "ROMs"));
    }

    /// <summary>
    ///  Gets the systems whose games Retrocore can start, by name.
    /// </summary>
    /// <returns>The systems.</returns>
    /// <exception cref="IOException">A list of systems cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    /// <exception cref="InvalidDataException">A list is not one ES-DE would read.</exception>
    internal IReadOnlyList<EsDeSystem> Systems()
    {
        XElement custom = Custom();
        XElement? bundled = Bundled(custom);
        string games = GamesFolder();
        List<EsDeSystem> systems = [];
        foreach ((string name, _) in s_systems)
        {
            XElement? own = Named(custom, name);
            if ((own ?? Named(bundled, name)) is not { } system || HasOwnRetrocore(system)) { continue; }
            string? folder = system.Element("path")?.Value.Trim().Replace("%ROMPATH%", games, StringComparison.OrdinalIgnoreCase);
            folder = string.IsNullOrEmpty(folder) || folder.Contains('%') ? null : Home(folder);
            folder = folder?.Replace('\\', Path.DirectorySeparatorChar).Replace('/', Path.DirectorySeparatorChar);
            systems.Add(new(
                name,
                system.Element("fullname")?.Value.Trim() ?? name,
                folder,
                Startable(name, Listed(system), isCopy: own is null),
                Ours(system) is not null,
                Ours(system) is { } ours && system.Element("command") == ours));
        }

        return [.. systems.OrderBy(system => system.FullName, StringComparer.CurrentCultureIgnoreCase)];
    }

    /// <summary>
    ///  Gets how many files a system has that ES-DE lists, once Retrocore is added, and Retrocore can start.
    /// </summary>
    /// <param name="system">The system.</param>
    /// <returns>The number, zero when its folder cannot be read.</returns>
    internal static int Games(EsDeSystem system)
    {
        if (system.Folder is null || !Directory.Exists(system.Folder)) { return 0; }
        EnumerationOptions options = new() { RecurseSubdirectories = true, IgnoreInaccessible = true };
        try
        {
            return Directory.EnumerateFiles(system.Folder, "*", options).Count(file => system.Extensions.Contains(Path.GetExtension(file).ToLowerInvariant()));
        }
        catch (IOException)
        {
            return 0;
        }
    }

    /// <summary>
    ///  Gets whether <see cref="Add"/> would change nothing: Retrocore is there as this version and place of it would put
    ///  it, beside the emulators ES-DE has now.
    /// </summary>
    /// <param name="app">Retrocore Desktop's program.</param>
    /// <returns>Whether it is current.</returns>
    /// <exception cref="IOException">A list of systems cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    /// <exception cref="InvalidDataException">A list is not one ES-DE would read.</exception>
    internal bool IsCurrent(string app)
    {
        XElement before = Custom();
        HashSet<string> defaults = [.. Systems().Where(system => system.IsDefault).Select(system => system.Name)];
        return XNode.DeepEquals(Bare(before), Bare(With(app, defaults)));

        // The order of the systems, the space between and what marks a copy do not matter.
        static XElement Bare(XElement list)
        {
            XElement systems = new("systemList", list.Elements("system").OrderBy(system => system.Element("name")?.Value, StringComparer.Ordinal));
            systems.Elements().Select(MarkerOf).OfType<XComment>().ToList().ForEach(marker => marker.Remove());
            return XElement.Parse(systems.ToString(SaveOptions.DisableFormatting));
        }
    }

    /// <summary>
    ///  Puts Retrocore among the emulators of every system it can, or brings what is there up to date.
    /// </summary>
    /// <param name="app">Retrocore Desktop's program.</param>
    /// <param name="defaults">The names of the systems it is the default emulator of.</param>
    /// <exception cref="IOException">A list cannot be read, or the person's cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    /// <exception cref="InvalidDataException">A list is not one ES-DE would read.</exception>
    internal void Add(string app, IReadOnlySet<string> defaults) => Save(With(app, defaults));

    /// <summary>
    ///  Takes Retrocore out of ES-DE again, and leaves the rest of the person's list.
    /// </summary>
    /// <exception cref="IOException">The list cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    /// <exception cref="InvalidDataException">The list is not one ES-DE would read.</exception>
    internal void Remove()
    {
        if (!File.Exists(CustomFile)) { return; }
        XElement list = Without(Custom());
        if ((list.Parent ?? list).DescendantNodes().Any(node => node != list && node is not XText)) { Save(list); }
        else { File.Delete(CustomFile); }
    }

    /// <summary>
    ///  Gets the command that starts a system's game.
    /// </summary>
    /// <param name="app">Retrocore Desktop's program.</param>
    /// <param name="models">The machines it may start in.</param>
    /// <returns>The command, in which ES-DE puts the game's path.</returns>
    internal static string Command(string app, string models) => $"\"{app}\" --launcher --fullscreen --model {models} %ROM%";

    // The person's list with Retrocore in each system.
    private XElement With(string app, IReadOnlySet<string> defaults)
    {
        XElement custom = Without(Custom());
        XElement? bundled = Bundled(custom);
        foreach ((string name, string models) in s_systems)
        {
            XElement command = new("command", new XAttribute("label", Label), Command(app, models));
            if (Named(custom, name) is { } own)
            {
                if (HasOwnRetrocore(own)) { continue; }
                Put(own, command, defaults.Contains(name));
                continue;
            }

            if (Named(bundled, name) is not { } theirs || HasOwnRetrocore(theirs)) { continue; }
            XElement copy = new(theirs);
            Put(copy, command, defaults.Contains(name));

            // ES-DE lists only the files whose extensions a system has.
            string[] listed = Listed(copy);
            IEnumerable<string> more = Images(name).SelectMany<string, string>(extension => [extension, extension.ToUpperInvariant()]);
            copy.Element("extension")?.Value = string.Join(' ', listed.Union(more));
            copy.AddFirst("\n        ", new XComment($" {Marker}{Hash(copy)} "));
            custom.Add("    ", copy, "\n");
        }

        return custom;
    }

    private static void Put(XElement system, XElement command, bool first)
    {
        if (system.Elements("command").FirstOrDefault(other => other.Attribute("label") is null) is { } unnamed)
        {
            unnamed.SetAttributeValue("label", OtherLabel);
        }

        XElement? beside = first ? system.Elements("command").FirstOrDefault() : system.Elements("command").LastOrDefault();
        if (beside is null) { system.Add(command); }
        else if (first) { beside.AddBeforeSelf(command, "\n        "); }
        else { beside.AddAfterSelf("\n        ", command); }
    }

    // A list without what Retrocore put in it. Copies stay in one that has become the only list, as ES-DE has no others.
    private static XElement Without(XElement list)
    {
        bool isOnlyList = IsOnlyList(list);
        foreach (XElement system in list.Elements("system").ToList())
        {
            if (MarkerOf(system) is { } marker)
            {
                string hash = marker.Value.Trim()[Marker.Length..];
                Take(marker);
                if (!isOnlyList && hash == Hash(system))
                {
                    Take(system);
                    continue;
                }
            }

            if (Ours(system) is not { } command) { continue; }
            Take(command);
            if (system.Elements("command").ToList() is [XElement only] && only.Attribute("label")?.Value == OtherLabel)
            {
                only.Attribute("label")?.Remove();
            }
        }

        return list;

        // With the space before it.
        static void Take(XNode node)
        {
            if (node.PreviousNode is XText space && string.IsNullOrWhiteSpace(space.Value)) { space.Remove(); }
            node.Remove();
        }
    }

    // What a copy was as it was made, to tell whether it was changed since; the space in it can be the writer's.
    private static string Hash(XElement system)
    {
        string text = string.Concat(new XElement(system).ToString(SaveOptions.DisableFormatting).Where(letter => !char.IsWhiteSpace(letter)));
        return Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(text)))[..16];
    }

    private static XComment? MarkerOf(XElement system) =>
        system.Nodes().OfType<XComment>().FirstOrDefault(comment => comment.Value.TrimStart().StartsWith(Marker, StringComparison.Ordinal));

    // The command Retrocore added. One of the same name that is not as Retrocore writes it is the person's.
    private static XElement? Ours(XElement system) =>
        system.Elements("command").FirstOrDefault(command => command.Attribute("label")?.Value == Label && Written().IsMatch(command.Value));

    // ES-DE tells a system's emulators apart by name, so there is no second of the same one.
    private static bool HasOwnRetrocore(XElement system) =>
        Ours(system) is null && system.Elements("command").Any(command => command.Attribute("label")?.Value == Label);

    // A command as Command writes it.
    [GeneratedRegex("^\"[^\"]+\" --launcher --fullscreen --model [a-z0-9,-]+ %ROM%$")]
    private static partial Regex Written();

    // ES-DE passes over a system whose name an earlier one has.
    private static XElement? Named(XElement? list, string name) =>
        list?.Elements("system").FirstOrDefault(system => system.Element("name")?.Value.Trim() == name);

    private static string[] Listed(XElement system) =>
        system.Element("extension")?.Value.Split(" ,\t\r\n".ToCharArray(), StringSplitOptions.RemoveEmptyEntries) ?? [];

    // The extensions of the files ES-DE lists, once Retrocore is added, that Retrocore starts: images, and those in archives.
    private static HashSet<string> Startable(string system, string[] listed, bool isCopy)
    {
        HashSet<string> shown = [.. listed.Select(extension => extension.ToLowerInvariant())];
        return [.. Images(system).Where(extension => isCopy || shown.Contains(extension)), .. shown.Intersect([".zip", ".gz"])];
    }

    // The extensions of the images a system's machines start with, with their dots. A KryoFlux capture has a .raw file for
    // each track, which would each be a game. A list of a game's disks starts it too.
    private static IEnumerable<string> Images(string system) => s_systems.First(entry => entry.System == system).Models.Split(',')
        .Select(MachineCatalog.ById)
        .OfType<CatalogMachine>()
        .SelectMany(MachineCatalog.StartChoices)
        .SelectMany(choice => choice.Formats)
        .Where(format => format != "raw")
        .Select(format => $".{format}")
        .Append(DiskList.Extension)
        .Distinct();

    // ES-DE's own list, unless the person's says that it is not used.
    private XElement? Bundled(XElement custom) => IsOnlyList(custom) ? null : Read(_bundled);

    private static bool IsOnlyList(XElement custom) => custom.Parent?.Element("loadExclusive") is not null;

    // The person's list, in an element for the file.
    private XElement Custom()
    {
        if (File.Exists(CustomFile)) { return Read(CustomFile); }
        XElement list = new("systemList", "\n");

        // The list is then in its file, as one that was read is.
        _ = new XElement("file", "\n", list, "\n");
        return list;
    }

    // A list's file is more than one element when it has loadExclusive, which is before the list, so what is in it goes
    // in an element made for it.
    private static XElement Read(string path)
    {
        XmlReaderSettings settings = new()
        {
            ConformanceLevel = ConformanceLevel.Fragment,
            DtdProcessing = DtdProcessing.Prohibit,
            XmlResolver = null
        };

        try
        {
            XElement file = new("file");
            using XmlReader reader = XmlReader.Create(path, settings);
            reader.Read();
            if (reader.NodeType == XmlNodeType.XmlDeclaration) { reader.Read(); }
            while (!reader.EOF) { file.Add(XNode.ReadFrom(reader)); }

            return file.Element("systemList") ?? throw new InvalidDataException($"{path} has no systemList.");
        }
        catch (XmlException exception)
        {
            throw new InvalidDataException($"{path} is not XML: {exception.Message}", exception);
        }
    }

    private void Save(XElement list)
    {
        string text = string.Concat((list.Parent?.Nodes() ?? []).Select(node => node.ToString(SaveOptions.DisableFormatting)));
        AtomicFile.WriteAllText(CustomFile, $"{Declaration}{text}".ReplaceLineEndings());
    }

    // ES-DE's ROMDirectory setting. Its settings file is a list of elements with no root.
    private string GamesFolder()
    {
        try
        {
            XmlReaderSettings settings = new()
            {
                ConformanceLevel = ConformanceLevel.Fragment,
                DtdProcessing = DtdProcessing.Prohibit
            };

            using XmlReader reader = XmlReader.Create(Path.Join(_data, "settings", "es_settings.xml"), settings);
            while (reader.Read())
            {
                if (reader.NodeType != XmlNodeType.Element || reader.GetAttribute("name") != "ROMDirectory")
                {
                    continue;
                }

                string? value = reader.GetAttribute("value")?.Trim();
                if (string.IsNullOrEmpty(value)) { break; }
                return Path.TrimEndingDirectorySeparator(Home(value.Replace("%ESPATH%", _program, StringComparison.Ordinal)));
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or XmlException)
        {
            // One never started has no settings yet, and what it cannot read it starts without.
        }

        return _defaultGames;
    }

    private string Home(string path) => path.StartsWith('~') ? _home + path[1..] : path;
}
