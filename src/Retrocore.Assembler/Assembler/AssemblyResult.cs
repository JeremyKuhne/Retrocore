// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Isa;
using System.Collections.ObjectModel;

namespace Retrocore.Assembler;

/// <summary>
///  An immutable snapshot of output, symbols, layout mappings and assembly diagnostics.
/// </summary>
public sealed class AssemblyResult
{
    /// <summary>
    ///  Creates successful resolved output.
    /// </summary>
    /// <param name="image">The independent compiler output.</param>
    internal AssemblyResult(AssemblyImage image)
    {
        Sections = Array.AsReadOnly(image.Sections);
        Symbols = new ReadOnlyDictionary<string, long>(image.Symbols);
        Exports = new ReadOnlyDictionary<string, long>(image.Exports);
        HistoricalNames = HistoricalNamesOf(image);
        Files = image.Files is { } files ? new ReadOnlyDictionary<string, ReadOnlyMemory<byte>>(files) : EmptyFiles;
        SymbolAliases = image.Project.SymbolAliases is { } aliases
            ? new ReadOnlyDictionary<string, string>(new Dictionary<string, string>(aliases, StringComparer.Ordinal))
            : EmptyAliases;

        AssemblySymbol[] symbols = new AssemblySymbol[image.Symbols.Count];
        int symbolIndex = 0;
        foreach (KeyValuePair<string, long> pair in image.Symbols)
        {
            AssemblyStatement definition = image.Definitions[pair.Key];
            symbols[symbolIndex++] = new(
                pair.Key,
                pair.Value,
                definition.Kind is AssemblyStatementKind.Constant or AssemblyStatementKind.Variable,
                image.SymbolExports is { } exportedNames ? exportedNames.Contains(pair.Key) : image.Exports.ContainsKey(pair.Key),
                definition.Location);
        }

        SymbolDefinitions = Array.AsReadOnly(symbols);
        Diagnostics = [];
        Information = image.Information is { } information ? information.AsReadOnly() : [];
        Usings = image.Usings is { } usings ? usings.AsReadOnly() : [];
        // Copy final values rather than retaining editable nodes or pass state for later model edits to change.
        AssemblySourceMapEntry[] mappings = new AssemblySourceMapEntry[image.StatementCount];
        for (int index = 0; index < mappings.Length; index++)
        {
            ref LayoutStatement statement = ref image.Statements[index];
            mappings[index] = new(
                in statement,
                image.Project.Statements[statement.Line],
                FormName(image, in statement),
                statement.CpuIndex < image.InstructionSets.Count ? image.InstructionSets[statement.CpuIndex] : null);
        }

        SourceMap = Array.AsReadOnly(mappings);
        Warnings = Array.AsReadOnly([.. AssemblyWarnings.Distinct(
            [.. image.Project.Warnings, .. image.AdditionalWarnings ?? [], .. AssemblyWarnings.Check(mappings, image.Sections)])]);
    }

    /// <summary>
    ///  Creates failed output without pretending bytes were emitted.
    /// </summary>
    /// <param name="diagnostics">The errors.</param>
    internal AssemblyResult(AssemblyDiagnostic[] diagnostics)
    {
        Diagnostics = Array.AsReadOnly(diagnostics);
        Information = [];
        Warnings = [];
        Usings = [];
        Sections = Array.AsReadOnly(Array.Empty<AssemblySection>());
        SourceMap = Array.AsReadOnly(Array.Empty<AssemblySourceMapEntry>());
        Symbols = new ReadOnlyDictionary<string, long>(new Dictionary<string, long>());
        Exports = Symbols;
        HistoricalNames = EmptyHistoricalNames;
        SymbolDefinitions = Array.AsReadOnly(Array.Empty<AssemblySymbol>());
        Files = EmptyFiles;
        SymbolAliases = EmptyAliases;
    }

    /// <summary>
    ///  Copies the output consumed by a machine builder without retaining a debugger assembly.
    /// </summary>
    /// <param name="result">The successful native assembly.</param>
    /// <param name="symbols">Whether BASIC needs resolved names.</param>
    internal AssemblyResult(AssemblyResult result, bool symbols) : this([])
    {
        Sections = result.Sections;
        if (symbols)
        {
            Symbols = result.Symbols;
            _symbolsWithHistoricalNames = result.SymbolsWithHistoricalNames;
        }
    }

    /// <summary>
    ///  Creates the output consumed by a machine builder from a copy kept outside the process.
    /// </summary>
    /// <param name="sections">The output sections.</param>
    /// <param name="symbols">The resolved names.</param>
    /// <param name="symbolsWithHistoricalNames">The resolved names with the historical ones.</param>
    internal AssemblyResult(
        AssemblySection[] sections,
        Dictionary<string, long> symbols,
        Dictionary<string, long> symbolsWithHistoricalNames) : this([])
    {
        Sections = Array.AsReadOnly(sections);
        Symbols = new ReadOnlyDictionary<string, long>(symbols);
        _symbolsWithHistoricalNames = ReferenceEquals(symbols, symbolsWithHistoricalNames)
            ? Symbols
            : new ReadOnlyDictionary<string, long>(symbolsWithHistoricalNames);
    }

