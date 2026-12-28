// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.RegularExpressions;

namespace Retrocore.Basic;

public sealed partial class BasicProgram
{
    // The words a line number follows, longest first where one starts another; and whether each takes a list
    // (ON X GOTO a,b) and must have a line (GOTO).
    private static readonly (string Word, bool List, bool Required)[] s_jumps =
    [
        ("GOSUB", true, true),
        ("GOTO", true, true),
        ("THEN", false, false),
        ("ELSE", false, false),
        ("RESUME", false, false),
        ("RESTORE", false, false),
        ("TRAP", false, false),
        ("DELETE", false, false),
        ("LLIST", false, false),
        ("LIST", false, false),
        ("EDIT", false, false),
        ("DEL", false, false),
        ("RUN", false, false)
    ];

    // TI BASIC's.
    private static readonly (string Word, bool List, bool Required)[] s_tiJumps =
    [
        ("GOSUB", true, true),
        ("GOTO", true, true),
        ("THEN", false, false),
        ("ELSE", false, false),
        ("RESTORE", false, false),
        ("BREAK", true, false),
        ("UNBREAK", true, false)
    ];

    // Extended BASIC has more: ON ERROR, PRINT USING, RUN, and the RETURN of an error's routine.
    private static readonly (string Word, bool List, bool Required)[] s_tiExtendedJumps =
    [
        .. s_tiJumps,
        ("ERROR", false, false),
        ("USING", false, false),
        ("RUN", false, false),
        ("RETURN", false, false)
    ];

    // BBC BASIC's words that take a line: the others', with DELETE's and LIST's range a comma between two (DELETE 10,
    // last), and TRACE, whose limit is a line number, kept as one. RUN takes none in BASIC II.
    private static readonly (string Word, bool List, bool Required)[] s_bbcJumps =
    [
        .. s_jumps.Where(jump => jump.Word != "RUN")
            .Select(jump => jump.Word is "DELETE" or "LIST" ? (jump.Word, true, false) : jump),
        ("TRACE", false, false)
    ];

    // Spectrum BASIC's, each of which takes any expression. A THEN is always before a statement, and LINE is SAVE's. ZX81 BASIC
    // has these but for RESTORE and LINE, which are names there.
    private static readonly (string Word, bool List, bool Required)[] s_sinclairJumps =
    [
        ("GOSUB", false, false),
        ("GOTO", false, false),
        ("RESTORE", false, false),
        ("LLIST", false, false),
        ("LIST", false, false),
        ("LINE", false, false),
        ("RUN", false, false)
    ];

