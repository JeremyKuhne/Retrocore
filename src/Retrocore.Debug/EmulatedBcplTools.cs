// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using System.Text.RegularExpressions;
using Retrocore.Media.Volumes;

namespace Retrocore.Debug;

/// <summary>
///  The Alto's BCPL compiler, assembler and loader, <c>BCPL.RUN</c>, <c>ASM.RUN</c> and <c>BLDR.RUN</c>, run on an
///  emulated Alto (<see cref="EmulatedAltoExecutive"/>) from a disk pack that has them.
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
    // The compiler names a source's files by what is before the first period, and .SYMS is the longest it can have.
    private const string NameRule = "A name is up to 33 letters, digits and + - ! $, before one period and its type.";

    // What every program takes; the compiler and the assembler are needed only for sources of theirs.
    private static readonly string[] s_tools = ["Sys.Boot", "Executive.Run", "BLDR.RUN", EmulatedAltoExecutive.StaticsFile];

    private const string Compiler = "BCPL.RUN";

    // Programs whose files would replace the tools' or the system's.
    private static readonly string[] s_taken = ["ASM", "BCPL", "BLDR", "EXECUTIVE", "SYS"];

    /// <summary>
    ///  Builds a program.
    /// </summary>
    /// <param name="pack">The image of a pack with the operating system and the tools.</param>
    /// <param name="name">The program's name.</param>
    /// <param name="files">
    ///  The paths of its sources, assembly's (<c>.asm</c>) among them, and of any compiled (<c>.br</c>) files, in the
    ///  order the loader takes them. It starts in the first, which can't be assembly.
    /// </param>
    /// <param name="lines">Whether to find which source line the code is for, for a debugger.</param>
    /// <param name="poll">Runs now and then on the way, and throws to stop.</param>
    /// <returns>The program, or its errors.</returns>
    /// <exception cref="ArgumentException">
    ///  A name isn't one the Alto takes, two files share one, or the first is assembly.
    /// </exception>
    /// <exception cref="InvalidDataException">The pack doesn't have what it needs, or never starts.</exception>
    /// <exception cref="IOException">A file doesn't read, or the pack has no room.</exception>
    /// <exception cref="TimeoutException">A tool never finished.</exception>
    internal static BcplProgram Build(
        byte[] pack,
        string name,
        IReadOnlyList<string> files,
        bool lines = false,
        Action? poll = null)
    {
        IEditableVolume volume = EmulatedAltoExecutive.Volume(pack);
        if (s_taken.Contains(name, StringComparer.OrdinalIgnoreCase))
        {
            throw new ArgumentException($"A program can't be named '{name}', as the pack's own files are.", nameof(name));
        }

        if (!IsStem(volume, name))
        {
            throw new ArgumentException($"A program can't be named '{name}'. {NameRule}", nameof(name));
        }

        // The loader starts a program at the second word of its first file's code, where the compiler puts the file's
        // first procedure. The assembler puts the source's own second word there.
        if (files.Count != 0 && IsAssembly(files[0]))
        {
            throw new ArgumentException(
                $"The program starts in its first file, which must be BCPL's, not assembly as {files[0]} is.",
                nameof(files));
        }

        IEnumerable<string> translators = files.Where(file => !IsCompiled(file))
            .Select(file => IsAssembly(file) ? Assembler : Compiler);

        foreach (string tool in s_tools.Concat(translators))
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
            if (!IsStem(volume, stem))
            {
                throw new ArgumentException($"{file} can't go on the Alto. {NameRule}", nameof(files));
            }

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

        // The compiler's and the assembler's output is found by what the pack didn't have before it.
        string[] translated = [.. files.Where(file => !IsCompiled(file)).Select(file => Path.GetFileName(file))];
        foreach (string source in translated)
        {
            pack = Remove(pack, Path.ChangeExtension(source, ".BR"));
            pack = Remove(pack, Listing(source));
            pack = Remove(pack, AssemblyListing(source));
        }

        foreach (string extension in (string[])[".RUN", ".BS", ".SYMS"])
        {
            pack = Remove(pack, name + extension);
        }

        Dictionary<string, string>? listings = lines ? [with(StringComparer.OrdinalIgnoreCase)] : null;
        pack = Translate(pack, translated, sources, errors, listings, poll);
        if (errors.Count != 0) { return Failed(errors); }

        Dictionary<string, BcplCode> code = [with(StringComparer.OrdinalIgnoreCase)];
        foreach ((string source, string listing) in listings ?? [])
        {
            string path = sources[source];
            code[Path.ChangeExtension(source, ".BR")] = IsAssembly(source)
                ? new(AltoAssemblyListing.Read(listing, path, (from, line) => Gotten(from, line, assembly: true)), [])
                : BcplListing.Read(listing, BcplListing.Lines(path, (from, line) => Gotten(from, line, assembly: false)));
        }

        string stemsInOrder = string.Join(' ', files.Select(Path.GetFileNameWithoutExtension));
        volume = EmulatedAltoExecutive.Volume(RunImage(pack, [$"BLDR/L/V/F {name}/S {stemsInOrder}"], poll));
        string map = Has(volume, $"{name}.BS") ? Text(volume.Read($"{name}.BS")) : "";
        errors.AddRange(LoaderErrors(map, translated.ToDictionary(source => Path.ChangeExtension(source, ".BR"), source => sources[source])));

        // A fatal error, which only the screen shows, leaves the start of a program, but no symbols.
        bool whole = Has(volume, $"{name}.RUN") && Has(volume, $"{name}.SYMS") && volume.Read($"{name}.SYMS").Length != 0;
        if (errors.Count == 0 && !whole)
        {
            errors.Add(new(
                File: null,
                Line: null,
                "The loader made no program. It takes 2,560 words of code from a file, and 512 names, at most."));
        }

        if (errors.Count != 0) { return Failed(errors); }

        Dictionary<string, byte[]> made = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (string file in (string[])[$"{name}.RUN", $"{name}.BS", $"{name}.SYMS"])
        {
            if (Has(volume, file)) { made[file] = volume.Read(file); }
        }

        return new(made, []) { Code = code };

        // The files that a line gets, on the host or on the pack.
        IEnumerable<(string Name, string? Path, string[] Text)> Gotten(string? path, string line, bool assembly)
        {
            foreach (string file in Gets(line, assembly))
            {
                if (path is not null && Beside(path, file) is { } beside)
                {
                    yield return (file, beside, File.ReadAllLines(beside));
                }
                else if (Has(volume, file))
                {
                    string[] text = Text(volume.Read(file)).Split('\n');
                    yield return (file, null, text[^1].Length == 0 ? text[..^1] : text);
                }
            }
        }
    }

    /// <summary>
    ///  Reads the errors in what the compiler wrote of a source.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   After the compiler's own line, there are source lines, the last being the one it was at, then an error or more
    ///   in that one: <c>ERROR :</c> with what is wrong, and for some a name on the next line. A line with a file's
    ///   name alone, after a space, says that the compiler began to read that file. Nothing says when it is back in the
    ///   one before, so the lines are looked for in every file read so far. Undefined names are listed again at the
    ///   end.
    ///  </para>
    /// </remarks>
    /// <param name="listing">The <c>.BT</c> file's text.</param>
    /// <param name="source">The source's name on the pack.</param>
    /// <param name="sources">The path of each file put on the pack, by its name there.</param>
    /// <param name="text">Gives a file's lines, by its name on the pack; none for a file it doesn't have.</param>
    /// <returns>The errors.</returns>
    internal static IEnumerable<BcplError> CompilerErrors(
        string listing,
        string source,
        IReadOnlyDictionary<string, string> sources,
        Func<string, string[]> text)
    {
        string[] lines = [.. listing.Split('\n').Skip(1)];
        List<string> files = [source];
        List<string> read = [];
        bool reported = false;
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

                // Without a line of its own, the error says what the source line is.
                (string file, int? at) = Locate(files, read, text);
                if (at is null && read.Count != 0) { message += $", at: {read[^1].Trim()}"; }
                yield return new(sources.GetValueOrDefault(file, file), at, message);
                reported = true;
            }
            else if (line.StartsWith(' ') && IsFile(line[1..], sources))
            {
                files.Add(line[1..]);
            }
            else if (line.Length != 0)
            {
                if (reported) { read.Clear(); }
                reported = false;
                read.Add(line);
            }
        }
    }

    // Finds the file and the line, from 1, of the source lines an error gives: the lines together, or the last alone.
    // The line is null when they are in no place or more than one, and the file is then the source unless only one file
    // has them.
    private static (string File, int? Line) Locate(List<string> files, List<string> read, Func<string, string[]> text)
    {
        string[] named = [.. files.Distinct(StringComparer.OrdinalIgnoreCase)];
        for (int skipped = 0; skipped < read.Count; skipped += Math.Max(1, read.Count - 1))
        {
            List<string> wanted = read[skipped..];
            List<(string File, int Line)> places =
                [.. named.SelectMany(file => Places(text(file), wanted).Select(index => (file, index + 1)))];

            if (places.Count == 1) { return places[0]; }
            if (places.Count != 0)
            {
                return (places.All(place => place.File == places[0].File) ? places[0].File : files[0], null);
            }
        }

        return (files[0], null);
    }

    /// <summary>
    ///  Reads the errors in a load map: names that two files define, names that none does, and what there was no room
    ///  for.
    /// </summary>
    /// <param name="map">The map's text.</param>
    /// <param name="compiled">The path of each source compiled or assembled, by its compiled file's name.</param>
    /// <returns>The errors.</returns>
    internal static IEnumerable<BcplError> LoaderErrors(string map, IReadOnlyDictionary<string, string> compiled)
    {
        const string Warning = "WARNING -- ";
        Dictionary<string, string> paths = new(compiled, StringComparer.OrdinalIgnoreCase);
        string? file = null;
        bool shortOfRoom = map.Contains("Not enough static", StringComparison.OrdinalIgnoreCase);
        foreach (string mapped in map.Split('\n'))
        {
            string line = mapped.TrimStart('\f');
            string[] words = line.Split(separator: null as char[], StringSplitOptions.RemoveEmptyEntries);
            string? named = words.Select(word => word.TrimEnd(':')).FirstOrDefault(IsCompiled);
            if (line.StartsWith(Warning, StringComparison.Ordinal))
            {
                // Each static past the room for them has a line of its own, besides the one that says there isn't
                // enough.
                if (!shortOfRoom || !line.Contains("outside a static area", StringComparison.Ordinal))
                {
                    yield return new(File: null, Line: null, $"{line[Warning.Length..].Trim()}.");
                }
            }
            else if (line.StartsWith("The ", StringComparison.Ordinal))
            {
                yield return new(file, Line: null, line.Trim());
            }
            else if (named is not null)
            {
                file = paths.GetValueOrDefault(named, named);
            }
            else if (words.Contains("UNDEF"))
            {
                yield return new(file, Line: null, $"{words[0]} is not defined in the files or the operating system.");
            }
        }
    }

    // The places in a source, by the last line's index, that have some lines one after another, blank ones apart.
    private static IEnumerable<int> Places(string[] source, List<string> wanted)
    {
        List<(string Text, int Index)> lines =
            [.. source.Select((text, index) => (text.TrimEnd(), index)).Where(line => line.Item1.Length != 0)];

        return Enumerable.Range(0, Math.Max(0, lines.Count - wanted.Count + 1))
            .Where(first => wanted.Index().All(line => lines[first + line.Index].Text == line.Item))
            .Select(first => lines[first + wanted.Count - 1].Index);
    }

    // Compiles and assembles the sources, adding what is wrong with them to the errors, and gives the pack with the
    // compiled files. The compiler's listings go in listings, or it makes none where that is null.
    private static byte[] Translate(
        byte[] pack,
        string[] translated,
        Dictionary<string, string> sources,
        List<BcplError> errors,
        Dictionary<string, string>? listings,
        Action? poll)
    {
        // A tool that stops without an error in what it writes keeps the ones after it from running: an assembler that
        // finds too many levels of .GET, or a compiler that has filled the pack, as listings can. So what is done is
        // kept, without the listings, and the rest runs again.
        string[] waiting = translated;
        string? unlisted = null;
        while (waiting.Length != 0)
        {
            byte[] image = RunImage(pack, [.. waiting.Select(Command)], poll);
            IEditableVolume volume = EmulatedAltoExecutive.Volume(image);
            int done = 0;
            foreach (string source in waiting)
            {
                string listing = Has(volume, Listing(source)) ? Text(volume.Read(Listing(source))) : "";
                BcplError[] found = IsAssembly(source)
                    ? [.. AssemblerErrors(listing, sources)]
                    : [.. CompilerErrors(listing, source, sources, name => Lines(volume, name))];

                errors.AddRange(found);
                string code = Path.ChangeExtension(source, ".BR");
                if (found.Length == 0)
                {
                    byte[] compiled = Has(volume, code) ? volume.Read(code) : [];
                    if (IsAssembly(source) ? !Assembled(listing) : compiled.Length == 0) { break; }
                    pack = Put(pack, code, compiled);
                    if (IsAssembly(source))
                    {
                        listing = Has(volume, AssemblyListing(source)) ? Text(volume.Read(AssemblyListing(source))) : "";
                    }

                    listings?.Add(source, listing);
                }

                done++;
            }

            if (done == 0 && listings is not null && unlisted != waiting[0])
            {
                // Its listing alone may be more than the pack has room for.
                unlisted = waiting[0];
                continue;
            }

            if (done == 0)
            {
                string why = IsAssembly(waiting[0])
                    ? "The assembler stopped without saying why. It does with more than three levels of .GET."
                    : "The compiler stopped without saying why.";

                errors.Add(new(sources[waiting[0]], Line: null, why));
                done = 1;
            }

            waiting = waiting[done..];
        }

        return pack;

        string Command(string source)
        {
            bool listed = listings is not null && source != unlisted;
            return IsAssembly(source)
                ? $"ASM/E{(listed ? "/L" : "")} {source}"
                : $"BCPL/F{(listed ? "/A" : "")} {source}";
        }

        string[] Lines(IEditableVolume volume, string name)
        {
            if (sources.TryGetValue(name, out string? path)) { return File.ReadAllLines(path); }
            return Has(volume, name) ? Text(volume.Read(name)).Split('\n') : [];
        }
    }

    // The text files that go on the pack: the sources, and what they get that is beside them.
    private static Dictionary<string, string> Sources(
        IReadOnlyList<string> files,
        IEditableVolume volume,
        List<BcplError> errors)
    {
        Dictionary<string, string> sources = [with(StringComparer.OrdinalIgnoreCase)];
        Queue<(string Path, bool Assembly)> waiting = [];
        foreach (string file in files.Where(file => !IsCompiled(file)))
        {
            sources.Add(Path.GetFileName(file), file);
            waiting.Enqueue((file, IsAssembly(file)));
        }

        List<(string Path, int Line, string Name, string? Beside)> gets = [];
        while (waiting.TryDequeue(out (string Path, bool Assembly) next))
        {
            (string path, bool assembly) = next;
            string[] lines = File.ReadAllLines(path);
            for (int line = 0; line < lines.Length; line++)
            {
                foreach (string name in Gets(lines[line], assembly))
                {
                    string? beside = Beside(path, name);
                    gets.Add((path, line + 1, name, beside));
                    if (beside is not null && sources.TryAdd(name, beside))
                    {
                        waiting.Enqueue((beside, assembly));
                    }
                }
            }
        }

        // The pack has one file of a name, so every source that gets it must mean the same one.
        foreach ((string path, int line, string name, string? beside) in gets)
        {
            string? put = sources.GetValueOrDefault(name);
            if (put is null && !Has(volume, name))
            {
                errors.Add(new(path, line, $"{name} is neither beside the source nor on the pack."));
            }
            else if (put is not null && (beside is null || Path.GetFullPath(beside) != Path.GetFullPath(put)))
            {
                errors.Add(new(path, line, $"{name} is not beside this source, or is another file than {put}, which the program also has."));
            }
        }

        return sources;
    }

    // The names of the files a source's line gets.
    private static IEnumerable<string> Gets(string line, bool assembly)
    {
        MatchCollection matches = assembly
            ? AssemblyGet().Matches(AssemblyComment().Replace(line, ""))
            : Get().Matches(Comment().Replace(line, ""));

        return matches.Select(match => match.Groups["name"].Value);
    }

    private static byte[] RunImage(byte[] pack, IReadOnlyList<string> commands, Action? poll)
    {
        try
        {
            return EmulatedAltoExecutive.Run(pack, commands, poll);
        }
        catch (TimeoutException exception)
        {
            // The Executive writes a command with its program's whole name: BCPL.RUN/F hello.bcpl.
            string hint = exception.Message.Contains($"{Compiler}/", StringComparison.OrdinalIgnoreCase)
                ? " The compiler goes round for good on a source with unused names that uses fewer than two. An external procedure counts as used."
                : "";

            throw new TimeoutException($"{exception.Message}{hint}", exception);
        }
    }

    private static BcplProgram Failed(List<BcplError> errors) => new(new Dictionary<string, byte[]>(), errors);

    private static bool Has(IEditableVolume volume, string name) =>
        volume.List().Any(file => string.Equals(volume.Listed(file.Path), name, StringComparison.OrdinalIgnoreCase));

    // The file a source gets that is beside it, whatever the case of its name, as on the Alto.
    private static string? Beside(string source, string name)
    {
        string folder = Path.GetDirectoryName(Path.GetFullPath(source)) ?? "";
        string[] files = [.. Directory.EnumerateFiles(folder).Where(file => Path.GetFileName(file).Equals(name, StringComparison.OrdinalIgnoreCase))];
        string? found = files.FirstOrDefault(file => Path.GetFileName(file) == name) ?? files.FirstOrDefault();
        return found is null ? null : Path.Join(Path.GetDirectoryName(source), Path.GetFileName(found));
    }

    // Whether a name can go before a period and a type on the pack.
    private static bool IsStem(IEditableVolume volume, string name) =>
        name.Length != 0 && !name.Contains('.', StringComparison.Ordinal) && volume.FitName($"{name}.SYMS") == $"{name}.SYMS";

    private static byte[] Put(byte[] pack, string name, byte[] contents) =>
        EmulatedAltoExecutive.Volume(pack).Write(name, contents, overwrite: true);

    private static byte[] Remove(byte[] pack, string name)
    {
        IEditableVolume volume = EmulatedAltoExecutive.Volume(pack);
        return Has(volume, name) ? volume.Delete(name) : pack;
    }

    // The file a source's errors go in.
    private static string Listing(string source) => Path.ChangeExtension(source, IsAssembly(source) ? ".ER" : ".BT");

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

    [GeneratedRegex("""\bget\s*"(?<name>[^"]+)""", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant)]
    private static partial Regex Get();

    [GeneratedRegex(@"^[-A-Za-z0-9+!$]+\.[-A-Za-z0-9+!$.]+$", RegexOptions.CultureInvariant)]
    private static partial Regex FileName();

    [GeneratedRegex("//.*$", RegexOptions.CultureInvariant)]
    private static partial Regex Comment();

    [GeneratedRegex("""^\s+"\s*(?<name>.*?)\s*"\s*$""", RegexOptions.CultureInvariant)]
    private static partial Regex QuotedName();
}
