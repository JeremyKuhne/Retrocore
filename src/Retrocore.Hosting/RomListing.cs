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
    private const string Version = "2";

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
        string processor)
    {
        foreach (string variant in set.Variants)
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
                Replace(path, text);
                return result.Success && !isWrong ? result : null;
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            Console.Error.WriteLine($"The listing {path} could not be written: {exception.Message}");
        }

        return null;

        AssemblyResult Assemble(string text) => set.AddressBits > 16 || set.Description != M6502Isa.Description
            ? SdkModules.AssembleAnyCpu(new AssemblySource(text, path), options)
            : SourceBuild.AssembleForMachine(new AssemblySource(text, path), options);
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

            int address = Hex(statement.Groups[1].ValueSpan);
            int digits = statement.Groups[2].Length;
            if ((digits != 0 && (digits + 1) / 3 != entry.Size) || address < first || address - first + entry.Size > rom.Length)
            {
                resized.Add(address);
            }
            else if (entry.Address != address) { isMoved = true; }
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
        int symbolsRange = rom.Length;
        int bank = Bank().Match(symbolsText) is { Success: true } inBank ? Hex(inBank.Groups[1].ValueSpan) : 0;
        bool[] data = Ranges("data"), gaps = Ranges("gap"), wideAccumulator = Ranges("a16"), wideIndex = Ranges("i16");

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

                // A label of a banked CPU's ROM has its bank in the symbol file.
                bool isLabel = isWide
                    ? IsOwn(value)
                    : value >= first && value < first + symbolsRange && !gaps[value - first] && !equates.Contains(full);

                if (isLabel)
                {
                    value &= 0xFFFF;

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
            if (symbol.Value < 0 || symbol.Value > set.AddressMask) { continue; }
            int value = (int)symbol.Value;
            string inner = symbol.Name[(symbol.Name.LastIndexOf(':') + 1)..];
            bool own = string.Equals(Path.GetFileName(symbol.Location?.Path), Path.GetFileName(symbolsPath), StringComparison.OrdinalIgnoreCase);
            bool isLocation = LocationName().IsMatch(inner) || (own && locationNames.Contains(inner));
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

            if (!isLocation) { continue; }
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
            if (gaps[at]) { at++; continue; }
            int limit = 1;
            while (at + limit < rom.Length
                && limit < (data[at] ? 8 : DisassembledInstruction.MaximumSize)
                && !labels.ContainsKey(first + at + limit)
                && data[at + limit] == data[at]
                && !gaps[at + limit])
            {
                limit++;
            }

            if (!data[at]
                && !asBytes.Contains(first + at)
                && Disassembler.TryDecode(rom.Slice(at, limit), (uint)(first + at), set, State(at), out DisassembledInstruction instruction)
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
        int expected = first;
        string accumulator = "", index = "";
        foreach ((int address, int size, DisassembledInstruction? instruction) in statements)
        {
            if (address != expected)
            {
                Enter(source, ref current, "", opened);
                source.Append(CultureInfo.InvariantCulture, $".org ${address:X4}\n\n");
            }

            expected = address + size;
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
            if (isWide && instruction is not null && ImmediateOf(bytes[0]) is { } immediate)
            {
                ref string width = ref (immediate == 'a' ? ref accumulator : ref index);
                string needed = $".{immediate}{(size == 3 ? 16 : 8)}";
                if (width != needed) { source.Append(CultureInfo.InvariantCulture, $"    {needed}\n"); }
                width = needed;
            }

            // The assembler follows the widths these set.
            if (isWide && bytes[0] is 0xC2 or 0xE2 or 0xFB or 0x28) { accumulator = index = ""; }
            string text = instruction is { } decoded ? Instruction(decoded) : Data(bytes);
            string shown = instruction is null ? "" : $"  {string.Join(' ', bytes.ToArray().Select(value => value.ToString("X2", CultureInfo.InvariantCulture)))}";
            source.Append(CultureInfo.InvariantCulture, $"    {text.PadRight(CommentColumn - 4)} ; {address:X4}{shown}\n");
        }

        Enter(source, ref current, "", opened);
        return source.ToString();

        static bool IsJump(DisassembledInstruction instruction) =>
            instruction.Flow is DisassemblyFlow.Jump or DisassemblyFlow.Call or DisassemblyFlow.IndirectJump
                && instruction.RelativeTarget is null;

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
            if (plain.Contains((int)instruction.Address)) { return $"{text[..space].ToLowerInvariant()} {operand}"; }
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

            return $"{text[..space].ToLowerInvariant()} {Local(operand, current)}";
        }

        // Another CPU's operand: the address it is for, and any whole address that has a name, as Z80's LD HL has. A small
        // number is rather a count, and one after # a value.
        string OtherOperand(DisassembledInstruction instruction, string operand)
        {
            const int Smallest = 0x100;
            uint? address = instruction.DirectTarget ?? instruction.MemoryOperandAddress();
            return Number().Replace(operand, match =>
            {
                if (!int.TryParse(match.Groups[1].ValueSpan, NumberStyles.HexNumber, CultureInfo.InvariantCulture, out int value))
                {
                    return match.Value;
                }

                // A small one that the instruction has whole would be assembled as a short address by name.
                bool isWhole = match.Groups[1].Length >= 4;
                if (isWhole && value < Smallest && instruction.DirectTarget != (uint)value) { return match.Value; }
                bool isOffset = match.Index != 0 && (operand[match.Index - 1] is '#' or '+' or '-' || BaseRegister().IsMatch(operand, match.Index));
                return (address == (uint)value || (isWhole && !isOffset)) && NameOf(value, instruction) is { } name ? $"::{name}" : match.Value;
            });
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
                && names.TryGetValue(value, out string? local)
                && (instruction.DirectTarget is not null || (instruction.Size == 3 && value >= first && data[value - first] && !others.ContainsKey(value))))
            {
                name = $"::{local}";
            }
            else if (others.TryGetValue(value, out string? other) && other.Length != 0)
            {
                name = $"::{other}";
            }

            // The size that a prefix gives is that of the name's value, but for a small address.
            if (name is null || (value < (isLong ? 0x1_0000 : 0x100) && instruction.Size != 2)) { return operand; }
            int start = number.Index;
            if (start >= 2 && operand[start - 1] == ':') { start -= 2; }
            return $"{operand[..start]}{name}{operand[(number.Index + number.Length)..]}";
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

    [GeneratedRegex(@"^[A-Za-z_]\w* = \d+$")]
    private static partial Regex Value();

    [GeneratedRegex(@"^; (data|gap|a16|i16): \$([0-9A-F]{4,8})-\$([0-9A-F]{4,8})", RegexOptions.Multiline)]
    private static partial Regex Range();

    [GeneratedRegex(@"^; bank: \$([0-9A-F]{2})", RegexOptions.Multiline)]
    private static partial Regex Bank();

    [GeneratedRegex(@"^; equate: ([\w:]+)", RegexOptions.Multiline)]
    private static partial Regex EquateName();

    [GeneratedRegex("^ .* ; ([0-9A-F]{4,8})(?:  ([0-9A-F ]+))?$")]
    private static partial Regex StatementAddress();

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
}