    /// <summary>
    ///  Finds where a statement line names a label in place of a line number.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A name after GOTO or GOSUB, and each in an ON list, is always a label, since BASIC takes only numbers there;
    ///   Integer BASIC, Atari BASIC, BBC BASIC, Spectrum BASIC and ZX81 BASIC take expressions there, so for them a name is a label
    ///   only when one of that name is defined.
    ///   After THEN, ELSE, RUN, LIST, RESUME and the like, a name is a label only when one of that name is defined
    ///   and nothing but the statement's end follows it, so <c>THEN A = 1</c> stays an assignment.
    ///  </para>
    /// </remarks>
    /// <param name="dialect">The dialect, for its remarks.</param>
    /// <param name="text">The statements.</param>
    /// <param name="labels">The labels defined.</param>
    /// <returns>
    ///  Each reference: where it is, the label's uppercase name, whether it must be a label, and the word it follows.
    /// </returns>
    public static List<(int Start, int End, string Name, bool Required, string Word)> LabelReferences(
        BasicDialect dialect,
        string text,
        IReadOnlyDictionary<string, BasicLabel> labels)
    {
        ArgumentNullException.ThrowIfNull(dialect);
        ArgumentNullException.ThrowIfNull(text);
        ArgumentNullException.ThrowIfNull(labels);
        List<(int, int, string, bool, string)> references = [];

        // BBC BASIC's jumps are where its tokeniser finds them, as the ROM's does: abbreviations such as G., words run
        // together as in IF1THEN, and none in a * command, REM, DATA or string.
        if (dialect is BbcBasicDialect)
        {
            BbcReferences(text, labels, references);
            return Defined(references, labels);
        }

        if (dialect is TiBasicDialect)
        {
            TiReferences(text, dialect is TiExtendedBasicDialect, labels, references);
            return references;
        }

        if (dialect is SinclairBasicDialect)
        {
            SinclairReferences(dialect, text, labels, references);
            return references;
        }

        if (dialect is LocomotiveBasicDialect)
        {
            LocomotiveReferences(dialect, text, labels, references);
            return references;
        }

        // The Micro-SEP 1600's jumps, remarks and data have Spanish words, and it has no GOTO or REM to look for.
        if (dialect == BasicDialect.MicrosepBasic) { return references; }

        bool inString = false;
        for (int index = 0; index < text.Length; index++)
        {
            char character = text[index];
            if (inString)
            {
                inString = character != '"';
                continue;
            }

            if (character == '"')
            {
                inString = true;
                continue;
            }

            if (character == '\'' && (dialect == BasicDialect.Level2 || dialect is MbasicDialect || dialect == BasicDialect.Model100 || dialect is ColorBasicDialect))
            {
                break;
            }

            // The PET's CRUNCH takes the first reserved word in search order at each place and goes on past it, with no
            // word boundaries, so THEN right after a digit is a jump and the end of FOR and an EM after it are no REM.
            // BASIC 1 skips spaces inside a word too, so R E M is a remark there.
            if (dialect is PetBasicDialect)
            {
                // BASIC 2 and 4's GO TO, with spaces between, is the GO token then TO, a jump all the same.
                if (!Spaced(dialect) && GoTo().Match(text, index) is { Success: true } go && go.Index == index)
                {
                    bool sub = go.Groups["word"].Value.Equals("SUB", StringComparison.OrdinalIgnoreCase);
                    index = Targets(text, index + go.Length, sub ? s_jumps[0] : s_jumps[1], labels, references) - 1;
                    continue;
                }

                (string? word, int length) = KeywordAt(dialect, text, index);
                if (word is null) { continue; }
                if (word == "REM") { break; }
                if (word == "DATA")
                {
                    index = SkipData(text, index);
                    continue;
                }

                // The word found is the jump: CRUNCH takes it whatever comes before, as in IF A=1THEN.
                int spacedJump = Array.FindIndex(s_jumps, candidate => candidate.Word == word);
                if (spacedJump >= 0)
                {
                    index = Targets(text, index + length, s_jumps[spacedJump], labels, references) - 1;
                    continue;
                }

                index += length - 1;
                continue;
            }

            // Business BASIC and MBASIC take REM and DATA only set apart from names, as REMAIN is a variable.
            bool separated = dialect == BasicDialect.BusinessBasic || dialect == BasicDialect.Mbasic;
            if (separated ? SetApart(text, index, "REM") : StartsWord(text, index, "REM")) { break; }
            if (separated ? SetApart(text, index, "DATA") : StartsWord(text, index, "DATA"))
            {
                index = SkipData(text, index);
                continue;
            }

            if (Jump(dialect, text, index, out int after) is not { } jump) { continue; }
            index = Targets(text, after, jump, labels, references) - 1;
        }

        return dialect is IntegerBasicDialect or AtariBasicDialect ? Defined(references, labels) : references;
    }

    // Integer BASIC's, BBC BASIC's and Atari BASIC's GOTO and GOSUB take any expression, such as GOSUB T, so a name
    // is a label only when one of that name is defined.
    private static List<(int, int, string, bool, string)> Defined(
        List<(int, int, string, bool, string)> references,
        IReadOnlyDictionary<string, BasicLabel> labels)
    {
        references.RemoveAll(reference => !labels.ContainsKey(reference.Item3));
        for (int index = 0; index < references.Count; index++)
        {
            references[index] = references[index] with { Item4 = false };
        }

        return references;
    }

