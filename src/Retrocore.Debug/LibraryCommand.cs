// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Encodings.Web;
using System.Text.Json;
using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Media.Floppy;

namespace Retrocore.Debug;

/// <summary>
///  Builds libraries of disks and tapes: makes one, adds images to its titles, finds them, sets what the library says of
///  them, checks it and packs it to give to someone.
/// </summary>
/// <remarks>
///  <para>
///   A library is named by its name or its folder. A title, release or image is named by its id, the first characters of
///   one, a title's name or an image's path.
///  </para>
///  <para>
///   <c>--from</c> says where an agent found a detail, such as the web page it read. A detail given with it waits to be
///   reviewed, until <c>accept</c>, or until a person sets it with no <c>--from</c>.
///  </para>
/// </remarks>
internal static class LibraryCommand
{
    private const string Usage = """
        Usage: retrocore library [list] [--json]
               retrocore library create <folder> [--shared | --compress]
               retrocore library compress <library> [--undo]
               retrocore library add <library> <image>... [--title <title>] [--kind <kind>] [--release <name>] [--platform <platform>]
                                     [--label <label>] [--side <side>] [--use <use>] [--origin <address>] [--folder <folder>] [--from <source>]
               retrocore library attach <library> <entry> <file>... [--kind <kind>] [--name <name>] [--origin <address>] [--from <source>]
               retrocore library sort <library> [<file, folder or zip>...] [--add] [--json]
               retrocore library find [<word>...] [--library <library>] [--platform <platform>] [--kind <kind>] [--json]
               retrocore library show <library> [<entry>] [--json]
               retrocore library set <library> [<entry>] <detail>=<value>... [--from <source>]
               retrocore library start <library> <entry> [--name <name>] [--machine <machine>] [--image <image>]... [--setting <setting>=<value>]...
                                       [--type <line>]... [--steps <file>] [--from <source>]
               retrocore library test <library> <entry> [--name <name>] [--seconds <seconds>] [--picture <file>] [--roms <folder>] [--json]
               retrocore library machines [<machine>] [--json]
               retrocore library accept <library> [<entry>]
               retrocore library remove <library> <entry>
               retrocore library check <library> [--json]
               retrocore library pack <library> <zip> [--details-only] [--name <name>] [--version <version>] [--overwrite]
               retrocore library use <folder or zip>
               retrocore library extract <library> <folder>
               retrocore library compare <library> <zip>
               retrocore library replace <library> <zip>
               retrocore library fill <library> <path>...
        """;

    // The options that take a value.
    private static readonly string[] s_valued =
        ["--title", "--kind", "--release", "--platform", "--label", "--side", "--use", "--origin", "--folder", "--from", "--library",
        "--name", "--machine", "--image", "--setting", "--type", "--steps", "--seconds", "--picture", "--roms", "--version"];

    // Those that can be given more than once, which are then in lines.
    private static readonly string[] s_repeated = ["--image", "--setting", "--type"];

    // Which options each command takes.
    private static readonly Dictionary<string, string[]> s_options = new()
    {
        ["list"] = ["--json"],
        ["create"] = ["--shared", "--compress"],
        ["compress"] = ["--undo"],
        ["add"] = ["--title", "--kind", "--release", "--platform", "--label", "--side", "--use", "--origin", "--folder", "--from"],
        ["attach"] = ["--kind", "--name", "--origin", "--from"],
        ["sort"] = ["--add", "--json"],
        ["find"] = ["--library", "--platform", "--kind", "--json"],
        ["show"] = ["--json"],
        ["set"] = ["--from"],
        ["start"] = ["--name", "--machine", "--image", "--setting", "--type", "--steps", "--from"],
        ["test"] = ["--name", "--seconds", "--picture", "--roms", "--json"],
        ["machines"] = ["--json"],
        ["accept"] = [],
        ["remove"] = [],
        ["check"] = ["--json"],
        ["pack"] = ["--details-only", "--name", "--version", "--overwrite"],
        ["use"] = [],
        ["extract"] = [],
        ["compare"] = [],
        ["replace"] = [],
        ["fill"] = [],
    };

    private static readonly JsonSerializerOptions s_json = new()
    {
        WriteIndented = true,

        // For a terminal or a program, not a web page, so a name's letters are written as they are.
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
    };

