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
///   bytes, and the names are only for a ROM with that digest, since with no source there are no bytes to compare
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

    // The generated source that stands for the ROM's, or null when it could not be written.
    private readonly SourceMapModule? _listing;

    private SymbolModule(AssemblyResult result, AssemblyResult? listing, Enum area, uint first, uint last)
    {
        _listing = listing is null ? null : new(listing, area);
        Area = area;
        Result = result;
        _first = first;
        _last = last;
        _names = new(result, area, equates: M6502Isa.Description);
        _labels =
        [
            .. _names.AddressConstants
                .Where(name => name.Value >= first && name.Value <= last)
                .Select(name => (name.Name, name.Value))
                .OrderBy(name => name.Value)
        ];

        // Only a location names what an instruction addresses; a value, such as a key, is in capitals.
        _constants = [.. _names.AddressConstants.Where(name => (name.Value < first || name.Value > last) && Location().IsMatch(name.Name))];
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
    /// <returns>The module, or null when there is no file or it is for another ROM.</returns>
    /// <exception cref="InvalidDataException">The symbol file does not assemble.</exception>
    internal static SymbolModule? Read(string path, Enum area, ReadOnlySpan<byte> rom, int origin, ProcessorVariant processor)
    {
        if (!SdkFiles.Exists(path)) { return null; }
        AssemblySource source = new(SdkFiles.ReadAllText(path), path);
        if (Heading().Match(source.Text) is not { Success: true } heading) { return null; }
        int first = int.Parse(heading.Groups[1].ValueSpan, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
        int last = int.Parse(heading.Groups[2].ValueSpan, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
        if (first < origin || last >= origin + rom.Length) { return null; }
        string digest = Convert.ToHexStringLower(SHA256.HashData(rom.Slice(first - origin, last - first + 1)));
        if (digest != heading.Groups[3].Value) { return null; }
        AssemblyOptions options = new(ProcessorVariant.Mos6502, 0, 0x10000)
        {
            SourceResolver = new SdkSourceResolver()
        };

        AssemblyResult result = SourceBuild.AssembleForMachine(source, options);
        if (!result.Success)
        {
            throw new InvalidDataException(string.Join(Environment.NewLine, result.Diagnostics.Select(diagnostic => diagnostic.Message)));
        }

        ReadOnlySpan<byte> bytes = rom.Slice(first - origin, last - first + 1);
        AssemblyResult? listing = RomListing.Get(path, source.Text, result, bytes, first, processor);
        return new(result, listing, area, (uint)first, (uint)last);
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
    public bool LabelApplies(IDebugMemory memory, uint address) => Covers(address);

    /// <inheritdoc/>
    public DocumentationSet Documentation => _names.Documentation;

    [GeneratedRegex(@"^; rom: \$([0-9A-F]{4})-\$([0-9A-F]{4}) sha256=([0-9a-f]{64})")]
    private static partial Regex Heading();

    [GeneratedRegex("((^|::)[A-Z][A-Za-z0-9]*[a-z][A-Za-z0-9]*|^LOC1|^CV)$")]
    private static partial Regex Location();
}