    // The labels after each of TI BASIC's jump words. A word is a whole name, so MY_DATA and GOTO_X are variables, but
    // it can be right after a number, as in IF A=1THEN.
    private static void TiReferences(
        string text,
        bool extended,
        IReadOnlyDictionary<string, BasicLabel> labels,
        List<(int, int, string, bool, string)> references)
    {
        (string Word, bool List, bool Required)[] jumps = extended ? s_tiExtendedJumps : s_tiJumps;
        bool go = false;
        for (int index = 0; index < text.Length;)
        {
            char character = text[index];
            int start = index++;
            if (character == ' ') { continue; }
            if (extended && character == '!') { return; }
            if (character == '"')
            {
                while (index < text.Length && text[index] != '"') { index++; }
                index++;
            }
            else if (char.IsAsciiDigit(character) || character == '.')
            {
                while (index < text.Length && (char.IsAsciiDigit(text[index]) || text[index] == '.')) { index++; }
                if (index < text.Length && text[index] == 'E') { index++; }
            }
            else if (TiBasicCruncher.IsNameCharacter(character))
            {
                while (index < text.Length && TiBasicCruncher.IsNameCharacter(text[index])) { index++; }
                string word = text[start..index].ToUpperInvariant();
                if (index < text.Length && text[index] == '$')
                {
                    index++;
                    word = "";
                }

                if (word is "REM" or "DATA" || (extended && word == "IMAGE")) { return; }

                if (go && word is "TO" or "SUB") { word = word == "SUB" ? "GOSUB" : "GOTO"; }
                int jump = Array.FindIndex(jumps, candidate => candidate.Word == word);
                if (jump >= 0)
                {
                    index = Targets(text, index, jumps[jump], labels, references, tail: extended ? '!' : null);
                }

                go = word == "GO";
                continue;
            }

            go = false;
        }
    }

    // The label after each of Spectrum BASIC's or ZX81 BASIC's jump words, which stand apart from names. DATA's values can hold none, and
    // nor can what follows a REM.
    private static void SinclairReferences(
        BasicDialect dialect,
        string text,
        IReadOnlyDictionary<string, BasicLabel> labels,
        List<(int, int, string, bool, string)> references)
    {
        // ZX81 BASIC has neither in two words: GO SUB is a name there, and GO TO a name and the word TO.
        bool isZx81 = dialect is Zx81BasicDialect;
        bool inString = false;
        for (int index = 0; index < text.Length; index++)
        {
            if (text[index] == '"') { inString = !inString; }
            if (inString || !char.IsAsciiLetter(text[index])) { continue; }
            if (SetApart(text, index, "REM")) { return; }
            Match go = GoTo().Match(text, index);
            int jump;
            int length;
            if (!isZx81 && go.Success && go.Index == index && !(index > 0 && char.IsAsciiLetterOrDigit(text[index - 1])))
            {
                jump = go.Groups["word"].Value.Equals("SUB", StringComparison.OrdinalIgnoreCase) ? 0 : 1;
                length = go.Length;
                if (index + length < text.Length && char.IsAsciiLetterOrDigit(text[index + length])) { continue; }
            }
            else
            {
                jump = Array.FindIndex(s_sinclairJumps, candidate => SetApart(text, index, candidate.Word));
                if (jump < 0 || (isZx81 && s_sinclairJumps[jump].Word is ("RESTORE" or "LINE"))) { continue; }
                length = s_sinclairJumps[jump].Word.Length;
            }

            index = Targets(text, index + length, s_sinclairJumps[jump], labels, references) - 1;
        }
    }

    // The labels after each of Locomotive BASIC's jump words, found as its ROM finds them.
    private static void LocomotiveReferences(
        BasicDialect dialect,
        string text,
        IReadOnlyDictionary<string, BasicLabel> labels,
        List<(int, int, string, bool, string)> references)
    {
        List<int> columns = [];
        CrunchOutput output;
        try
        {
            output = dialect.Crunch(BasicText.Parse(text, columns, zero: true));
        }
        catch (FormatException)
        {
            return;
        }

        byte[] bytes = output.ToArray();
        int scanned = 0;
        foreach (LocomotiveElement element in LocomotiveBasicDialect.Elements(bytes))
        {
            if (element.Kind != LocomotiveElementKind.Word || columns[output.Positions[element.Start]] < scanned)
            {
                continue;
            }

            string? word = dialect.Word(bytes[element.Start]);
            int jump = Array.FindIndex(s_jumps, candidate => candidate.Word == word);
            if (jump < 0) { continue; }
            int after = element.End < bytes.Length ? columns[output.Positions[element.End]] : text.Length;
            scanned = Targets(text, after, s_jumps[jump], labels, references, tail: '\'');
        }
    }