    /// <summary>
    ///  Runs the command.
    /// </summary>
    /// <param name="args">The arguments after <c>library</c>.</param>
    /// <param name="output">Where the results go.</param>
    /// <param name="error">Where problems go.</param>
    /// <returns>
    ///  The process exit code: 0, 1 when something failed, was not found or is wrong, or 2 for arguments it does not take.
    /// </returns>
    internal static int Run(string[] args, TextWriter output, TextWriter error)
    {
        string command = args.Length == 0 || args[0].StartsWith("--", StringComparison.Ordinal) ? "list" : args[0];
        if (!s_options.TryGetValue(command, out string[]? takes)) { return Refused(error); }
        List<string> names = [];
        Dictionary<string, string> options = [];
        for (int index = args.Length != 0 && args[0] == command ? 1 : 0; index < args.Length; index++)
        {
            string arg = args[index];
            if (!arg.StartsWith("--", StringComparison.Ordinal))
            {
                names.Add(arg);
                continue;
            }

            bool valued = s_valued.Contains(arg);
            if (!takes.Contains(arg) || (valued && index + 1 == args.Length)) { return Refused(error); }
            string value = valued ? args[++index] : "";
            options[arg] = s_repeated.Contains(arg) && options.TryGetValue(arg, out string? before) ? $"{before}\n{value}" : value;
        }

        LibraryPack.Wait(RetrocorePlaces.Current);
        try
        {
            return (command, names) switch
            {
                ("list", []) => List(options, output, error),
                ("create", [var folder]) => Create(folder, options, output),
                ("compress", [var library]) => Compress(Library(library), options, output, error),
                ("add", [var library, _, ..]) => Add(Library(library), names[1..], options, output),
                ("attach", [var library, var entry, _, ..]) => Attach(Library(library), entry, names[2..], options, output),
                ("sort", [var library, ..]) => Sort(Library(library), names[1..], options, output, error),
                ("find", _) => Find(string.Join(' ', names), options, output, error),
                ("show", [var library]) => Show(Library(library), entry: null, options, output),
                ("show", [var library, var entry]) => Show(Library(library), entry, options, output),
                ("set", [var library, _, ..]) => Set(Library(library), names[1..], options, output),
                ("start", [var library, var entry]) => Start(Library(library), entry, options, output),
                ("test", [var library, var entry]) => Test(Library(library), entry, options, output, error),
                ("machines", []) => Machines(options, output),
                ("machines", [var machine]) => Machine(LibraryStart.MachineNamed(machine), options, output),
                ("accept", [var library]) => Accept(Library(library), entry: null, output),
                ("accept", [var library, var entry]) => Accept(Library(library), entry, output),
                ("remove", [var library, var entry]) => Remove(Library(library), entry, output),
                ("check", [var library]) => Check(Library(library), options, output),
                ("pack", [var library, var zip]) => Pack(Library(library), Path.GetFullPath(zip), options, output),
                ("use", [var place]) => Use(place, output),
                ("compare", [var library, var zip]) => Compare(Library(library), zip, output),
                ("replace", [var library, var zip]) => Replace(Library(library), zip, output),
                ("fill", [var library, _, ..]) => Fill(Library(library), names[1..], output, error),
                ("extract", [var library, var folder]) => Extract(Library(library), folder, output),
                _ => Refused(error),
            };
        }
        catch (Exception exception) when (exception is InvalidDataException
            or IOException
            or NotSupportedException
            or UnauthorizedAccessException
            or InvalidOperationException
            or ArgumentException)
        {
            // It can quote a library that someone else made.
            error.WriteLine(MediaCommand.Printable(exception.Message));
            return 1;
        }
    }

    private static int Refused(TextWriter error)
    {
        error.WriteLine(Usage);
        return 2;
    }

    private static int List(Dictionary<string, string> options, TextWriter output, TextWriter error)
    {
        JsonObject found = MediaLibraries.List([]);
        if (options.ContainsKey("--json"))
        {
            output.WriteLine(found.ToJsonString(s_json));
            return 0;
        }

        foreach (JsonObject library in Objects(found["libraries"]))
        {
            string kind = library["archive"]?.GetValue<bool>() == true ? "archive" : "shared";
            if (library["compress"]?.GetValue<bool>() == true) { kind += ", compressed"; }
            if (library["readOnly"]?.GetValue<bool>() == true) { kind += ", read-only"; }
            output.WriteLine($"{Printable(library, "name")} ({kind})  {Printable(library, "zip") ?? Printable(library, "root")}");
        }

        Say(LibraryTitles.Texts(found["problems"]), error);
        return 0;
    }

