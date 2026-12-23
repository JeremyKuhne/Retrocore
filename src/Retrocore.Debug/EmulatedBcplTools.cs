// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.RegularExpressions;
using Retrocore.Media.Volumes;

namespace Retrocore.Debug;

/// <summary>
///  The Alto's BCPL compiler and loader, <c>BCPL.RUN</c> and <c>BLDR.RUN</c>, run on an emulated Alto
///  (<see cref="EmulatedAltoExecutive"/>) from a disk pack that has them.
/// </summary>
/// <remarks>
///  <para>
///   The sources go on a copy of the pack, with the files they <c>get</c> that are beside them on the host. The
///   compiler writes its errors in a source's <c>.BT</c> file (<c>/F</c>), each after the source lines it was reading,
///   which is how an error's line is found. The loader writes its errors in the load map (sections 8 and 9 of the
///   <i>BCPL Reference Manual</i>).
///  </para>
/// </remarks>
internal static partial class EmulatedBcplTools
{
    private static readonly string[] s_tools = ["BCPL.RUN", "BLDR.RUN", EmulatedAltoExecutive.StaticsFile];

    // Programs whose files would replace the tools' or the system's.
    private static readonly string[] s_taken = ["BCPL", "BLDR", "EXECUTIVE", "SYS"];

    /// <summary>
    ///  Builds a program.
    /// </summary>
    /// <param name="pack">The image of a pack with the operating system and the tools.</param>
    /// <param name="name">The program's name.</param>
    /// <param name="files">
    ///  The paths of its sources and of any compiled (<c>.br</c>) files, in the order the loader takes them.
    /// </param>
    /// <returns>The program, or its errors.</returns>
    /// <exception cref="ArgumentException">A name isn't one the Alto takes, or two files share one.</exception>
    /// <exception cref="InvalidDataException">The pack doesn't have what it needs.</exception>
    /// <exception cref="IOException">A file doesn't read, or the pack has no room.</exception>
    /// <exception cref="TimeoutException">The compiler or the loader never finished.</exception>
    internal static BcplProgram Build(byte[] pack, string name, IReadOnlyList<string> files)
    {
        if (s_taken.Contains(name, StringComparer.OrdinalIgnoreCase) || name.Contains('.', StringComparison.Ordinal))
        {
            throw new ArgumentException($"A program can't be named {name}.", nameof(name));
        }

        IEditableVolume volume = EmulatedAltoExecutive.Volume(pack);
        foreach (string tool in s_tools)
        {
            if (!Has(volume, tool))
            {
                throw new InvalidDataException($"The pack has no {tool}, which building a BCPL program takes.");
            }
        }

        HashSet<string> stems = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (string file in files)
        {
            string stem = Path.GetFileNameWithoutExtension(file);
            if (!stems.Add(stem)) { throw new ArgumentException($"Two of the files are named {stem}.", nameof(files)); }
        }

        // Every file that goes on the pack, by its name there.
        List<BcplError> errors = [];
        Dictionary<string, string> sources = Sources(files, volume, errors);
        if (errors.Count != 0) { return Failed(errors); }
        foreach ((string source, string path) in sources) { pack = Put(pack, source, AltoText(path)); }
        foreach (string file in files.Where(IsCompiled))
        {
            pack = Put(pack, Path.GetFileName(file), File.ReadAllBytes(file));
        }

        // The compiler's output is found by what the pack didn't have before it.
        string[] compiles = [.. files.Where(file => !IsCompiled(file)).Select(file => Path.GetFileName(file))];
        foreach (string source in compiles)
        {
            pack = Remove(pack, Path.ChangeExtension(source, ".BR"));
            pack = Remove(pack, Path.ChangeExtension(source, ".BT"));
        }

        foreach (string extension in (string[])[".RUN", ".BS", ".SYMS"])
        {
            pack = Remove(pack, name + extension);
        }

        if (compiles.Length != 0) { pack = Compile(pack, compiles, sources, errors); }
        if (errors.Count != 0) { return Failed(errors); }

        string stemsInOrder = string.Join(' ', files.Select(Path.GetFileNameWithoutExtension));
        volume = Run(pack, "loader", [$"BLDR/L/V {name}/S {stemsInOrder}"]);
        string map = Has(volume, $"{name}.BS") ? Text(volume.Read($"{name}.BS")) : "";
        errors.AddRange(LoaderErrors(map, sources));
        if (errors.Count == 0 && !Has(volume, $"{name}.RUN"))
        {
            errors.Add(new(File: null, Line: null, "The loader made no program."));
        }

        if (errors.Count != 0) { return Failed(errors); }

        Dictionary<string, byte[]> made = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (string file in (string[])[$"{name}.RUN", $"{name}.BS", $"{name}.SYMS"])
        {
            if (Has(volume, file)) { made[file] = volume.Read(file); }
        }

        return new(made, []);
    }

