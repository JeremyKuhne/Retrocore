// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

/// <summary>
///  Writes the symbol files of the Apple II, II Plus, IIe and IIc's ROMs from their sources: <c>--symbols folder</c>.
/// </summary>
/// <remarks>
///  <para>
///   A symbol file is a source of equates alone: each routine and table of a ROM with its address, its documentation
///   and its historical names, and the ROM's range and SHA-256. It has no instruction and no byte of the ROM.
///  </para>
/// </remarks>
internal static partial class SymbolsCommand
{
    // The models, each with the name its files have.
    private static readonly (Apple2Model Model, string Variant, string Title)[] s_models =
    [
        (Apple2Model.II, "II", "Apple II"),
        (Apple2Model.IIPlus, "IIPlus", "Apple II Plus"),
        (Apple2Model.IIe, "Original", "original Apple IIe"),
        (Apple2Model.IIeEnhanced, "Enhanced", "Enhanced Apple IIe")
    ];

    // The IIc's ROM versions, newest first, each with the name its files have.
    private static readonly (byte Version, string Variant)[] s_versions =
    [
        (5, "IIcPlus"),
        (4, "IIc4"),
        (3, "IIc3"),
        (0, "IIc0"),
        (0xFF, "IIc255")
    ];

    // The hand-written files of equates that the symbol files share with the sources.
    private static readonly string[] s_shared = ["IIeEquates.asm", "MonitorEntries.asm", "ControlCodes.asm"];

    // The two locations that keep their historical names, as DOS has names of its own spelled like the current ones.
    private static readonly string[] s_historical = ["LOC1", "CV"];

    /// <summary>
    ///  Runs the command.
    /// </summary>
    /// <param name="args">The arguments after <c>--symbols</c>.</param>
    /// <returns>The process exit code.</returns>
    internal static int Run(string[] args)
    {
        if (args is not [string folder])
        {
            Console.Error.WriteLine("Usage: --symbols folder");
            return 2;
        }

        Directory.CreateDirectory(folder);
        string roms = SdkModules.Apple2Directory(directory: null);
        HashSet<string> linked = LinkedNames(roms);
        string monitor = Path.Join(roms, "System", "Monitor.asm");
        foreach ((Apple2Model model, string variant, string title) in s_models)
        {
            Write(
                $"{title}'s {(model == Apple2Model.IIPlus ? "Autostart " : "")}Monitor",
                SdkModules.AssembleSystem(monitor, SdkModules.MonitorOrigin, SdkModules.MonitorSize, model),
                SdkModules.MonitorOrigin,
                SdkModules.MonitorSize,
                Path.Join(folder, $"Monitor.{variant}.asm"),
                linked);

            if (model == Apple2Model.II)
            {
                Write(
                    $"{title}'s Integer BASIC",
                    SdkModules.AssembleIntegerBasic(SdkModules.IntegerBasicPath(roms)),
                    SdkModules.IntegerBasicOrigin,
                    SdkModules.IntegerBasicSize,
                    Path.Join(folder, $"IntegerBasic.{variant}.asm"),
                    linked);

                Write(
                    "Programmer's Aid #1",
                    SdkModules.AssembleProgrammersAid(SdkModules.ProgrammersAidPath(roms)),
                    SdkModules.ProgrammersAidOrigin,
                    SdkModules.ProgrammersAidSize,
                    Path.Join(folder, $"ProgrammersAid.{variant}.asm"),
                    linked);

                continue;
            }

            // The II Plus's AppleSoft has the original IIe's names at the same addresses, so one file is for both.
            if (model != Apple2Model.IIPlus)
            {
                string appleSoft = SdkModules.AppleSoftPath(roms);
                Write(
                    $"{title}{(model == Apple2Model.IIe ? " and II Plus" : "")}'s AppleSoft II",
                    SdkModules.AssembleAppleSoft(appleSoft, model),
                    SdkModules.AppleSoftOrigin,
                    SdkModules.AppleSoftSize,
                    Path.Join(folder, $"AppleSoft.{variant}.asm"),
                    linked,
                    model == Apple2Model.IIe ? [SdkModules.AssembleAppleSoft(appleSoft, Apple2Model.IIPlus)] : []);
            }

            if (!model.IsIIe()) { continue; }
            Write(
                $"{title}'s internal firmware",
                SdkModules.AssembleSystem(SdkModules.FirmwarePath(model, roms), SdkModules.FirmwareOrigin, SdkModules.FirmwareSize, model),
                SdkModules.FirmwareOrigin,
                SdkModules.FirmwareSize,
                Path.Join(folder, $"Firmware.{variant}.asm"),
                linked);
        }

        WriteIIc(folder, linked);
        return 0;
    }

