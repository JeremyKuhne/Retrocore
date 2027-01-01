// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using Retrocore.Assembler;
using Retrocore.Documentation;
using Retrocore.Isa;

namespace Retrocore.Hosting;

/// <summary>
///  The names and documentation of a ROM that has no source here, from its symbol file.
/// </summary>
/// <remarks>
///  <para>
///   A symbol file is a source of equates alone. Its first line gives the addresses of the ROM and the SHA-256 of its
///   bytes, one line for each ROM with the same names, and the names are only for a ROM with such a digest, since with no source there are no bytes to compare
///   statement by statement.
///  </para>
/// </remarks>
internal sealed partial class SymbolModule : IDebugModule
{
    private readonly SourceMapModule _names;
    private readonly (string Name, long Value)[] _labels;
    private readonly (string Name, long Value, IsaDescription Cpu, string? Path)[] _constants;
    private readonly uint _first;
    private readonly uint _last;

    private readonly Func<IDebugMemory, uint, bool>? _condition;

    // The generated source that stands for the ROM's, or null when it could not be written.
    private readonly SourceMapModule? _listing;

    private SymbolModule(
        AssemblyResult result,
        AssemblyResult? listing,
        HashSet<string> equates,
        HashSet<string> locations,
        HashSet<string> copied,
        Enum area,
        uint first,
        uint last,
        Func<IDebugMemory, uint, bool>? condition,
        IsaDescription cpu)
    {
        _listing = listing is null ? null : new(listing, area, condition: condition);
        _condition = condition;
        Area = area;
        Result = result;
        _first = first;
        _last = last;
        _names = new(result, area, equates: cpu);

        // A place in code that is copied to RAM names no address here: other programs use the same RAM. The listing has it.
        var constants = _names.AddressConstants.Where(name => !copied.Contains(name.Name)).ToArray();
        _labels =
        [
            .. constants
                .Where(name => name.Value >= first && name.Value <= last && !equates.Contains(name.Name))
                .Select(name => (name.Name, name.Value))
                .OrderBy(name => name.Value)
        ];

        // Only a location names what an instruction addresses; a value, such as a key, is in capitals.
        // The shared equates have more, such as the IIe's switches and firmware, which a II lacks, so it must also be one that
        // the ROM's instructions address, where the listing tells.
        HashSet<uint>? addressed = listing is null ? null : SourceMapModule.AddressedBy(listing);
        _constants =
        [
            .. constants.Where(name => (name.Value < first || name.Value > last || equates.Contains(name.Name))
                && (Location().IsMatch(name.Name) || locations.Contains(name.Name))
                && addressed?.Contains((uint)name.Value) != false)
        ];
    }

    /// <summary>
    ///  Gets the symbol file's assembly, for the names a target looks up.
    /// </summary>
    internal AssemblyResult Result { get; }

    /// <summary>
    ///  Reads a symbol file, if it is for the ROM that is installed.
    /// </summary>
    /// <param name="path">The symbol file.</param>
    /// <param name="area">The memory area the ROM is in.</param>
    /// <param name="rom">The installed ROM.</param>
    /// <param name="origin">The address of the ROM's first byte.</param>
    /// <param name="processor">The CPU whose instructions the ROM has.</param>
    /// <param name="other">
    ///  Another ROM at the same addresses, such as a firmware card's, or empty. While memory reads it, the names don't
    ///  apply.
    /// </param>
    /// <param name="otherOrigin">The address of the other ROM's first byte.</param>
    /// <returns>The module, or null when there is no file or it is for another ROM.</returns>
    /// <exception cref="InvalidDataException">The symbol file does not assemble.</exception>
    internal static SymbolModule? Read(
        string path,
        Enum area,
        ReadOnlySpan<byte> rom,
        int origin,
        string processor,
        ReadOnlySpan<byte> other = default,
        int otherOrigin = 0)
    {
        if (!SdkFiles.Exists(path)) { return null; }
        AssemblySource source = new(SdkFiles.ReadAllText(path), path);
        if (Installed(source.Text, rom, origin) is not { } range) { return null; }
        (int first, int last) = range;
        AssemblyResult result = Assemble(source);
        ReadOnlySpan<byte> bytes = rom.Slice(first - origin, last - first + 1);
        AssemblyResult? listing = RomListing.Get(path, source.Text, result, bytes, first, processor);
        HashSet<string> equates = RomListing.Equates(source.Text);
        HashSet<string> locations = RomListing.Locations(source.Text);
        HashSet<string> copied = [.. RomListing.CopiedLabels(source.Text).Keys];
        IsaDescription cpu = CpuCatalog.InstructionSets[processor].Description;
        if (other.IsEmpty)
        {
            return new(result, listing, equates, locations, copied, area, (uint)first, (uint)last, condition: null, cpu);
        }

        // Some code is in both at the same addresses, so the bytes of a statement don't tell which is read. The first place
        // where the two differ does.
        int mark = bytes.CommonPrefixLength(other.Slice(first - otherOrigin, bytes.Length));
        if (mark == bytes.Length)
        {
            return new(result, listing, equates, locations, copied, area, (uint)first, (uint)last, condition: null, cpu);
        }

        byte expected = bytes[mark];
        return new(result, listing, equates, locations, copied, area, (uint)first, (uint)last, (memory, _) => memory.Peek((uint)(first + mark)) == expected, cpu);
    }

