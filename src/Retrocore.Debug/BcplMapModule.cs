// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;
using Retrocore.Hosting;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

/// <summary>
///  The names in the load map (<c>.BS</c>) that the Alto's BCPL loader writes with <c>/L/V</c>: a program's procedures,
///  labels and static variables (section 9.3 of the <i>BCPL Reference Manual</i>). It has no source lines.
/// </summary>
/// <remarks>
///  <para>
///   Each name has a static, a word of memory, and the static's first value, which for a procedure or a label is its
///   code's place. The map's addresses are words and the debugger's are bytes. A name stands for its code, or for a
///   variable's static. What the operating system defines, which the loader reads from <c>Sys.Bk</c>, has only a
///   static here: the system puts the value there as the program starts.
///  </para>
///  <para>
///   Nothing says where a procedure ends, so the code after an inner procedure, in the one around it, has the inner
///   one's name.
///  </para>
/// </remarks>
internal sealed partial class BcplMapModule : IDebugModule
{
    // The code's names by address, each with its static and where its file's code ends, and the names of the statics
    // that aren't of the program's code.
    private readonly SortedList<uint, (string Name, uint Static, uint End, bool Procedure)> _code = [];
    private readonly Dictionary<uint, string> _statics = [];
    private readonly Dictionary<string, long> _values = [];
    private readonly Dictionary<string, long> _anyCase = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Reads a load map.
    /// </summary>
    /// <param name="map">The map's text, with any line ends.</param>
    /// <exception cref="InvalidDataException">The text has no procedure's place.</exception>
    internal BcplMapModule(string map)
    {
        List<(string Name, uint Static, uint Value, bool Procedure)> waiting = [];
        bool isSystem = false;
        foreach (string line in map.Split('\r', '\n', '\f'))
        {
            if (Entry().Match(line) is { Success: true } entry)
            {
                string name = entry.Groups["name"].Value;
                uint cell = Address(entry.Groups["static"].Value);
                bool isCode = entry.Groups["kind"].Value != "V" && !isSystem;
                uint value = isCode ? Address(entry.Groups["value"].Value) : cell;
                if (isCode)
                {
                    waiting.Add((name, cell, value, entry.Groups["kind"].Value == "P"));
                }
                else
                {
                    _statics.TryAdd(cell, name);
                }

                _values.TryAdd(name, value);
                _anyCase.TryAdd(name, value);
            }
            else if (End().Match(line) is { Success: true } end)
            {
                // The last word of a file's code follows its names.
                foreach ((string name, uint cell, uint value, bool procedure) in waiting)
                {
                    _code.TryAdd(value, (name, cell, Address(end.Groups["last"].Value) + 2, procedure));
                }

                waiting.Clear();
            }
            else if (FileName().Match(line) is { Success: true } file)
            {
                isSystem = file.Groups["name"].Value.Equals("SYS.BK", StringComparison.OrdinalIgnoreCase);
            }
        }

        if (_code.Count == 0)
        {
            throw new InvalidDataException("The file isn't a BCPL load map with its procedures, which BLDR/L/V writes.");
        }
    }

    /// <inheritdoc/>
    public Enum? Area => null;

    /// <inheritdoc/>
    public bool Covers(uint address) => Label(address) is not null;

    /// <inheritdoc/>
    public DebugPosition? Position(IDebugMemory memory, uint address) => null;

    /// <inheritdoc/>
    public IEnumerable<uint> Entries(string path, int line) => [];

    /// <inheritdoc/>
    public bool TryResolve(string name, out long value) =>
        _values.TryGetValue(name, out value) || _anyCase.TryGetValue(name, out value);

    /// <inheritdoc/>
    public bool Spells(string name) => _values.ContainsKey(name);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A goto's label names only its own address: the code after it is still the procedure's.
    ///  </para>
    /// </remarks>
    public string? Label(uint address) =>
        CodeAt(address) is { } code ? code.Name : _statics.GetValueOrDefault(address & ~1u);

    /// <inheritdoc/>
    public IEnumerable<(string Name, long Value)> Labels => _values.Select(pair => (pair.Key, pair.Value));

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The operating system and other programs use the same memory. A procedure is in memory when its static has its
    ///   place, and the variables are when the program's first procedure is.
    ///  </para>
    /// </remarks>
    public bool LabelApplies(IDebugMemory memory, uint address)
    {
        (uint value, uint cell) = CodeAt(address) is { } code
            ? (code.Value, code.Static)
            : (_code.GetKeyAtIndex(0), _code.GetValueAtIndex(0).Static);

        return ((memory.Peek(cell) << 8) | memory.Peek(cell + 1)) == value / 2;
    }

    /// <inheritdoc/>
    public bool InMemory(IDebugMemory memory) => LabelApplies(memory, _code.GetKeyAtIndex(0));

    /// <inheritdoc/>
    public DocumentationSet Documentation => field ??= DocumentationSet.Create([], new Dictionary<string, long>());

    // The name of the code at an address: a label's own, or the closest procedure's before it in the same file.
    private (string Name, uint Value, uint Static)? CodeAt(uint address)
    {
        uint word = address & ~1u;
        for (int index = _code.Count - 1; index >= 0; index--)
        {
            uint value = _code.GetKeyAtIndex(index);
            (string name, uint cell, uint end, bool procedure) = _code.GetValueAtIndex(index);
            if (value > word || (!procedure && value != word)) { continue; }
            return word < end ? (name, value, cell) : null;
        }

        return null;
    }

    // A word's address, in octal, as a byte's.
    private static uint Address(string octal) => Convert.ToUInt32(octal, 8) * 2;

    // A name, its static, the static's first value and its kind: a procedure, a label or a variable.
    [GeneratedRegex(@"^\t(?<name>\S+)\s+(?<static>[0-7]{1,6})\s+(?<value>[0-7]{1,6})\s+(?<kind>[PLV])(\s|$)")]
    private static partial Regex Entry();

    // The last word of a file's code and the code's length, in octal and decimal.
    [GeneratedRegex(@"^\t\t+\s*(?<last>[0-7]{1,6})\s+[0-7]+ \(\d+\)")]
    private static partial Regex End();

    // A file's name, alone or with where its code begins.
    [GeneratedRegex(@"^ *(?<name>[^\s.]+\.(BR|BK))(\s+[0-7]+)?\s*$", RegexOptions.IgnoreCase)]
    private static partial Regex FileName();
}