    // The labels after each of BBC BASIC's jump tokens, found by its tokeniser with each byte's place in the text.
    private static void BbcReferences(
        string text,
        IReadOnlyDictionary<string, BasicLabel> labels,
        List<(int, int, string, bool, string)> references)
    {
        List<int> columns = [];
        CrunchOutput output;
        try
        {
            output = BbcBasicDialect.Instance.Crunch(BasicText.Parse(text, columns, zero: true));
        }
        catch (FormatException)
        {
            return;
        }

        byte[] bytes = output.ToArray();
        IReadOnlyList<int> positions = output.Positions;
        int Column(int index) =>
            index < positions.Count && positions[index] < columns.Count ? columns[positions[index]] : text.Length;

        // Nothing the tokeniser copied as it is, after REM, DATA or a * command, holds a jump, whatever its bytes.
        int tokenised = output.Rest >= 0 ? output.Rest : bytes.Length;
        bool inString = false;
        int scanned = 0;
        for (int index = 0; index < tokenised; index++)
        {
            if (bytes[index] == '"') { inString = !inString; }
            if (inString || bytes[index] < 0x80 || BbcBasicDialect.Instance.Word(bytes[index]) is not { } word)
            {
                continue;
            }

            int jump = Array.FindIndex(s_bbcJumps, candidate => candidate.Word == word);
            if (jump < 0 || Column(index) < scanned) { continue; }
            int found = references.Count;
            scanned = Targets(text, Column(index + 1), s_bbcJumps[jump], labels, references, bbc: true);

            // A label is a whole name: target% and target$ are other variables, and target( an array, so GOTO target%
            // is a computed jump.
            for (int reference = references.Count - 1; reference >= found; reference--)
            {
                int end = references[reference].Item2;
                if (end < text.Length && "%$`(".Contains(text[end])) { references.RemoveAt(reference); }
            }
        }
    }

    /// <summary>
    ///  Gets a line's statements with each label it names replaced by its line's number, as they are stored.
    /// </summary>
    /// <param name="dialect">The dialect.</param>
    /// <param name="line">The line.</param>
    /// <param name="labels">The labels.</param>
    /// <returns>The statements.</returns>
    internal static string Resolved(BasicDialect dialect, BasicTextLine line, IReadOnlyDictionary<string, BasicLabel> labels) =>
        Resolve(dialect, line, labels, diagnostics: null);

    // Puts the numbers of the labels a line names in place of their names.
    private static string Resolve(
        BasicDialect dialect,
        BasicTextLine line,
        IReadOnlyDictionary<string, BasicLabel> labels,
        List<BasicDiagnostic>? diagnostics)
    {
        string text = line.Statements;

        // BASIC 1 may spell a jump G O T O, which holds no GO.
        if (labels.Count == 0 && !Spaced(dialect) && !text.Contains("GO", StringComparison.OrdinalIgnoreCase))
        {
            return text;
        }

        List<(int Start, int End, string Name, bool Required, string Word)> references = LabelReferences(dialect, text, labels);
        for (int index = references.Count - 1; index >= 0; index--)
        {
            (int start, int end, string name, bool required, _) = references[index];
            if (labels.TryGetValue(name, out BasicLabel? label))
            {
                text = $"{text[..start]}{label.Number}{text[end..]}";
            }
            else if (required && diagnostics is not null)
            {
                Error(diagnostics, line.Line, $"There is no label {name}.", line.Column + start, line.Column + end);
            }
        }

        return text;
    }

