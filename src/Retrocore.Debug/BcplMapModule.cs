// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;
using Retrocore.Hosting;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

/// <summary>
///  The names in the load map (<c>.BS</c>) that the Alto's BCPL loader writes with <c>/L/V</c>: a program's procedures,
///  labels and static variables (section 9.3 of the <i>BCPL Reference Manual</i>). The map has no source lines: a build
///  gives them (<see cref="BcplListing"/>, <see cref="AltoAssemblyListing"/>).
/// </summary>
/// <remarks>
///  <para>
///   Each name has a static, a word of memory, and the static's first value, which for a procedure or a label is its
///   code's place. The map's addresses are words and the debugger's are bytes. A name stands for its code, or for a
///   variable's static. What the operating system defines, which the loader reads from <c>Sys.Bk</c>, has only a
///   static here: the system puts the value there as the program starts. A name that isn't external can be in the map
///   more than once: the first has it, and a later one its file's name before it, as <c>other::Count</c>, and a number
///   after it if that is taken too.
///  </para>
///  <para>
///   Nothing says where a procedure ends, so the code after an inner procedure, in the one around it, has the inner
///   one's name. Overlays, whose code shares a place, aren't told apart.
///  </para>
/// </remarks>
internal sealed partial class BcplMapModule : IDebugModule
{
    // The code's names by address, each with its static and where its file's code ends, and the names of the statics
    // that aren't of the program's code.
    private readonly SortedList<uint, (string Name, uint Static, uint End, bool Procedure)> _code = [];
    private readonly Dictionary<uint, string> _statics = [];

    // The source line of the code from each address on, with whether the line begins there, and where its code ends.
    private readonly SortedList<uint, (SourceLine? Line, bool Begins, uint End)> _lines = [];

    // The procedures of each file, whose words are counted from the first address, with the end of its code.
    private readonly List<(uint Begins, uint End, IReadOnlyList<BcplProcedure> Procedures)> _procedures = [];
    private readonly Dictionary<string, long> _values = [];
    private readonly Dictionary<string, long> _anyCase = [with(StringComparer.OrdinalIgnoreCase)];

    /// <summary>
    ///  Reads a load map.
    /// </summary>
    /// <param name="map">The map's text, with any line ends.</param>
    /// <param name="sources">The sources' lines and variables in the code, by compiled file (<c>.BR</c>).</param>
    /// <exception cref="InvalidDataException">The text has no file's code with a name in it.</exception>
    internal BcplMapModule(string map, IReadOnlyDictionary<string, BcplCode>? sources = null)
    {
        uint begins = 0;
        List<(string Name, uint Static, uint Value, bool Procedure)> waiting = [];
        HashSet<uint> cells = [];
        string file = "";
        foreach (string line in map.Split('\r', '\n', '\f'))
        {
            if (Entry().Match(line) is { Success: true } entry)
            {
                // A file that defines an external name again has a line for it too.
                uint cell = Address(entry.Groups["static"].Value);
                if (!cells.Add(cell)) { continue; }
                string name = Unused(entry.Groups["name"].Value, Path.GetFileNameWithoutExtension(file));
                bool isCode = entry.Groups["kind"].Value != "V" && !IsSystem(file);
                uint value = isCode ? Address(entry.Groups["value"].Value) : cell;
                if (isCode)
                {
                    waiting.Add((name, cell, value, entry.Groups["kind"].Value == "P"));
                }
                else
                {
                    _statics.Add(cell, name);
                }

                _values.Add(name, value);
                _anyCase.TryAdd(name, value);
            }
            else if (End().Match(line) is { Success: true } end)
            {
                // The last word of a file's code follows its names. An assembly source's are all labels, and stand for
                // the code after them.
                bool assembled = waiting.All(code => !code.Procedure);
                foreach ((string name, uint cell, uint value, bool procedure) in waiting)
                {
                    _code.TryAdd(value, (name, cell, Address(end.Groups["last"].Value) + 2, procedure || assembled));
                }

                waiting.Clear();
                if (sources?.GetValueOrDefault(file) is { } source)
                {
                    uint after = Address(end.Groups["last"].Value) + 2;
                    AddLines(source.Places, begins, after);
                    _procedures.Add((begins, after, source.Procedures));
                }
            }
            else if (FileName().Match(line) is { Success: true } heading)
            {
                file = heading.Groups["name"].Value;
                if (heading.Groups["code"] is { Success: true } code)
                {
                    begins = Address(code.Value);
                    if (Start == 0) { Start = begins + 2; }
                }
            }
        }

        if (_code.Count == 0)
        {
            throw new InvalidDataException("The file isn't a BCPL load map with its code's names, which BLDR/L/V writes.");
        }

        // The operating system's procedures are in .BK files, whose lines have no code here.
        static bool IsSystem(string file) => file.EndsWith(".BK", StringComparison.OrdinalIgnoreCase);
    }

