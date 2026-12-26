// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

// Locomotive BASIC's lines, whose variables and lines' numbers are tokens of their own.
internal sealed partial class BasicLineScanner
{
    private void RunLocomotive(List<BasicSite> sites)
    {
        List<LocomotiveElement> elements = LocomotiveBasicDialect.Elements(_bytes);
        string? via = null;
        bool afterFunction = false;
        int comma = 0;
        for (int at = 0; at < elements.Count; at++)
        {
            LocomotiveElement element = elements[at];
            byte value = _bytes[element.Start];
            if (value == ' ') { continue; }
            bool label = _skip.Any(range => Column(element.Start) >= range.Start && Column(element.Start) < range.End);
            switch (element.Kind)
            {
                case LocomotiveElementKind.Separator:
                    via = null;
                    break;
                case LocomotiveElementKind.Word when !label:
                    int token = element.Length == 2 ? (value << 8) | _bytes[element.Start + 1] : value;
                    if (_dialect.Word(token) is not { } word) { break; }
                    sites.Add(LocomotiveSite(BasicSiteKind.Keyword, element) with { Token = token, Word = word });
                    if (char.IsAsciiLetter(word[0]))
                    {
                        via = word;
                        comma = 0;
                    }

                    break;
                case LocomotiveElementKind.LineNumber when Names(via, comma):
                    int number = _bytes[element.Start + 1] | (_bytes[element.Start + 2] << 8);
                    sites.Add(LocomotiveSite(BasicSiteKind.LineReference, element) with { Number = number, Via = via });
                    break;
                case LocomotiveElementKind.Variable when !label:
                    int next = at + 1 < elements.Count ? element.End : -1;
                    sites.Add(LocomotiveName(element, afterFunction, next, erased: via == "ERASE"));
                    break;
                case LocomotiveElementKind.Character when value == ',':
                    comma++;
                    break;
            }

            afterFunction = value == LocomotiveBasicDialect.FunctionCall && element.Kind == LocomotiveElementKind.Word;
        }

        // AUTO's number is a new line's, as is RENUM's first, and its third is a step.
        static bool Names(string? word, int comma) => word != "AUTO" && (word != "RENUM" || comma == 1);
    }

    // A variable, or after FN a function. ERASE's arrays have no bracket. All of a name counts, in either case. A name with an exclamation mark is
    // taken for the one without it, though after a DEFINT or DEFSTR for its letter they are two.
    private BasicSite LocomotiveName(LocomotiveElement element, bool function, int next, bool erased)
    {
        while (next > 0 && next < _bytes.Length && _bytes[next] == ' ') { next++; }
        bool bracket = next > 0 && next < _bytes.Length && _bytes[next] is (byte)'(' or (byte)'[';
        bool array = !function && (bracket || erased);
        string name = LocomotiveBasicDialect.NameOf(_bytes, element).ToUpperInvariant();
        string sign = LocomotiveBasicDialect.TypeSign(_bytes[element.Start]);
        return LocomotiveSite(function ? BasicSiteKind.Function : BasicSiteKind.Variable, element) with
        {
            Key = $"{name}{(sign == "!" ? "" : sign)}{(array ? "(" : "")}",
            Name = name + sign,
            Subscripted = array
        };
    }

    private BasicSite LocomotiveSite(BasicSiteKind kind, LocomotiveElement element) =>
        Site(kind, element.Start, End(element.End - 1));

    // Where the interpreter is as each statement starts: after a separator. It goes past an empty statement, which is
    // left out here unless the line has no other, and an ELSE is still in its IF's statement, or ends the line.
    private List<BasicStatement> LocomotiveStatements()
    {
        List<int> starts = LocomotiveBasicDialect.StatementStarts(_bytes);
        return [.. starts.Select(start => new BasicStatement(start, start < _bytes.Length ? FirstColumn(start) : _text.Length))];
    }
}