    private static int Create(string folder, Dictionary<string, string> options, TextWriter output)
    {
        bool shared = options.ContainsKey("--shared");
        bool compress = options.ContainsKey("--compress");
        if (shared && compress)
        {
            throw new ArgumentException("A shared library's images stay as they are, as machines write them. Only an archive's can be compressed.");
        }

        string root = Path.GetFullPath(folder);
        if (!Directory.Exists(root))
        {
            LibraryFolders.RefuseReadOnly(root);
            Directory.CreateDirectory(root);
        }

        MediaLibrary added = LibraryFolders.Add(RetrocorePlaces.Current, root, archive: !shared, compress);

        // A folder that is a library already keeps what it says.
        if (compress && !added.Compress)
        {
            throw new InvalidOperationException($"{added.Name} was a library already, and is listed as it is. Compress it with 'library compress'.");
        }

        Added(added, output);
        return 0;
    }

    private static int Compress(MediaLibrary library, Dictionary<string, string> options, TextWriter output, TextWriter error)
    {
        bool compress = !options.ContainsKey("--undo");
        LibraryCompression compression = new(library, RetrocorePlaces.Current.LocalData);
        LibraryCompressed done = compression.Store(compress, CancellationToken.None);
        string images = done.Images == 1 ? "1 image is" : $"{done.Images:N0} images are";
        string now = compress ? "compressed" : "unpacked";
        string later = compress ? "compressed" : "as they are";
        output.WriteLine($"{images} {now}, from {done.Before:N0} bytes to {done.After:N0}.");
        output.WriteLine($"Images added to {MediaCommand.Printable(library.Name)} are stored {later}.");
        foreach ((string image, string why) in done.Left)
        {
            error.WriteLine(MediaCommand.Printable($"{image}: {why}"));
        }

        return done.Left.Count == 0 ? 0 : 1;
    }

    private static int Use(string place, TextWriter output)
    {
        string root = Path.GetFullPath(place);
        if (!LibraryFolders.IsLibrary(root))
        {
            throw new ArgumentException($"{root} has no {MediaLibrary.FileName}. Make it a library with retrocore library create.");
        }

        Added(LibraryFolders.Add(RetrocorePlaces.Current, root, archive: true), output);
        return 0;
    }

    private static int Extract(MediaLibrary library, string folder, TextWriter output)
    {
        Added(LibraryFolders.Extract(RetrocorePlaces.Current, library, folder), output);
        return 0;
    }

    private static int Compare(MediaLibrary library, string zip, TextWriter output)
    {
        Say(LibraryChanges.Between(library, LibraryFolders.NewerVersion(RetrocorePlaces.Current, library, zip), RetrocorePlaces.Current.LocalData).Lines(), output);
        return 0;
    }

    private static int Replace(MediaLibrary library, string zip, TextWriter output)
    {
        LibraryChanges changes = LibraryChanges.Between(library, LibraryFolders.NewerVersion(RetrocorePlaces.Current, library, zip), RetrocorePlaces.Current.LocalData);
        Added(LibraryFolders.Replace(RetrocorePlaces.Current, library, zip), output);
        Say(changes.Lines(), output);
        return 0;
    }

    private static int Fill(MediaLibrary library, List<string> paths, TextWriter output, TextWriter error)
    {
        FoundMissing found = new MissingImages(library, RetrocorePlaces.Current.LocalData).Find(paths, CancellationToken.None);
        Say(found.Copied, output);
        Say(found.Left.Select(left => $"{left.File}: {left.Why}"), error);
        output.WriteLine($"Found {Count(found.Copied.Count, "image")}. {found.Missing} {(found.Missing == 1 ? "is" : "are")} still missing.");
        return found.Missing == 0 ? 0 : 1;
    }

    private static void Added(MediaLibrary library, TextWriter output) => output.WriteLine(
        $"{MediaCommand.Printable(library.Name)} is {(library.Archive ? "an archive" : "a shared library")} at {MediaCommand.Printable(library.Place)}.");

    private static int Add(MediaLibrary library, List<string> images, Dictionary<string, string> options, TextWriter output)
    {
        foreach (string image in images)
        {
            if (!File.Exists(image)) { throw new FileNotFoundException($"{image} is not there."); }
        }

        AddedImages added = new LibraryEditor(library).Add(
            [.. images.Select(Path.GetFullPath)],
            new ImageOf(
                Title: options.GetValueOrDefault("--title"),
                Kind: options.GetValueOrDefault("--kind"),
                Release: options.GetValueOrDefault("--release"),
                Platform: options.GetValueOrDefault("--platform"),
                Label: options.GetValueOrDefault("--label"),
                Side: options.GetValueOrDefault("--side"),
                Use: options.GetValueOrDefault("--use"),
                Origin: options.GetValueOrDefault("--origin"),
                Folder: options.GetValueOrDefault("--folder"),
                From: options.GetValueOrDefault("--from")),
            RetrocorePlaces.Current.LocalData);

        output.WriteLine($"{Printable(added.Title, "name")}  {Printable(added.Title, "id")}");
        output.WriteLine($"  {Edition(added.Release)}  {Printable(added.Release, "id")}");
        foreach (JsonObject image in added.Images)
        {
            output.WriteLine($"    {Printable(image, "path")}  {Printable(image, "id")}");
        }

        foreach (string path in added.Already)
        {
            output.WriteLine($"    {MediaCommand.Printable(path)} was there already");
        }

        return 0;
    }

