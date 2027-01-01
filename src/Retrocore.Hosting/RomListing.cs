// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using Retrocore.Assembler;
using Retrocore.Isa;

namespace Retrocore.Hosting;

/// <summary>
///  Writes a source for a ROM that has only a symbol file: its instructions, from its bytes, with the symbol file's
///  names and documentation.
/// </summary>
/// <remarks>
///  <para>
///   The listing is a file on the user's machine, made there from the ROM that is installed, so the debugger and the
///   editor treat it as any other source. It assembles to the ROM's own bytes; a statement that would not is written as
///   <c>.byte</c>.
///  </para>
/// </remarks>
internal static partial class RomListing
{
    // Changes with what the listing looks like, so an older version's file is not used.
    private const string Version = "1";

    private const int CommentColumn = 40;

    /// <summary>
    ///  Gets whether a file is a listing, whose code nobody here wrote and so needs no advice.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>Whether it is.</returns>
    internal static bool Is(string path) => Path.GetFullPath(path).StartsWith(
        Path.GetFullPath(Path.Join(RetrocorePlaces.Current.LocalData, "Listings")) + Path.DirectorySeparatorChar,
        StringComparison.OrdinalIgnoreCase);

    /// <summary>
    ///  Gets a ROM's listing, writing it on first use.
    /// </summary>
    /// <param name="symbolsPath">The symbol file.</param>
    /// <param name="symbolsText">Its text.</param>
    /// <param name="symbols">Its assembly.</param>
    /// <param name="rom">The bytes of the symbol file's range.</param>
    /// <param name="first">The range's first address.</param>
    /// <param name="processor">The CPU whose instructions the ROM has.</param>
    /// <returns>The listing's assembly, or null when it could not be written or does not assemble to the ROM.</returns>
    internal static AssemblyResult? Get(
        string symbolsPath,
        string symbolsText,
        AssemblyResult symbols,
        ReadOnlySpan<byte> rom,
        int first,
        ProcessorVariant processor)
    {
        byte[] key = [.. SHA256.HashData(rom), .. SHA256.HashData(Encoding.UTF8.GetBytes($"{Version} {processor} {symbolsPath} {symbolsText}"))];
        string folder = Path.Join(RetrocorePlaces.Current.LocalData, "Listings", Convert.ToHexStringLower(SHA256.HashData(key))[..12]);
        string path = Path.Join(folder, Path.GetFileName(symbolsPath));
        AssemblyOptions options = new(processor, 0, 0x10000)
        {
            SourceResolver = new SdkSourceResolver()
        };

        try
        {
            HashSet<int> bytes = [];
            if (File.Exists(path)
                && Assemble(File.ReadAllText(path)) is { Success: true } kept
                && !Differences(kept, rom, first, bytes))
            {
                return kept;
            }

            bytes.Clear();
            for (int attempt = 0; attempt < 4; attempt++)
            {
                string text = Write(symbolsPath, symbolsText, symbols, rom, first, processor, bytes);
                AssemblyResult result = Assemble(text);
                if (!result.Success || !Differences(result, rom, first, bytes))
                {
                    if (!result.Success)
                    {
                        AssemblyDiagnostic error = result.Diagnostics[0];
                        Console.Error.WriteLine($"{path}: {error.Location?.Line + 1}: {error.Message}");
                    }

                    Directory.CreateDirectory(folder);

                    Replace(path, text);
                    return result.Success ? result : null;
                }
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            Console.Error.WriteLine($"The listing {path} could not be written: {exception.Message}");
        }

        return null;

        AssemblyResult Assemble(string text) => SourceBuild.AssembleForMachine(new AssemblySource(text, path), options);
    }

    // Writes a file whole and then moves it into place, as another session may be reading or writing it. A move
    // that the other one blocks can be left out, as it writes the same text.
    private static void Replace(string path, string text)
    {
        string part = $"{path}.{Guid.NewGuid():N}";
        try
        {
            File.WriteAllText(part, text);
            try
            {
                if (File.Exists(path)) { File.SetAttributes(path, FileAttributes.Normal); }
                File.Move(part, path, overwrite: true);
                File.SetAttributes(path, FileAttributes.ReadOnly);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException && File.Exists(path))
            {
            }
        }
        finally
        {
            File.Delete(part);
        }
    }

    // Notes the statements that assemble to other bytes than the ROM's.
    private static bool Differences(AssemblyResult result, ReadOnlySpan<byte> rom, int first, HashSet<int> bytes)
    {
        bool any = false;
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            int at = entry.Address - first;
            if (entry.Size == 0 || at < 0 || at + entry.Size > rom.Length) { continue; }
            if (!result.Sections[entry.Section].Bytes.Span.Slice(entry.Offset, entry.Size).SequenceEqual(rom.Slice(at, entry.Size)))
            {
                any |= bytes.Add(entry.Address);
            }
        }

        return any;
    }