    // Writes the files of the Apple IIc and IIc Plus's ROMs, by version. ROMs whose names are the same share the newest
    // one's file.
    private static void WriteIIc(string folder, HashSet<string> linked)
    {
        Dictionary<(string Part, int Origin, int Size, string Text), List<(string Variant, AssemblyResult Result)>> found = [];
        foreach ((byte version, string variant) in s_versions)
        {
            (AssemblyResult firmware, AssemblyResult appleSoft, AssemblyResult monitor, AssemblyResult? second) = SdkModules.AssembleApple2c(version);
            Add("Apple2cFirmware", firmware, SdkModules.FirmwareOrigin, SdkModules.FirmwareSize, variant);
            Add("AppleSoft", appleSoft, SdkModules.AppleSoftOrigin, SdkModules.AppleSoftSize, variant);
            Add("Monitor", monitor, SdkModules.MonitorOrigin, SdkModules.MonitorSize, variant);
            if (second is not null)
            {
                Add("Apple2cSecondBank", second, SdkModules.FirmwareOrigin, 0x10000 - SdkModules.FirmwareOrigin, variant);
            }
        }

        foreach (((string part, int origin, int size, _), List<(string Variant, AssemblyResult Result)> roms) in found)
        {
            string name = part switch
            {
                "Apple2cFirmware" => "firmware",
                "Apple2cSecondBank" => "second bank",
                "AppleSoft" => "AppleSoft II",
                _ => part
            };

            IEnumerable<string> versions = roms.Select(rom => rom.Variant == "IIcPlus" ? "5 (the IIc Plus)" : rom.Variant[3..]);
            Write(
                $"Apple IIc's {name}, ROM version {string.Join(" and ", versions)}",
                roms[0].Result,
                origin,
                size,
                Path.Join(folder, $"{part}.{roms[0].Variant}.asm"),
                linked,
                [.. roms.Skip(1).Select(rom => rom.Result)],
                IsBanked(part));
        }

        static bool IsBanked(string part) => part is "Apple2cFirmware" or "Apple2cSecondBank";

        void Add(string part, AssemblyResult result, int origin, int size, string variant)
        {
            (string, int, int, string) key = (part, origin, size, Text("", result, origin, size, linked, IsBanked(part)));
            if (!found.TryGetValue(key, out List<(string Variant, AssemblyResult Result)>? roms))
            {
                found[key] = roms = [];
            }

            roms.Add((variant, result));
        }
    }

    // Writes one file; the twins are other models' ROMs with the same names at the same addresses. Of a banked ROM, one of
    // several at the same addresses, an equate there can be for another.
    private static void Write(
        string title,
        AssemblyResult result,
        int origin,
        int size,
        string output,
        HashSet<string> linked,
        AssemblyResult[]? twins = null,
        bool banked = false)
    {
        IEnumerable<string> roms = ((AssemblyResult[])[result, .. twins ?? []])
            .Select(rom => $"; rom: ${origin:X4}-${origin + size - 1:X4} sha256={Digest(rom, origin, size)}\n")
            .Distinct();

        File.WriteAllText(output, string.Concat(roms) + Text(title, result, origin, size, linked, banked));
        Console.WriteLine(Path.GetFileName(output));
    }