    private AssemblyResult(AssemblyResult result) : this([])
    {
        Diagnostics = result.Diagnostics;
        Symbols = result.Symbols;
        Usings = result.Usings;
        SkippedLines = result.SkippedLines;
    }

    private AssemblyResult(AssemblyResult result, int first, int size, int origin) : this(result)
    {
        AssemblySection whole = result.Sections[0];
        Sections = [new(whole.Name, origin, whole.Bytes.Slice(first, size).ToArray())];
        Retrocore.Isa.InstructionSet? cpu = result.SourceMap
            .Where(entry => entry.AddressMode.Length != 0 && entry.Offset >= first && entry.Offset < first + size)
            .GroupBy(entry => entry.InstructionSet)
            .OrderByDescending(entries => entries.Count())
            .FirstOrDefault()?.Key;

        AssemblySourceMapEntry[] own = [.. result.SourceMap
            .Where(entry => entry.Section == 0
                && entry.Offset >= first
                && entry.Offset < first + size
                && entry.Address - origin == entry.Offset - first
                && (entry.InstructionSet == cpu || entry.AddressMode.Length == 0))];

        SourceMap = [.. own.Select(entry => new AssemblySourceMapEntry(entry, first))];
        HashSet<(string?, int?)> others = [.. result.SourceMap
            .Where(entry => cpu is not null && entry.InstructionSet is not null && entry.InstructionSet != cpu)
            .Select(entry => (entry.Location?.Path, entry.Location?.Line))];

        HashSet<(string?, int?)> places = [.. own.Select(entry => (entry.Location?.Path, entry.Location?.Line))];
        bool IsOwn(AssemblySymbol symbol) => places.Contains((symbol.Location?.Path, symbol.Location?.Line));
        SymbolDefinitions = [.. result.SymbolDefinitions
            .Where(symbol => symbol.IsConstant
                || IsOwn(symbol)
                || ((symbol.Value < origin || symbol.Value >= origin + size)
                    && !others.Contains((symbol.Location?.Path, symbol.Location?.Line))))
            .Select(symbol => symbol.IsConstant || IsOwn(symbol)
                ? symbol
                : new AssemblySymbol(symbol.Name, symbol.Value, constant: true, symbol.IsExported, symbol.Location))];
    }

    /// <summary>
    ///  Gets one part of an image whose parts run at the same addresses, such as a bank, as an assembly of its own.
    /// </summary>
    /// <param name="first">The offset of the part's first byte in the first section.</param>
    /// <param name="size">The part's size.</param>
    /// <param name="origin">The address of its first byte.</param>
    /// <returns>
    ///  The part's bytes, the statements that are for the place they are at and for the CPU that most of the part's are, and
    ///  the labels of those with the image's constants. A label of another part's for
    ///  the same CPU, outside this one's addresses, is a constant.
    /// </returns>
    internal AssemblyResult Part(int first, int size, int origin) => new(this, first, size, origin);

    /// <summary>
    ///  Keeps the status, names and conditional and scope information needed by SDK lookup, but not the emitted image.
    /// </summary>
    /// <returns>The result for an already documented SDK module.</returns>
    internal AssemblyResult ForSdkLookup() => new(this);

    /// <summary>
    ///  Gets the lines conditional assembly skipped in each file the assembly opened, also when it failed; null for a
    ///  project not made by parsing.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Branches are chosen while sources are expanded, so this is the expansion's report even when assembly
    ///   failed later; see <see cref="AssemblySkippedLines"/> for what an expansion error leaves undecided. A parsed
    ///   project whose statements were edited before assembling keeps the report of the source it was parsed from.
    ///  </para>
    /// </remarks>
    public AssemblySkippedLines? SkippedLines { get; internal init; }

    /// <summary>
    ///  Gets whether valid bytes were emitted.
    /// </summary>
    public bool Success => Diagnostics.Count == 0;

    /// <summary>
    ///  Gets absolute output sections.
    /// </summary>
    public IReadOnlyList<AssemblySection> Sections { get; }

    /// <summary>
    ///  Gets resolved labels and constants.
    /// </summary>
    public IReadOnlyDictionary<string, long> Symbols { get; }

    /// <summary>
    ///  Gets typed resolved symbol metadata.
    /// </summary>
    public IReadOnlyList<AssemblySymbol> SymbolDefinitions { get; }

    /// <summary>
    ///  Gets explicitly exported symbols.
    /// </summary>
    public IReadOnlyDictionary<string, long> Exports { get; }