    private static int Attach(MediaLibrary library, string entry, List<string> files, Dictionary<string, string> options, TextWriter output)
    {
        IReadOnlyList<JsonObject> added = new LibraryExtras(library).Add(
            entry,
            [.. files.Select(Path.GetFullPath)],
            options.GetValueOrDefault("--kind"),
            options.GetValueOrDefault("--name"),
            options.GetValueOrDefault("--origin"),
            options.GetValueOrDefault("--from"));

        foreach (JsonObject extra in added) { Write(extra, "", output); }
        return 0;
    }

    private static void Write(JsonObject extra, string indent, TextWriter output) =>
        output.WriteLine($"{indent}{MediaCommand.Printable(LibraryExtras.NameOf(extra))}: {Printable(extra, "path")}  {Short(extra)}");

    private static int Sort(MediaLibrary library, List<string> paths, Dictionary<string, string> options, TextWriter output, TextWriter error)
    {
        List<string> problems = [];
        using ImageSorter sorter = new(library, RetrocorePlaces.Current.LocalData);
        SortedImages sorted = sorter.Sort(paths, MediaLibrary.Find(RetrocorePlaces.Current, problems), CancellationToken.None);
        Say(problems, error);
        HashSet<SortedTitle> refused = [];
        if (options.ContainsKey("--add"))
        {
            foreach (SortedTitle title in sorted.Titles)
            {
                try
                {
                    sorter.Add(title);
                }
                catch (Exception exception) when (exception is ArgumentException or IOException or UnauthorizedAccessException)
                {
                    // Such as a title the library has twice; the others are added.
                    refused.Add(title);
                    error.WriteLine(MediaCommand.Printable($"{title.Name} was not added: {exception.Message}"));
                }
            }
        }

        if (options.ContainsKey("--json"))
        {
            output.WriteLine(new JsonObject
            {
                ["added"] = options.ContainsKey("--add"),
                ["titles"] = new JsonArray([.. sorted.Titles.Select(title => new JsonObject
                {
                    ["name"] = title.Name,
                    ["release"] = title.Release,
                    ["platform"] = title.Platform,
                    ["publisher"] = title.Publisher,
                    ["year"] = title.Year,
                    ["sources"] = new JsonObject(title.Sources.Select(source => KeyValuePair.Create(source.Key, (JsonNode?)source.Value))),
                    ["images"] = new JsonArray([.. title.Images.Select(image => new JsonObject
                    {
                        ["file"] = image.From, ["label"] = image.Label
                    })]),
                    ["look"] = title.Look.ToJsonArray(),
                    ["refused"] = refused.Contains(title),
                })]),
                ["already"] = new JsonArray([.. sorted.Already.Select(image => new JsonObject
                {
                    ["file"] = image.Image, ["library"] = image.Library, ["sameFile"] = image.IsSameFile
                })]),
                ["twice"] = new JsonArray([.. sorted.Twice.Select(image => new JsonObject
                {
                    ["file"] = image.Image, ["same"] = image.Same
                })]),
                ["others"] = new JsonArray([.. sorted.Others.Select(other => new JsonObject
                {
                    ["file"] = other.File, ["why"] = other.Why
                })]),
            }.ToJsonString(s_json));

            return refused.Count == 0 ? 0 : 1;
        }

        List<SortedTitle> titles = [.. sorted.Titles.Where(title => !refused.Contains(title))];
        List<SortedTitle> ready = [.. titles.Where(title => title.Look.Count == 0)];
        foreach (SortedTitle title in ready) { WriteSorted(title, output); }
        foreach (SortedTitle title in titles.Where(title => title.Look.Count != 0))
        {
            WriteSorted(title, output);
            output.WriteLine($"  Look at it first: {MediaCommand.Printable(string.Join("; ", title.Look))}.");
        }

        foreach ((string image, string named, bool isSameFile) in sorted.Already)
        {
            output.WriteLine(MediaCommand.Printable($"{image} is in {named} already{(isSameFile ? "" : ", as another file of the same disk")}."));
        }

        foreach ((string image, string same) in sorted.Twice)
        {
            output.WriteLine(MediaCommand.Printable($"{image} is the same as {same}."));
        }

        foreach ((string other, string? why) in sorted.Others.Where(other => other.Why is not null))
        {
            output.WriteLine(MediaCommand.Printable($"{other}: {why}"));
        }

        int unnamed = sorted.Others.Count(other => other.Why is null);
        output.WriteLine($"{Count(titles.Count, "title")}{(options.ContainsKey("--add") ? " added" : "")}, {ready.Count} ready and {titles.Count - ready.Count} to look at. {Count(sorted.Already.Count, "image")} in a library already, {sorted.Twice.Count} the same as another, {Count(unnamed, "other file")}.");
        return refused.Count == 0 ? 0 : 1;
    }

