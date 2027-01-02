// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Text.RegularExpressions;

namespace Retrocore.Pascal;

/// <summary>
///  An Apple Pascal compiler listing: where each source line's code is, the segments' and procedures' names, and the
///  variables they declare.
/// </summary>
/// <remarks>
///  <para>
///   Each line of a listing is a line the Compiler read, with its number, segment number and procedure number, then
///   <c>D</c> for a declaration or the statement's nesting depth, then an offset, as in
///   <c>    9   1    1:2    13 SHOW(I)</c>. A statement's offset is where its code starts, in bytes from the
///   procedure's entry; a declaration's is the word its variables start at. Other lines, such as page headings and
///   errors, are left out.
///  </para>
///  <para>
///   A segment is named by the first <c>PROGRAM</c>, <c>UNIT</c> or <c>SEGMENT</c> heading in it, and a procedure by
///   its heading, as the compiler names them: the first eight characters, in capitals, are what a code file keeps.
///  </para>
///  <para>
///   The p-System's version IV.0 writes the same columns, but means other things by some (<see cref="IsPSystem"/>).
///  </para>
/// </remarks>
public sealed partial class PascalListing
{
    private readonly Dictionary<int, string> _segments = [];
    private readonly Dictionary<(int Segment, int Procedure), string> _procedures = [];
    private readonly Dictionary<(int Segment, int Procedure), List<PascalListingLine>> _statements = [];
    private readonly Dictionary<(int Segment, int Procedure), List<PascalVariable>> _variables = [];
    private readonly Dictionary<int, PascalListingLine> _lines = [];

    private PascalListing(List<PascalListingLine> lines, bool pSystem)
    {
        Lines = lines;
        IsPSystem = pSystem;
        if (pSystem)
        {
            ReadPSystem(lines);
            return;
        }

        foreach (PascalListingLine line in lines)
        {
            _lines.TryAdd(line.Line, line);
            (int, int) procedure = (line.Segment, line.Procedure);
            if (!line.IsDeclaration)
            {
                AddStatement(line);
                continue;
            }

            if (Heading().Match(Code(line.Text)) is { Success: true } heading)
            {
                string name = heading.Groups["name"].Value;
                _procedures.TryAdd(procedure, name);
                if (heading.Groups["segment"].Success || heading.Groups["kind"].Value.ToUpperInvariant() is "PROGRAM" or "UNIT")
                {
                    _segments.TryAdd(line.Segment, name);
                }
            }
        }

        SortStatements();
        Declarations(lines);
    }

    /// <summary>
    ///  Gets the listing's lines, in order.
    /// </summary>
    public IReadOnlyList<PascalListingLine> Lines { get; }

    /// <summary>
    ///  Gets whether the Compiler of the p-System's version IV.0 wrote it, rather than one of Apple Pascal's.
    /// </summary>
    public bool IsPSystem { get; }

    /// <summary>
    ///  Reads a listing.
    /// </summary>
    /// <param name="text">The listing, as plain text.</param>
    /// <returns>The listing.</returns>
    public static PascalListing Parse(string text)
    {
        ArgumentNullException.ThrowIfNull(text);
        List<PascalListingLine> lines = [];
        bool pSystem = IsPSystemListing(text);
        foreach (string line in text.Split('\n'))
        {
            if (pSystem)
            {
                if (PSystemLine(line.TrimEnd('\r')) is { } read) { lines.Add(read); }
                continue;
            }

            if (Entry().Match(line.TrimEnd('\r')) is not { Success: true } match) { continue; }

            string depth = match.Groups["depth"].Value;
            lines.Add(new PascalListingLine(
                Number(match.Groups["line"].Value),
                Number(match.Groups["segment"].Value),
                Number(match.Groups["procedure"].Value),
                depth is "D" or "d" ? null : Number(depth),
                Number(match.Groups["offset"].Value),
                match.Groups["text"].Value));
        }

        return new PascalListing(lines, pSystem);
    }

    /// <summary>
    ///  Reads a text file as a listing when most of its lines are a listing's.
    /// </summary>
    /// <param name="text">The file, as plain text.</param>
    /// <returns>The listing, or null for another text.</returns>
    internal static PascalListing? Find(string text)
    {
        PascalListing listing = Parse(text);
        int lines = text.Split('\n').Count(line => line.Trim().Length != 0);
        return listing.Lines.Count != 0 && listing.Lines.Count * 2 >= lines ? listing : null;
    }

