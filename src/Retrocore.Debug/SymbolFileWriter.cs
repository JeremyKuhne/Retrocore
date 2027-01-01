// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I80286;
using Retrocore.Cpu.I8086;
using Retrocore.Hosting;
using Retrocore.Isa;
using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

/// <summary>
///  Writes a family of machines' symbol files, each from the assembly of a ROM's source.
/// </summary>
/// <param name="folder">The folder to write to.</param>
/// <param name="roms">The folder of the family's ROM sources, whose links tell which inner names to keep.</param>
internal sealed partial class SymbolFileWriter(string folder, string roms)
{
    private const string Also = ";; Also: ";

    private readonly HashSet<string> _linked = LinkedNames(roms);

    /// <summary>
    ///  Gets the hand-written files of equates whose names the symbol files have from them, and so don't repeat.
    /// </summary>
    internal string[] Shared { get; init; } = [];

    /// <summary>
    ///  Sets the one shared file that a symbol file includes when its source does, and the path to include it by.
    /// </summary>
    internal (string Shared, string Path)? Include
    {
        init => Includes = value is { } include ? [include] : [];
    }

    /// <summary>
    ///  Gets the shared files that a symbol file includes when its source does, each with the path to include it by.
    /// </summary>
    internal (string Shared, string Path)[] Includes { get; init; } = [];

    /// <summary>
    ///  Gets the files of ROMs' entry points, each with the module that defines them, to which a link to one goes.
    /// </summary>
    internal (string File, string Module)[] Entries { get; init; } = [];

    /// <summary>
    ///  Gets the names of the values, 0 by default, that choose what the included file defines.
    /// </summary>
    internal string[] Choices { get; init; } = [];

    /// <summary>
    ///  Gets the names of locations at a ROM's addresses that are never its own, as of hardware that can cover the ROM.
    /// </summary>
    internal string[] Elsewhere { get; init; } = [];

    /// <summary>
    ///  Gets the names in capitals that are locations, where a location's name is otherwise in PascalCase.
    /// </summary>
    internal string[] Historical { get; init; } = [];

    /// <summary>
    ///  Gets whether a name in capitals is a location too when an instruction addresses it by that name.
    /// </summary>
    internal bool CapitalLocations { get; init; } = true;

    /// <summary>
    ///  Gets whether ROMs can have ranges that are other parts', which no statement of the source is for. They are marked,
    ///  and don't count when the ROM is checked. A W65C816's always are.
    /// </summary>
    internal bool HasGaps { get; init; }

    /// <summary>
    ///  Gets whether a location within an instruction is a table's start less an index, and so an equate and no label.
    /// </summary>
    internal bool HasIndexBases { get; init; }

    /// <summary>
    ///  Gets what else of a ROM doesn't count when it is checked, though the source has statements for it, such as a sum over
    ///  another part: the first and last addresses of each range. It needs <see cref="HasGaps"/>.
    /// </summary>
    internal (int From, int To)[] OtherGaps { get; init; } = [];

    /// <summary>
    ///  Gets whether a name's document can be a comment on its own line, as where a group of equates has one each.
    /// </summary>
    internal bool HasLineComments { get; init; }

    /// <summary>
    ///  Gets the names to keep that the sources' documents don't link to, such as those a debug target looks up.
    /// </summary>
    internal string[] Keep { get; init; } = [];

    /// <summary>
    ///  Gets the scope whose names are all kept and are values, though they look like locations' names, such as the numbers of
    ///  calls. Null for none.
    /// </summary>
    internal string? Numbered { get; init; }

    /// <summary>
    ///  Gets whether a name is left out, such as that of a variable this version of the ROM doesn't have.
    /// </summary>
    internal Func<AssemblySymbol, bool> LeftOut { get; init; } = static _ => false;

    /// <summary>
    ///  Gets whether an equate at a banked ROM's addresses is a place in the bank itself, by its name and the ROM's first
    ///  and last addresses.
    /// </summary>
    internal Func<string, int, int, bool> OwnInBank { get; init; } = static (_, _, _) => false;

    /// <summary>
    ///  Writes one file.
    /// </summary>
    /// <param name="title">
    ///  What the file's ROM is, as <c>Apple II Plus's AppleSoft II</c>; its first line says so.
    /// </param>
    /// <param name="result">The ROM's assembly.</param>
    /// <param name="origin">The ROM's first address.</param>
    /// <param name="size">Its size.</param>
    /// <param name="file">The file's name, <c>{part}.{variant}.asm</c>.</param>
    /// <param name="twins">Other models' ROMs with the same names at the same addresses, which share the file.</param>
    /// <param name="banked">
    ///  Whether the ROM is one of several at the same addresses, so an equate there can be for another.
    /// </param>
    /// <param name="bank">The bank a W65C816's ROM is in, or null for another CPU's.</param>
    internal void Write(
        string title,
        AssemblyResult result,
        int origin,
        int size,
        string file,
        AssemblyResult[]? twins = null,
        bool banked = false,
        int? bank = null)
    {
        IEnumerable<string> roms = ((AssemblyResult[])[result, .. twins ?? []])
            .Select(rom => $"; rom: ${origin:X4}-${origin + size - 1:X4} sha256={Digest(rom, origin, size, HasGaps || bank is not null)}\n")
            .Distinct();

        File.WriteAllText(Path.Join(folder, file), string.Concat(roms) + Text(title, result, origin, size, banked, bank));
        Console.WriteLine(file);
    }