    /// <summary>
    ///  Reads the errors in what the compiler wrote of a source.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   After the compiler's own line, an error is the source lines it was reading, the last being where it stopped,
    ///   then <c>ERROR :</c> and what is wrong, and for some errors a name on the next line. A line with a file's name
    ///   alone, after a space, says that the errors after it are in that file. Undefined names are listed again at the
    ///   end.
    ///  </para>
    /// </remarks>
    /// <param name="listing">The <c>.BT</c> file's text.</param>
    /// <param name="source">The source's name on the pack.</param>
    /// <param name="sources">The path of each file put on the pack, by its name there.</param>
    /// <returns>The errors.</returns>
    internal static IEnumerable<BcplError> CompilerErrors(
        string listing,
        string source,
        IReadOnlyDictionary<string, string> sources)
    {
        string[] lines = [.. listing.Split('\n').Skip(1)];
        Dictionary<string, int> reached = [with(StringComparer.OrdinalIgnoreCase)];
        string file = source;
        List<string> read = [];
        for (int index = 0; index < lines.Length; index++)
        {
            string line = lines[index].TrimEnd();
            if (line.StartsWith("ERROR :", StringComparison.Ordinal))
            {
                string message = line["ERROR :".Length..].Trim();
                if (index + 1 < lines.Length && QuotedName().Match(lines[index + 1]) is { Success: true } named)
                {
                    message += $": {named.Groups["name"].Value}";
                    index++;
                }

                string path = sources.GetValueOrDefault(file, file);
                int? at = File.Exists(path) ? Find(File.ReadAllLines(path), read, reached.GetValueOrDefault(file)) : null;
                if (at is { } found) { reached[file] = found; }
                yield return new(path, at + 1, message);
                read.Clear();
            }
            else if (line.StartsWith(' ') && IsFile(line[1..], sources))
            {
                file = line[1..];
                read.Clear();
            }
            else if (line.Length != 0)
            {
                read.Add(line);
            }
        }
    }

    /// <summary>
    ///  Reads the errors in a load map: names that two files define, and names that none does.
    /// </summary>
    /// <param name="map">The map's text.</param>
    /// <param name="sources">The path of each file put on the pack, by its name there.</param>
    /// <returns>The errors.</returns>
    internal static IEnumerable<BcplError> LoaderErrors(string map, IReadOnlyDictionary<string, string> sources)
    {
        string? file = null;
        foreach (string line in map.Split('\n'))
        {
            string[] words = line.Split([' ', '\t'], StringSplitOptions.RemoveEmptyEntries);
            string? compiled = words.Select(word => word.TrimEnd(':')).FirstOrDefault(IsCompiled);
            if (line.StartsWith("The ", StringComparison.Ordinal))
            {
                yield return new(file, Line: null, line.Trim());
            }
            else if (compiled is not null)
            {
                file = PathOf(compiled);
            }
            else if (words.Contains("UNDEF"))
            {
                yield return new(file, Line: null, $"{words[0]} is not defined in the files or the operating system.");
            }
        }

        // A compiled file's source, where it was compiled here.
        string PathOf(string name) =>
            sources.GetValueOrDefault(Path.ChangeExtension(name, ".bcpl"), name);
    }

    /// <summary>
    ///  Finds where the source lines an error gives are.
    /// </summary>
    /// <param name="source">The source's lines.</param>
    /// <param name="read">The lines the error gives.</param>
    /// <param name="from">The line of the last error in the file, which this one is likely after.</param>
    /// <returns>The last of the lines' index, or null when they aren't there.</returns>
    internal static int? Find(string[] source, IReadOnlyList<string> read, int from)
    {
        if (read.Count == 0) { return null; }

        // The lines together, after the last error and then anywhere; then the last line alone.
        return Search(read, from) ?? Search(read, 0) ?? Search([read[^1]], from) ?? Search([read[^1]], 0);

        int? Search(IReadOnlyList<string> wanted, int first)
        {
            for (int last = Math.Max(first, wanted.Count - 1); last < source.Length; last++)
            {
                bool same = true;
                for (int index = 0; index < wanted.Count && same; index++)
                {
                    same = source[last - wanted.Count + 1 + index].TrimEnd() == wanted[index];
                }

                if (same) { return last; }
            }

            return null;
        }
    }