    /// <summary>
    ///  Gets the name of a segment the listing compiles, such as a program's.
    /// </summary>
    /// <param name="segment">The segment's number.</param>
    /// <returns>The name, or null.</returns>
    public string? SegmentName(int segment) => _segments.GetValueOrDefault(segment);

    /// <summary>
    ///  Gets the segment numbers the listing names.
    /// </summary>
    public IEnumerable<int> Segments => _segments.Keys;

    /// <summary>
    ///  Says whether the listing compiles a segment a code file names, comparing the first eight characters as the
    ///  compiler keeps them.
    /// </summary>
    /// <param name="segment">The segment's number.</param>
    /// <param name="name">Its name in the code file, such as <c>PASCALSY</c>.</param>
    /// <returns>True when the listing's segment of that number has that name.</returns>
    public bool Compiles(int segment, string name) =>
        _segments.TryGetValue(segment, out string? own) && string.Equals(CodeName(own), CodeName(name), StringComparison.Ordinal);

    /// <summary>
    ///  Gets the number of a segment the listing compiles, by the first eight characters of its name.
    /// </summary>
    /// <param name="name">Its name in the code file, such as <c>PASCALIO</c>.</param>
    /// <returns>The number, or null.</returns>
    public int? NumberOf(string name)
    {
        string code = CodeName(name);
        foreach ((int segment, string own) in _segments)
        {
            if (string.Equals(CodeName(own), code, StringComparison.Ordinal)) { return segment; }
        }

        return null;
    }

    /// <summary>
    ///  Gets a procedure's name.
    /// </summary>
    /// <param name="segment">The segment's number.</param>
    /// <param name="procedure">The procedure's number.</param>
    /// <returns>The name, or null.</returns>
    public string? ProcedureName(int segment, int procedure) => _procedures.GetValueOrDefault((segment, procedure));

    /// <summary>
    ///  Gets the statement a line's code starts at, if it has code.
    /// </summary>
    /// <param name="line">The line's number in the listing (<see cref="LinesOf"/>).</param>
    /// <returns>The listing's line, or null for a line that declares or that the listing does not have.</returns>
    public PascalListingLine? Statement(int line) =>
        _lines.TryGetValue(line, out PascalListingLine? found)
            && _statements.TryGetValue((found.Segment, found.Procedure), out List<PascalListingLine>? statements)
            && statements.Contains(found)
                ? found
                : null;

    /// <summary>
    ///  Gets the line a p-code of a procedure is in: the last statement whose code starts at or before it.
    /// </summary>
    /// <param name="segment">The segment's number.</param>
    /// <param name="procedure">The procedure's number.</param>
    /// <param name="offset">The p-code's offset from the procedure's entry.</param>
    /// <returns>The line, or null when the listing has none of the procedure's statements.</returns>
    public PascalListingLine? LineAt(int segment, int procedure, int offset)
    {
        if (!_statements.TryGetValue((segment, procedure), out List<PascalListingLine>? statements)) { return null; }

        PascalListingLine? found = null;
        foreach (PascalListingLine line in statements)
        {
            if (line.Offset > offset) { break; }

            // Of the lines that start at one offset, a BEGIN and the statement after it, the statement.
            if (found is null || line.Offset > found.Offset || line.Depth >= found.Depth) { found = line; }
        }

        return found;
    }

    /// <summary>
    ///  Gets the variables and parameters a procedure declares whose words the listing shows.
    /// </summary>
    /// <param name="segment">The segment's number.</param>
    /// <param name="procedure">The procedure's number.</param>
    /// <returns>The variables, by word.</returns>
    public IReadOnlyList<PascalVariable> Variables(int segment, int procedure) =>
        _variables.TryGetValue((segment, procedure), out List<PascalVariable>? variables) ? variables : [];

    /// <summary>
    ///  Gets the name a code file keeps for a segment or procedure: its first eight characters, in capitals. The
    ///  Compiler passes over underscores.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>The code file's name.</returns>
    public static string CodeName(string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        string upper = name.ToUpperInvariant().Replace("_", "", StringComparison.Ordinal);
        return upper.Length > 8 ? upper[..8] : upper;
    }