    // The jump word starting at an index, and where the text after it starts. Business BASIC takes a word only with
    // a separator before and after it, a period being part of a name, so GOTOCOUNT=1 is an assignment there.
    private static (string Word, bool List, bool Required)? Jump(BasicDialect dialect, string text, int index, out int after)
    {
        after = index;
        // Business BASIC and MBASIC take a word only set apart from names, which hold periods in both.
        bool separated = dialect == BasicDialect.BusinessBasic || dialect == BasicDialect.Mbasic;
        if (index > 0 && InName(text[index - 1], separated)) { return null; }
        int end = -1;
        (string Word, bool List, bool Required)? found = null;
        if (GoTo().Match(text, index) is { Success: true } go && go.Index == index)
        {
            // GO TO, and Color BASIC's GO SUB, with spaces between.
            end = index + go.Length;
            found = go.Groups["word"].Value.Equals("SUB", StringComparison.OrdinalIgnoreCase) ? s_jumps[0] : s_jumps[1];
        }
        else
        {
            bool spaced = Spaced(dialect);
            foreach ((string word, bool list, bool required) jump in s_jumps)
            {
                // TRAP is Atari BASIC's alone; elsewhere it is letters of a name. (Commodore BASIC's labels are found
                // by KeywordAt, which takes BASIC 7.0's TRAP as CRUNCH does.)
                if (jump.word == "TRAP" && dialect is not AtariBasicDialect) { continue; }
                int length = spaced
                    ? SpacedLength(text, index, jump.word)
                    : string.Compare(text, index, jump.word, 0, jump.word.Length, StringComparison.OrdinalIgnoreCase) == 0 ? jump.word.Length : -1;

                if (length >= 0)
                {
                    end = index + length;
                    found = jump;
                    break;
                }
            }
        }

        if (found is null) { return null; }
        if (separated && end < text.Length && InName(text[end], separated)) { return null; }
        after = end;
        return found;
    }

    // Whether a character can be part of a name; Business BASIC's and MBASIC's names hold periods.
    private static bool InName(char character, bool periods) =>
        char.IsAsciiLetterOrDigit(character) || (periods && character == '.');

    // Reads the line numbers and labels after a jump word: one, or a list after GOTO and GOSUB. A remark can start
    // with the character in tail, as with Extended BASIC's !.
    private static int Targets(
        string text,
        int at,
        (string Word, bool List, bool Required) jump,
        IReadOnlyDictionary<string, BasicLabel> labels,
        List<(int, int, string, bool, string)> references,
        bool bbc = false,
        char? tail = null)
    {
        while (true)
        {
            at = SkipSpaces(text, at);
            if (Name().Match(text, at) is { Success: true } name && name.Index == at)
            {
                // BBC BASIC's labels are case-sensitive, as its names are.
                string label = bbc ? name.Groups["name"].Value : name.Groups["name"].Value.ToUpperInvariant();
                int end = at + name.Length;
                int next = SkipSpaces(text, end);
                bool alone = next >= text.Length
                    || text[next] == ':'
                    || text[next] == tail
                    || StartsWord(text, next, "ELSE")
                    || (bbc && BbcWordAt(text, next) is "ELSE" or "REM")
                    || (jump.List && text[next] == ',');

                if (!jump.Required && !(labels.ContainsKey(label) && alone))
                {
                    // Not a label, such as GOTO in THEN GOTO: the scan goes on from the word itself.
                    return at;
                }

                references.Add((at, end, label, jump.Required, jump.Word));
                at = end;
            }
            else
            {
                while (at < text.Length && char.IsAsciiDigit(text[at])) { at++; }
            }

            int separator = SkipSpaces(text, at);
            if (!jump.List || separator >= text.Length || text[separator] != ',') { return at; }
            at = separator + 1;
        }
    }