    // A file's text after the lines that name its ROMs.
    private static string Text(string title, AssemblyResult result, int origin, int size, HashSet<string> linked, bool banked)
    {
        Dictionary<string, string[]> texts = [with(StringComparer.Ordinal)];
        string[] Lines(string path)
        {
            if (!texts.TryGetValue(path, out string[]? lines)) { texts[path] = lines = SdkFiles.ReadAllLines(path); }
            return lines;
        }

        HashSet<string> labels = [with(StringComparer.Ordinal)];
        foreach (AssemblySymbol symbol in result.SymbolDefinitions)
        {
            if (!symbol.IsConstant) { labels.Add(symbol.Name); }
        }

        // What the file defines: the ROM's routines and tables, the labels inside them that a document names, and the
        // locations in RAM the ROM uses.
        List<(string Name, long Value, bool IsValue, List<string> Comment)> kept = [];
        HashSet<string> known = [with(StringComparer.Ordinal)];
        HashSet<string> entries = [with(StringComparer.Ordinal)];
        HashSet<string> paths = [with(StringComparer.Ordinal)];
        List<string> equates = [];
        bool shared = false;
        foreach (AssemblySymbol symbol in result.SymbolDefinitions)
        {
            // A build's own symbols, such as ROM_VERSION, have a path like <predefined>.
            if (symbol.Location is not { Path.Length: > 0 } location
                || location.Path.StartsWith('<')
                || !Identifier().IsMatch(symbol.Name))
            {
                continue;
            }

            if (s_shared.Contains(Path.GetFileName(location.Path)))
            {
                shared |= Path.GetFileName(location.Path) == "IIeEquates.asm";

                // The Monitor defines its entry points itself, so a link to one names the Monitor.
                (Path.GetFileName(location.Path) == "MonitorEntries.asm" ? entries : known).Add(symbol.Name);
                continue;
            }

            // The characters' names, which IIeEquates.asm includes.
            if (Path.GetFileName(location.Path) == "ascii.inc")
            {
                known.Add(symbol.Name);
                continue;
            }

            paths.Add(location.Path);
            string plain = symbol.Name[(symbol.Name.LastIndexOf(':') + 1)..];
            bool isLinked = linked.Contains(Tail(symbol.Name)) || linked.Contains(InFile(location.Path, plain));
            bool isValue = symbol.IsConstant && !LocationName().IsMatch(plain) && !s_historical.Contains(plain);
            if (isValue && !isLinked) { continue; }
            if (symbol.Value is < 0 or > 0xFFFF || (!symbol.IsConstant && (symbol.Value < origin || symbol.Value >= origin + size)))
            {
                continue;
            }

            List<string> comment = Comment(Lines(location.Path), location, result);
            int separator = symbol.Name.LastIndexOf("::", StringComparison.Ordinal);
            bool inner = !symbol.IsConstant && separator >= 0 && labels.Contains(symbol.Name[..separator]);
            if (inner && !isLinked && !comment.Any(line => line.Contains("Also:", StringComparison.Ordinal)))
            {
                continue;
            }

            if (!known.Add(symbol.Name)) { continue; }
            kept.Add((symbol.Name, symbol.Value, isValue, comment));

            // Apple2cFirmware/SecondBank.asm's names are places in the second bank itself.
            bool isOwn = origin + size > SdkModules.AppleSoftOrigin && symbol.Name.StartsWith("SecondBank::", StringComparison.Ordinal);
            if (banked && !isOwn && symbol.IsConstant && !isValue && symbol.Value >= origin && symbol.Value < origin + size)
            {
                equates.Add(symbol.Name);
            }
        }

        Dictionary<string, List<string>> scopeComments = [with(StringComparer.Ordinal)];
        foreach (string path in paths) { ScopeComments(Lines(path), path, result, scopeComments); }

        StringBuilder text = new();
        foreach ((int from, int to) in Data(result, origin, size))
        {
            text.Append(CultureInfo.InvariantCulture, $"; data: ${from:X4}-${to:X4}\n");
        }

        // No statement of this ROM's own is at these, though their addresses are in it: the IIc's two banks have the same
        // addresses, the IIc Plus's MIG is at some of them, and a table can have a name for its start less an index.
        foreach (string name in equates.Order(StringComparer.Ordinal))
        {
            text.Append(CultureInfo.InvariantCulture, $"; equate: {name}\n");
        }

        text.Append(CultureInfo.InvariantCulture, $";; The names of {(title.StartsWith("Programmer", StringComparison.Ordinal) ? "" : "the ")}{title}, ${origin:X4}-${origin + size - 1:X4}\n;;\n");
        text.Append(";; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the\n");
        text.Append(";; ROM comes from a file, or from a full source where there is one.\n\n");
        if (shared) { text.Append(".include \"../IIeEquates.asm\"\n\n"); }

        string scope = "";
        HashSet<string> opened = [with(StringComparer.Ordinal)];
        foreach ((string name, long value, bool isValue, List<string> comment) in kept
            .OrderBy(item => item.IsValue ? 0 : item.Value < origin ? 1 : 2)
            .ThenBy(item => item.IsValue ? item.Name[..Math.Max(item.Name.LastIndexOf("::", StringComparison.Ordinal), 0)] : "", StringComparer.Ordinal)
            .ThenBy(item => item.Value)
            .ThenBy(item => item.Name, StringComparer.Ordinal))
        {
            int separator = name.LastIndexOf("::", StringComparison.Ordinal);
            string own = separator < 0 ? "" : name[..separator];
            if (own != scope)
            {
                Close(scope);
                string path = "";
                foreach (string part in Parts(own))
                {
                    path += path.Length == 0 ? part : $"::{part}";
                    if (!opened.Contains(path) && scopeComments.TryGetValue(path, out List<string>? about))
                    {
                        foreach (string line in about)
                        {
                            text.Append(Link().Replace(line, match => Linked(match, known, entries, path))).Append('\n');
                        }
                    }

                    text.Append(CultureInfo.InvariantCulture, $".scope {part}{(opened.Add(path) ? "" : " continued")}\n");
                }

                text.Append('\n');
                scope = own;
            }

            foreach (string line in comment)
            {
                text.Append(Link().Replace(line, match => Linked(match, known, entries, own))).Append('\n');
            }

            // A value is written in decimal, which tells it from a location.
            string plain = name[(own.Length == 0 ? 0 : own.Length + 2)..];
            if (isValue) { text.Append(CultureInfo.InvariantCulture, $"{plain} = {value}\n\n"); continue; }
            text.Append(CultureInfo.InvariantCulture, $"{plain} = ${(value < 0x100 ? value.ToString("X2", CultureInfo.InvariantCulture) : value.ToString("X4", CultureInfo.InvariantCulture))}\n\n");
        }

        Close(scope);
        return text.ToString();

        void Close(string open)
        {
            foreach (string _ in Parts(open)) { text.Append(".endscope\n"); }
            if (open.Length != 0) { text.Append('\n'); }
        }
    }

