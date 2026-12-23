// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;

namespace Retrocore.Hosting;

/// <summary>
///  The symbols of a GEMDOS program where GEMDOS loaded it, which name its addresses while its basepage is there. The
///  file has no source lines, so the module has no positions.
/// </summary>
internal sealed class StProgramModule : IDebugModule
{
    private readonly uint _basepage;
    private readonly uint _text;
    private readonly uint _end;
    private readonly uint _textLength;
    private readonly Dictionary<string, long> _anyCase = [with(StringComparer.OrdinalIgnoreCase)];
    private readonly Dictionary<string, long> _values = [];
    private readonly List<(string Name, long Value)> _labels = [];

    /// <summary>
    ///  Creates the module.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <param name="basepage">The address of its basepage, which its text follows.</param>
    internal StProgramModule(StProgram program, uint basepage)
    {
        _basepage = basepage;
        _text = basepage + StBasepage.Length;
        _textLength = program.TextLength;
        _end = _text + program.TextLength + program.DataLength + program.BssLength;
        foreach (StProgramSymbol symbol in program.Symbols)
        {
            long value = symbol.IsConstant ? symbol.Offset : (long)_text + symbol.Offset;
            _values.TryAdd(symbol.Name, value);
            _anyCase.TryAdd(symbol.Name, value);
            if (!symbol.IsConstant) { _labels.Add((symbol.Name, value)); }
        }

        _labels.Sort((left, right) => left.Value.CompareTo(right.Value));
    }

    /// <inheritdoc/>
    public Enum? Area => null;

    /// <inheritdoc/>
    public DebugPosition? Position(IDebugMemory memory, uint address) => null;

    /// <inheritdoc/>
    public bool Covers(uint address) => address >= _text && address < _end;

    /// <inheritdoc/>
    public bool DocumentsAt(IDebugMemory memory, uint address) => false;

    /// <inheritdoc/>
    public IEnumerable<uint> Entries(string path, int line) => [];

    /// <inheritdoc/>
    public bool TryResolve(string name, out long value) =>
        _values.TryGetValue(name, out value) || _anyCase.TryGetValue(name, out value);

    /// <inheritdoc/>
    public bool Spells(string name) => _values.ContainsKey(name);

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
    public bool InMemory(IDebugMemory memory) =>
        StBasepage.IsOf(memory.Peek, _basepage, _text) && StBasepage.TextLength(memory.Peek, _basepage) == _textLength;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A label at the end of the program, such as the one a linker puts after the BSS, applies too.
    ///  </para>
    /// </remarks>
    public bool LabelApplies(IDebugMemory memory, uint address) =>
        address >= _text && address <= _end && InMemory(memory);

    /// <inheritdoc/>
    public DocumentationSet Documentation => field ??= DocumentationSet.Create([], _values);
}
