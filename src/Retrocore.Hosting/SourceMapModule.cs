// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Documentation;
using Retrocore.Isa;

namespace Retrocore.Hosting;

/// <summary>
///  Debug information read directly from an assembly's source map, for any dialect.
/// </summary>
/// <remarks>
///  <para>
///   Each emitted statement keeps its full macro chain. A source line applies only while memory holds the bytes
///   that statement assembled to, so a module built from SDK sources can describe a ROM dump wherever the two
///   agree, and RAM code that has since been overwritten shows no stale source. Both indexing and comparison
///   use the statement's run ranges, including operands that wrap within the program bank.
///  </para>
/// </remarks>
internal sealed partial class SourceMapModule : IDebugModule
{
    // Compiler-generated names: private scope labels, Merlin macro locals and loop counters, and variable versions.
    private static readonly string[] s_internalMarkers = ["__retro_", "__merlin_", "__Merlin", "#"];

    private readonly Statement[] _statements;

    // Index covered addresses directly without allocating pages for gaps. Zero is not covered; other entries
    // are the latest statement's index plus one. Whether the statement applies is always checked against memory.
    private readonly int[]?[] _byAddress = new int[]?[256];

    // The same, for the pages above the first 64K: a wide CPU's.
    private readonly Dictionary<uint, int[]> _highPages = [];

    // The widest address mask of the assembled CPUs, at least $FFFF, for a statement whose CPU isn't named.
    private readonly uint _addressMask;

    // The earlier statements at an address that a later one also covers, as code assembled for where it is copied
    // overlaps code assembled where it is stored; the one whose bytes memory holds applies.
    private readonly Dictionary<uint, List<int>> _overlapped = [];
    private readonly Dictionary<string, Dictionary<int, List<uint>>> _entries = [with(StringComparer.OrdinalIgnoreCase)];
    private readonly Dictionary<string, long> _symbols = [with(StringComparer.OrdinalIgnoreCase)];

    // The names of _symbols that are only a scoped symbol's plain name.
    private readonly HashSet<string> _innerNames = [with(StringComparer.OrdinalIgnoreCase)];
    private readonly (string Name, long Value)[] _labels;
    private readonly (string Name, long Value, IsaDescription Cpu, string? Path)[] _addressConstants;
    private readonly Dictionary<string, string[]> _sourceText = [with(StringComparer.OrdinalIgnoreCase)];
    private readonly AssemblyResult _result;
    private readonly SourceMapBank? _bank;
    private readonly int _relocation;
    private readonly bool _wholeImage;
    private readonly Func<IDebugMemory, uint, bool>? _condition;
    private readonly bool _equates;
    private DocumentationSet? _documentation;

    /// <summary>
    ///  Reads an assembly's source map.
    /// </summary>
    /// <param name="result">The successful assembly.</param>
    /// <param name="area">The memory area the code runs from, or null for whatever the memory map selects.</param>
    /// <param name="collapseSingleStatementMacros">
    ///  Whether an invocation that emits one statement debugs as its call line rather than stepping into the macro,
    ///  as for MACRO-10 sources that define instructions as macros.
    /// </param>
    /// <param name="relocation">
    ///  How far the code runs from where it was assembled, added to its statements' and labels' addresses but not to
    ///  its constants: for code that uses no absolute address inside itself, such as a slot ROM that works in any slot.
    /// </param>
    /// <param name="wholeImage">
    ///  Whether the module applies only while memory holds every byte it assembled, not just the statement's: for a
    ///  card's firmware, whose first instructions other cards' ROMs share.
    /// </param>
    /// <param name="condition">
    ///  What must be true of memory for the statement at an address to apply, besides holding its bytes: for a program
    ///  whose addresses other programs share, some of whose bytes there can happen to be the same.
    /// </param>
    /// <param name="equates">
    ///  The CPU whose memory the source's constants name, for a source of equates alone, such as a system's low-memory
    ///  globals, or null: with no code to use them, all of them are address constants while
    ///  <paramref name="condition"/>, asked of address 0, is true.
    /// </param>
    /// <param name="range">
    ///  The first and last assembled addresses that the module is for, or null for all of them: for one part of an image
    ///  whose parts run from different places.
    /// </param>
    /// <param name="bank">
    ///  The bank that the module is for, of an image whose banks run at the same addresses, or null for all of the image.
    /// </param>
    internal SourceMapModule(
        AssemblyResult result,
        Enum? area,
        bool collapseSingleStatementMacros = false,
        int relocation = 0,
        bool wholeImage = false,
        Func<IDebugMemory, uint, bool>? condition = null,
        IsaDescription? equates = null,
        (int First, int Last)? range = null,
        SourceMapBank? bank = null)
    {
        ArgumentNullException.ThrowIfNull(result);
        Area = area;
        _result = result;
        _bank = bank;
        _relocation = relocation;
        _wholeImage = wholeImage;
        _condition = condition;
        _equates = equates is not null;

        // Statements emit in source order, so each invocation's statements are contiguous.
        _addressMask = 0xFFFF;
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            if (entry.InstructionSet is { } set) { _addressMask = Math.Max(_addressMask, set.AddressMask); }
        }