    private static string Digest(AssemblyResult result, int origin, int size)
    {
        AssemblySection section = result.Sections.First(section => section.Origin <= origin && section.Origin + section.Bytes.Length >= origin + size);
        return Convert.ToHexStringLower(SHA256.HashData(section.Bytes.Span.Slice(origin - section.Origin, size)));
    }

    // The names the SDK's documents link to or list as entries, each with the scope it is in. A label inside a routine, or a
    // value, is in the symbol file only when one does. A name without its scope is one of the same file's.
    private static HashSet<string> LinkedNames(string roms)
    {
        HashSet<string> names = [with(StringComparer.Ordinal)];
        foreach (string path in Directory.EnumerateFiles(roms, "*.asm", SearchOption.AllDirectories))
        {
            if (Path.GetFileName(Path.GetDirectoryName(path)) == "Symbols") { continue; }
            List<string> entries = [];
            bool inEntries = false;
            foreach (string line in SdkFiles.ReadAllLines(path))
            {
                string text = line.Trim();
                if (text.StartsWith(";;", StringComparison.Ordinal))
                {
                    foreach (Match match in Link().Matches(text))
                    {
                        string name = match.Groups[1].Value.TrimStart(':');
                        names.Add(Tail(ModuleName().Replace(name, "")));
                        if (!name.Contains(':', StringComparison.Ordinal)) { names.Add(InFile(path, name)); }
                    }

                    foreach (Match match in Parameter().Matches(text))
                    {
                        names.Add(InFile(path, match.Groups[1].Value));
                    }

                    if (Section().IsMatch(text)) { inEntries = text.StartsWith(";; Entry:", StringComparison.Ordinal); }
                    else if (inEntries && Entry().Match(text) is { Success: true } entry)
                    {
                        entries.Add(entry.Groups[1].Value);
                    }
                }
                else if (entries.Count != 0 && Definition().Match(text) is { Success: true } definition)
                {
                    foreach (string entry in entries) { names.Add($"{definition.Groups[1].Value}::{entry}"); }
                    entries.Clear();
                    inEntries = false;
                }
            }
        }

        return names;
    }

    private static string InFile(string path, string name) => $"{Path.GetFullPath(path)}|{name}";

    // A name with the one scope it is in, which is enough to tell the documents' links apart.
    private static string Tail(string name) => string.Join("::", name.Split("::")[^Math.Min(2, name.Split("::").Length)..]);

    // The documentation of a file's scopes, by the scopes' names.
    private static void ScopeComments(string[] lines, string path, AssemblyResult result, Dictionary<string, List<string>> comments)
    {
        List<string> open = [];
        for (int line = 0; line < lines.Length; line++)
        {
            string text = lines[line].Trim();
            if (text.StartsWith(".endscope", StringComparison.Ordinal) || text.StartsWith(".endproc", StringComparison.Ordinal))
            {
                if (open.Count != 0) { open.RemoveAt(open.Count - 1); }
            }
            else if (Scope().Match(text) is { Success: true } scope)
            {
                open.Add(scope.Groups[1].Value);
                if (text.StartsWith(".scope", StringComparison.Ordinal)
                    && Comment(lines, new AssemblyLocation(path, line, 0), result) is { Count: > 0 } comment)
                {
                    comments.TryAdd(string.Join("::", open), comment);
                }
            }
        }
    }