    // The variables of each procedure, from its declarations: a heading's parameters, then its VAR sections, from the
    // word each line starts at. Words go as the Compiler allocates them (see Locals and Parameters).
    private void Declarations(List<PascalListingLine> lines)
    {
        Dictionary<(int, int), string> sections = [];
        foreach (PascalListingLine line in lines.Where(line => line.IsDeclaration))
        {
            (int, int) procedure = (line.Segment, line.Procedure);
            string code = Code(line.Text).Trim();
            string section = sections.GetValueOrDefault(procedure, "");
            string groups = "";
            int word = line.Offset;
            bool parameters = false;
            if (Heading().Match(code) is { Success: true } heading)
            {
                section = "";
                string kind = heading.Groups["kind"].Value.ToUpperInvariant();
                string rest = code[heading.Length..];
                int open = rest.IndexOf('(', StringComparison.Ordinal);
                int close = rest.LastIndexOf(')');
                if (kind != "PROGRAM" && open >= 0 && close > open)
                {
                    groups = rest[(open + 1)..close];
                    parameters = true;
                }

                // A function's result is in the words before its parameters.
                if (kind == "FUNCTION" && line.Offset > 1)
                {
                    string result = close >= 0 ? rest[(close + 1)..] : rest;
                    int colon = result.IndexOf(':', StringComparison.Ordinal);
                    string type = colon < 0 ? "" : result[(colon + 1)..].Trim().TrimEnd(';').Trim();
                    Add(procedure, new PascalVariable(heading.Groups["name"].Value, 1, line.Offset - 1, type));
                }
            }
            else if (Section().Match(code) is { Success: true } keyword)
            {
                section = keyword.Groups["keyword"].Value.ToUpperInvariant();
                groups = section == "VAR" ? code[keyword.Length..] : "";
            }
            else if (section == "VAR")
            {
                groups = code;
            }

            sections[procedure] = section;
            List<(List<string> Names, int Size, string Type, bool Reference)> declared =
            [
                .. Groups(groups, parameters).Select(group =>
                    (group.Names, group.Reference ? 1 : Size(group.Type, parameters), group.Type, group.Reference))
            ];

            if (parameters)
            {
                Parameters(procedure, declared, word);
            }
            else
            {
                Locals(procedure, declared, word);
            }
        }
    }

    // The names a declaration has, by type.
    private static List<(List<string> Names, string Type, bool Reference)> Groups(string text, bool parameters)
    {
        List<(List<string> Names, string Type, bool Reference)> groups = [];
        foreach (string group in text.Split(';'))
        {
            int colon = group.IndexOf(':', StringComparison.Ordinal);
            if (colon < 0) { continue; }

            string names = group[..colon].Trim();
            bool reference = parameters && names.StartsWith("VAR ", StringComparison.OrdinalIgnoreCase);
            if (reference) { names = names[4..]; }
            string type = group[(colon + 1)..].Trim();
            List<string> identifiers =
                [.. names.Split(',').Select(name => name.Trim()).Where(name => Identifier().IsMatch(name))];

            if (identifiers.Count > 0) { groups.Add((identifiers, type, reference)); }
        }

        return groups;
    }

    // A VAR section's names: each group's words follow the last group's, and a group gives its last name the lowest
    // word, as the Compiler allocates a list from its end. A size that is not known ends what can be placed.
    // Gets the word after them, or null.
    private int? Locals((int, int) procedure, List<(List<string> Names, int Size, string Type, bool Reference)> declared, int word)
    {
        foreach ((List<string> names, int size, string type, bool reference) in declared)
        {
            if (size <= 0)
            {
                Add(procedure, new PascalVariable(names[^1], word, 0, type, reference));
                return null;
            }

            for (int index = 0; index < names.Count; index++)
            {
                Add(procedure, new PascalVariable(names[index], word + ((names.Count - 1 - index) * size), size, type, reference));
            }

            word += names.Count * size;
        }

        return word;
    }

    // A heading's parameters: in the order their arguments are pushed, so the last has the lowest word and the first
    // the highest. A size that is not known ends what can be placed, from the last.
    private void Parameters((int, int) procedure, List<(List<string> Names, int Size, string Type, bool Reference)> declared, int word)
    {
        List<(string Name, int Size, string Type, bool Reference)> all = [];
        foreach ((List<string> names, int size, string type, bool reference) in declared)
        {
            all.AddRange(names.Select(name => (name, size, type, reference)));
        }

        int[] words = new int[all.Count];
        int first = all.Count;
        for (int index = all.Count - 1; index >= 0; index--)
        {
            words[index] = word;
            first = index;
            if (all[index].Size <= 0) { break; }
            word += all[index].Size;
        }

        for (int index = first; index < all.Count; index++)
        {
            (string name, int size, string type, bool reference) = all[index];
            Add(procedure, new PascalVariable(name, words[index], Math.Max(size, 0), type, reference));
        }
    }