    private static void WriteSorted(SortedTitle title, TextWriter output)
    {
        string[] details = [.. new[]
        {
            title.Release, title.Platform, title.Publisher, title.Year?.ToString(System.Globalization.CultureInfo.InvariantCulture)
        }.OfType<string>()];

        output.WriteLine(MediaCommand.Printable($"{title.Name}{(details.Length == 0 ? "" : $" ({string.Join(", ", details)})")}"));
        foreach (SortedImage image in title.Images)
        {
            output.WriteLine(MediaCommand.Printable($"    {image.From}{(image.Label is null ? "" : $"  {image.Label}")}"));
        }
    }

    private static int Find(string text, Dictionary<string, string> options, TextWriter output, TextWriter error)
    {
        List<string> problems = [];
        List<MediaLibrary> libraries = options.TryGetValue("--library", out string? named)
            ? [Library(named)]
            : MediaLibrary.Find(RetrocorePlaces.Current, problems);

        JsonObject found = new LibrarySearch(text, options.GetValueOrDefault("--platform"), options.GetValueOrDefault("--kind"))
            .Find(libraries, RetrocorePlaces.Current.LocalData, problems);

        Say(problems, error);
        List<JsonObject> titles = Objects(found["titles"]);
        List<JsonObject> images = Objects(found["images"]);
        if (options.ContainsKey("--json"))
        {
            output.WriteLine(found.ToJsonString(s_json));
        }
        else
        {
            foreach (JsonObject title in titles) { Write(title, output, library: true); }
            foreach (JsonObject image in images)
            {
                output.WriteLine($"{Printable(image, "path")}  (in no title, {Printable(image, "library")})");
            }
        }

        return titles.Count + images.Count == 0 ? 1 : 0;
    }

    private static int Show(MediaLibrary library, string? entry, Dictionary<string, string> options, TextWriter output)
    {
        LibraryFile file = new LibraryEditor(library).Read();
        JsonObject shown = entry is not null
            ? LibraryEditor.Find(file, entry).Entry
            : new JsonObject
            {
                ["name"] = library.Name,
                ["id"] = library.Id,
                ["root"] = library.Root,
                ["archive"] = library.Archive,
                ["compress"] = library.Compress,
                ["titles"] = new JsonArray([.. file.Titles.Select(title => title.DeepClone())]),
            };

        if (entry is null)
        {
            foreach (string key in LibraryEditor.LibraryKeys)
            {
                if (LibraryTitles.Text(file.Details, key) is { } value) { shown[key] = value; }
            }

            if (file.Details["sources"] is { } sources) { shown["sources"] = sources.DeepClone(); }
        }

        if (entry is not null || options.ContainsKey("--json"))
        {
            output.WriteLine(shown.ToJsonString(s_json));
            return 0;
        }

        output.WriteLine($"{MediaCommand.Printable(library.Name)} ({(library.Archive ? "archive" : "shared")})  {MediaCommand.Printable(library.Root)}");
        foreach (string key in LibraryEditor.LibraryKeys)
        {
            if (LibraryTitles.Text(file.Details, key) is { } value)
            {
                output.WriteLine($"{key}: {MediaCommand.Printable(value)}");
            }
        }

        foreach (JsonObject title in file.Titles) { Write(title, output, library: false); }
        return 0;
    }