    /// <summary>
    ///  Gets the definitions that the historical names in <c>;; Also:</c> sections reach, by historical name, each
    ///  with the value the name has; a name two definitions give is not here.
    /// </summary>
    public IReadOnlyDictionary<string, AssemblySymbol> HistoricalNames { get; }

    /// <summary>
    ///  Gets the value of every name code reaches: each symbol by its name, and each name in
    ///  <see cref="HistoricalNames"/> that no symbol has, as code resolves them.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A lookup by a definition's old name keeps working when the definition is renamed and keeps the old name in its
    ///   <c>;; Also:</c> section. A name that is neither a symbol nor an unambiguous historical name is not here.
    ///  </para>
    /// </remarks>
    public IReadOnlyDictionary<string, long> SymbolsWithHistoricalNames =>
        _symbolsWithHistoricalNames ??= SymbolsWithHistoricalNamesOf(Symbols, HistoricalNames);

    private IReadOnlyDictionary<string, long>? _symbolsWithHistoricalNames;

    private static IReadOnlyDictionary<string, long> SymbolsWithHistoricalNamesOf(
        IReadOnlyDictionary<string, long> symbols,
        IReadOnlyDictionary<string, AssemblySymbol> historical)
    {
        if (historical.Count == 0) { return symbols; }
        Dictionary<string, long> names = [with(StringComparer.Ordinal)];
        foreach (KeyValuePair<string, long> symbol in symbols) { names.Add(symbol.Key, symbol.Value); }

        // Code reaches an old name only where no symbol has it.
        foreach (KeyValuePair<string, AssemblySymbol> name in historical.Where(name => !names.ContainsKey(name.Key)))
        {
            names.Add(name.Key, name.Value.Value);
        }

        return new ReadOnlyDictionary<string, long>(names);
    }

    private static IReadOnlyDictionary<string, AssemblySymbol> EmptyHistoricalNames { get; } =
        new ReadOnlyDictionary<string, AssemblySymbol>(new Dictionary<string, AssemblySymbol>());

    private static IReadOnlyDictionary<string, AssemblySymbol> HistoricalNamesOf(AssemblyImage image) =>
        image.HistoricalNames is null
            ? EmptyHistoricalNames
            : new ReadOnlyDictionary<string, AssemblySymbol>(image.HistoricalNames);

    /// <summary>
    ///  Gets immutable output/source mappings.
    /// </summary>
    public IReadOnlyList<AssemblySourceMapEntry> SourceMap { get; }

    /// <summary>
    ///  Gets assembly errors.
    /// </summary>
    public IReadOnlyList<AssemblyDiagnostic> Diagnostics { get; }

    /// <summary>
    ///  Gets a successful assembly's warnings, each under a lint rule (<see cref="AssemblyDiagnostic.Rule"/>): a
    ///  <c>.warning</c> directive's message, and what the assembler checks of the code laid out, as an NMOS
    ///  <c>JMP ($xxFF)</c>. They are before <c>ignore=</c> exclusions, which their callers apply. One that the same
    ///  place gives more than once, as a <c>.repeat</c> or a file included twice does, is here once. A
    ///  <c>.warning</c>'s comes from the source as parsed, so a project whose statements a caller edits afterwards
    ///  keeps the ones it was parsed with.
    /// </summary>
    public IReadOnlyList<AssemblyDiagnostic> Warnings { get; }

    /// <summary>
    ///  Gets notes about a successful assembly that are not errors, such as a <c>.using</c> whose scopes give the
    ///  code no name, which an editor shows as unnecessary.
    /// </summary>
    public IReadOnlyList<AssemblyDiagnostic> Information { get; }

    /// <summary>
    ///  Gets the <c>.using</c> directives a successful assembly took, so documentation follows the same ones.
    /// </summary>
    public IReadOnlyList<AssemblyUsing> Usings { get; }

    private static IReadOnlyDictionary<string, ReadOnlyMemory<byte>> EmptyFiles { get; } =
        new ReadOnlyDictionary<string, ReadOnlyMemory<byte>>(new Dictionary<string, ReadOnlyMemory<byte>>());

    /// <summary>
    ///  Gets owned linked file images by configured filename; empty for native assembly or failed output.
    /// </summary>
    public IReadOnlyDictionary<string, ReadOnlyMemory<byte>> Files { get; }

    private static IReadOnlyDictionary<string, string> EmptyAliases { get; } =
        new ReadOnlyDictionary<string, string>(new Dictionary<string, string>());

    /// <summary>
    ///  Gets original Merlin names mapped to their collision-checked compiler identifiers.
    /// </summary>
    public IReadOnlyDictionary<string, string> SymbolAliases { get; }

    // The encoding's form name, as the source map reports it.
    private static string FormName(AssemblyImage image, in LayoutStatement statement)
    {
        if (statement.Encoding is not { } encoding) { return ""; }
        InstructionSet set = image.InstructionSets[statement.CpuIndex];
        return set.Forms[set.Encodings[encoding].Form].Name;
    }
}