    private void AddStatement(PascalListingLine line)
    {
        (int, int) procedure = (line.Segment, line.Procedure);
        if (!_statements.TryGetValue(procedure, out List<PascalListingLine>? statements))
        {
            _statements[procedure] = statements = [];
        }

        statements.Add(line);
    }

    private void SortStatements()
    {
        foreach (List<PascalListingLine> statements in _statements.Values)
        {
            statements.Sort((first, second) => first.Offset != second.Offset ? first.Offset.CompareTo(second.Offset) : first.Line.CompareTo(second.Line));
        }
    }

    private void Add((int, int) procedure, PascalVariable variable)
    {
        if (!_variables.TryGetValue(procedure, out List<PascalVariable>? variables))
        {
            _variables[procedure] = variables = [];
        }

        if (!variables.Exists(known => known.Word == variable.Word && known.IsArgument == variable.IsArgument))
        {
            variables.Add(variable);
        }
    }

    /// <summary>
    ///  Gets how many words a variable of a type takes, where the type says: 1 for an integer, subrange, character,
    ///  boolean, pointer or enumeration, 2 for a real and a string's length over two, plus one.
    /// </summary>
    /// <param name="type">The type, as declared.</param>
    /// <returns>The words, or 0 for a named, array, record or set type, whose size the listing does not show.</returns>
    public static int WordsOf(string type)
    {
        ArgumentNullException.ThrowIfNull(type);
        return Size(type, parameter: false);
    }

    // The words a type takes, or 0 when the listing cannot tell: a named type, an array, a record or a set. A
    // structured value parameter's size is not known either.
    private static int Size(string type, bool parameter)
    {
        string upper = type.ToUpperInvariant().Replace(" ", "", StringComparison.Ordinal);
        if (upper is "CHAR" or "BOOLEAN" || IsOrdinal(type) || upper.StartsWith('^') || (upper.StartsWith('(') && upper.EndsWith(')')))
        {
            return 1;
        }

        if (parameter) { return 0; }
        if (upper == "REAL") { return 2; }
        if (upper == "STRING") { return 41; }
        return StringOf().Match(upper) is { Success: true } sized ? (Number(sized.Groups["length"].Value) + 2) / 2 : 0;
    }

    /// <summary>
    ///  Says whether a type is an integer or a subrange of one, such as <c>INTEGER</c> or <c>1..10</c>, rather than a
    ///  structured type with a range in it, such as <c>ARRAY[1..3] OF INTEGER</c>.
    /// </summary>
    /// <param name="type">The type, as declared.</param>
    /// <returns>Whether it is a one-word integer.</returns>
    public static bool IsOrdinal(string type)
    {
        ArgumentNullException.ThrowIfNull(type);
        string upper = type.ToUpperInvariant().Replace(" ", "", StringComparison.Ordinal);
        return upper == "INTEGER" || Subrange().IsMatch(upper);
    }

    // A line's code, without its comments.
    private static string Code(string text) => Comment().Replace(text, " ");

    private static int Number(string text) => int.Parse(text, NumberStyles.None, CultureInfo.InvariantCulture);

    [GeneratedRegex(@"^\s*(?<line>\d+)\s+(?<segment>\d+)\s+(?<procedure>\d+):(?<depth>[Dd]|\d+)\s+(?<offset>\d+) ?(?<text>.*)$")]
    private static partial Regex Entry();

    [GeneratedRegex(@"^\s*(?<segment>SEGMENT\s+)?(?<kind>PROGRAM|PROCEDURE|PROCESS|FUNCTION|UNIT)\s+(?<name>[A-Za-z][A-Za-z0-9_]*)", RegexOptions.IgnoreCase)]
    private static partial Regex Heading();

    [GeneratedRegex(@"^(?<keyword>VAR|TYPE|CONST|LABEL|BEGIN|USES|INTERFACE|IMPLEMENTATION)\b", RegexOptions.IgnoreCase)]
    private static partial Regex Section();

    [GeneratedRegex(@"^\s*[A-Za-z][A-Za-z0-9_]*\s*$")]
    private static partial Regex Identifier();

    [GeneratedRegex(@"^-?[A-Z0-9_']+\.\.-?[A-Z0-9_']+$")]
    private static partial Regex Subrange();

    [GeneratedRegex(@"^STRING\[(?<length>\d+)\]$")]
    private static partial Regex StringOf();

    [GeneratedRegex(@"\(\*.*?\*\)|\{.*?\}")]
    private static partial Regex Comment();
}