    private static int Set(MediaLibrary library, List<string> names, Dictionary<string, string> options, TextWriter output)
    {
        // The first is the entry unless it is a detail of the library itself. A name can have an equals sign.
        string? entry = names.Count != 1 && (Detail(names[0]) is not { } first || !LibraryEditor.LibraryKeys.Contains(first.Key))
            ? names[0]
            : null;

        Dictionary<string, JsonNode?> details = [];
        foreach (string name in entry is null ? names : names[1..])
        {
            (string key, string value) = Detail(name) ?? throw new ArgumentException($"{name} is not a detail and its value, such as year=1983.");
            details[key] = value.Length == 0 ? null : JsonValue.Create(value);
        }

        if (details.Count == 0) { throw new ArgumentException("Give a detail to set, such as year=1983."); }
        JsonObject now = new LibraryEditor(library).Set(entry, details, options.GetValueOrDefault("--from"));
        now.Remove("releases");

        // A release's are entries of their own; a start's say which it has.
        if ((now["images"] as JsonArray)?.FirstOrDefault() is JsonObject) { now.Remove("images"); }
        output.WriteLine(now.ToJsonString(s_json));
        return 0;

        static (string Key, string Value)? Detail(string name) => name.IndexOf('=') is var at and > 0 && name[..at].All(char.IsAsciiLetter)
            ? (name[..at], name[(at + 1)..].Trim())
            : null;
    }

    private static int Start(MediaLibrary library, string entry, Dictionary<string, string> options, TextWriter output)
    {
        string[]? lines = options.GetValueOrDefault("--type")?.Split('\n');
        if (lines is not null && options.ContainsKey("--steps"))
        {
            throw new ArgumentException("Give either --type or --steps.");
        }

        JsonObject? startup = lines is not null
            ? new JsonObject { ["type"] = lines.ToJsonArray() }
            : options.TryGetValue("--steps", out string? file) ? Steps(file) : null;

        Dictionary<string, string>? settings = null;
        foreach (string setting in options.GetValueOrDefault("--setting")?.Split('\n') ?? [])
        {
            int equals = setting.IndexOf('=');
            if (equals <= 0)
            {
                throw new ArgumentException($"{setting} is not a setting and its value, such as video=pal.");
            }

            (settings ??= [])[setting[..equals]] = setting[(equals + 1)..];
        }

        JsonObject start = new LibraryEditor(library).Start(entry, new StartOf(
            options.GetValueOrDefault("--name"),
            options.GetValueOrDefault("--machine"),
            options.GetValueOrDefault("--image")?.Split('\n'),
            settings,
            startup,
            options.GetValueOrDefault("--from")), RetrocorePlaces.Current.LocalData);

        output.WriteLine(start.ToJsonString(s_json));
        return 0;
    }

    // A script's file, which has the steps alone or the whole of what startup has.
    private static JsonObject Steps(string file)
    {
        try
        {
            return JsonNode.Parse(File.ReadAllText(file)) switch
            {
                JsonArray steps => new JsonObject { ["steps"] = steps },
                JsonObject startup => startup,
                _ => throw new ArgumentException($"{file} has no list of steps."),
            };
        }
        catch (JsonException exception)
        {
            throw new InvalidDataException($"{file} is not JSON: {exception.Message}", exception);
        }
    }

    private static int Test(MediaLibrary library, string entry, Dictionary<string, string> options, TextWriter output, TextWriter error)
    {
        double seconds = 30;
        if (options.TryGetValue("--seconds", out string? given)
            && (!double.TryParse(given, System.Globalization.CultureInfo.InvariantCulture, out seconds) || seconds is not (> 0 and <= LongestTest)))
        {
            throw new ArgumentException($"--seconds is a number up to {LongestTest}.");
        }

        string? picture = options.GetValueOrDefault("--picture");
        if (picture is not null && MediaLibraries.WritesIntoReadOnly(Path.GetFullPath(picture)))
        {
            throw new InvalidOperationException($"{picture} is in a read-only library.");
        }

        // A machine can write a hard disk as it runs, so the test has copies.
        string copies = Directory.CreateTempSubdirectory("retrocore-library-test-").FullName;
        try
        {
            LibraryStart start = new LibraryEditor(library).Starting(entry, options.GetValueOrDefault("--name"), RetrocorePlaces.Current.LocalData, original =>
            {
                string folder = Directory.CreateDirectory(Path.Join(copies, Guid.NewGuid().ToString("N"))).FullName;
                if (PackedImage.IsCompressed(original)) { return ImageCopy.To(folder, original).Path; }
                foreach (FileInfo file in KryoFluxImage.Files(original))
                {
                    string copy = file.CopyTo(Path.Join(folder, file.Name)).FullName;
                    File.SetAttributes(copy, FileAttributes.Normal);
                }

                return Path.Join(folder, Path.GetFileName(original));
            });

            if (options.TryGetValue("--roms", out string? roms))
            {
                LaunchRoms.WithFolders(start.Configuration, [Path.GetFullPath(roms)]);
            }

            HeadlessRun run = HeadlessRun.Run(start.Configuration, start.Script, seconds, LongestTest);
            if (picture is not null && run.Picture is { } png) { File.WriteAllBytes(picture, png); }
            string[] rows = [.. run.Screen.Split('\n').Select(row => row.TrimEnd())];
            if (options.ContainsKey("--json"))
            {
                output.WriteLine(new JsonObject
                {
                    ["machine"] = start.Machine.Id,
                    ["typed"] = run.Typed.ToJsonArray(),
                    ["seconds"] = Math.Round(run.Seconds, 1),
                    ["problem"] = run.Problem,
                    ["screen"] = rows.ToJsonArray(),
                    ["picture"] = picture is not null && run.Picture is not null ? Path.GetFullPath(picture) : null,
                }.ToJsonString(s_json));
            }
            else
            {
                output.WriteLine($"{start.Machine.Label}, after {run.Seconds:0} seconds of its own time:");
                foreach (string row in rows.AsSpan().TrimEnd("")) { output.WriteLine(MediaCommand.Printable(row)); }
                if (run.Problem is not null) { error.WriteLine(MediaCommand.Printable(run.Problem)); }
            }

            return run.Problem is null ? 0 : 1;
        }
        finally
        {
            Directory.Delete(copies, recursive: true);
        }
    }