    // The ranges that hold no instructions: tables, text and filler.
    private static List<(int From, int To)> Data(AssemblyResult result, int origin, int size)
    {
        bool[] code = new bool[size + 1];
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            if (entry.AddressMode.Length == 0) { continue; }
            for (int at = entry.Address; at < entry.Address + entry.Size; at++)
            {
                if (at >= origin && at < origin + size) { code[at - origin] = true; }
            }
        }

        List<(int From, int To)> ranges = [];
        code[size] = true;
        int start = -1;
        for (int at = 0; at <= size; at++)
        {
            if (!code[at]) { if (start < 0) { start = at; } }
            else if (start >= 0) { ranges.Add((origin + start, origin + at - 1)); start = -1; }
        }

        return ranges;
    }

    private static string[] Parts(string scope) => scope.Length == 0 ? [] : scope.Split("::");

    // The documentation above a definition, less the lines this build leaves out.
    private static List<string> Comment(string[] lines, AssemblyLocation location, AssemblyResult result)
    {
        List<string> found = [];

        string name = Defined(lines[location.Line]);

        // How many whole conditional blocks the line is in, each between the definition and its comment.
        int blocks = 0;
        for (int line = location.Line - 1; line >= 0; line--)
        {
            string text = lines[line].Trim();
            if (text.StartsWith(".endif", StringComparison.OrdinalIgnoreCase)) { blocks++; }
            if (blocks > 0 && text.StartsWith(".if", StringComparison.OrdinalIgnoreCase)) { blocks--; }
            if (text.StartsWith(";;", StringComparison.Ordinal))
            {
                if (result.SkippedLines?.IsAssembled(location.Path, line) != false) { found.Insert(0, text); }
            }
            else if (!Conditional().IsMatch(text)
                && (blocks > 0
                    || name.Length == 0
                    || Defined(text) != name
                    || result.SkippedLines?.IsAssembled(location.Path, line) != false))
            {
                // The comment of a name that each branch of a condition defines is above them all, so its definitions in
                // the other branches are passed over.
                break;
            }
        }

        return found;

        // The name a line starts with.
        static string Defined(string text) => LineName().Match(text.Trim()).Value;
    }

    // A link to a name the file has stays; another becomes the name alone.
    private static string Linked(Match match, HashSet<string> known, HashSet<string> entries, string scope)
    {
        string name = match.Groups[1].Value.TrimStart(':');
        for (string at = scope; ; at = at.Contains("::", StringComparison.Ordinal) ? at[..at.LastIndexOf("::", StringComparison.Ordinal)] : "")
        {
            if (known.Contains(at.Length == 0 ? name : $"{at}::{name}")) { return match.Value; }
            if (at.Length == 0) { break; }
        }

        if (entries.Contains(name)) { return $"<Monitor:{name}>"; }
        return ModuleLink().IsMatch(name) ? match.Value : $"`{name}`";
    }

    [GeneratedRegex("^[A-Za-z_][A-Za-z0-9_]*(::[A-Za-z_][A-Za-z0-9_]*)*$")]
    private static partial Regex Identifier();

    // The style's name for a location: PascalCase.
    [GeneratedRegex("^[A-Z][A-Za-z0-9]*[a-z][A-Za-z0-9]*$")]
    private static partial Regex LocationName();

    [GeneratedRegex(@"^[A-Za-z_]\w*")]
    private static partial Regex LineName();

    [GeneratedRegex(@"^\.(if\w*|else\w*|endif)\b", RegexOptions.IgnoreCase)]
    private static partial Regex Conditional();

    [GeneratedRegex(@"<((?:::)?[A-Za-z_]\w*(?::{1,2}[A-Za-z_]\w*)*)>")]
    private static partial Regex Link();

    [GeneratedRegex(@"^[A-Za-z_]\w*:(?!:)")]
    private static partial Regex ModuleName();

    [GeneratedRegex(@"^;; [A-Z]\w*:")]
    private static partial Regex Section();

    [GeneratedRegex(@"^;; {2,4}(\w+) = ")]
    private static partial Regex Entry();

    // A value that a document gives the meaning of, as an In: line does.
    [GeneratedRegex(@"\b([A-Z][A-Z0-9_]{2,}) = ")]
    private static partial Regex Parameter();

    [GeneratedRegex(@"^(?:\.\w+ )?([A-Za-z_]\w*)")]
    private static partial Regex Definition();

    [GeneratedRegex(@"^\.(?:scope|proc) (\w+)")]
    private static partial Regex Scope();

    [GeneratedRegex(@"^[A-Za-z_]\w*:[A-Za-z_]")]
    private static partial Regex ModuleLink();
}