    /// <summary>
    ///  Assembles a symbol file.
    /// </summary>
    /// <param name="source">The symbol file.</param>
    /// <returns>The assembly, which has names and no bytes.</returns>
    /// <exception cref="InvalidDataException">It has errors.</exception>
    internal static AssemblyResult Assemble(AssemblySource source)
    {
        AssemblyOptions options = new(ProcessorVariant.Mos6502, 0, 0x10000)
        {
            SourceResolver = new SdkSourceResolver()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(source, options);
        if (!result.Success)
        {
            throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
        }

        return result;
    }

    /// <summary>
    ///  Gets the addresses of the ROM that a symbol file is for, if that ROM is the one installed.
    /// </summary>
    /// <param name="text">The symbol file's text.</param>
    /// <param name="rom">The installed ROM.</param>
    /// <param name="origin">The address of the ROM's first byte.</param>
    /// <returns>The first and last addresses, or null for another ROM.</returns>
    internal static (int First, int Last)? Installed(string text, ReadOnlySpan<byte> rom, int origin)
    {
        foreach (Match heading in Heading().Matches(text))
        {
            int first = int.Parse(heading.Groups[1].ValueSpan, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
            int last = int.Parse(heading.Groups[2].ValueSpan, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
            if (first < origin || last >= origin + rom.Length) { continue; }

            // What is in a gap is another part's, and counts as zeros.
            byte[] bytes = rom.Slice(first - origin, last - first + 1).ToArray();
            foreach (Match gap in Gap().Matches(text))
            {
                int from = int.Parse(gap.Groups[1].ValueSpan, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
                int to = int.Parse(gap.Groups[2].ValueSpan, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
                bytes.AsSpan(from - first, to - from + 1).Clear();
            }

            if (Convert.ToHexStringLower(SHA256.HashData(bytes)) == heading.Groups[3].Value) { return (first, last); }
        }

        return null;
    }

    /// <inheritdoc/>
    public Enum? Area { get; }

    /// <inheritdoc/>
    public DebugPosition? Position(IDebugMemory memory, uint address) => _listing?.Position(memory, address);

    /// <inheritdoc/>
    public bool Covers(uint address) => address >= _first && address <= _last;

    /// <inheritdoc/>
    public IEnumerable<uint> Entries(string path, int line) => _listing?.Entries(path, line) ?? [];

    /// <inheritdoc/>
    public IEnumerable<uint> DataStatements => _listing?.DataStatements ?? [];

    /// <inheritdoc/>
    public bool TryResolve(string name, out long value) => _names.TryResolve(name, out value);

    /// <inheritdoc/>
    public bool Spells(string name) => _names.Spells(name);

    /// <inheritdoc/>
    public bool IsInnerName(string name) => _names.IsInnerName(name);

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

    /// <inheritdoc/>
    public IEnumerable<(string Name, long Value)> Labels => _labels;

    /// <inheritdoc/>
    public IEnumerable<(string Name, long Value, IsaDescription Cpu, string? Path)> AddressConstants => _constants;

    /// <inheritdoc/>
    public bool InMemory(IDebugMemory memory) => _listing?.InMemory(memory) ?? _condition?.Invoke(memory, 0) ?? true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A firmware card's ROM and the board's have the same addresses, so a label is for the one that is read now.
    ///  </para>
    /// </remarks>
    public bool LabelApplies(IDebugMemory memory, uint address) =>
        Covers(address)
            && (_listing is null ? _condition?.Invoke(memory, address) ?? true : _listing.Position(memory, address) is not null);

    /// <inheritdoc/>
    public bool DocumentsAt(IDebugMemory memory, uint address) => _condition?.Invoke(memory, address) != false;

    /// <inheritdoc/>
    public DocumentationSet Documentation => _names.Documentation;

    [GeneratedRegex(@"^; rom: \$([0-9A-F]{4,8})-\$([0-9A-F]{4,8}) sha256=([0-9a-f]{64})", RegexOptions.Multiline)]
    private static partial Regex Heading();

    [GeneratedRegex(@"^; gap: \$([0-9A-F]{4,8})-\$([0-9A-F]{4,8})", RegexOptions.Multiline)]
    private static partial Regex Gap();

    [GeneratedRegex("((^|::)[A-Z][A-Za-z0-9]*[a-z][A-Za-z0-9]*|^LOC1|^CV)$")]
    private static partial Regex Location();
}
