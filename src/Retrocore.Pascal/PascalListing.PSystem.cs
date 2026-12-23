// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;

namespace Retrocore.Pascal;

// The listings of the p-System's version IV.0, from TI's UCSD Pascal Compiler manual (section 7.1.1) and from what TI's
// Compiler (release 99/4 IV.0 C1a) writes for its code files.
//
// A line has the numbers of where the Compiler was at its end: the procedure, the depth of statements and, for a
// statement, the offset where its code starts. So a heading's line has the outer procedure's number, until something
// follows the heading on it, and so has a line on which a procedure's code ends, whose offset is then 0 and says nothing;
// a segment procedure's last line keeps its own number. A procedure all on one line, or with no more than its heading
// before that line, has no number in the listing, and neither has a FORWARD heading until the procedure's code.
//
// A unit inside a program is compiled as a program of its own: its segment has the number 2 as the program's does, and
// its procedures start again from 1. Its segments get UnitSegments added for each program and unit before it, as the p-System knows
// segments only by name.
//
// A procedure's words are its locals, then its parameters, the last one first, then a function's result. A string
// passed by value is two words that say where it is, and the procedure starts by copying it into its last locals, the
// first parameter's the last of them. The word a VAR line has is its first variable's, but less the words of the parameters in an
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
        Stack<PSystemBlock> blocks = [];
        string? heading = null;
        int units = -1;
        for (int index = 0; index < lines.Count; index++)
        {
            bool inBlock = text.InBlock;
            bool inRecord = text.InRecord;
            PSystemCode code = text.Read(lines[index].Text);
            string declarations = code.Declarations;
            Match match = Heading().Match(declarations);
            string kind = match.Groups["kind"].Value.ToUpperInvariant();
            if (kind is "PROGRAM" or "UNIT") { blocks.Push(new(declarations, unit: ++units)); }

            // Before the first heading, and after the last block.
            if (!blocks.TryPeek(out PSystemBlock? top))
            {
                _lines.TryAdd(lines[index].Line, lines[index]);
                continue;
            }

            PascalListingLine line = lines[index] with
            {
                Segment = lines[index].Segment + (top.Unit * UnitSegments)
            };

            if (kind is "PROGRAM" or "UNIT")
            {
                Start(top, (OuterSegment + (top.Unit * UnitSegments), 1));
            }
            else if (!inBlock && code.Text.Length != 0)
            {
                if (heading is not null || match.Success)
                {
                    heading = $"{heading} {declarations}".Trim();
                    int end = EndOfHeading(heading);
                    declarations = end < 0 ? "" : heading[end..].Trim();
                    if (declarations.Length == 0 && !code.StartsBlock) { Start(top, line); }
                    if (end >= 0)
                    {
                        if (top.InInterface)
                        {
                            top.Forward[HeadingName(heading)] = heading[..end];
                            declarations = "";
                        }
                        else
                        {
                            blocks.Push(top = new(heading[..end], top.Unit, top.Forward));
                        }

                        heading = null;
                    }
                }

                if (declarations.Length != 0 && IsElsewhere(declarations) && !top.IsOuter)
                {
                    // The code comes later, or from the Linker.
                    PSystemBlock declared = blocks.Pop();
                    top = blocks.Peek();
                    top.Forward[HeadingName(declared.Heading)] = declared.Heading;
                    declarations = "";
                }

                if (declarations.Length != 0)
                {
                    if (!code.EndsBlock) { Start(top, line); }
                    if (!inRecord) { Declare(top, declarations, line); }
                }
            }

            if (code.EndsBlock || code.EndsUnit)
            {
                PSystemBlock ended = blocks.Pop();
                if (blocks.TryPeek(out PSystemBlock? outer) && !ended.IsSegment) { Start(outer, line); }
                if (ended.IsSegment) { Start(ended, line); }

                // A block's last line has no offset of its own, unless it is its first too.
                if (code.StartsBlock && ended.Number is { } number)
                {
                    line = line with { Segment = number.Segment, Procedure = number.Procedure, Offset = 0 };
                    AddStatement(line);
                }
            }
            else if (inBlock || code.StartsBlock)
            {
                Start(top, line);
                AddStatement(line);
            }

            lines[index] = line;
            _lines.TryAdd(line.Line, line);
        }

        SortStatements();
    }

    // Where a heading ends, past the semicolon after its parameters and result, or -1 when it goes on.
    private static int EndOfHeading(string heading)
    {
        int depth = 0;
        for (int index = 0; index < heading.Length; index++)
        {
            if (heading[index] == '(') { depth++; }
            if (heading[index] == ')') { depth--; }
            if (heading[index] == ';' && depth <= 0) { return index + 1; }
        }

        return -1;
    }

    /// <summary>
    ///  Gets the name in a heading.
    /// </summary>
    /// <param name="heading">The heading.</param>
    /// <returns>The name.</returns>
    internal static string HeadingName(string heading) => Heading().Match(heading).Groups["name"].Value;

    private static bool IsElsewhere(string code) =>
        code.StartsWith("FORWARD", StringComparison.OrdinalIgnoreCase)
            || code.StartsWith("EXTERNAL", StringComparison.OrdinalIgnoreCase);

    private void Start(PSystemBlock block, PascalListingLine line) => Start(block, (line.Segment, line.Procedure));

    // Gives a block its number, once a line shows it, and with it its name and its parameters.
    private void Start(PSystemBlock block, (int Segment, int Procedure) procedure)
    {
        string heading = block.Heading;
        Match match = Heading().Match(heading);
        string name = match.Groups["name"].Value;
        if (block.Number is not null || !_procedures.TryAdd(procedure, name)) { return; }

        block.Number = procedure;
        if (block.IsOuter || block.IsSegment) { _segments.TryAdd(procedure.Segment, name); }
        if (block.IsOuter) { return; }

        string parameters = heading[match.Length..];
        int open = parameters.IndexOf('(', StringComparison.Ordinal);
        int close = parameters.LastIndexOf(')');
        List<(string Name, int Size, string Type, bool Reference)> declared =
            open >= 0 && close > open ? Parameters(parameters[(open + 1)..close]) : [];

        PlaceStrings(procedure, declared);
        string result = parameters[(close + 1)..];
        int colon = result.IndexOf(':', StringComparison.Ordinal);
        if (PlaceParameters(procedure, declared) is { } words && colon >= 0)
        {
            string type = result[(colon + 1)..].Split(';')[0].Trim();
            Add(procedure, new(name, words + 1, PSystemSize(type), type) { IsArgument = true });
        }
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
    private void Declare(PSystemBlock block, string code, PascalListingLine line)
    {
        PSystemWords words = block.Words;
        if (Section().Match(code) is { Success: true } section)
        {
            string keyword = section.Groups["keyword"].Value.ToUpperInvariant();
            if (keyword == "INTERFACE") { block.InInterface = true; }
            if (keyword == "IMPLEMENTATION") { block.InInterface = false; }
            words.InVariables = keyword == "VAR";
            words.Pending = "";
            code = code[section.Length..];
        }

        if (line.IsDeclaration) { words.At(line.Offset); }
        words.Known = words.InVariables && line.IsDeclaration;
        if (!words.InVariables) { return; }

        string pending = $"{words.Pending} {code}".Trim();
        if (pending.Length == 0) { return; }
        if (!pending.EndsWith(';') && !Record().IsMatch(pending))
        {
            words.Pending = pending;
            return;
        }

        words.Pending = "";
        if (words.Next is { } next && block.Number is { } procedure)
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

    [GeneratedRegex(@"\bRECORD\b", RegexOptions.IgnoreCase)]
    private static partial Regex Record();

    [GeneratedRegex(@"^Pascal Compiler IV\.", RegexOptions.Multiline)]
    private static partial Regex PSystemPage();

    [GeneratedRegex(@"\A\s*1\s+0\s+0:d ")]
    private static partial Regex PSystemStart();

    [GeneratedRegex(
        @"^\s*(?<line>\d+)\s+(?<segment>\d+)\s+(?<procedure>\d+):(?<depth>d|\d+)(?<offset>[ \d]{5})(?:  (?<text>.*))?$")]
    private static partial Regex PSystemEntry();
}