        List<(uint Address, byte[] Bytes, List<AssemblyLocation> Levels, bool Data, uint Mask, int FirstLength, uint SecondAddress)> emitted = [];
        Dictionary<AssemblyLocation, int> invocationSizes = [with(ReferenceEqualityComparer.Instance)];
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            if (entry.Size == 0 || entry.Location is not { } location) { continue; }
            if (bank?.Holds(entry) == false) { continue; }
            List<AssemblyLocation> levels = [location];
            for (AssemblyLocation level = location; level.IsMacroExpansion && level.ExpandedFrom is { } call; level = call)
            {
                levels.Add(call);
                invocationSizes[call] = invocationSizes.GetValueOrDefault(call) + 1;
            }

            byte[] bytes = result.Sections[entry.Section].Bytes.Slice(entry.Offset, entry.Size).ToArray();
            // A statement with no operand form, such as .byte, is data.
            // Explicit origin gaps are linear even on a CPU whose program counter wraps.
            uint mask = entry.InstructionSet?.AddressMask ?? _addressMask;
            (AssemblyAddressRange first, AssemblyAddressRange second) = entry.RunRanges;
            if (range is { } part && (first.Address < part.First || first.Address > part.Last)) { continue; }
            long at = (long)first.Address + relocation;
            if (at < 0 || at > mask) { throw new OverflowException($"${at:X} is beyond the CPU's addresses."); }
            uint secondAddress = (uint)(((long)second.Address + relocation) & mask);
            emitted.Add(((uint)at, bytes, levels, string.IsNullOrEmpty(entry.AddressMode), mask, first.Length, secondAddress));
        }

        HashSet<AssemblyLocation> started = [with(ReferenceEqualityComparer.Instance)];
        HashSet<AssemblyLocation> previous = [with(ReferenceEqualityComparer.Instance)];

        // Each file's lines share one full path, which compares and hashes faster as the debugger follows lines.
        Dictionary<string, string> fullPaths = [with(StringComparer.Ordinal)];
        _statements = new Statement[emitted.Count];
        for (int index = 0; index < emitted.Count; index++)
        {
            (uint address, byte[] bytes, List<AssemblyLocation> levels, bool data, uint mask, int firstLength, uint secondAddress) =
                emitted[index];

            // A single-statement invocation debugs as its call line when collapsing is requested.
            List<AssemblyLocation> kept = [];
            for (int level = 0; level < levels.Count; level++)
            {
                bool macro = level < levels.Count - 1;
                if (!macro || !collapseSingleStatementMacros || invocationSizes[levels[level + 1]] != 1)
                {
                    kept.Add(levels[level]);
                }
            }

            // The invocations this statement starts are the innermost kept levels whose call is new.
            int entryDepth = 0;
            while (entryDepth < kept.Count - 1 && started.Add(Invocation(kept[entryDepth]))) { entryDepth++; }

            SourceLine[] chain = new SourceLine[kept.Count];
            for (int level = 0; level < kept.Count; level++)
            {
                AssemblyLocation location = kept[level];
                string? name = level < kept.Count - 1 ? CallText(Invocation(location)) : null;
                if (!fullPaths.TryGetValue(location.Path, out string? fullPath))
                {
                    fullPaths.Add(location.Path, fullPath = Path.GetFullPath(location.Path));
                }

                chain[level] = new(fullPath, location.Line + 1, name);

                // Every statement starts its innermost line; an outer line starts where its occurrence begins.
                if (level == 0 || !previous.Contains(location)) { Entry(chain[level], address); }
            }

            previous.Clear();
            previous.UnionWith(kept);
            Statement statement = new(address, bytes, chain, entryDepth, data, mask, firstLength, secondAddress);
            _statements[index] = statement;
            for (int offset = 0; offset < bytes.Length; offset++)
            {
                uint at = statement.AddressOf(offset);
                int[] page = Page(at);
                ref int entry = ref page[at & 0xFF];
                if (entry != 0)
                {
                    if (!_overlapped.TryGetValue(at, out List<int>? list)) { _overlapped[at] = list = []; }
                    list.Add(entry - 1);
                }

                entry = index + 1;
            }
        }

        // Whether a symbol is a label in another part of the image.
        bool IsOutside(AssemblySymbol symbol) =>
            !symbol.IsConstant && range is { } part && (symbol.Value < part.First || symbol.Value > part.Last);

        // Another bank's names are none of this one's, nor are the first bank's labels, in no scope, of the others'.
        bool IsOtherBanks(AssemblySymbol symbol)
        {
            if (bank is null) { return false; }
            if (bank.NameOf(symbol.Name) is not { } known) { return true; }
            return bank.Scope is not null && !symbol.IsConstant && known.Length == symbol.Name.Length;
        }

        Dictionary<string, string> sourceNames = [with(StringComparer.Ordinal)];
        foreach (KeyValuePair<string, string> alias in result.SymbolAliases) { sourceNames[alias.Value] = alias.Key; }

        List<(string Name, long Value)> labels = [];
        List<(string Name, long Value)> plain = [];
        foreach (AssemblySymbol symbol in result.SymbolDefinitions)
        {
            string name = sourceNames.TryGetValue(symbol.Name, out string? source) ? source : symbol.Name;
            if (s_internalMarkers.Any(marker => name.Contains(marker, StringComparison.Ordinal))) { continue; }

            if (IsOutside(symbol) || IsOtherBanks(symbol)) { continue; }

            if (bank?.NameOf(name) is { } own) { name = own; }

            // A scoped name resolves qualified, and by its plain name when that is unambiguous enough to be first.
            long value = symbol.IsConstant ? symbol.Value : symbol.Value + relocation;
            _symbols[name] = value;
            int separator = name.LastIndexOf("::", StringComparison.Ordinal);
            if (separator >= 0) { plain.Add((name[(separator + 2)..], value)); }
            if (!symbol.IsConstant) { labels.Add((name, value)); }
        }

        // A historical name, from an Also: section, resolves where no symbol has the name, as it does in code: before
        // a scoped symbol's plain name, which code outside the scope does not reach.
        foreach ((string name, AssemblySymbol symbol) in result.HistoricalNames)
        {
            if (IsOutside(symbol) || IsOtherBanks(symbol)) { continue; }

            // The target may be inside an anonymous scope, whose private name it carries; old names never reach a
            // scope's hidden labels.
            _symbols.TryAdd(name, symbol.IsConstant ? symbol.Value : symbol.Value + relocation);
        }

        foreach ((string name, long value) in plain)
        {
            if (_symbols.TryAdd(name, value)) { _innerNames.Add(name); }
        }

        _labels = [.. labels.OrderBy(label => label.Value).ThenBy(label => label.Name, StringComparer.Ordinal)];
        _addressConstants = equates is null
            ? AddressConstantsOf(result, sourceNames, relocation)
            :
            [
                .. result.SymbolDefinitions
                    .Where(symbol => symbol.IsConstant && symbol.Value >= 0)
                    .Select(symbol => (symbol.Name, symbol.Value, equates, symbol.Location?.Path))
            ];
    }

    /// <inheritdoc/>
    public IEnumerable<(string Name, long Value, IsaDescription Cpu, string? Path)> AddressConstants => _addressConstants;

    /// <inheritdoc/>
    public IEnumerable<uint> DataStatements =>
        _statements.Where(statement => statement.Data).Select(statement => statement.Address);

    /// <summary>
    ///  Gets the actual storage runs of source data, independently of the current mapping.
    /// </summary>
    internal IEnumerable<(uint StatementStart, AssemblyAddressRange Range)> DataRuns
    {
        get
        {
            foreach (Statement statement in _statements)
            {
                if (!statement.Data) { continue; }
                yield return (statement.Address, new((int)statement.Address, 0, statement.FirstLength));
                if (statement.FirstLength != statement.Bytes.Length)
                {
                    yield return (statement.Address, new((int)statement.SecondAddress, statement.FirstLength, statement.Bytes.Length - statement.FirstLength));
                }
            }
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   At least half its instructions are in memory and meet the module's condition; data, such as a buffer of zeros,
    ///   matches empty RAM too. A source of equates has neither, and applies where its condition is met.
    ///  </para>
    /// </remarks>
    public bool InMemory(IDebugMemory memory)
    {
        if (_equates) { return _condition?.Invoke(memory, 0) ?? true; }
        int instructions = _statements.Count(statement => !statement.Data);
        int held = 0, missed = 0;
        foreach (Statement statement in _statements)
        {
            if (statement.Data) { continue; }
            if (Holds(memory, statement) && DocumentsAt(memory, statement.Address)) { held++; } else { missed++; }
            if (held * 2 >= instructions) { return instructions > 0; }
            if (missed * 2 > instructions) { return false; }
        }

        return false;
    }

    // The constants an instruction addresses memory through, as STA CursorColumn or LDA (TextBase),Y do: a constant the
    // operand names whose value is the address the instruction's bytes encode, its memory operand or pointer, or on the
    // 6809 an indirect or PC-relative postbyte's address, or whose offset is a data bank operand's. Matching the value
    // leaves out an immediate value, an index's offset and a term added to another address, and picks the right one of
    // names that differ only in case or scope.
    private static (string Name, long Value, IsaDescription Cpu, string? Path)[] AddressConstantsOf(
        AssemblyResult result,
        Dictionary<string, string> sourceNames,
        int relocation)
    {
        // Each constant by the names an operand can spell it with: its own, the source's alias, the last part of a
        // scoped name, and its historical names, from its Also: section, which code not yet converted still uses
        // (the IIe firmware's STA LCBANK2 for LanguageCardBank2ReadWrite).
        Dictionary<string, List<AssemblySymbol>> byName = [with(StringComparer.OrdinalIgnoreCase)];
        void Add(string name, AssemblySymbol symbol)
        {
            if (!byName.TryGetValue(name, out List<AssemblySymbol>? list)) { byName[name] = list = []; }
            if (!list.Contains(symbol)) { list.Add(symbol); }
        }

        bool Named(AssemblySymbol symbol, out string display)
        {
            string shown = sourceNames.TryGetValue(symbol.Name, out string? source) ? source : symbol.Name;
            display = shown;
            return symbol.IsConstant
                && symbol.Value is >= 0 and <= uint.MaxValue
                && !s_internalMarkers.Any(marker => shown.Contains(marker, StringComparison.Ordinal));
        }

        foreach (AssemblySymbol symbol in result.SymbolDefinitions)
        {
            if (!Named(symbol, out string display)) { continue; }
            foreach (string name in (string[])[symbol.Name, display])
            {
                Add(name, symbol);
                int separator = name.LastIndexOf("::", StringComparison.Ordinal);
                if (separator >= 0) { Add(name[(separator + 2)..], symbol); }
            }
        }

        // A historical name's symbol is the definition's own, so code that uses both names finds it once.
        Dictionary<string, AssemblySymbol> definitions = [with(StringComparer.Ordinal)];
        foreach (AssemblySymbol symbol in result.SymbolDefinitions) { definitions.TryAdd(symbol.Name, symbol); }
        foreach ((string name, AssemblySymbol symbol) in result.HistoricalNames)
        {
            AssemblySymbol definition = definitions.GetValueOrDefault(symbol.Name, symbol);
            if (Named(definition, out _)) { Add(name, definition); }
        }

        if (byName.Count == 0) { return []; }
        HashSet<(AssemblySymbol Symbol, IsaDescription Cpu)> found = [];
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            // Data directives, such as .byte $85, CH, have no operand form: their bytes are not an instruction.
            if (entry.Size == 0 || entry.InstructionSet is not { } isa || string.IsNullOrEmpty(entry.AddressMode))
            {
                continue;
            }

            ReadOnlySpan<byte> bytes = result.Sections[entry.Section].Bytes.Span.Slice(entry.Offset, entry.Size);
            uint at = (uint)(entry.Address + relocation) & isa.AddressMask;
            if (EncodedAddress(bytes, at, isa) is not { } encoded) { continue; }
            foreach (AssemblySymbol symbol in OperandConstants(entry.Operand, byName))
            {
                bool named = encoded.InDataBank
                    ? symbol.Value >> isa.PcWrapBits != 0 && (symbol.Value & (uint.MaxValue >> (32 - isa.PcWrapBits))) == encoded.Address
                    : symbol.Value == encoded.Address;

                if (named) { found.Add((symbol, isa.Description)); }
            }
        }

        return [.. found.Select(item => (
                sourceNames.TryGetValue(item.Symbol.Name, out string? source) ? source : item.Symbol.Name,
                item.Symbol.Value,
                item.Cpu,
                item.Symbol.Location?.Path))
            .OrderBy(item => item.Item2)
            .ThenBy(item => item.Item1, StringComparer.Ordinal)];
    }

    /// <summary>
    ///  Gets the addresses that an assembly's instructions give in their operands to access.
    /// </summary>
    /// <param name="result">The assembly, for a CPU with a flat address space.</param>
    /// <returns>The addresses.</returns>
    internal static HashSet<uint> AddressedBy(AssemblyResult result) =>
        [.. AddressedOperands(result).Select(operand => operand.Address)];

    /// <summary>
    ///  Gets the addresses that an assembly's instructions access, each with the operand as the source has it.
    /// </summary>
    /// <param name="result">The assembly.</param>
    /// <returns>The addresses and operands.</returns>
    internal static IEnumerable<(uint Address, string Operand)> AddressedOperands(AssemblyResult result)
    {
        foreach (AssemblySourceMapEntry entry in result.SourceMap)
        {
            if (entry.Size == 0 || entry.InstructionSet is not { } isa || string.IsNullOrEmpty(entry.AddressMode))
            {
                continue;
            }

            ReadOnlySpan<byte> bytes = result.Sections[entry.Section].Bytes.Span.Slice(entry.Offset, entry.Size);
            if (EncodedAddress(bytes, (uint)entry.Address, isa) is not { } encoded) { continue; }
            yield return (encoded.Address, entry.Operand);
        }
    }

    // The address an instruction's bytes give it to access: a memory or pointer operand, or a postbyte's pointer or
    // PC-relative target; null for immediate values, registers, offsets from a register and branches. An operand in the
    // data bank gives only its offset there, and the bank is the constant's to say: the 65C816's ORA A:SettingBorder,
    // $E102DC, is ORA $02DC. An indexed one can start from a base before its table, as BuffersMade,X with X from $C1,
    // so it names nothing.
    private static (uint Address, bool InDataBank)? EncodedAddress(ReadOnlySpan<byte> bytes, uint address, InstructionSet isa)
    {
        if (!Disassembler.TryDecode(bytes, address, isa, out DisassembledInstruction instruction)) { return null; }
        if (isa.PcWrapBits < isa.AddressBits)
        {
            OperandForm banked = instruction.Form;
            uint? known = instruction.MemoryOperandAddress()
                ?? (banked.AddressBank == IsaBankSource.Encoded ? instruction.DirectTarget : null);

            if (known is { } full) { return (full, false); }
            bool inDataBank = banked.HasAddressOperand
                && banked.Role == OperandRole.Memory
                && !banked.IsIndexed
                && banked.AddressBank == IsaBankSource.Data;

            return inDataBank ? (instruction.Operand, true) : null;
        }

        OperandForm form = instruction.Form;
        if (form.FieldCount == 0) { return null; }
        if (form.HasPostbyte)
        {
            return instruction.PostbyteReference == PostbyteReference.None
                ? null
                : ((uint)instruction.Operand & isa.AddressMask, false);
        }

        return form.Role == OperandRole.None || form.IsRegisterRelative
            ? null
            : ((uint)instruction.Operand & isa.AddressMask, false);
    }

    // The constants an operand's names can mean.
    private static IEnumerable<AssemblySymbol> OperandConstants(
        string operand,
        Dictionary<string, List<AssemblySymbol>> byName)
    {
        int index = 0;
        while (index < operand.Length)
        {
            char character = operand[index];
            if (character == ';') { yield break; }
            if (character is '\'' or '"')
            {
                int close = operand.IndexOf(character, index + 1);
                index = close < 0 ? operand.Length : close + 1;
                continue;
            }

            if (!(char.IsAsciiLetter(character) || character is '_' or '.' or '@' or '?'))
            {
                // A number's digits, as in $C0E8, are not a name.
                if (character is '$' or '%' || char.IsAsciiDigit(character))
                {
                    index++;
                    while (index < operand.Length && char.IsAsciiLetterOrDigit(operand[index])) { index++; }
                }
                else
                {
                    index++;
                }

                continue;
            }

            int start = index;
            while (index < operand.Length && (char.IsAsciiLetterOrDigit(operand[index]) || operand[index] is '_' or '.' or '@' or '?' or ':'))
            {
                index++;
            }

            // A width override, as in STA z:CH or STA a:CH, is not part of the name; a scope's :: is.
            bool width = index - start > 2 && operand[start + 1] == ':' && operand[start + 2] != ':';
            string token = operand[(width ? start + 2 : start)..index];
            if (!byName.TryGetValue(token, out List<AssemblySymbol>? symbols)) { continue; }
            foreach (AssemblySymbol symbol in symbols) { yield return symbol; }
        }
    }

    /// <inheritdoc/>
    public Enum? Area { get; }

    /// <inheritdoc/>
    public DocumentationSet Documentation => _documentation ??= _bank is null
        ? DocumentationSet.Create(ParseFiles(_result.SourceMap), _result, relocation: _relocation)
        : DocumentationSet.Create(
            ParseFiles(_result.SourceMap.Where(_bank.Holds)),
            _bank.SymbolsOf(_result),
            sourceMap: _result.SourceMap.Where(_bank.Holds),
            skippedLines: _result.SkippedLines);

    // The documentation in the files that some statements came from.
    private IEnumerable<DocumentationFile> ParseFiles(IEnumerable<AssemblySourceMapEntry> entries) =>
        DebugDocumentation.Parse(entries
            .SelectMany(entry => Levels(entry.Location))
            .Concat(_equates ? _result.SymbolDefinitions.Select(symbol => symbol.Location?.Path ?? "") : [])
            .Where(path => path.Length != 0)
            .Select(Path.GetFullPath),
            _result);

    /// <inheritdoc/>
    public bool Covers(uint address) => IndexAt(address) >= 0;

    /// <inheritdoc/>
    public DebugPosition? Position(IDebugMemory memory, uint address)
    {
        int index = IndexAt(address);
        if (index < 0) { return null; }
        if (Applies(memory, index)) { return At(index, address); }
        if (!_overlapped.TryGetValue(address, out List<int>? earlier)) { return null; }
        for (int candidate = earlier.Count - 1; candidate >= 0; candidate--)
        {
            if (Applies(memory, earlier[candidate])) { return At(earlier[candidate], address); }
        }

        return null;
    }

    private int IndexAt(uint address)
    {
        int[]? page = address < 0x10000 ? _byAddress[address >> 8] : _highPages.GetValueOrDefault(address >> 8);
        return page is null ? -1 : page[address & 0xFF] - 1;
    }

    // The page of statement indexes an address is in, made when first needed.
    private int[] Page(uint address)
    {
        if (address < 0x10000) { return _byAddress[address >> 8] ??= new int[256]; }
        if (!_highPages.TryGetValue(address >> 8, out int[]? page)) { _highPages[address >> 8] = page = new int[256]; }
        return page;
    }

    /// <inheritdoc/>
    public bool DocumentsAt(IDebugMemory memory, uint address) => _condition?.Invoke(memory, address) != false;

    // Whether a statement applies: memory holds its bytes, its condition is true, and for a whole image, memory holds
    // every statement's bytes.
    private bool Applies(IDebugMemory memory, int index)
    {
        Statement statement = _statements[index];
        if (!Holds(memory, statement) || _condition?.Invoke(memory, statement.Address) == false) { return false; }
        if (!_wholeImage) { return true; }

        // Memory that does not change keeps whether the whole image holds, found once.
        Dictionary<object, bool>? findings = memory.Findings;
        if (findings is not null && findings.TryGetValue(this, out bool whole)) { return whole; }
        whole = _statements.All(other => Holds(memory, other));
        findings?.Add(this, whole);
        return whole;
    }

    // A statement's position, entering its macro levels only at its first byte.
    private DebugPosition At(int index, uint address)
    {
        Statement statement = _statements[index];
        return new(
            statement.Chain,
            address == statement.Address ? statement.EntryDepth : 0,
            statement.Address,
            statement.Bytes.Length,
            statement.Data);
    }

    // Whether memory holds the bytes a statement assembled to, where it runs; memory that does not change keeps
    // the answer, so a long statement is compared once, not at each of its bytes.
    private static bool Holds(IDebugMemory memory, Statement statement)
    {
        Dictionary<object, bool>? findings = memory.Findings;
        if (findings is null) { return Compare(memory, statement); }
        if (!findings.TryGetValue(statement, out bool held))
        {
            held = Compare(memory, statement);
            findings.Add(statement, held);
        }

        return held;
    }

    // Keep the contiguous case on a single byte-comparison loop.
    private static bool Compare(IDebugMemory memory, Statement statement)
    {
        ReadOnlySpan<byte> bytes = statement.Bytes;
        if (statement.FirstLength == bytes.Length)
        {
            return CompareRun(memory, statement.Address, statement.Mask, bytes);
        }

        return CompareRun(memory, statement.Address, statement.Mask, bytes[..statement.FirstLength])
            && CompareRun(memory, statement.SecondAddress, statement.Mask, bytes[statement.FirstLength..]);
    }

    private static bool CompareRun(IDebugMemory memory, uint start, uint mask, ReadOnlySpan<byte> bytes)
    {
        for (int offset = 0; offset < bytes.Length; offset++)
        {
            if (memory.Peek((start + (uint)offset) & mask) != bytes[offset]) { return false; }
        }

        return true;
    }

    /// <inheritdoc/>
    public IEnumerable<uint> Entries(string path, int line)
    {
        bool found = _entries.TryGetValue(Path.GetFullPath(path), out Dictionary<int, List<uint>>? lines);
        return found && lines is not null && lines.TryGetValue(line, out List<uint>? addresses) ? addresses : [];
    }

    /// <inheritdoc/>
    public IEnumerable<(string Name, long Value)> Labels => _labels;

    /// <inheritdoc/>
    public bool TryResolve(string name, out long value) => _symbols.TryGetValue(name.TrimStart('.'), out value);

    /// <inheritdoc/>
    public bool Spells(string name)
    {
        ReadOnlySpan<char> plain = name.AsSpan().TrimStart('.');
        return _symbols.GetAlternateLookup<ReadOnlySpan<char>>().TryGetValue(plain, out string? spelled, out _)
            && plain.SequenceEqual(spelled);
    }

    /// <inheritdoc/>
    public bool IsInnerName(string name) => _innerNames.Contains(name.TrimStart('.'));

    // A location and the macro and include lines it came from.
    private static IEnumerable<string> Levels(AssemblyLocation? location)
    {
        for (AssemblyLocation? level = location; level is not null; level = level.ExpandedFrom)
        {
            yield return level.Path;
        }
    }

    /// <inheritdoc/>
    public string? Label(uint address)
    {
        string? label = null;
        foreach ((string name, long value) in _labels)
        {
            if (value > address) { break; }
            label = name;
        }

        return label;
    }

    private static AssemblyLocation Invocation(AssemblyLocation body) =>
        body.ExpandedFrom ?? throw new InvalidOperationException("A macro body line has an invocation.");

    private void Entry(SourceLine line, uint address)
    {
        if (!_entries.TryGetValue(line.Path, out Dictionary<int, List<uint>>? lines))
        {
            lines = [];
            _entries.Add(line.Path, lines);
        }

        if (!lines.TryGetValue(line.Line, out List<uint>? addresses))
        {
            addresses = [];
            lines.Add(line.Line, addresses);
        }

        addresses.Add(address);
    }

    /// <summary>
    ///  Gets an invocation's source text as a stack frame name, such as <c>inner 7</c>.
    /// </summary>
    /// <param name="call">The invocation's location.</param>
    /// <returns>The trimmed line without its comment, or the file and line when the source cannot be read.</returns>
    private string CallText(AssemblyLocation call)
    {
        if (!_sourceText.TryGetValue(call.Path, out string[]? lines))
        {
            try
            {
                lines = SdkFiles.ReadAllLines(call.Path);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException or ArgumentException)
            {
                lines = [];
            }

            _sourceText.Add(call.Path, lines);
        }

        if (call.Line >= lines.Length) { return $"{Path.GetFileName(call.Path)}:{call.Line + 1}"; }
        string text = lines[call.Line];
        int comment = text.IndexOf(';');
        return (comment < 0 ? text : text[..comment]).Trim();
    }
}