    /// <summary>
    ///  Writes the files of a part's versions. Versions whose files would have the same names share the first one's.
    /// </summary>
    /// <param name="part">The part's name, which is its source's.</param>
    /// <param name="title">
    ///  Gets what the ROM is from the variants that share a file, as for <see cref="Write"/>.
    /// </param>
    /// <param name="versions">The variants, each with its ROM's assembly.</param>
    /// <param name="origin">The ROM's first address.</param>
    /// <param name="size">Its size.</param>
    /// <param name="banked">
    ///  Whether the ROM is one of several at the same addresses, so an equate there can be for another.
    /// </param>
    /// <param name="bank">The bank a W65C816's ROM is in, or null for another CPU's.</param>
    internal void WriteVersions(
        string part,
        Func<string[], string> title,
        IEnumerable<(string Variant, AssemblyResult Result)> versions,
        int origin,
        int size,
        bool banked = false,
        int? bank = null)
    {
        foreach (var same in versions.GroupBy(version => Text("", version.Result, origin, size, banked, bank)))
        {
            (string Variant, AssemblyResult Result)[] group = [.. same];
            Write(
                title([.. group.Select(version => version.Variant)]),
                group[0].Result,
                origin,
                size,
                $"{part}.{group[0].Variant}.asm",
                [.. group[1..].Select(version => version.Result)],
                banked,
                bank);
        }
    }