    // The most of a machine's own time that a test runs, in seconds.
    private const int LongestTest = 1800;

    private static int Machines(Dictionary<string, string> options, TextWriter output)
    {
        if (options.ContainsKey("--json"))
        {
            JsonNode[] machines = [.. MachineCatalog.Machines.Select(machine => new JsonObject
            {
                ["id"] = machine.Id, ["name"] = machine.Label
            })];

            output.WriteLine(new JsonArray(machines).ToJsonString(s_json));
            return 0;
        }

        foreach (CatalogMachine machine in MachineCatalog.Machines)
        {
            output.WriteLine($"{machine.Id}  {machine.Label}");
        }

        return 0;
    }

    private static int Machine(CatalogMachine machine, Dictionary<string, string> options, TextWriter output)
    {
        if (options.ContainsKey("--json"))
        {
            output.WriteLine(new JsonObject
            {
                ["id"] = machine.Id,
                ["name"] = machine.Label,
                ["settings"] = new JsonArray([.. LibraryStart.Settings(machine).Select(setting => new JsonObject
                {
                    ["setting"] = setting.Option,
                    ["name"] = setting.Label,
                    ["values"] = new JsonArray([.. setting.Values.Select(value => MachineCatalog.Node(value.Value))]),
                })]),
            }.ToJsonString(s_json));

            return 0;
        }

        output.WriteLine($"{machine.Id}  {machine.Label}");
        foreach (MachineChoice setting in LibraryStart.Settings(machine))
        {
            output.WriteLine($"  {setting.Option}: {string.Join(", ", setting.Values.Select(value => MachineCatalog.Node(value.Value)))}  ({setting.Label})");
        }

        return 0;
    }

    private static int Accept(MediaLibrary library, string? entry, TextWriter output)
    {
        int accepted = new LibraryEditor(library).Accept(entry);
        output.WriteLine($"Accepted {Count(accepted, "detail")}.");
        return 0;
    }

    private static int Remove(MediaLibrary library, string entry, TextWriter output)
    {
        JsonObject removed = new LibraryEditor(library).Remove(entry);
        output.WriteLine($"Took {Printable(removed, "name") ?? Printable(removed, "path") ?? Printable(removed, "id")} out of {MediaCommand.Printable(library.Name)}. Its files are still in the folder.");
        return 0;
    }

    private static int Check(MediaLibrary library, Dictionary<string, string> options, TextWriter output)
    {
        LibraryCheck check = new LibraryEditor(library).Check(RetrocorePlaces.Current.LocalData);
        if (options.ContainsKey("--json"))
        {
            output.WriteLine(new JsonObject
            {
                ["problems"] = check.Problems.ToJsonArray(),
                ["toReview"] = check.ToReview,
                ["untitled"] = check.Untitled,
            }.ToJsonString(s_json));
        }
        else
        {
            foreach (string problem in check.Problems) { output.WriteLine(MediaCommand.Printable(problem)); }
            output.WriteLine($"{Count(check.Problems.Count, "problem")}, {Count(check.ToReview, "detail")} to review, {Count(check.Untitled, "image")} in no title.");
        }

        return check.Problems.Count == 0 ? 0 : 1;
    }

