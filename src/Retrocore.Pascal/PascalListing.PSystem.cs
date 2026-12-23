// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;

namespace Retrocore.Pascal;

// The listings of the p-System's version IV.0, from TI's UCSD Pascal Compiler manual (section 7.1.1) and from what TI's
// Compiler (release 99/4 IV.0 C1a) writes for its code files.
//
// A line has the numbers of where the Compiler was when it went on to the next one, so a heading has the outer
// procedure's, and the line that ends a procedure's code has the outer one's too, with the offset 0. A heading's own
// number is the first new one after it. A FORWARD heading's, or an INTERFACE's, isn't known until the procedure's code.
//
// A unit inside a program is compiled as a program of its own: its segment has the number 2 as the program's does, and
// its procedures start again from 1. Its segments get UnitSegments added for each unit before it, as the p-System knows
// segments only by name.
//
// A procedure's words are its locals, then its parameters, the last one first, then a function's result. A string
// passed by value is two words that say where it is, and the procedure starts by copying it into its last locals, the
// last parameter's first. The word a VAR line has is its first variable's, but less the words of the parameters in an
// INTERFACE's headings before it.
public sealed partial class PascalListing
{
    // A program's or unit's own segment.
    private const int OuterSegment = 2;

    // What the numbers of the segments of a unit inside a program are raised by, for each such unit.
    private const int UnitSegments = 256;

    /// <summary>
    ///  Gets the variables of the outer block of the program or unit a segment belongs to, in a listing of the
    ///  p-System's version IV.0.
    /// </summary>
    /// <param name="segment">The segment's number.</param>
    /// <returns>The variables, by word.</returns>
    public IReadOnlyList<PascalVariable> Globals(int segment) =>
        Variables(segment - (segment % UnitSegments) + OuterSegment, 1);

    // The Compiler of version IV.0 writes its name on each page, but {$P-} leaves pages out. Until PROGRAM or UNIT its
    // lines are in segment 0.
    private static bool IsPSystemListing(string text) => PSystemPage().IsMatch(text) || PSystemStart().IsMatch(text);

    private static PascalListingLine? PSystemLine(string line)
    {
        // The offset takes five columns, which a heading's later lines can leave blank, and two spaces follow it.
        if (PSystemEntry().Match(line) is not { Success: true } match) { return null; }

        string depth = match.Groups["depth"].Value;
        string offset = match.Groups["offset"].Value.Trim();
        return new(
            Number(match.Groups["line"].Value),
            Number(match.Groups["segment"].Value),
            Number(match.Groups["procedure"].Value),
            depth == "d" ? null : Number(depth),
            offset.Length == 0 ? 0 : Number(offset),
            match.Groups["text"].Value);
    }

    private void ReadPSystem(List<PascalListingLine> lines)
    {
        PSystemText text = new();
        HashSet<(int, int)> seen = [];
        Dictionary<(int, int), PSystemWords> words = [];
        Dictionary<(int Unit, string Name), string> forward = [];
        string? heading = null;
        int units = 0;
        int unit = 0;
        bool inOuterBlock = false;
        for (int index = 0; index < lines.Count; index++)
        {
            bool inRecord = text.InRecord;
            PSystemCode code = text.Read(lines[index].Text);
            Match match = Heading().Match(code.Text);
            string kind = match.Groups["kind"].Value.ToUpperInvariant();

            // A unit after a program's heading, or after another unit.
            if (kind == "UNIT" && seen.Contains((OuterSegment, 1))) { unit = ++units; }

            PascalListingLine line = lines[index] with { Segment = lines[index].Segment + (unit * UnitSegments) };
            lines[index] = line;
            _lines.TryAdd(line.Line, line);

            (int, int) procedure = (line.Segment, line.Procedure);
            bool started = seen.Add(procedure);
            if (started && heading is not null) { Start(procedure, unit, heading, forward); }
            if (started || code.StartsImplementation) { Forget(ref heading, unit, forward, keep: !started); }
            if (!words.TryGetValue(procedure, out PSystemWords? declared)) { words[procedure] = declared = new(); }

            if (match.Success)
            {
                // One before it that has no code of its own is FORWARD, or in an INTERFACE.
                Forget(ref heading, unit, forward, keep: true);
                if (line.IsDeclaration) { declared.At(line.Offset); }
                declared.InVariables = false;
                declared.Known = false;
                declared.Pending = "";
                if (kind is "PROGRAM" or "UNIT")
                {
                    Start(procedure, unit, code.Text, forward);
                }
                else if (!code.StartsBlock)
                {
                    heading = code.Text;
                }

                // A procedure all on one line isn't numbered anywhere.
                continue;
            }

            if (heading is not null)
            {
                // The code of one whose number isn't shown.
                if (code.StartsBlock)
                {
                    heading = null;
                    continue;
                }

                if (!IsWhole(heading))
                {
                    heading += $" {code.Text}";
                    continue;
                }
            }

            if (code.StartsBlock && procedure == (OuterSegment + (unit * UnitSegments), 1)) { inOuterBlock = true; }
            if (line.Depth > 0 || code.StartsBlock)
            {
                AddStatement(line);
            }
            else if (!inRecord)
            {
                Declare(procedure, declared, code.Text, line);
            }

            if (code.EndsUnit || (inOuterBlock && code.EndsBlock))
            {
                inOuterBlock = false;
                unit = 0;
            }
        }

        SortStatements();
    }

    // Lets a heading go, keeping it for the procedure's code when that is still to come.
    private static void Forget(
        ref string? heading,
        int unit,
        Dictionary<(int Unit, string Name), string> forward,
        bool keep)
    {
        if (keep && heading is not null)
        {
            forward.TryAdd((unit, Heading().Match(heading).Groups["name"].Value.ToUpperInvariant()), heading);
        }

        heading = null;
    }