    /// <summary>
    ///  Gets where the program starts, the second word of its first file's code, which is the first procedure of a file
    ///  from the compiler.
    /// </summary>
    internal uint Start { get; }

    /// <inheritdoc/>
    public Enum? Area => null;

    /// <inheritdoc/>
    public bool Covers(uint address) => Label(address) is not null;

    /// <inheritdoc/>
    public DebugPosition? Position(IDebugMemory memory, uint address)
    {
        uint word = address & ~1u;
        for (int index = _lines.Count - 1; index >= 0; index--)
        {
            uint start = _lines.GetKeyAtIndex(index);
            if (start > word) { continue; }
            (SourceLine? found, _, uint end) = _lines.GetValueAtIndex(index);
            return found is { } line && word < end && LabelApplies(memory, address)
                ? new([line], EntryDepth: 0, start, (int)(end - start))
                : null;
        }

        return null;
    }

    /// <inheritdoc/>
    public IEnumerable<uint> Entries(string path, int line) => _lines
        .Where(entry => entry.Value.Begins
            && entry.Value.Line is { } own
            && own.Line == line
            && own.Path.Equals(path, StringComparison.OrdinalIgnoreCase))
        .Select(entry => entry.Key);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   AC2 has the address of the procedure's stack frame (section 10.1 of the manual), which the variables are in.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<DebugLocal> Locals(IDebugMemory memory, uint address, Func<string, long?> register)
    {
        List<DebugLocal> locals = [];
        if (register("AC2") is not { } frame || !LabelApplies(memory, address)) { return locals; }
        foreach ((uint begins, uint end, IReadOnlyList<BcplProcedure> procedures) in _procedures)
        {
            if (address < begins || address >= end) { continue; }
            int word = (int)(address - begins) / 2;
            foreach ((string name, int offset) in procedures.SelectMany(procedure => procedure.Variables(word)))
            {
                uint place = (uint)(ushort)(frame + offset) * 2;
                locals.Add(new(name, place, (ushort)((memory.Peek(place) << 8) | memory.Peek(place + 1))));
            }
        }

        return locals;
    }

    /// <inheritdoc/>
    public bool TryResolve(string name, out long value) =>
        _values.TryGetValue(name, out value) || _anyCase.TryGetValue(name, out value);

    /// <inheritdoc/>
    public bool Spells(string name) => _values.ContainsKey(name);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A goto's label names only its own address: the code after it is still the procedure's. In a file with no
    ///   procedure, which an assembly source makes, a label names what is after it too.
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
    ///   place, and the variables are when the lowest procedure or label is. Another program that the loader gave the
    ///   same place for that one passes for this program.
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

    // Adds a file's lines, each up to the next.
    private void AddLines(IReadOnlyList<BcplPlace> lines, uint begins, uint end)
    {
        for (int index = 0; index < lines.Count; index++)
        {
            // What makes no code can be at the end, where the next file's begins.
            if (begins + ((uint)lines[index].Word * 2) >= end) { break; }
            uint next = index + 1 < lines.Count ? begins + ((uint)lines[index + 1].Word * 2) : end;
            _lines.TryAdd(begins + ((uint)lines[index].Word * 2), (lines[index].Line, lines[index].Begins, next));
        }
    }

    // A name that no other has: the name itself, else after its file's name, else with a number after it as well. An
    // expression's name has no punctuation but _ and @, and doesn't begin with a digit, which an Alto file's name may.
    private string Unused(string name, string file)
    {
        string unused = name;
        file = NotInNames().Replace(file, "_");
        for (int number = 1; _values.ContainsKey(unused); number++)
        {
            unused = $"{file}::{name}{(number == 1 ? "" : number)}";
        }

        return unused;
    }

    // The name of the code at an address: a label's own, or that of the closest procedure before it in the same file,
    // where the labels of a file with no procedure count as such.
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

    // What a file's name can have and an expression's can't, with the place before a first digit.
    [GeneratedRegex(@"[^a-zA-Z0-9_]|^(?=[0-9])")]
    private static partial Regex NotInNames();

    // A file's name, alone or with where its code begins.
    [GeneratedRegex(@"^ *(?<name>[^\s.]+\.(BR|BK))(\s+(?<code>[0-7]{1,6}))?\s*$", RegexOptions.IgnoreCase)]
    private static partial Regex FileName();
}
