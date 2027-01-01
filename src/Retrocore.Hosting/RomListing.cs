// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using Retrocore.Assembler;
using Retrocore.Cpu.I80286;
using Retrocore.Cpu.I8086;
using Retrocore.Cpu.M68000;
using Retrocore.Cpu.Tms9900;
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
    private const string Version = "6";

    private const int CommentColumn = 40;

    // The CPU with banks, whose immediate operands are of 8 or 16 bits.
    private const string WideCpu = "W65C816";

    /// <summary>
    ///  Gets whether a file is a listing, whose code nobody here wrote and so needs no advice.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>Whether it is.</returns>
    internal static bool Is(string path) => Path.GetFullPath(path).StartsWith(
        Path.GetFullPath(Path.Join(RetrocorePlaces.Current.LocalData, "Listings")) + Path.DirectorySeparatorChar,
        StringComparison.OrdinalIgnoreCase);

    /// <summary>
    ///  Gets the listing of a part of a ROM that has no source, from the symbol file that is for the bytes installed. It can
    ///  take the place of the source's assembly.
    /// </summary>
    /// <param name="set">The symbol files of the machine's family.</param>
    /// <param name="directory">The folder of the family's ROM sources.</param>
    /// <param name="part">The part's name, the first of its symbol files' names.</param>
    /// <param name="rom">The ROM the part is in, or a bank of it.</param>
    /// <param name="origin">The address of the ROM's first byte.</param>
    /// <param name="processor">The CPU whose instructions the part has, as <c>.cpu</c> names it.</param>
    /// <param name="machine">
    ///  The variant of the machine's own ROM, if that is known: its file is taken where another one's has the same bytes.
    /// </param>
    /// <returns>
    ///  The listing's assembly, or null when no symbol file is for these bytes. Where the listing could not be written, it
    ///  is the symbol file's, which has the names and no statements.
    /// </returns>
    internal static AssemblyResult? Find(
        RomSymbolSet set,
        string directory,
        string part,
        ReadOnlySpan<byte> rom,
        int origin,
        string processor,
        string? machine = null)
    {
        foreach (string variant in set.Variants.OrderBy(variant => variant == machine ? 0 : 1))
        {
            string path = Path.Join(directory, set.Folder, $"{part}.{variant}.asm");
            if (!SdkFiles.Exists(path)) { continue; }
            string text = SdkFiles.ReadAllText(path);
            if (SymbolModule.Installed(text, rom, origin) is not { } range) { continue; }
            ReadOnlySpan<byte> bytes = rom.Slice(range.First - origin, range.Last - range.First + 1);
            AssemblyResult symbols = SymbolModule.Assemble(new AssemblySource(text, path));
            return Get(path, text, symbols, bytes, range.First, processor) ?? symbols;
        }

        return null;
    }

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
        string processor)
    {
        byte[] key = [.. SHA256.HashData(rom), .. SHA256.HashData(Encoding.UTF8.GetBytes($"{Version} {processor} {symbolsPath} {symbolsText}"))];
        string folder = Path.Join(RetrocorePlaces.Current.LocalData, "Listings", Convert.ToHexStringLower(SHA256.HashData(key))[..12]);
        string path = Path.Join(folder, Path.GetFileName(symbolsPath));
        InstructionSet set = CpuCatalog.InstructionSets[processor];
        // A statement that comes out longer at first moves those after it.
        const int Spare = 0x1000;
        int size = rom.Length;
        bool isLarge = set.AddressBits > 16 && processor != WideCpu;
        AssemblyOptions options = new(processor, isLarge ? first : 0, isLarge ? (int)Math.Min(rom.Length + Spare, set.AddressMask + 1L - first) : 0x10000)
        {
            SourceResolver = new SdkSourceResolver()
        };

        try
        {
            HashSet<int> bytes = [];
            if (File.Exists(path)
                && File.ReadAllText(path) is { } keptText
                && Assemble(keptText) is { Success: true } kept
                && !Differences(kept, keptText, path, rom, first, bytes))
            {
                if (isLarge && !File.Exists(Path.ChangeExtension(path, ".cfg"))) { WriteConfiguration(); }
                return kept;
            }

            // A statement that isn't the ROM's own is written again with no name, and then as bytes.
            HashSet<int> plain = [];
            bytes.Clear();
            const int Attempts = 12;
            for (int attempt = 1; attempt <= Attempts; attempt++)
            {
                string text = Write(symbolsPath, symbolsText, symbols, rom, first, processor, plain, bytes);
                AssemblyResult result = Assemble(text);
                HashSet<int> wrong = [];
                bool isWrong = result.Success ? Differences(result, text, path, rom, first, wrong) : Errors(result, text, path, wrong);
                if (isWrong && attempt != Attempts)
                {
                    bool isNew = false;
                    foreach (int address in wrong) { isNew |= plain.Add(address) || bytes.Add(address); }
                    if (isNew) { continue; }
                }

                if (!result.Success)
                {
                    AssemblyDiagnostic error = result.Diagnostics[0];
                    Console.Error.WriteLine($"{path}: {error.Location?.Line + 1}: {error.Message}");
                }

                Directory.CreateDirectory(folder);

                if (isLarge) { WriteConfiguration(); }
                Replace(path, text);
                return result.Success && !isWrong ? result : null;
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            Console.Error.WriteLine($"The listing {path} could not be written: {exception.Message}");
        }

        return null;

        // The editor assembles a source into 64K from 0, but for one with a configuration beside it.
        void WriteConfiguration() => Replace(Path.ChangeExtension(path, ".cfg"), Configuration(first, size));

        AssemblyResult Assemble(string text) => set.AddressBits > 16 || set.Description != M6502Isa.Description
            ? SdkModules.AssembleAnyCpu(new AssemblySource(text, path), options)
            : SourceBuild.AssembleForMachine(new AssemblySource(text, path), options);
    }

    private static string Configuration(int first, int size) => $$"""
        # Where the listing beside this assembles: the ROM's addresses.
        MEMORY {
            ROM: start = ${{first:X}}, size = ${{size:X}}, fill = yes, file = %O;
        }

        SEGMENTS {
            CODE: load = ROM, type = ro;
        }

        """;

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

    // Notes the statements that assemble to other bytes than the ROM's. One of another size moves those after it, and so
    // what refers to them, which is no fault of theirs: only it is noted then.
    private static bool Differences(AssemblyResult result, string text, string path, ReadOnlySpan<byte> rom, int first, HashSet<int> bytes)
    {
        string[] lines = text.Split('\n');
        List<int> resized = [], changed = [];
        bool isMoved = false;
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            if (entry.Size == 0
                || entry.Location?.Path != path
                || entry.Location.Line >= lines.Length
                || StatementAddress().Match(lines[entry.Location.Line]) is not { Success: true } statement)
            {
                continue;
            }

            // Where the statement is in the ROM, which is not where code that is copied runs.
            int address = Hex(statement.Groups[1].ValueSpan);
            int place = result.Sections[entry.Section].Origin + entry.Offset;
            int digits = statement.Groups[2].Length;
            if ((digits != 0 && (digits + 1) / 3 != entry.Size) || address < first || address - first + entry.Size > rom.Length)
            {
                resized.Add(address);
            }
            else if (place != address) { isMoved = true; }
            else if (!result.Sections[entry.Section].Bytes.Span.Slice(entry.Offset, entry.Size)
                .SequenceEqual(rom.Slice(address - first, entry.Size)))
            {
                changed.Add(address);
            }
        }

        bytes.UnionWith(resized.Count != 0 ? resized : changed);
        return isMoved || resized.Count + changed.Count != 0;
    }

    // Notes the statements that do not assemble, by the address in each one's comment. Returns whether there are any.
    private static bool Errors(AssemblyResult result, string text, string path, HashSet<int> addresses)
    {
        string[] lines = text.Split('\n');
        foreach (AssemblyDiagnostic diagnostic in result.Diagnostics)
        {
            if (diagnostic.Location is { } location
                && location.Path == path
                && location.Line < lines.Length
                && StatementAddress().Match(lines[location.Line]) is { Success: true } address)
            {
                addresses.Add(Hex(address.Groups[1].ValueSpan));
            }
        }

        return addresses.Count != 0;
    }

    private static string Write(
        string symbolsPath,
        string symbolsText,
        AssemblyResult symbols,
        ReadOnlySpan<byte> rom,
        int first,
        string processor,
        HashSet<int> plain,
        HashSet<int> asBytes)
    {
        InstructionSet set = CpuCatalog.InstructionSets[processor];
        bool is6502 = set.Description == M6502Isa.Description;
        bool isWide = processor == WideCpu;
        bool is8086 = set.Description == I8086Isa.Description || set.Description == I80286Isa.Description;
        bool is68000 = set.Description == M68000Isa.Description;
        int symbolsRange = rom.Length;
        int bank = Bank().Match(symbolsText) is { Success: true } inBank ? Hex(inBank.Groups[1].ValueSpan) : 0;
        bool[] data = Ranges("data"), gaps = Ranges("gap"), wideAccumulator = Ranges("a16"), wideIndex = Ranges("i16");

        // A smaller number is rather a count or an offset than an address, where the instruction doesn't tell.
        const int Smallest = 0x100;

        // How far from its place in the ROM each byte runs, and the names of the places in code that runs elsewhere.
        int[] moved = new int[rom.Length], runs = new int[rom.Length];
        int runCount = 0;
        foreach (Match run in Run().Matches(symbolsText))
        {
            int from = Hex(run.Groups[1].ValueSpan), to = Hex(run.Groups[2].ValueSpan);
            moved.AsSpan(from - first, to - from + 1).Fill(Hex(run.Groups[3].ValueSpan) - from);
            runs.AsSpan(from - first, to - from + 1).Fill(++runCount);
        }

        Dictionary<string, int> movedLabels = CopiedLabels(symbolsText);

        HashSet<string> equates = Equates(symbolsText);

        // The locations with a name in capitals that are in a file the symbol file includes.
        HashSet<string> includedNames =
        [
            .. IncludedLocations().Matches(symbolsText).SelectMany(match => match.Groups[1].Value.Split(", "))
        ];

        // Names that aren't for a memory operand, such as those of a chip's registers, which a variable can share a value with.
        HashSet<string> numbers = [.. NumberName().Matches(symbolsText).Select(match => match.Groups[1].Value)];

        // The symbol file's definitions, with the scope and the comment of each: those in the ROM become labels, by where they
        // are there, and so do those in code that runs elsewhere.
        SortedDictionary<int, List<(string Scope, string Name, List<string> Comment)>> labels = [], copyLabels = [];
        StringBuilder locations = new();
        List<string> scopes = [];
        List<string> comment = [];
        List<string> heading = [];
        string written = "";
        HashSet<string> opened = [];
        HashSet<string> locationNames = [], valueNames = [];

        // The values before an included file choose what it defines, so they come before it here too.
        bool isBeforeInclude = Include().IsMatch(symbolsText);
        List<string> choices = [];
        foreach (string line in symbolsText.Split('\n'))
        {
            string text = line.TrimEnd('\r');
            if (text.StartsWith(";;", StringComparison.Ordinal)) { comment.Add(text); continue; }
            if (isBeforeInclude && Include().IsMatch(text)) { isBeforeInclude = false; }
            if (isBeforeInclude && Value().IsMatch(text)) { choices.Add(text); continue; }
            if (text.StartsWith(".scope ", StringComparison.Ordinal)) { scopes.Add(text.Split(' ')[1]); }
            else if (text == ".endscope") { scopes.RemoveAt(scopes.Count - 1); }
            else if (Equate().Match(text) is { Success: true } equate)
            {
                int value = Hex(equate.Groups[2].ValueSpan);
                string scope = string.Join("::", scopes);
                locationNames.Add(equate.Groups[1].Value);
                string full = scope.Length == 0 ? equate.Groups[1].Value : $"{scope}::{equate.Groups[1].Value}";

                // A label of a banked CPU's ROM has its bank in the symbol file.
                bool isLabel = isWide
                    ? IsOwn(value)
                    : value >= first && value < first + symbolsRange && !gaps[value - first] && !equates.Contains(full);

                bool isMoved = movedLabels.TryGetValue(full, out int place);
                if (isMoved) { (value, isLabel) = (place, true); }
                if (isLabel)
                {
                    if (isWide) { value &= 0xFFFF; }

                    var places = isMoved ? copyLabels : labels;
                    if (!places.TryGetValue(value, out var here)) { places[value] = here = []; }
                    here.Add((scope, equate.Groups[1].Value, [.. comment]));
                }
                else
                {
                    Enter(locations, ref written, scope, opened);
                    foreach (string part in comment) { locations.Append(part).Append('\n'); }
                    locations.Append(text).Append("\n\n");
                }
            }
            else if (Value().Match(text) is { Success: true } number)
            {
                valueNames.Add(string.Join("::", [.. scopes, number.Groups[1].Value]));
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
            // A 68000's hardware is often at its memory's end, and then written with all 32 bits.
            const uint LastBank = 0xFF00_0000;
            bool isAtEnd = is68000 && symbol.Value is >= LastBank and <= uint.MaxValue;
            if (symbol.Value < 0 || (symbol.Value > set.AddressMask && !isAtEnd)) { continue; }
            if (movedLabels.ContainsKey(symbol.Name)) { continue; }
            int value = unchecked((int)symbol.Value);
            bool isLocation = IsLocation(symbol);
            if (isWide)
            {
                if (isLocation && !IsOwn(value)) { others[value] = others.ContainsKey(value) ? "" : symbol.Name; }
                continue;
            }

            if (value >= first && value < first + rom.Length && !gaps[value - first])
            {
                if (equates.Contains(symbol.Name)) { others[value] = others.ContainsKey(value) ? "" : symbol.Name; }
                continue;
            }

            if (!isLocation || numbers.Contains(symbol.Name)) { continue; }
            names[value] = names.ContainsKey(value) ? "" : symbol.Name;
        }

        foreach ((int address, var here) in labels) { names[address] = FullName(here[0]); }

        // The names in code that runs elsewhere, by where they are in the ROM, as several places can run at one address. From
        // outside that code, an address has the name of the only place that runs there.
        Dictionary<int, string> copied = [], reached = [];
        foreach ((int address, var here) in copyLabels)
        {
            int runsAt = RunsAt(address);
            copied[address] = FullName(here[0]);
            if (runsAt >= first && runsAt < first + rom.Length && moved[runsAt - first] == 0 && !gaps[runsAt - first])
            {
                continue;
            }

            reached[runsAt] = reached.ContainsKey(runsAt) ? "" : copied[address];
        }

        // The calls of a Macintosh's ROM are words that start with $A, and those in an early Atari ST's GEM with $F, which are
        // no instructions of the CPU.
        Dictionary<int, string> traps = is68000 ? Traps(rom) : [];

        // A name that an 8086's IN or OUT uses is a port's, which no address in memory has.
        Dictionary<int, string> ports = [];
        string? segmentName = null;
        int segment = 0;
        if (is8086) { ReadSegment(); }

        // Where each statement starts, then the branch targets among them that have no name.
        List<(int Address, int Size, DisassembledInstruction? Instruction)> statements = [];
        for (int at = 0; at < rom.Length;)
        {
            if (gaps[at]) { at++; continue; }
            if (traps.ContainsKey(first + at))
            {
                statements.Add((first + at, 2, null));
                at += 2;
                continue;
            }

            int limit = 1;
            while (at + limit < rom.Length
                && limit < (data[at] ? 8 : DisassembledInstruction.MaximumSize)
                && !labels.ContainsKey(first + at + limit)
                && !copyLabels.ContainsKey(first + at + limit)
                && data[at + limit] == data[at]
                && !gaps[at + limit]
                && runs[at + limit] == runs[at])
            {
                limit++;
            }

            if (!data[at]
                && Disassembler.TryDecode(rom.Slice(at, limit), (uint)RunsAt(first + at), set, State(at), out DisassembledInstruction instruction)
                && instruction.Size <= limit)
            {
                // One that doesn't assemble to its bytes is written as them, whole, so that the next starts where it does.
                statements.Add((first + at, instruction.Size, asBytes.Contains(first + at) ? null : instruction));
                at += instruction.Size;
            }
            else
            {
                int size = data[at] ? limit : 1;
                statements.Add((first + at, size, null));
                at += size;
            }
        }

        // What follows a CS prefix, which is a statement of its own, is in the ROM's segment.
        HashSet<int> ofRom = [];
        for (int next = 1; is8086 && next < statements.Count; next++)
        {
            (int address, int size, DisassembledInstruction? prefix) = statements[next - 1];
            if (prefix is not null && size == 1 && rom[address - first] == 0x2E)
            {
                ofRom.Add(statements[next].Address);
            }
        }

        HashSet<int> named = [.. names.Keys];
        HashSet<int> starts = [.. statements.Select(statement => statement.Address)];
        Dictionary<int, string> made = [];

        // The statement whose operand is being named.
        int position = first;
        foreach ((int address, _, DisassembledInstruction? instruction) in statements)
        {
            if (instruction is not { } jump) { continue; }
            if ((TargetOf(jump) ?? (is68000 ? RelativeAddress(jump) : null)) is not { } directTarget) { continue; }
            position = address;
            int target = (int)directTarget;
            if (PlaceInCopy(target) is { } place)
            {
                if (starts.Contains(place) && copied.TryAdd(place, $"L_{place:X4}")) { made[place] = copied[place]; }
            }
            else if (starts.Contains(target)
                && moved[target - first] == 0
                && !names.ContainsKey(target)
                && !(IsJump(jump) && others.ContainsKey(target)))
            {
                made[target] = names[target] = $"L_{target:X4}";
            }
        }

        StringBuilder source = new();
        source.Append("; Made by Retrocore from the ROM installed here and its symbols, as there is no source for it. It assembles to the\n");
        source.Append("; same bytes. To change it, copy it to a project; this copy is written again when it is missing.\n;\n");
        foreach (string line in heading.Take(1)) { source.Append(line).Append('\n'); }
        source.Append(CultureInfo.InvariantCulture, $"\n.cpu {processor}\n\n");
        foreach (string choice in choices) { source.Append(choice).Append('\n'); }
        foreach (Match include in Include().Matches(symbolsText))
        {
            string included = Path.GetFullPath(Path.Join(Path.GetDirectoryName(symbolsPath), include.Groups[1].Value)).Replace('\\', '/');
            source.Append(CultureInfo.InvariantCulture, $".include \"{included}\"\n\n");
        }

        source.Append(locations).Append(CultureInfo.InvariantCulture, $"\n.org ${first:X4}\n\n");
        string current = "";
        int expected = first;
        string accumulator = "", index = "";
        int distance = 0;
        foreach ((int address, int size, DisassembledInstruction? instruction) in statements)
        {
            position = address;
            if (address != expected)
            {
                MoveTo(address, 0);
                Enter(source, ref current, "", opened);
                source.Append(CultureInfo.InvariantCulture, $".org ${address:X4}\n\n");
            }

            expected = address + size;

            // A name for where the code is in the ROM comes before the address it runs at.
            if (labels.TryGetValue(address, out var here))
            {
                MoveTo(address, 0);
                Label(here);
            }

            MoveTo(address, moved[address - first]);
            if (copyLabels.TryGetValue(address, out here)) { Label(here); }
            if (made.TryGetValue(address, out string? madeName))
            {
                // A made name is outside every scope, so that any part of the ROM reaches it.
                Enter(source, ref current, "", opened);
                source.Append(madeName).Append(":\n");
            }

            ReadOnlySpan<byte> bytes = rom.Slice(address - first, size);
            if (isWide && instruction is not null && ImmediateOf(bytes[0]) is { } immediate)
            {
                ref string width = ref (immediate == 'a' ? ref accumulator : ref index);
                string needed = $".{immediate}{(size == 3 ? 16 : 8)}";
                if (width != needed) { source.Append(CultureInfo.InvariantCulture, $"    {needed}\n"); }
                width = needed;
            }

            // The assembler follows the widths these set.
            if (isWide && bytes[0] is 0xC2 or 0xE2 or 0xFB or 0x28) { accumulator = index = ""; }
            string text = instruction is { } decoded ? Instruction(decoded, plain.Contains(address)) : traps.GetValueOrDefault(address) ?? Data(bytes);
            string shown = instruction is null ? "" : $"  {string.Join(' ', bytes.ToArray().Select(value => value.ToString("X2", CultureInfo.InvariantCulture)))}";
            source.Append(CultureInfo.InvariantCulture, $"    {text.PadRight(CommentColumn - 4)} ; {address:X4}{shown}\n");
        }

        Enter(source, ref current, "", opened);
        return source.ToString();

        // The address at which a place in the ROM runs.
        int RunsAt(int address) => address + moved[address - first];

        // Goes on at an address that is this far from the place in the ROM.
        void MoveTo(int address, int to)
        {
            if (distance == to) { return; }
            distance = to;
            Enter(source, ref current, "", opened);
            source.Append(CultureInfo.InvariantCulture, $"\n.logicalorg{(to == 0 ? "" : $" ${address + to:X4}")}\n");
        }

        void Label(List<(string Scope, string Name, List<string> Comment)> here)
        {
            foreach ((string scope, string name, List<string> documentation) in here)
            {
                if (scope != current) { Enter(source, ref current, scope, opened); } else { source.Append('\n'); }
                foreach (string line in documentation) { source.Append(line).Append('\n'); }
                source.Append(name).Append(":\n");
            }
        }

        static string FullName((string Scope, string Name, List<string>) label) =>
            label.Scope.Length == 0 ? label.Name : $"{label.Scope}::{label.Name}";

        // Where in the ROM an address is for the code that runs elsewhere with this statement, or null for any other address.
        int? PlaceInCopy(int address)
        {
            int run = runs[position - first], place = address - moved[position - first];
            return run != 0 && place >= first && place < first + symbolsRange && runs[place - first] == run ? place : null;
        }

        // The name of an address outside the copy, or null. A small number is rather a location than a place in a copy.
        string? NameAt(int address, bool isJump)
        {
            return names.TryGetValue(address, out string? name) || ((isJump || address >= Smallest) && reached.TryGetValue(address, out name))
                ? name.Length != 0 ? name : null
                : null;
        }

        bool IsLocation(AssemblySymbol symbol)
        {
            string inner = symbol.Name[(symbol.Name.LastIndexOf(':') + 1)..];
            if (valueNames.Contains(symbol.Name)) { return false; }
            bool isOwn = string.Equals(Path.GetFileName(symbol.Location?.Path), Path.GetFileName(symbolsPath), StringComparison.OrdinalIgnoreCase);
            return LocationName().IsMatch(inner)
                || includedNames.Contains(symbol.Name)
                || equates.Contains(symbol.Name)
                || (isOwn && locationNames.Contains(inner))
                || (is68000 && !isOwn && SystemVariableName().IsMatch(inner));
        }

        static bool IsJump(DisassembledInstruction instruction) =>
            instruction.Flow is DisassemblyFlow.Jump or DisassemblyFlow.Call or DisassemblyFlow.IndirectJump
                && instruction.RelativeTarget is null;

        // The name an operand has for an address, or null. Where an equate has one too, a branch still means this ROM's own; a
        // JMP or JSR to code can be for either bank, so it gets none; and another operand means the equate, unless the
        // symbol file has a label in the code there. Code that is copied to RAM can only mean the other bank by a jump to an
        // address that isn't in the copy.
        string? NameOf(int address, DisassembledInstruction instruction)
        {
            if (PlaceInCopy(address) is { } place)
            {
                // Where the copy has no label, an address outside the ROM can still have a name of its own, such as an equate's.
                return copied.GetValueOrDefault(place)
                    ?? (address >= Smallest && (address < first || address >= first + symbolsRange) ? NameAt(address, isJump: false) : null);
            }

            bool isJump = IsJump(instruction);
            bool isBranch = instruction.DirectTarget is not null && !isJump;
            string? name = NameAt(address, instruction.DirectTarget is not null);
            if (isBranch || !others.TryGetValue(address, out string? other)) { return name; }
            if (!data[address - first] && !(isJump && distance != 0))
            {
                if (isJump) { return null; }
                if (named.Contains(address)) { return name; }
            }

            return other.Length != 0 ? other : name;
        }

        string Instruction(DisassembledInstruction instruction, bool isPlain)
        {
            string text = instruction.ToString();
            int space = text.IndexOf(' ');
            if (space < 0) { return text.ToLowerInvariant(); }
            string operand = text[(space + 1)..];

            // A zero-page address that a 6502's instruction has in two bytes would be assembled in one.
            bool isAbsolute = is6502
                && instruction.Size == 3
                && operand.StartsWith("$00", StringComparison.Ordinal)
                && instruction.DirectTarget is null;

            if (isPlain) { return $"{text[..space].ToLowerInvariant()} {(isAbsolute ? "a:" : "")}{operand}"; }
            if (is8086)
            {
                return $"{text[..space].ToLowerInvariant()} {Local(SegmentedOperand(instruction, text[..space], operand), current)}";
            }

            if (!is6502 && !isWide)
            {
                return $"{text[..space].ToLowerInvariant()} {Local(OtherOperand(instruction, operand), current)}";
            }

            if (isWide)
            {
                return $"{text[..space].ToLowerInvariant()} {Local(WideOperand(instruction, operand), current)}";
            }

            if (!operand.StartsWith('#'))
            {
                operand = Number().Replace(operand, match =>
                    NameOf(Hex(match.Groups[1].ValueSpan), instruction) is { } name ? $"::{name}" : match.Value);
            }

            operand = Local(operand, current);
            if (isAbsolute) { operand = operand.StartsWith(':') ? $"a: {operand}" : $"a:{operand}"; }
            return $"{text[..space].ToLowerInvariant()} {operand}";
        }

        // Another CPU's operand: the address it is for, and any whole address that has a name, as Z80's LD HL has. A small
        // number is rather a count, and one after # a value.
        string OtherOperand(DisassembledInstruction instruction, string operand)
        {
            uint? address = instruction.DirectTarget ?? instruction.MemoryOperandAddress();
            bool isGpl = set.Description == GplIsa.Description;

            // What a TMS 9900 adds or masks is no address.
            if (set.Description == Tms9900Isa.Description && instruction.ToString().Split(' ')[0] is "AI" or "ANDI" or "ORI")
            {
                return operand;
            }

            return Number().Replace(operand, match =>
            {
                if (!int.TryParse(match.Groups[1].ValueSpan, NumberStyles.HexNumber, CultureInfo.InvariantCulture, out int value))
                {
                    return match.Value;
                }

                // GPL's addresses are as short as they are. One is after @ or *, or in a memory's parentheses. Only those
                // of a branch and in ROM() are this ROM's; the others are in the CPU's memory or the display's.
                if (isGpl)
                {
                    bool isPlace = match.Index != 0 && operand[match.Index - 1] is '@' or '*' or '(';
                    bool isRom = address == (uint)value && !isPlace
                        || operand.AsSpan(0, match.Index).EndsWith("ROM(", StringComparison.OrdinalIgnoreCase);

                    if (!isPlace && !isRom) { return match.Value; }
                    bool isInRange = value >= first && value < first + symbolsRange;
                    string? place = isInRange && !isRom ? others.GetValueOrDefault(value) : names.GetValueOrDefault(value);
                    return string.IsNullOrEmpty(place) ? match.Value : $"::{place}";
                }

                // A small one that the instruction has whole would be assembled as a short address by name, but for a
                // 68000's, which says its size.
                bool isWhole = match.Groups[1].Length >= 4;
                bool isSized = is68000 && AbsoluteEnd().IsMatch(operand, match.Index + match.Length);
                if (isWhole && !isSized && value is >= 0 and < Smallest && instruction.DirectTarget != (uint)value)
                {
                    return match.Value;
                }

                // The 68000 extends a short address's sign, so the upper half are the last of its memory.
                if (isSized && value is >= 0x8000 and <= 0xFFFF && operand.AsSpan(match.Index + match.Length).StartsWith("].W"))
                {
                    value -= 0x1_0000;
                }

                bool isOffset = match.Index != 0 && (operand[match.Index - 1] is '#' or '+' or '-' || BaseRegister().IsMatch(operand, match.Index));
                return (address == (uint)value || (isWhole && !isOffset)) && NameOf(value, instruction) is { } name ? $"::{name}" : match.Value;
            });
        }

        // The address that a branch or jump goes to. An 8086's is in its segment, where an offset past the end goes on at the
        // start.
        uint? TargetOf(DisassembledInstruction instruction)
        {
            uint? target = instruction.DirectTarget;
            return target is not null && segmentName is not null && (target < first || target >= first + symbolsRange)
                ? (uint)(segment + ((target - segment) & 0xFFFF))
                : target;
        }

        // The address that a 68000's operand gives by its distance, as in [$400100,PC].
        static uint? RelativeAddress(DisassembledInstruction instruction)
        {
            Match relative = ProgramRelative().Match(instruction.ToString());
            return relative.Success ? (uint)Hex(relative.Groups[1].ValueSpan) : null;
        }

        // An 8086's operand. It has an address's offset in a segment: one of the ROM's own is its name less the segment's
        // address, and another that of a variable, in the one segment that the symbol file has the variables of.
        string SegmentedOperand(DisassembledInstruction instruction, string operation, string operand)
        {
            const int Smallest = 0x100;
            bool isPort = operation is "IN" or "OUT";
            bool isLoad = operation == "MOV";
            bool isInRom = ofRom.Contains((int)instruction.Address);
            return Number().Replace(operand, match =>
            {
                int value = Hex(match.Groups[1].ValueSpan);
                bool isMemory = match.Index != 0 && operand.LastIndexOf('[', match.Index) > operand.LastIndexOf(']', match.Index);
                bool isFar = match.Index != 0 && operand[match.Index - 1] == ':';
                if (!isFar && TargetOf(instruction) is { } target)
                {
                    return NameOf((int)target, instruction) is { } name ? $"::{name}" : match.Value;
                }

                if (isPort || (isLoad && value >= Smallest && operand.StartsWith("DX,$", StringComparison.Ordinal) && ports.ContainsKey(value)))
                {
                    return ports.TryGetValue(value, out string? port) && port.Length != 0 ? $"::{port}" : match.Value;
                }

                if (match.Groups[1].Length != 4) { return match.Value; }
                bool isIndexed = isMemory && operand[match.Index - 1] is '+' or '-';

                // A small number in BX or BP is rather a count or an index, and a zero in any is where something starts.
                Match load = PointerLoad().Match(operand);
                bool isPointer = isLoad && load.Success && (value >= Smallest || (value != 0 && load.Groups[1].Value is "SI" or "DI"));
                bool isOwn = isInRom || (!isMemory && (isPointer || segment != first)) || (isIndexed && segment != first) || isFar;
                if (isOwn
                    && value >= Smallest
                    && operand[Math.Max(match.Index - 1, 0)] != '-'
                    && segmentName is not null
                    && names.TryGetValue(segment + value, out string? label)
                    && label.Length != 0
                    && named.Contains(segment + value))
                {
                    return $"::{label} - ::{segmentName}";
                }

                return !isInRom && ((isMemory && !isIndexed) || isPointer) && names.TryGetValue(value, out string? variable) && variable.Length != 0
                    ? $"::{variable}"
                    : match.Value;
            });
        }

        // The segment of an 8086's ROM, which the sources name, and its ports.
        void ReadSegment()
        {
            HashSet<string> portNames = [.. PortName().Matches(symbolsText).Select(match => match.Groups[1].Value)];
            foreach (AssemblySymbol symbol in symbols.SymbolDefinitions)
            {
                if (SegmentName().IsMatch(symbol.Name) && symbol.Value <= first && first + symbolsRange - symbol.Value <= 0x1_0000)
                {
                    segmentName = symbol.Name;
                    segment = (int)symbol.Value;
                }

                if (portNames.Contains(symbol.Name))
                {
                    int value = (int)symbol.Value;
                    ports[value] = ports.ContainsKey(value) ? "" : symbol.Name;
                }
            }

            foreach (IGrouping<long, AssemblySymbol> place in symbols.SymbolDefinitions
                .Where(symbol => ports.ContainsKey((int)symbol.Value) && !portNames.Contains(symbol.Name) && !numbers.Contains(symbol.Name) && IsLocation(symbol))
                .GroupBy(symbol => symbol.Value)
                .ToArray())
            {
                names[(int)place.Key] = place.Count() == 1 ? place.First().Name : "";
            }

            foreach (int value in ports.Keys)
            {
                if (names.TryGetValue(value, out string? name) && portNames.Contains(name)) { names.Remove(value); }
            }
        }

        // The words of the Macintosh's calls, and of those in the Atari ST's first versions of GEM, by their addresses, each as
        // the sources write it: those that the code runs into.
        Dictionary<int, string> Traps(ReadOnlySpan<byte> words)
        {
            const string Scope = "Traps::", GemScope = "GemCall::";
            const int GemWord = 0xF000;
            Dictionary<int, string> calls = [], gemCalls = [];
            foreach (AssemblySymbol symbol in symbols.SymbolDefinitions)
            {
                if (symbol.Name.StartsWith(Scope, StringComparison.Ordinal))
                {
                    calls.TryAdd((int)symbol.Value, symbol.Name);
                }
                else if (symbol.Name.StartsWith(GemScope, StringComparison.Ordinal))
                {
                    gemCalls.TryAdd(GemWord | (int)symbol.Value, symbol.Name);
                }
            }

            Dictionary<int, string> found = [];
            for (int at = first & 1; at + 1 < words.Length; at += 2)
            {
                if (!data[at] || !data[at + 1] || (at >= 2 && data[at - 1] && !found.ContainsKey(first + at - 2)))
                {
                    continue;
                }

                int word = (words[at] << 8) | words[at + 1];
                if (gemCalls.TryGetValue(word, out string? gemCall))
                {
                    found.Add(first + at, $".dbyt ${GemWord:X4} | ::{gemCall}");
                    continue;
                }

                foreach (int flags in (ReadOnlySpan<int>)[0, 0x200, 0x400, 0x600])
                {
                    if ((word & flags) != flags || !calls.TryGetValue(word & ~flags, out string? name)) { continue; }
                    found.Add(first + at, flags == 0 ? $".dbyt ::{name}" : $".dbyt ::{name} | ${flags:X4}");
                    break;
                }
            }

            return found;
        }

        // Whether an address, with its bank, is in a banked CPU's ROM.
        bool IsOwn(int value) =>
            value >> 16 == bank && (value & 0xFFFF) >= first && (value & 0xFFFF) < first + symbolsRange && !gaps[(value & 0xFFFF) - first];

        // A banked CPU's operand: a branch, or a jump in the bank, is for this ROM, and a long address tells its bank. The
        // bank of any other isn't known, so it is for the ROM's own only where the ROM has data.
        string WideOperand(DisassembledInstruction instruction, string operand)
        {
            if (operand.StartsWith('#')
                || operand.Contains(",S", StringComparison.Ordinal)
                || instruction.ToString()[..3] is "PEA" or "MVN" or "MVP" or "COP" or "BRK" or "WDM"
                || Number().Match(operand) is not { Success: true } number)
            {
                return operand;
            }

            int value = Hex(number.Groups[1].ValueSpan);
            bool isLong = instruction.Form.AddressBank == IsaBankSource.Encoded;
            string? name = null;
            if (isLong && IsOwn(value))
            {
                if (names.TryGetValue(value & 0xFFFF, out string? own)) { name = $"::{own} + ${bank:X2}0000"; }
            }
            else if (!isLong
                && (PlaceInCopy(value) is { } place ? copied.GetValueOrDefault(place) : NameAt(value, instruction.DirectTarget is not null)) is { } local
                && (instruction.DirectTarget is not null
                    || (instruction.Size == 3
                        && value >= first
                        && value < first + symbolsRange
                        && data[value - first]
                        && !others.ContainsKey(value))))
            {
                name = $"::{local}";
            }
            else if (others.TryGetValue(value, out string? other) && other.Length != 0)
            {
                name = $"::{other}";
            }

            // An address that fits a shorter form, or that could be meant as a long one, says that it is absolute.
            bool isSmall = value < (isLong ? 0x1_0000 : 0x100) && instruction.Size != 2;
            bool isAbsolute = instruction.Size == 3 && instruction.DirectTarget is null && number.Index == 0;
            if (isSmall) { return isAbsolute ? $"a:{operand}" : operand; }
            if (name is null) { return operand; }
            int start = number.Index;
            if (start >= 2 && operand[start - 1] == ':') { start -= 2; }
            return $"{operand[..start]}{(isAbsolute && others.GetValueOrDefault(value) is null ? "a:" : "")}{name}{operand[(number.Index + number.Length)..]}";
        }

        bool[] Ranges(string kind)
        {
            bool[] found = new bool[symbolsRange + 1];
            foreach (Match range in Range().Matches(symbolsText))
            {
                if (!range.Groups[1].ValueSpan.SequenceEqual(kind)) { continue; }
                int from = Hex(range.Groups[2].ValueSpan) - first, to = Hex(range.Groups[3].ValueSpan) - first;
                found.AsSpan(from, to - from + 1).Fill(value: true);
            }

            return found;
        }

        IsaDecodeState State(int at) => isWide ? new(E: false, M: !wideAccumulator[at], X: !wideIndex[at]) : default;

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
    ///  Gets which register's width an opcode's immediate operand has.
    /// </summary>
    /// <param name="opcode">A W65C816's opcode.</param>
    /// <returns>
    ///  <c>a</c> for the accumulator or <c>i</c> for an index register, as the directives for their widths start, or null
    ///  for an opcode without such an operand.
    /// </returns>
    internal static char? ImmediateOf(byte opcode) => opcode switch
    {
        0xA0 or 0xA2 or 0xC0 or 0xE0 => 'i',
        _ when (opcode & 0x1F) == 0x09 => 'a',
        _ => null
    };

    /// <summary>
    ///  Gets the names of a symbol file that are equates at its ROM's addresses and name no statement of the ROM's own: the
    ///  other bank's of an Apple IIc's ROM, other memory's, or a table's start less an index.
    /// </summary>
    /// <param name="symbolsText">The symbol file's text.</param>
    /// <returns>The names, with their scopes.</returns>
    internal static HashSet<string> Equates(string symbolsText) =>
        [.. EquateName().Matches(symbolsText).Select(match => match.Groups[1].Value)];

    /// <summary>
    ///  Gets the names of a symbol file that are places in code that the ROM copies elsewhere, where the file's equates
    ///  have them.
    /// </summary>
    /// <param name="symbolsText">The symbol file's text.</param>
    /// <returns>The names, with their scopes, and where each is in the ROM.</returns>
    internal static Dictionary<string, int> CopiedLabels(string symbolsText)
    {
        Dictionary<string, int> places = [];
        foreach (Match label in MovedLabel().Matches(symbolsText))
        {
            places[label.Groups[2].Value] = Hex(label.Groups[1].ValueSpan);
        }

        return places;
    }

    /// <summary>
    ///  Gets the names of a symbol file's locations, whose addresses are in hexadecimal; a value is in decimal.
    /// </summary>
    /// <param name="symbolsText">The symbol file's text.</param>
    /// <returns>The names, with their scopes.</returns>
    internal static HashSet<string> Locations(string symbolsText)
    {
        HashSet<string> names = [];
        List<string> scopes = [];
        foreach (string line in symbolsText.Split('\n'))
        {
            string text = line.TrimEnd('\r');
            if (text.StartsWith(".scope ", StringComparison.Ordinal)) { scopes.Add(text.Split(' ')[1]); }
            else if (text == ".endscope") { scopes.RemoveAt(scopes.Count - 1); }
            else if (Equate().Match(text) is { Success: true } equate)
            {
                names.Add(string.Join("::", [.. scopes, equate.Groups[1].Value]));
            }
        }

        return names;
    }

    private static int Hex(ReadOnlySpan<char> digits) => int.Parse(digits, NumberStyles.HexNumber, CultureInfo.InvariantCulture);

    [GeneratedRegex(@"^([A-Za-z_]\w*) = \$([0-9A-F]+)$")]
    private static partial Regex Equate();

    [GeneratedRegex(@"^([A-Za-z_]\w*) = -?\d+$")]
    private static partial Regex Value();

    [GeneratedRegex(@"^; (data|gap|a16|i16): \$([0-9A-F]{4,8})-\$([0-9A-F]{4,8})", RegexOptions.Multiline)]
    private static partial Regex Range();

    [GeneratedRegex(@"^; runs: \$([0-9A-F]{4,8})-\$([0-9A-F]{4,8}) at \$([0-9A-F]{4,8})", RegexOptions.Multiline)]
    private static partial Regex Run();

    [GeneratedRegex(@"^; label: \$([0-9A-F]{4,8}) ([\w:]+)", RegexOptions.Multiline)]
    private static partial Regex MovedLabel();

    [GeneratedRegex(@"^; bank: \$([0-9A-F]{2})", RegexOptions.Multiline)]
    private static partial Regex Bank();

    [GeneratedRegex(@"^; location: ([\w:, ]+)", RegexOptions.Multiline)]
    private static partial Regex IncludedLocations();

    [GeneratedRegex(@"^; equate: ([\w:]+)", RegexOptions.Multiline)]
    private static partial Regex EquateName();

    [GeneratedRegex("^ .* ; ([0-9A-F]{4,8})(?:  ([0-9A-F ]+))?$")]
    private static partial Regex StatementAddress();

    [GeneratedRegex(@"^; port: ([\w:]+)", RegexOptions.Multiline)]
    private static partial Regex PortName();

    [GeneratedRegex(@"^; number: ([\w:]+)", RegexOptions.Multiline)]
    private static partial Regex NumberName();

    // The name of the address of an 8086's ROM's segment, as the sources have it.
    [GeneratedRegex("^[A-Z]+_BASE$")]
    private static partial Regex SegmentName();

    // A register that is given an address, as in SI,$001E.
    [GeneratedRegex(@"^(SI|DI|BX|BP),\$")]
    private static partial Regex PointerLoad();

    [GeneratedRegex(@"\[\$([0-9A-F]+),PC")]
    private static partial Regex ProgramRelative();

    // The end of a 68000's absolute address, as in [$007C].W.
    [GeneratedRegex(@"\G\]\.[WL]")]
    private static partial Regex AbsoluteEnd();

    // An offset from a 68000's address register, as in [$0400,A5].
    [GeneratedRegex(@"\G\$[0-9A-F]+,A[0-7]")]
    private static partial Regex BaseRegister();

    [GeneratedRegex(@"\$([0-9A-F]+)")]
    private static partial Regex Number();

    [GeneratedRegex(@"(^|[(\[ ,])::")]
    private static partial Regex Outermost();

    [GeneratedRegex("^\\.include \"([^\"]+)\"", RegexOptions.Multiline)]
    private static partial Regex Include();

    [GeneratedRegex("^[A-Z][A-Za-z0-9]*[a-z][A-Za-z0-9]*$")]
    private static partial Regex LocationName();

    // A name such as _hz_200, which Atari gave a system variable.
    [GeneratedRegex(@"^_?[a-z]\w*$")]
    private static partial Regex SystemVariableName();
}