    /// <summary>
    ///  Gets a file's text after the lines that name its ROMs. ROMs with the same text can share a file.
    /// </summary>
    /// <param name="title">
    ///  What the file's ROM is, as <c>Apple II Plus's AppleSoft II</c>; its first line says so.
    /// </param>
    /// <param name="result">The ROM's assembly.</param>
    /// <param name="origin">The ROM's first address.</param>
    /// <param name="size">Its size.</param>
    /// <param name="banked">
    ///  Whether the ROM is one of several at the same addresses, so an equate there can be for another.
    /// </param>
    /// <param name="bank">The bank a W65C816's ROM is in, or null for another CPU's.</param>
    /// <returns>The text.</returns>
    internal string Text(string title, AssemblyResult result, int origin, int size, bool banked = false, int? bank = null)
    {
        Dictionary<string, string[]> texts = [with(StringComparer.Ordinal)];
        string[] Lines(string path)
        {
            if (!texts.TryGetValue(path, out string[]? lines)) { texts[path] = lines = SdkFiles.ReadAllLines(path); }
            return lines;
        }

        List<(int From, int To, int Distance)> runs = Runs(result, origin, size);
        List<(int Place, string Name)> movedLabels = [];
        HashSet<string> locations = CapitalLocations ? Addressed(result) : [];
        HashSet<string> used = [.. SourceMapModule.AddressedOperands(result)
            .SelectMany(operand => Word().Matches(operand.Operand))
            .Select(match => match.Value)];

        HashSet<string> labels = [with(StringComparer.Ordinal)];

        // The addresses within instructions, where a location isn't a statement.
        HashSet<long> inside = [.. result.SourceMap
            .Where(entry => HasIndexBases && entry.AddressMode.Length != 0)
            .SelectMany(entry => Enumerable.Range(1, Math.Max(entry.Size - 1, 0)).Select(offset => entry.Address + (long)offset))];

        foreach (AssemblySymbol symbol in result.SymbolDefinitions)
        {
            if (!symbol.IsConstant) { labels.Add(symbol.Name); }
        }

        // What the file defines: the ROM's routines and tables, the labels inside them that a document names, and the
        // locations in RAM the ROM uses.
        List<(string Name, long Value, bool IsValue, List<string> Comment)> kept = [];
        HashSet<string> known = [with(StringComparer.Ordinal)];
        HashSet<(string Path, int Line)> places = [];
        Dictionary<(string Path, int Line, long Value), int> copies = [];
        Dictionary<string, string> entries = [with(StringComparer.Ordinal)];
        HashSet<string> paths = [with(StringComparer.Ordinal)];
        List<string> equates = [], included = [];
        HashSet<string> files = [with(StringComparer.Ordinal)];
        foreach (AssemblySymbol symbol in result.SymbolDefinitions)
        {
            // A build's own symbols, such as ROM_VERSION, have a path like <predefined>.
            if (symbol.Location is not { Path.Length: > 0 } location
                || location.Path.StartsWith('<')
                || !Identifier().IsMatch(symbol.Name))
            {
                continue;
            }

            string file = Path.GetFileName(location.Path);
            files.Add(file);

            // A ROM defines its entry points itself, so a link to one names the ROM. An address in this one is of another
            // bank, whose routine has the same address.
            if (Array.Find(Entries, entry => entry.File == file).Module is { } module
                && (symbol.Value < origin || symbol.Value >= origin + size))
            {
                entries[symbol.Name] = module;
                continue;
            }

            string plain = symbol.Name[(symbol.Name.LastIndexOf(':') + 1)..];
            if (Shared.Contains(file))
            {
                // The file doesn't tell a location in capitals from a value, and the listing needs to know.
                known.Add(symbol.Name);
                if (Includes.Any(include => files.Contains(include.Shared))
                    && CapitalLocations
                    && used.Contains(plain)
                    && !LocationName().IsMatch(plain)
                    && (locations.Contains(symbol.Name) || Historical.Contains(plain)))
                {
                    (symbol.Value >= origin && symbol.Value < origin + size ? equates : included).Add(symbol.Name);
                }

                continue;
            }

            // What the assembler has itself, as <ascii.inc>, is no file here.
            if (!SdkFiles.Exists(location.Path) || LeftOut(symbol)) { continue; }

            // A variable (.set) has only the last value it was given.
            if (Variable().IsMatch(Lines(location.Path)[location.Line])) { continue; }

            paths.Add(location.Path);
            bool isNumbered = Numbered is not null && symbol.Name.StartsWith($"{Numbered}::", StringComparison.Ordinal);
            bool isLinked = isNumbered
                || Keep.Contains(symbol.Name)
                || _linked.Contains(Tail(symbol.Name))
                || _linked.Contains(InFile(location.Path, plain));

            bool isValue = isNumbered
                || (symbol.IsConstant && !LocationName().IsMatch(plain) && !Historical.Contains(plain) && !locations.Contains(symbol.Name));

            if (isValue && !isLinked) { continue; }

            // Of the labels outside the ROM, only those of code that it copies and those of space in RAM are names here.
            (string, int, long) definition = (location.Path, location.Line, symbol.Value);
            int earlier = copies.GetValueOrDefault(definition);
            copies[definition] = earlier + 1;
            int? place = symbol.IsConstant ? null : Place(symbol, location, earlier, result, runs, origin, size);
            bool isOutside = !symbol.IsConstant && place is null && (symbol.Value < origin || symbol.Value >= origin + size);
            if ((symbol.Value < 0 && !isValue)
                || symbol.Value > 0xFFFF_FFFF
                || (isOutside && !IsSpace(Lines(location.Path), location.Line)))
            {
                continue;
            }

            List<string> comment = Comment(Lines(location.Path), location, result);

            // A file that two banks include has one place for a historical name: the first.
            if (!places.Add((location.Path, location.Line))) { RemoveHistoricalNames(comment); }
            int separator = symbol.Name.LastIndexOf("::", StringComparison.Ordinal);
            bool inner = !symbol.IsConstant && separator >= 0 && labels.Contains(symbol.Name[..separator]);
            if (inner && !isLinked && !comment.Any(line => line.Contains("Also:", StringComparison.Ordinal)))
            {
                continue;
            }

            if (!known.Add(symbol.Name)) { continue; }

            if (place == NoPlace) { equates.Add(symbol.Name); }
            else if (place is { } inRom) { movedLabels.Add((inRom, symbol.Name)); }

            // A banked CPU's label has its bank, which tells it from an equate.
            kept.Add((symbol.Name, symbol.IsConstant || place is not null ? symbol.Value : symbol.Value | ((long)(bank ?? 0) << 16), isValue, comment));

            bool isOwn = OwnInBank(symbol.Name, origin, origin + size - 1);
            if (symbol.IsConstant
                && !isValue
                && symbol.Value >= origin
                && symbol.Value < origin + size
                && ((banked && !isOwn) || inside.Contains(symbol.Value) || Elsewhere.Contains(symbol.Name)))
            {
                equates.Add(symbol.Name);
            }
        }

        Dictionary<string, List<string>> scopeComments = [with(StringComparer.Ordinal)];
        Dictionary<string, string> scopeUses = [with(StringComparer.Ordinal)];
        foreach (string path in paths) { ReadScopes(Lines(path), path, result, scopeComments, scopeUses); }

        StringBuilder text = new();
        if (bank is null && HasGaps) { Ranges("gap", Gaps(result, origin, size)); }
        if (bank is { } number)
        {
            text.Append(CultureInfo.InvariantCulture, $"; bank: ${number:X2}\n");
            Ranges("gap", Gaps(result, origin, size));
            Ranges("a16", Wide(result, 'a'));
            Ranges("i16", Wide(result, 'i'));
        }

        foreach ((int from, int to) in Data(result, origin, size))
        {
            text.Append(CultureInfo.InvariantCulture, $"; data: ${from:X4}-${to:X4}\n");
        }

        // Code that is copied elsewhere before it runs, and the places in it, whose addresses are where it runs.
        foreach ((int from, int to, int distance) in runs)
        {
            text.Append(CultureInfo.InvariantCulture, $"; runs: ${from:X4}-${to:X4} at ${from + distance:X4}\n");
        }

        foreach ((int place, string name) in movedLabels.Order())
        {
            text.Append(CultureInfo.InvariantCulture, $"; label: ${place:X4} {name}\n");
        }

        // These name no statement of this ROM's own, though their addresses are in it: the IIc's two banks have the same
        // addresses, the IIc Plus's MIG is at some of them, a table can have a name for its start less an index, and the
        // BBC Micro's hardware covers a part of its ROM.
        foreach (string name in equates.Order(StringComparer.Ordinal))
        {
            text.Append(CultureInfo.InvariantCulture, $"; equate: {name}\n");
        }

        foreach (string[] names in included.Order(StringComparer.Ordinal).Chunk(4))
        {
            text.Append(CultureInfo.InvariantCulture, $"; location: {string.Join(", ", names)}\n");
        }

        foreach (string name in Ports(result).Where(known.Contains).Order(StringComparer.Ordinal))
        {
            text.Append(CultureInfo.InvariantCulture, $"; port: {name}\n");
        }

        foreach (string name in Numbers(result).Except(Ports(result)).Where(known.Contains).Order(StringComparer.Ordinal))
        {
            text.Append(CultureInfo.InvariantCulture, $"; number: {name}\n");
        }

        text.Append(CultureInfo.InvariantCulture, $";; The names of {(title.StartsWith("Programmer", StringComparison.Ordinal) ? "" : "the ")}{title}, ${origin:X4}-${origin + size - 1:X4}\n;;\n");
        text.Append(";; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the\n");
        text.Append(";; ROM comes from a file, or from a full source where there is one.\n\n");

        // The documents' registers and flags are this CPU's. A 6502's need no line, as the symbol files are its by default.
        if (Cpu(result) is { } cpu) { text.Append(CultureInfo.InvariantCulture, $".cpu {cpu}\n\n"); }
        foreach ((string file, string path) in Includes.Where(include => files.Contains(include.Shared)))
        {
            foreach (AssemblySymbol symbol in result.SymbolDefinitions.Where(symbol => Choices.Contains(symbol.Name) && symbol.Value != 0))
            {
                text.Append(CultureInfo.InvariantCulture, $"{symbol.Name} = {symbol.Value}\n");
            }

            text.Append(CultureInfo.InvariantCulture, $".include \"{path}\"\n\n");
        }

        string scope = "";
        HashSet<string> opened = [with(StringComparer.Ordinal)];
        HashSet<string> historical = [with(StringComparer.Ordinal)];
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
                            text.Append(Link().Replace(line, match => Linked(match, known, entries, path, scopeUses))).Append('\n');
                        }
                    }

                    text.Append(CultureInfo.InvariantCulture, $".scope {part}{(opened.Add(path) ? "" : " continued")}\n");
                }

                // The documents in the scope name what it uses of another.
                if (scopeUses.TryGetValue(own, out string? other) && kept.Exists(item => item.Name.StartsWith($"{other}::", StringComparison.Ordinal)))
                {
                    text.Append(CultureInfo.InvariantCulture, $".using {other}\n");
                }

                text.Append('\n');
                scope = own;
            }

            foreach (string written in comment)
            {
                // Two places can have had the same name in different files of the original source, and the first keeps it. A
                // name that no source here could write, such as MID$LP, can't be looked up.
                string line = written;
                if (line.StartsWith(Also, StringComparison.Ordinal))
                {
                    string[] items =
                    [
                        .. from item in AlsoItem().Split(line[Also.Length..])
                           let also = AlsoName().Match(item)
                           where also.Success && historical.Add(also.Value)
                           select item
                    ];

                    if (items.Length == 0) { continue; }
                    line = Also + string.Join(", ", items);
                }

                text.Append(Link().Replace(line, match => Linked(match, known, entries, own, scopeUses))).Append('\n');
            }

            // A value is written in decimal, which tells it from a location.
            string plain = name[(own.Length == 0 ? 0 : own.Length + 2)..];
            if (isValue) { text.Append(CultureInfo.InvariantCulture, $"{plain} = {value}\n\n"); continue; }
            text.Append(CultureInfo.InvariantCulture, $"{plain} = ${(value < 0x100 ? value.ToString("X2", CultureInfo.InvariantCulture) : value.ToString("X4", CultureInfo.InvariantCulture))}\n\n");
        }

        Close(scope);
        return text.ToString();

        void Ranges(string kind, List<(int From, int To)> ranges)
        {
            foreach ((int from, int to) in ranges)
            {
                text.Append(CultureInfo.InvariantCulture, $"; {kind}: ${from:X4}-${to:X4}\n");
            }
        }

        void Close(string open)
        {
            foreach (string _ in Parts(open)) { text.Append(".endscope\n"); }
            if (open.Length != 0) { text.Append('\n'); }
        }
    }

    // The CPU of a ROM's first instruction, or null for the 6502's family but the W65C816, whose
    // documents name registers that the others lack.
    private static string? Cpu(AssemblyResult result)
    {
        InstructionSet? set = result.SourceMap
            .FirstOrDefault(entry => entry.Size != 0 && entry.AddressMode.Length != 0 && entry.InstructionSet is not null)?.InstructionSet;

        return set is null || set.Description == M6502Isa.Description ? null : set.Name;
    }

    // The constants that an instruction addresses by name.
    private static HashSet<string> Addressed(AssemblyResult result)
    {
        Dictionary<long, List<string>> constants = [];
        foreach (AssemblySymbol symbol in result.SymbolDefinitions)
        {
            if (!symbol.IsConstant) { continue; }
            if (!constants.TryGetValue(symbol.Value, out List<string>? names)) { constants[symbol.Value] = names = []; }
            names.Add(symbol.Name);
        }

        HashSet<string> found = [with(StringComparer.Ordinal)];
        foreach ((uint address, string written) in SourceMapModule.AddressedOperands(result))
        {
            // An HD6301's OIM has a mask before its address.
            string operand = Immediate().Replace(written, "");
            // A small number before an index is rather an offset, such as a structure's, from where the register points.
            if (address < 0x100 && Index().IsMatch(operand)) { continue; }
            if (!constants.TryGetValue(address, out List<string>? names)) { continue; }
            HashSet<string> used = [.. Word().Matches(operand).Select(match => match.Value)];
            found.UnionWith(names.Where(name => used.Contains(name[(name.LastIndexOf(':') + 1)..])));
        }

        return found;
    }

    // The constants that an 8086's IN and OUT use, or that are put in DX and never address memory. A variable can
    // have the same value.
    private static HashSet<string> Ports(AssemblyResult result)
    {
        HashSet<string> used = [with(StringComparer.Ordinal)];
        HashSet<string> loaded = [with(StringComparer.Ordinal)];
        HashSet<string> others = [with(StringComparer.Ordinal)];
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            if (entry.Size == 0 || entry.AddressMode.Length == 0 || !Is8086(entry))
            {
                continue;
            }

            bool isPort = entry.Operation.ToUpperInvariant() is "IN" or "OUT";
            bool isLoad = entry.Operation.Equals("MOV", StringComparison.OrdinalIgnoreCase) && PortLoad().IsMatch(entry.Operand);
            string names = isPort || isLoad ? entry.Operand : string.Concat(MemoryOperand().Matches(entry.Operand).Select(match => match.Value));
            (isPort ? used : isLoad ? loaded : others).UnionWith(Word().Matches(names).Select(match => match.Value));
        }

        // BASIC has the addresses of variables in DX too, and most of those are memory operands somewhere.
        loaded.ExceptWith(others);
        used.UnionWith(loaded);
        return [.. result.SymbolDefinitions
            .Where(symbol => symbol.IsConstant
                && LocationName().IsMatch(symbol.Name[(symbol.Name.LastIndexOf(':') + 1)..])
                && used.Contains(symbol.Name[(symbol.Name.LastIndexOf(':') + 1)..]))
            .Select(symbol => symbol.Name)];
    }

    // The constants that are in no memory operand of an 8086 and either go in a register as bytes, such as the numbers of the
    // PC AT's clock's registers, or have the same value as a variable.
    private static HashSet<string> Numbers(AssemblyResult result)
    {
        HashSet<string> numbers = [with(StringComparer.Ordinal)];
        HashSet<string> others = [with(StringComparer.Ordinal)];
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            if (entry.Size == 0 || entry.AddressMode.Length == 0 || !Is8086(entry)) { continue; }
            if (entry.Operation.ToUpperInvariant() is "IN" or "OUT") { continue; }
            if (RegisterLoad().Match(entry.Operand) is { Success: true } load) { numbers.UnionWith(Names(load.Value)); }
            foreach (Match place in MemoryOperand().Matches(entry.Operand)) { others.UnionWith(Names(place.Value)); }
        }

        // One that is used in another way, or not at all, only counts where its value is a variable's too.
        AssemblySymbol[] locations = [.. result.SymbolDefinitions.Where(symbol => symbol.IsConstant && LocationName().IsMatch(Last(symbol)))];
        HashSet<long> places = [.. locations.Where(symbol => others.Contains(Last(symbol))).Select(symbol => symbol.Value)];
        return
        [
            .. from symbol in locations
               let name = Last(symbol)
               where !others.Contains(name) && (numbers.Contains(name) || places.Contains(symbol.Value))
               select symbol.Name
        ];

        static string Last(AssemblySymbol symbol) => symbol.Name[(symbol.Name.LastIndexOf(':') + 1)..];

        static IEnumerable<string> Names(string operand) => Word().Matches(operand).Select(match => match.Value);
    }

    private static bool Is8086(AssemblySourceMapEntry entry) =>
        entry.InstructionSet?.Description == I8086Isa.Description || entry.InstructionSet?.Description == I80286Isa.Description;

    // What is in a gap counts as zeros.
    private string Digest(AssemblyResult result, int origin, int size, bool hasGaps)
    {
        AssemblySection section = result.Sections.First(section => section.Origin <= origin && section.Origin + section.Bytes.Length >= origin + size);
        byte[] bytes = section.Bytes.Slice(origin - section.Origin, size).ToArray();
        foreach ((int from, int to) in hasGaps ? Gaps(result, origin, size) : [])
        {
            bytes.AsSpan(from - origin, to - from + 1).Clear();
        }

        return Convert.ToHexStringLower(SHA256.HashData(bytes));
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
                        string name = match.Groups[1].Value;
                        names.Add(name.Contains(':', StringComparison.Ordinal) ? Tail(name) : InFile(path, name));
                    }

                    if (Section().IsMatch(text)) { inEntries = text.StartsWith(";; Entry:", StringComparison.Ordinal); }
                    if (inEntries)
                    {
                        entries.AddRange(Entry().Matches(text).SelectMany(entry => Word().Matches(entry.Groups[1].Value)).Select(name => name.Value));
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

    // The documentation of a file's scopes, and the scope that each uses from its start (.using), by the scopes' names.
    private void ReadScopes(
        string[] lines,
        string path,
        AssemblyResult result,
        Dictionary<string, List<string>> comments,
        Dictionary<string, string> uses)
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

                if (text.StartsWith(".scope", StringComparison.Ordinal)
                    && line + 1 < lines.Length
                    && Using().Match(lines[line + 1]) is { Success: true } use)
                {
                    uses.TryAdd(string.Join("::", open), use.Groups[1].Value);
                }
            }
        }
    }

    // The ranges of the ROM that run at other addresses, each with the distance there.
    private static List<(int From, int To, int Distance)> Runs(AssemblyResult result, int origin, int size)
    {
        List<(int From, int To, int Distance)> runs = [];
        foreach ((int place, AssemblySourceMapEntry entry) in result.SourceMap
            .Where(entry => entry.Size != 0)
            .Select(entry => (result.Sections[entry.Section].Origin + entry.Offset, entry))
            .OrderBy(pair => pair.Item1))
        {
            int distance = entry.Address - place;
            if (distance == 0 || place < origin || place + entry.Size > origin + size) { continue; }
            if (runs.Count != 0 && runs[^1].To + 1 == place && runs[^1].Distance == distance)
            {
                runs[^1] = (runs[^1].From, place + entry.Size - 1, distance);
            }
            else
            {
                runs.Add((place, place + entry.Size - 1, distance));
            }
        }

        return runs;
    }

    // The place of a label at the end of a range that runs elsewhere, whose address there no statement has.
    private const int NoPlace = -1;

    // Where a label of code that runs elsewhere is in the ROM, or null for another label. Several places can run at one
    // address, or be there in the ROM, and then the statement after the label tells. A file that several banks include has it
    // once for each, and the label as often, so the earlier labels of the same line have the earlier places.
    private static int? Place(
        AssemblySymbol symbol,
        AssemblyLocation location,
        int earlier,
        AssemblyResult result,
        List<(int From, int To, int Distance)> runs,
        int origin,
        int size)
    {
        int[] places =
        [
            .. from run in runs
               where symbol.Value >= run.From + run.Distance && symbol.Value <= run.To + run.Distance
               select (int)symbol.Value - run.Distance
        ];

        bool isOutside = symbol.Value < origin || symbol.Value >= origin + size;
        if (runs.Count == 0 || (places.Length == 0 && isOutside)) { return null; }
        if (places.Length == 1 && isOutside) { return places[0]; }
        AssemblySourceMapEntry[] after =
        [
            .. result.SourceMap.Where(entry => entry.Size != 0
                && entry.Location?.Path == location.Path
                && entry.Location.Line >= location.Line)
        ];

        // At the end of a range that runs elsewhere, the next statement has another address. The label is after the one before
        // it or before the next, and if neither is at its address, it is in a bank that runs elsewhere.
        if (Next(entry => entry.Address == symbol.Value) is not { } place)
        {
            int?[] own = [EndBefore(), Next(_ => true)];
            return !own.Contains((int)symbol.Value) && own.Any(end => runs.Any(run => end + run.Distance == symbol.Value))
                ? NoPlace
                : null;
        }

        return place == symbol.Value ? null : place;

        int? EndBefore()
        {
            int[]? found = result.SourceMap
                .Where(entry => entry.Size != 0 && entry.Location?.Path == location.Path && entry.Location.Line < location.Line)
                .GroupBy(entry => entry.Location?.Line)
                .MaxBy(line => line.Key)
                ?.Select(entry => result.Sections[entry.Section].Origin + entry.Offset + entry.Size)
                .Order()
                .ToArray();

            return found?[Math.Min(earlier, found.Length - 1)];
        }

        int? Next(Func<AssemblySourceMapEntry, bool> isFor)
        {
            int[]? found = after.Where(isFor)
                .GroupBy(entry => entry.Location?.Line)
                .MinBy(line => line.Key)
                ?.Select(entry => result.Sections[entry.Section].Origin + entry.Offset)
                .Order()
                .ToArray();

            return found?[Math.Min(earlier, found.Length - 1)];
        }
    }

    // The ranges that no statement is for, such as other parts of the ROM.
    private List<(int From, int To)> Gaps(AssemblyResult result, int origin, int size)
    {
        bool[] covered = new bool[size];
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            // What .org leaves out is no part of this one.
            if (entry.Operation.Equals(".ORG", StringComparison.OrdinalIgnoreCase)) { continue; }
            int place = result.Sections[entry.Section].Origin + entry.Offset;
            int from = Math.Clamp(place - origin, 0, size), to = Math.Clamp(place - origin + entry.Size, 0, size);
            covered.AsSpan(from, to - from).Fill(value: true);
        }

        foreach ((int from, int to) in OtherGaps) { covered.AsSpan(from - origin, to - from + 1).Clear(); }

        List<(int From, int To)> gaps = [];
        for (int at = 0; at < size; at++)
        {
            if (covered[at]) { continue; }
            int from = at;
            while (at + 1 < size && !covered[at + 1]) { at++; }
            gaps.Add((origin + from, origin + at));
        }

        return gaps;
    }

    // The ranges where a W65C816's immediate operands for a register are of 16 bits.
    private static List<(int From, int To)> Wide(AssemblyResult result, char register)
    {
        List<(int From, int To)> ranges = [];
        bool isOpen = false;
        foreach ((int place, AssemblySourceMapEntry entry) in result.SourceMap
            .Select(entry => (result.Sections[entry.Section].Origin + entry.Offset, entry))
            .OrderBy(pair => pair.Item1))
        {
            if (entry.Size == 0 || entry.AddressMode.Length == 0) { continue; }
            byte opcode = result.Sections[entry.Section].Bytes.Span[entry.Offset];
            if (RomListing.ImmediateOf(opcode) != register) { continue; }
            if (entry.Size != 3) { isOpen = false; continue; }
            int last = place + entry.Size - 1;
            if (isOpen) { ranges[^1] = (ranges[^1].From, last); } else { ranges.Add((place, last)); }
            isOpen = true;
        }

        return ranges;
    }

    // The ranges that hold no instructions of the CPU the file is for: tables, text, filler and code of another CPU.
    private static List<(int From, int To)> Data(AssemblyResult result, int origin, int size)
    {
        string? cpu = Cpu(result);
        bool[] code = new bool[size + 1];
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            if (entry.AddressMode.Length == 0) { continue; }

            // A listing has one CPU, so another's code, such as the 8502's in the C128's Z80 BIOS, is data in it.
            if (cpu is not null && entry.InstructionSet is { } set && set.Name != cpu) { continue; }
            int place = result.Sections[entry.Section].Origin + entry.Offset;
            for (int at = place; at < place + entry.Size; at++)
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
    private List<string> Comment(string[] lines, AssemblyLocation location, AssemblyResult result)
    {
        List<string> found = [];

        // One of a group can have its comment on its own line; what is above it is then not its own.
        if (HasLineComments && LineComment().Match(lines[location.Line]) is { Success: true } own)
        {
            return [own.Value];
        }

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

        return found is [";; Inherit:"] ? Other() : found;

        // The documentation of the same name in another branch of a condition, which is what this one has.
        List<string> Other()
        {
            for (int line = 0; line < lines.Length; line++)
            {
                if (line == location.Line || name.Length == 0 || Defined(lines[line]) != name) { continue; }
                int end = line;
                while (end > 0 && Conditional().IsMatch(lines[end - 1].Trim())) { end--; }
                int start = end;
                while (start > 0 && lines[start - 1].StartsWith(";;", StringComparison.Ordinal)) { start--; }
                if (start < end && lines[start] != ";; Inherit:") { return [.. lines[start..end]]; }
            }

            return found;
        }

        // The name a line starts with.
        static string Defined(string text) => LineName().Match(text.Trim()).Value;
    }

    // A link to a name the file has stays; another becomes the name alone.
    private static string Linked(
        Match match,
        HashSet<string> known,
        Dictionary<string, string> entries,
        string scope,
        Dictionary<string, string> scopeUses)
    {
        if (match.Groups[1].Value.EndsWith(".asm", StringComparison.Ordinal)) { return $"`{match.Groups[1].Value}`"; }
        string name = match.Groups[1].Value.TrimStart(':');
        for (string at = scope; ; at = at.Contains("::", StringComparison.Ordinal) ? at[..at.LastIndexOf("::", StringComparison.Ordinal)] : "")
        {
            if (known.Contains(at.Length == 0 ? name : $"{at}::{name}")) { return match.Value; }
            if (scopeUses.TryGetValue(at, out string? used) && known.Contains($"{used}::{name}"))
            {
                return match.Value;
            }

            if (at.Length == 0) { break; }
        }

        if (entries.TryGetValue(name, out string? module)) { return $"<{module}:{name}>"; }
        return ModuleLink().IsMatch(name) ? match.Value : $"`{name}`";
    }

    [GeneratedRegex(@"^\s*\.using\s+([\w:]+)")]
    private static partial Regex Using();

    // Removes the Also: section.
    private static void RemoveHistoricalNames(List<string> comment)
    {
        int first = comment.FindIndex(line => line.StartsWith(";; Also:", StringComparison.Ordinal));
        if (first < 0) { return; }
        int next = comment.FindIndex(first + 1, line => Section().IsMatch(line));
        comment.RemoveRange(first, (next < 0 ? comment.Count : next) - first);
    }

    // Whether a label names space: its line reserves some, or has the label alone and the line after such lines does. Space
    // after code that runs elsewhere can be what fills the rest of the ROM.
    private static bool IsSpace(string[] lines, int line)
    {
        while (line < lines.Length - 1 && LabelAlone().IsMatch(lines[line])) { line++; }
        return Reserved().IsMatch(lines[line])
            || (line < lines.Length - 1 && EndOfCopy().IsMatch(lines[line]) && Fill().IsMatch(lines[line + 1]));
    }

    // A line that has only a label, and maybe a comment.
    [GeneratedRegex(@"^\s*\w+:\s*(;.*)?$")]
    private static partial Regex LabelAlone();

    // A line that names space.
    [GeneratedRegex(@"^\s*\w+:?\s+\.res\b", RegexOptions.IgnoreCase)]
    private static partial Regex Reserved();

    // A line that ends code that runs elsewhere.
    [GeneratedRegex(@"^\s*\.logicalorg\s*(;.*)?$", RegexOptions.IgnoreCase)]
    private static partial Regex EndOfCopy();

    // A line that only reserves space.
    [GeneratedRegex(@"^\s*\.res\b", RegexOptions.IgnoreCase)]
    private static partial Regex Fill();

    // A line that gives a variable of the assembler's a value.
    [GeneratedRegex(@"^\s*(\w+:?\s+\.set\b|\.set\s)", RegexOptions.IgnoreCase)]
    private static partial Regex Variable();

    [GeneratedRegex("^[A-Za-z_][A-Za-z0-9_]*(::[A-Za-z_][A-Za-z0-9_]*)*$")]
    private static partial Regex Identifier();

    // The style's name for a location: PascalCase.
    [GeneratedRegex("^[A-Z][A-Za-z0-9]*[a-z][A-Za-z0-9]*$")]
    private static partial Regex LocationName();

    // An index added to the address itself, not to a pointer there.
    [GeneratedRegex(@"^[^(\[]*,\s*[XY]\b", RegexOptions.IgnoreCase)]
    private static partial Regex Index();

    // A number put in DX whole, and not from memory.
    [GeneratedRegex(@"^dx,\s*[A-Za-z_][\w:]*(\s*[+-]\s*\d+)?$", RegexOptions.IgnoreCase)]
    private static partial Regex PortLoad();

    [GeneratedRegex(@"^[ABCD][LH],[^\[]*$", RegexOptions.IgnoreCase)]
    private static partial Regex RegisterLoad();

    // What an 8086's operand has in memory, or puts in a register to point to it.
    [GeneratedRegex(@"\[[^\]]*\]|^(?:BX|SI|DI),.*", RegexOptions.IgnoreCase)]
    private static partial Regex MemoryOperand();

    [GeneratedRegex(@"[A-Za-z_]\w*")]
    private static partial Regex Word();

    [GeneratedRegex("#[^,]*")]
    private static partial Regex Immediate();

    [GeneratedRegex(@"^[A-Za-z_]\w*")]
    private static partial Regex LineName();

    // A comment that documents what its line defines; no definition here has a string with semicolons.
    [GeneratedRegex(";;(?!;).*")]
    private static partial Regex LineComment();

    [GeneratedRegex(@"^\.(if\w*|else\w*|endif)\b", RegexOptions.IgnoreCase)]
    private static partial Regex Conditional();

    [GeneratedRegex(@"<((?:::)?[A-Za-z_]\w*(?:(?::{1,2}[A-Za-z_]\w*)*|\.asm))>")]
    private static partial Regex Link();

    [GeneratedRegex(@"^[A-Za-z_]\w*:(?!:)")]
    private static partial Regex ModuleName();

    [GeneratedRegex(@"^;; [A-Z]\w*:")]
    private static partial Regex Section();

    [GeneratedRegex(@"((?:\w+(?:, | and ))*\w+) = ")]
    private static partial Regex Entry();

    // A value that a document gives the meaning of, as an In: line does.
    [GeneratedRegex(@"\b((?:\w+::)*[A-Z][A-Z0-9_]{2,}) =(?: |$)")]
    private static partial Regex Parameter();

    // What is between two historical names, and not between the documents of one.
    [GeneratedRegex(@", (?=[^()]*\()")]
    private static partial Regex AlsoItem();

    [GeneratedRegex(@"^\w+(?= |$)")]
    private static partial Regex AlsoName();

    [GeneratedRegex(@"^(?:\.\w+ )?([A-Za-z_]\w*)")]
    private static partial Regex Definition();

    [GeneratedRegex(@"^\.(?:scope|proc) (\w+)")]
    private static partial Regex Scope();

    [GeneratedRegex(@"^[A-Za-z_]\w*:[A-Za-z_]")]
    private static partial Regex ModuleLink();
}