    private static string Write(
        string symbolsPath,
        string symbolsText,
        AssemblyResult symbols,
        ReadOnlySpan<byte> rom,
        int first,
        ProcessorVariant processor,
        HashSet<int> asBytes)
    {
        InstructionSet set = CpuCatalog.InstructionSets[processor.ToString()];
        bool[] data = new bool[rom.Length + 1];
        foreach (Match range in DataRange().Matches(symbolsText))
        {
            int from = Hex(range.Groups[1].ValueSpan) - first, to = Hex(range.Groups[2].ValueSpan) - first;
            for (int at = from; at <= to; at++) { data[at] = true; }
        }

        HashSet<string> equates = Equates(symbolsText);

        // The symbol file's definitions, with the scope and the comment of each: those in the ROM become labels.
        SortedDictionary<int, List<(string Scope, string Name, List<string> Comment)>> labels = [];
        StringBuilder locations = new();
        List<string> scopes = [];
        List<string> comment = [];
        List<string> heading = [];
        string written = "";
        HashSet<string> opened = [];
        HashSet<string> locationNames = [];
        foreach (string line in symbolsText.Split('\n'))
        {
            string text = line.TrimEnd('\r');
            if (text.StartsWith(";;", StringComparison.Ordinal)) { comment.Add(text); continue; }
            if (text.StartsWith(".scope ", StringComparison.Ordinal)) { scopes.Add(text.Split(' ')[1]); }
            else if (text == ".endscope") { scopes.RemoveAt(scopes.Count - 1); }
            else if (Equate().Match(text) is { Success: true } equate)
            {
                int value = Hex(equate.Groups[2].ValueSpan);
                string scope = string.Join("::", scopes);
                locationNames.Add(equate.Groups[1].Value);
                string full = scope.Length == 0 ? equate.Groups[1].Value : $"{scope}::{equate.Groups[1].Value}";
                if (value >= first && value < first + rom.Length && !equates.Contains(full))
                {
                    if (!labels.TryGetValue(value, out var here)) { labels[value] = here = []; }
                    here.Add((scope, equate.Groups[1].Value, [.. comment]));
                }
                else
                {
                    Enter(locations, ref written, scope, opened);
                    foreach (string part in comment) { locations.Append(part).Append('\n'); }
                    locations.Append(text).Append("\n\n");
                }
            }
            else if (Value().IsMatch(text))
            {
                Enter(locations, ref written, string.Join("::", scopes), opened);
                foreach (string part in comment) { locations.Append(part).Append('\n'); }
                locations.Append(text).Append("\n\n");
            }
            else if (heading.Count == 0 && comment.Count != 0 && text.Length == 0) { heading.AddRange(comment); }

            comment.Clear();
        }

        Enter(locations, ref written, "", opened);

        // The names an operand can take: a place in the ROM by its first label, and a location that has one name.
        Dictionary<int, string> names = [];

        // The equates at the ROM's addresses, which only some operands mean.
        Dictionary<int, string> others = [];
        foreach (AssemblySymbol symbol in symbols.SymbolDefinitions)
        {
            if (symbol.Value is < 0 or > 0xFFFF) { continue; }
            int value = (int)symbol.Value;
            if (value >= first && value < first + rom.Length)
            {
                if (equates.Contains(symbol.Name)) { others[value] = others.ContainsKey(value) ? "" : symbol.Name; }
                continue;
            }

            string plain = symbol.Name[(symbol.Name.LastIndexOf(':') + 1)..];
            bool own = string.Equals(Path.GetFileName(symbol.Location?.Path), Path.GetFileName(symbolsPath), StringComparison.OrdinalIgnoreCase);
            if (!LocationName().IsMatch(plain) && !(own && locationNames.Contains(plain))) { continue; }
            names[value] = names.ContainsKey(value) ? "" : symbol.Name;
        }

        foreach ((int address, var here) in labels)
        {
            names[address] = here[0].Scope.Length == 0 ? here[0].Name : $"{here[0].Scope}::{here[0].Name}";
        }

        // Where each statement starts, then the branch targets among them that have no name.
        List<(int Address, int Size, DisassembledInstruction? Instruction)> statements = [];
        for (int at = 0; at < rom.Length;)
        {
            int limit = 1;
            while (at + limit < rom.Length && limit < 8 && !labels.ContainsKey(first + at + limit) && data[at + limit] == data[at])
            {
                limit++;
            }

            if (!data[at]
                && !asBytes.Contains(first + at)
                && Disassembler.TryDecode(rom.Slice(at, Math.Min(limit, DisassembledInstruction.MaximumSize)), (uint)(first + at), set, out DisassembledInstruction instruction)
                && instruction.Size <= limit)
            {
                statements.Add((first + at, instruction.Size, instruction));
                at += instruction.Size;
            }
            else
            {
                int size = data[at] ? limit : 1;
                statements.Add((first + at, size, null));
                at += size;
            }
        }

        HashSet<int> named = [.. names.Keys];
        HashSet<int> starts = [.. statements.Select(statement => statement.Address)];
        foreach ((_, _, DisassembledInstruction? instruction) in statements)
        {
            if (instruction is { DirectTarget: { } target } jump
                && starts.Contains((int)target)
                && !names.ContainsKey((int)target)
                && !(IsJump(jump) && others.ContainsKey((int)target)))
            {
                names[(int)target] = $"L_{target:X4}";
            }
        }

        StringBuilder source = new();
        source.Append("; Made by Retrocore from the ROM installed here and its symbols, as there is no source for it. It assembles to the\n");
        source.Append("; same bytes. To change it, copy it to a project; this copy is written again when it is missing.\n;\n");
        foreach (string line in heading.Take(1)) { source.Append(line).Append('\n'); }
        source.Append(CultureInfo.InvariantCulture, $"\n.cpu {processor}\n\n");
        foreach (Match include in Include().Matches(symbolsText))
        {
            string included = Path.GetFullPath(Path.Join(Path.GetDirectoryName(symbolsPath), include.Groups[1].Value)).Replace('\\', '/');
            source.Append(CultureInfo.InvariantCulture, $".include \"{included}\"\n\n");
        }

        source.Append(locations).Append(CultureInfo.InvariantCulture, $"\n.org ${first:X4}\n\n");
        string current = "";
        foreach ((int address, int size, DisassembledInstruction? instruction) in statements)
        {
            if (labels.TryGetValue(address, out var here))
            {
                foreach ((string scope, string name, List<string> documentation) in here)
                {
                    if (scope != current) { Enter(source, ref current, scope, opened); } else { source.Append('\n'); }
                    foreach (string line in documentation) { source.Append(line).Append('\n'); }
                    source.Append(name).Append(":\n");
                }
            }
            else if (!named.Contains(address) && names.TryGetValue(address, out string? made))
            {
                // A made name is outside every scope, so that any part of the ROM reaches it.
                Enter(source, ref current, "", opened);
                source.Append(made).Append(":\n");
            }

            ReadOnlySpan<byte> bytes = rom.Slice(address - first, size);
            string text = instruction is { } decoded ? Instruction(decoded) : Data(bytes);
            string shown = instruction is null ? "" : $"  {string.Join(' ', bytes.ToArray().Select(value => value.ToString("X2", CultureInfo.InvariantCulture)))}";
            source.Append(CultureInfo.InvariantCulture, $"    {text.PadRight(CommentColumn - 4)} ; {address:X4}{shown}\n");
        }

        Enter(source, ref current, "", opened);
        return source.ToString();

        static bool IsJump(DisassembledInstruction instruction) => instruction.ToString().StartsWith('J');

        // The name an operand has for an address, or null. Where an equate has one too, a branch still means this ROM's own; a
        // JMP or JSR to code can be for either bank, so it gets none; and another operand means the equate, unless the
        // symbol file has a label in the code there.
        string? NameOf(int address, DisassembledInstruction instruction)
        {
            string? name = names.TryGetValue(address, out string? own) && own.Length != 0 ? own : null;
            bool isJump = IsJump(instruction);
            bool isBranch = instruction.DirectTarget is not null && !isJump;
            if (isBranch || !others.TryGetValue(address, out string? other)) { return name; }
            if (!data[address - first])
            {
                if (isJump) { return null; }
                if (named.Contains(address)) { return name; }
            }

            return other.Length != 0 ? other : name;
        }

        string Instruction(DisassembledInstruction instruction)
        {
            string text = instruction.ToString();
            int space = text.IndexOf(' ');
            if (space < 0) { return text.ToLowerInvariant(); }
            string operand = text[(space + 1)..];
            if (!operand.StartsWith('#'))
            {
                operand = Number().Replace(operand, match =>
                    NameOf(Hex(match.Groups[1].ValueSpan), instruction) is { } name ? $"::{name}" : match.Value);
            }

            return $"{text[..space].ToLowerInvariant()} {Local(operand, current)}";
        }

        static string Data(ReadOnlySpan<byte> bytes) =>
            $".byte {string.Join(", ", bytes.ToArray().Select(value => $"${value:X2}"))}";
    }