    private static int Pack(MediaLibrary library, string zip, Dictionary<string, string> options, TextWriter output)
    {
        bool detailsOnly = options.ContainsKey("--details-only");
        int images = new LibraryEditor(library).Pack(
            zip,
            detailsOnly,
            options.ContainsKey("--overwrite"),
            RetrocorePlaces.Current.LocalData,
            options.GetValueOrDefault("--name"),
            options.GetValueOrDefault("--version"));

        output.WriteLine(detailsOnly
            ? $"Packed the details of {Count(images, "image")}, without the images, in {zip}."
            : $"Packed {Count(images, "image")} in {zip}.");

        return 0;
    }

    // A library by its name or its folder, which can be one that is not listed on this PC.
    private static MediaLibrary Library(string named)
    {
        List<MediaLibrary> found = MediaLibrary.Find(RetrocorePlaces.Current, []);
        if (found.FirstOrDefault(library => string.Equals(library.Name, named, StringComparison.OrdinalIgnoreCase)) is { } one)
        {
            return one;
        }

        string root = Path.TrimEndingDirectorySeparator(Path.GetFullPath(named));
        if (found.FirstOrDefault(library => LibraryFile.PathComparer.Equals(library.Place, root)) is { } listed)
        {
            return listed;
        }

        if (!LibraryFolders.IsLibrary(root))
        {
            throw new ArgumentException($"There is no library {named}. Make one with retrocore library create.");
        }

        if (!LibraryPack.IsPack(root)) { return MediaLibrary.Read(root, Path.GetFileName(root), readOnly: false, []); }
        List<string> problems = [];
        return MediaLibrary.ReadZip(root, RetrocorePlaces.Current.LocalData, problems, wait: true)
            ?? throw new ArgumentException(problems.Count == 0 ? $"{root} is not there." : string.Join(" ", problems));
    }

    private static void Write(JsonObject title, TextWriter output, bool library)
    {
        string?[] about = [Printable(title, "publisher"), title["year"] is { } year ? MediaCommand.Printable(year.ToString()) : null, Printable(title, "kind"), library ? Printable(title, "library") : null];
        string said = string.Join(", ", about.OfType<string>());
        output.WriteLine($"{Printable(title, "name")}{(said.Length == 0 ? "" : $" ({said})")}  {Short(title)}");
        foreach (JsonObject extra in LibraryTitles.Extras(title)) { Write(extra, "  ", output); }
        foreach (JsonObject release in LibraryTitles.Releases(title))
        {
            output.WriteLine($"  {Edition(release)}  {Short(release)}");
            foreach (JsonObject image in LibraryTitles.Images(release))
            {
                string place = LibraryTitles.Place(image) is { } name ? $"{MediaCommand.Printable(name)}: " : "";
                string missing = image["missing"] is null ? "" : "  (missing)";
                output.WriteLine($"    {place}{Printable(image, "path")}  {Short(image)}{missing}");
            }

            foreach (JsonObject start in LibraryTitles.Starts(release))
            {
                string on = LibraryTitles.Text(start, "machine") is { } machine ? $" on {MediaCommand.Printable(MachineCatalog.ById(machine)?.Label ?? machine)}" : "";
                output.WriteLine($"    starts: {Printable(start, "name")}{on}  {Short(start)}");
            }

            foreach (JsonObject extra in LibraryTitles.Extras(release)) { Write(extra, "    ", output); }
        }
    }

    private static string Edition(JsonObject release) =>
        string.Join(", ", ((string?[])[Printable(release, "platform"), Printable(release, "name")]).OfType<string>()) is
            {
            Length: > 0
        } edition
            ? edition
            : "Release";

    // The start of an id, which names the entry as the whole one does.
    private static string? Short(JsonObject entry) => Printable(entry, "id") is { } id ? id[..Math.Min(id.Length, LibraryEditor.ShortId)] : null;

    private static string? Printable(JsonObject entry, string key) =>
        LibraryTitles.Text(entry, key) is { } text ? MediaCommand.Printable(text) : null;

    private static string Count(int count, string what) => $"{count} {what}{(count == 1 ? "" : "s")}";

    private static List<JsonObject> Objects(JsonNode? node) => [.. (node as JsonArray ?? []).OfType<JsonObject>()];

    private static void Say(IEnumerable<string> problems, TextWriter error)
    {
        foreach (string problem in problems) { error.WriteLine(MediaCommand.Printable(problem)); }
    }
}