    // Whether a heading has ended, with the semicolon after its parameters and result.
    private static bool IsWhole(string heading)
    {
        int close = heading.LastIndexOf(')');
        return heading.Count(c => c == '(') <= heading.Count(c => c == ')')
            && heading.IndexOf(';', Math.Max(close, 0)) >= 0;
    }

    // Names a procedure, and places its parameters.
    private void Start(
        (int Segment, int Procedure) procedure,
        int unit,
        string heading,
        Dictionary<(int Unit, string Name), string> forward)
    {
        Match match = Heading().Match(heading);
        string name = match.Groups["name"].Value;
        string kind = match.Groups["kind"].Value.ToUpperInvariant();
        bool outer = kind is "PROGRAM" or "UNIT";
        _procedures.TryAdd(procedure, name);
        if (outer || procedure.Segment % UnitSegments != OuterSegment) { _segments.TryAdd(procedure.Segment, name); }
        if (outer) { return; }

        // The heading of a procedure declared before has no parameters or result.
        string parameters = heading[match.Length..];
        if (!parameters.Contains(':', StringComparison.Ordinal)
            && forward.TryGetValue((unit, name.ToUpperInvariant()), out string? first))
        {
            parameters = first[Heading().Match(first).Length..];
        }

        int open = parameters.IndexOf('(', StringComparison.Ordinal);
        int close = parameters.LastIndexOf(')');
        List<(string Name, int Size, string Type, bool Reference)> declared =
            open >= 0 && close > open ? Parameters(parameters[(open + 1)..close]) : [];

        PlaceStrings(procedure, declared);
        if (PlaceParameters(procedure, declared) is not { } words || kind != "FUNCTION") { return; }

        string result = parameters[(close + 1)..];
        int colon = result.IndexOf(':', StringComparison.Ordinal);
        if (colon < 0) { return; }

        string type = result[(colon + 1)..].Split(';')[0].Trim();
        Add(procedure, new(name, words + 1, PSystemSize(type), type) { IsArgument = true });
    }

    // Places the parameters past the locals, from the last, and gets how many words they take, or null when one's size
    // isn't known.
    private int? PlaceParameters(
        (int, int) procedure,
        List<(string Name, int Size, string Type, bool Reference)> declared)
    {
        int word = 0;
        foreach ((string name, int size, string type, bool reference) in Enumerable.Reverse(declared))
        {
            if (!reference && size == 0) { return null; }
            if (!reference && IsString(type))
            {
                word += 2;
                continue;
            }

            int words = reference ? 1 : size;
            Add(procedure, new(name, word + 1, words, type, reference)
            {
                IsArgument = true,
                ValueWords = size
            });

            word += words;
        }

        return word;
    }

    // Places the copies of strings passed by value: the first parameter's is the last of the locals. A type that isn't
    // known can have one too.
    private void PlaceStrings(
        (int, int) procedure,
        List<(string Name, int Size, string Type, bool Reference)> declared)
    {
        int word = 1;
        foreach ((string name, int size, string type, bool reference) in declared)
        {
            if (reference) { continue; }
            if (size == 0) { return; }
            if (!IsString(type)) { continue; }

            word -= size;
            Add(procedure, new(name, word, size, type) { IsArgument = true });
        }
    }

    // A line of declarations: places a VAR section's variables. One's type can be on a later line than its name.
    private void Declare((int, int) procedure, PSystemWords words, string code, PascalListingLine line)
    {
        if (Section().Match(code) is { Success: true } section)
        {
            words.InVariables = section.Groups["keyword"].Value.Equals("VAR", StringComparison.OrdinalIgnoreCase);
            words.Pending = "";
            code = code[section.Length..];
        }

        if (line.IsDeclaration) { words.At(line.Offset); }
        words.Known = words.InVariables && line.IsDeclaration;
        if (!words.InVariables) { return; }

        string pending = $"{words.Pending} {code}".Trim();
        bool isRecord = pending.Contains("RECORD", StringComparison.OrdinalIgnoreCase);
        if (pending.Length == 0) { return; }
        if (!pending.EndsWith(';') && !isRecord)
        {
            words.Pending = pending;
            return;
        }

        words.Pending = "";
        if (words.Next is { } next)
        {
            words.Next = Locals(
                procedure,
                [
                    .. Groups(pending, parameters: false)
                        .Select(group => (group.Names, PSystemSize(group.Type), group.Type, group.Reference))
                ],
                next);
        }
    }

    // A heading's parameters, each with the words its value takes, or 0 when the listing doesn't say.
    private static List<(string Name, int Size, string Type, bool Reference)> Parameters(string text) =>
    [
        .. Groups(text, parameters: true).SelectMany(group =>
            group.Names.Select(name => (name, PSystemSize(group.Type), group.Type, group.Reference)))
    ];

    private static bool IsString(string type) => type.StartsWith("STRING", StringComparison.OrdinalIgnoreCase);

    // The words a type takes, as WordsOf has them but for TI's real numbers, which are eight bytes.
    private static int PSystemSize(string type) =>
        type.Equals("REAL", StringComparison.OrdinalIgnoreCase) ? 4 : WordsOf(type);

    [GeneratedRegex(@"^Pascal Compiler IV\.", RegexOptions.Multiline)]
    private static partial Regex PSystemPage();

    [GeneratedRegex(@"\A\s*1\s+0\s+0:d ")]
    private static partial Regex PSystemStart();

    [GeneratedRegex(
        @"^\s*(?<line>\d+)\s+(?<segment>\d+)\s+(?<procedure>\d+):(?<depth>d|\d+)(?<offset>[ \d]{5})(?:  (?<text>.*))?$")]
    private static partial Regex PSystemEntry();
}