    // The word BBC BASIC's tokeniser makes of the text at a column, abbreviated or not (EL. is ELSE), or null.
    private static string? BbcWordAt(string text, int at)
    {
        try
        {
            byte[] bytes = BbcBasicDialect.Instance.Crunch(BasicText.Parse(text[at..], [], zero: true)).ToArray();
            return bytes.Length != 0 && bytes[0] >= 0x80 ? BbcBasicDialect.Instance.Word(bytes[0]) : null;
        }
        catch (FormatException)
        {
            return null;
        }
    }

    /// <summary>
    ///  Gets whether BBC BASIC's tokeniser finds a word in a name, as it finds PRINT in PRINTX and PROC in PROCinit, so
    ///  that a line of the name and a colon is a statement, not a label.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>Whether the tokeniser makes a token of any of it.</returns>
    internal static bool BbcTokenises(string name)
    {
        try
        {
            return BbcBasicDialect.Instance.Crunch(BasicText.Parse(name, [], zero: true)).ToArray().Any(value => value >= 0x80);
        }
        catch (FormatException)
        {
            return true;
        }
    }

    private static int SkipSpaces(string text, int at)
    {
        while (at < text.Length && text[at] == ' ') { at++; }
        return at;
    }

    // Skips a DATA statement, which ends at a colon outside quotes.
    private static int SkipData(string text, int index)
    {
        bool inString = false;
        for (int at = index; at < text.Length; at++)
        {
            if (text[at] == '"') { inString = !inString; }
            if (text[at] == ':' && !inString) { return at; }
        }

        return text.Length;
    }

    // Whether a word starts at an index with no name's character, a period included, before or after it.
    private static bool SetApart(string text, int index, string word)
    {
        if (index > 0 && InName(text[index - 1], periods: true)) { return false; }
        if (string.Compare(text, index, word, 0, word.Length, StringComparison.OrdinalIgnoreCase) != 0)
        {
            return false;
        }

        int end = index + word.Length;
        return end >= text.Length || !InName(text[end], periods: true);
    }


    private static bool StartsWord(string text, int index, string word, bool spaced = false)
    {
        if (index > 0 && char.IsAsciiLetterOrDigit(text[index - 1])) { return false; }
        if (!spaced)
        {
            return string.Compare(text, index, word, 0, word.Length, StringComparison.OrdinalIgnoreCase) == 0;
        }

        return SpacedLength(text, index, word) >= 0;
    }

    // The first reserved word in search order at an index, as the PET's CRUNCH finds it (on BASIC 1 with spaces skipped
    // inside it, and on BASIC 7.0 its two-byte words first), and the characters it takes; none when the character there
    // starts no word.
    private static (string? Word, int Length) KeywordAt(BasicDialect dialect, string text, int index)
    {
        bool spaced = Spaced(dialect);
        IEnumerable<string> words = dialect is PetBasicDialect pet ? pet.SearchOrder.Select(entry => entry.Word) : dialect.Keywords;
        foreach (string keyword in words.Where(word => word.Length > 0))
        {
            int length = spaced
                ? SpacedLength(text, index, keyword)
                : string.Compare(text, index, keyword, 0, keyword.Length, StringComparison.OrdinalIgnoreCase) == 0 ? keyword.Length : -1;

            if (length > 0) { return (keyword, length); }
        }

        return (null, 0);
    }

    // Whether a dialect skips spaces inside reserved words, as BASIC 1's RESCON does.
    private static bool Spaced(BasicDialect dialect) => dialect is PetBasicDialect { Version: 1 };

    // How many characters a reserved word takes from an index with spaces between its letters, or -1 when it is not
    // there.
    private static int SpacedLength(string text, int index, string word)
    {
        int at = index;
        for (int letter = 0; letter < word.Length; letter++, at++)
        {
            while (letter > 0 && at < text.Length && text[at] == ' ') { at++; }
            if (at >= text.Length || char.ToUpperInvariant(text[at]) != word[letter]) { return -1; }
        }

        return at - index;
    }

    [GeneratedRegex(@"GO\s+(?<word>TO|SUB)", RegexOptions.IgnoreCase)]
    private static partial Regex GoTo();

    [GeneratedRegex(@"@?(?<name>[A-Za-z_][A-Za-z0-9_]*)")]
    private static partial Regex Name();
}