    // Compiles the sources, adding what is wrong with them to the errors, and gives the pack with the compiled files.
    private static byte[] Compile(byte[] pack, string[] compiles, Dictionary<string, string> sources, List<BcplError> errors)
    {
        byte[] compiled = RunImage(pack, "compiler", [.. compiles.Select(source => $"BCPL/F {source}")]);
        IEditableVolume volume = EmulatedAltoExecutive.Volume(compiled);
        foreach (string source in compiles)
        {
            string listing = Path.ChangeExtension(source, ".BT");
            int before = errors.Count;
            if (Has(volume, listing)) { errors.AddRange(CompilerErrors(Text(volume.Read(listing)), source, sources)); }

            // A compiler that stops without an error in the listing, such as for want of room, leaves no code.
            string code = Path.ChangeExtension(source, ".BR");
            if (errors.Count == before && (!Has(volume, code) || volume.Read(code).Length == 0))
            {
                errors.Add(new(sources[source], Line: null, "The compiler stopped without saying why."));
            }
        }

        return compiled;
    }

    // The text files that go on the pack: the sources, and what they get that is beside them.
    private static Dictionary<string, string> Sources(
        IReadOnlyList<string> files,
        IEditableVolume volume,
        List<BcplError> errors)
    {
        Dictionary<string, string> sources = [with(StringComparer.OrdinalIgnoreCase)];
        Queue<string> waiting = [];
        foreach (string file in files.Where(file => !IsCompiled(file)))
        {
            sources.Add(Path.GetFileName(file), file);
            waiting.Enqueue(file);
        }

        while (waiting.TryDequeue(out string? path))
        {
            string[] lines = File.ReadAllLines(path);
            for (int line = 0; line < lines.Length; line++)
            {
                foreach (Match match in Get().Matches(Comment().Replace(lines[line], "")))
                {
                    string name = match.Groups["name"].Value;
                    if (sources.ContainsKey(name)) { continue; }
                    string beside = Path.Join(Path.GetDirectoryName(path), name);
                    if (File.Exists(beside))
                    {
                        sources.Add(name, beside);
                        waiting.Enqueue(beside);
                    }
                    else if (!Has(volume, name))
                    {
                        errors.Add(new(path, line + 1, $"{name} is neither beside the source nor on the pack."));
                    }
                }
            }
        }

        return sources;
    }

    private static IEditableVolume Run(byte[] pack, string tool, IReadOnlyList<string> commands) =>
        EmulatedAltoExecutive.Volume(RunImage(pack, tool, commands));

    private static byte[] RunImage(byte[] pack, string tool, IReadOnlyList<string> commands)
    {
        try
        {
            return EmulatedAltoExecutive.Run(pack, commands);
        }
        catch (TimeoutException exception)
        {
            string hint = tool == "compiler"
                ? " One cause is a source that defines nothing external and no static: declare one of its procedures external."
                : "";

            throw new TimeoutException($"The {tool} never finished.{hint}", exception);
        }
    }

    private static BcplProgram Failed(List<BcplError> errors) => new(new Dictionary<string, byte[]>(), errors);

    private static bool Has(IEditableVolume volume, string name) =>
        volume.List().Any(file => string.Equals(volume.Listed(file.Path), name, StringComparison.OrdinalIgnoreCase));

    private static byte[] Put(byte[] pack, string name, byte[] contents) =>
        EmulatedAltoExecutive.Volume(pack).Write(name, contents, overwrite: true);

    private static byte[] Remove(byte[] pack, string name)
    {
        IEditableVolume volume = EmulatedAltoExecutive.Volume(pack);
        return Has(volume, name) ? volume.Delete(name) : pack;
    }

    private static bool IsCompiled(string file) => Path.GetExtension(file).Equals(".br", StringComparison.OrdinalIgnoreCase);

    // Whether a line of the compiler's is a file's name, of one put on the pack or one already there.
    private static bool IsFile(string name, IReadOnlyDictionary<string, string> sources) =>
        sources.ContainsKey(name) || FileName().IsMatch(name);

    // A file of the Alto's as text with the host's line ends.
    private static string Text(byte[] contents) => Encoding.Latin1.GetString(contents).Replace('\r', '\n');

    // A host's text file as the Alto's: ASCII, with a carriage return to end each line.
    private static byte[] AltoText(string path)
    {
        string[] lines = File.ReadAllLines(path);
        for (int line = 0; line < lines.Length; line++)
        {
            if (lines[line].Any(character => character > '\x7F'))
            {
                throw new InvalidDataException($"{path}({line + 1}): error: The line has a character that isn't ASCII.");
            }
        }

        return Encoding.ASCII.GetBytes(string.Concat(lines.Select(line => $"{line}\r")));
    }

    [GeneratedRegex("""\bget\s+"(?<name>[^"]+)""", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Get();

    [GeneratedRegex(@"^[-A-Za-z0-9+!$]+\.[-A-Za-z0-9+!$.]+$", RegexOptions.CultureInvariant)]
    private static partial Regex FileName();

    [GeneratedRegex("//.*$", RegexOptions.CultureInvariant)]
    private static partial Regex Comment();

    [GeneratedRegex("""^\s+"\s*(?<name>.*?)\s*"\s*$""", RegexOptions.CultureInvariant)]
    private static partial Regex QuotedName();
}