    // A name from the outermost scope, as short as its place allows.
    private static string Local(string operand, string scope) =>
        scope.Length != 0 && operand.Contains($"::{scope}::", StringComparison.Ordinal)
            ? operand.Replace($"::{scope}::", "", StringComparison.Ordinal)
            : scope.Length == 0 ? Outermost().Replace(operand, "$1") : operand;

    private static void Enter(StringBuilder text, ref string current, string scope, HashSet<string> opened)
    {
        if (current == scope) { return; }
        if (current.Length != 0)
        {
            foreach (string _ in current.Split("::")) { text.Append(".endscope\n"); }
        }

        text.Append('\n');
        if (scope.Length != 0)
        {
            string path = "";
            foreach (string part in scope.Split("::"))
            {
                path += $"::{part}";
                text.Append(CultureInfo.InvariantCulture, $".scope {part}{(opened.Add(path) ? "" : " continued")}\n");
            }

            text.Append('\n');
        }

        current = scope;
    }

    /// <summary>
    ///  Gets the names of a symbol file that are equates at its ROM's addresses and name no statement of the ROM's own: the
    ///  other bank's of an Apple IIc's ROM, other memory's, or a table's start less an index.
    /// </summary>
    /// <param name="symbolsText">The symbol file's text.</param>
    /// <returns>The names, with their scopes.</returns>
    internal static HashSet<string> Equates(string symbolsText) =>
        [.. EquateName().Matches(symbolsText).Select(match => match.Groups[1].Value)];

    private static int Hex(ReadOnlySpan<char> digits) => int.Parse(digits, NumberStyles.HexNumber, CultureInfo.InvariantCulture);

    [GeneratedRegex(@"^([A-Za-z_]\w*) = \$([0-9A-F]+)$")]
    private static partial Regex Equate();

    [GeneratedRegex(@"^[A-Za-z_]\w* = \d+$")]
    private static partial Regex Value();

    [GeneratedRegex(@"^; data: \$([0-9A-F]{4})-\$([0-9A-F]{4})", RegexOptions.Multiline)]
    private static partial Regex DataRange();

    [GeneratedRegex(@"^; equate: ([\w:]+)", RegexOptions.Multiline)]
    private static partial Regex EquateName();

    [GeneratedRegex(@"\$([0-9A-F]+)")]
    private static partial Regex Number();

    [GeneratedRegex(@"(^|[(\[ ,])::")]
    private static partial Regex Outermost();

    [GeneratedRegex("^\\.include \"([^\"]+)\"", RegexOptions.Multiline)]
    private static partial Regex Include();

    [GeneratedRegex("^[A-Z][A-Za-z0-9]*[a-z][A-Za-z0-9]*$")]
    private static partial Regex LocationName();
}
