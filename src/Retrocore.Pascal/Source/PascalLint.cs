// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Documentation;
using Retrocore.Media;

namespace Retrocore.Pascal.Source;

/// <summary>
///  Checks Apple Pascal sources against the SDK's Pascal style (docs/PascalStyle.md): what the SDK's tests
///  require, and the editor reports, less the style rules its settings leave off (<see cref="StyleRules"/>).
/// </summary>
public static class PascalLint
{
    /// <summary>
    ///  The widest a line may be: the Editor's screen.
    /// </summary>
    public const int LineWidth = 80;

    /// <summary>
    ///  The most text the strictest Editor loads: Apple Pascal 1.1's and 1.2's on a 64K Apple II, in bytes as the disk
    ///  stores it, leading blanks compressed and each page's padding left out (measured; see docs/PascalStyle.md).
    /// </summary>
    public const int EditorBytes = 16_348;

    /// <summary>
    ///  The longest a file's name may be, its suffix included.
    /// </summary>
    public const int FileNameLength = 15;

    private const int PageSize = 1024;

    /// <summary>
    ///  Gets the rules about style, which the editor leaves off until its settings name them. <see cref="Check"/>
    ///  runs every rule.
    /// </summary>
    public static IReadOnlyCollection<string> StyleRules { get; } =
        ["line-length", "tab", "comment", "case", "name-style", "doc-placement", "doc-section", "also"];

    /// <summary>
    ///  Checks a program and each of its files.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <param name="bibliography">
    ///  The documents the <c>Also:</c> sections may cite, or null not to check their keys.
    /// </param>
    /// <returns>The problems, by file and line.</returns>
    public static List<PascalDiagnostic> Check(PascalProgram program, DocumentationBibliography? bibliography)
    {
        ArgumentNullException.ThrowIfNull(program);
        List<PascalDiagnostic> problems = [];
        foreach (PascalSourceFile file in program.Files)
        {
            CheckFile(file, problems);
        }

        CheckIncludes(program, problems);
        CheckCase(program, problems);
        CheckNames(program, problems);
        CheckDocs(program, bibliography, problems);
        return
        [
            .. problems
                .OrderBy(problem => problem.File, StringComparer.Ordinal)
                .ThenBy(problem => problem.Line)
                .ThenBy(problem => problem.Column)
        ];
    }

    // What a file's text alone decides: its lines, its name, its size, its comments.
    private static void CheckFile(PascalSourceFile file, List<PascalDiagnostic> problems)
    {
        CheckLines(file.Path, file.Lines, problems);
        foreach (PascalToken token in file.Tokens)
        {
            if (token.Kind != PascalTokenKind.BraceComment) { continue; }
            int end = token.Line == token.EndLine ? token.EndColumn : token.Column + 1;
            string message = token.Text.StartsWith("{$", StringComparison.Ordinal)
                ? "Write options as (*$ *), not in braces."
                : "Write comments as (* *), and documentation as (** *).";

            problems.Add(new(file.Path, token.Line, token.Column, end, IsError: false, "comment", message));
        }
    }

    /// <summary>
    ///  Checks a text file for the Editor alone: its lines, its name and its size, as for a source of Apple's
    ///  Assembler that a Pascal program's code links with.
    /// </summary>
    /// <param name="path">The file's path.</param>
    /// <param name="text">Its text.</param>
    /// <returns>The problems, by line.</returns>
    public static List<PascalDiagnostic> CheckText(string path, string text)
    {
        ArgumentNullException.ThrowIfNull(path);
        ArgumentNullException.ThrowIfNull(text);
        List<PascalDiagnostic> problems = [];
        CheckLines(path, PascalLexer.Lines(text), problems);
        return problems;
    }

    // What a file's lines alone decide: their width, the file's name and its size.
    private static void CheckLines(string path, string[] lines, List<PascalDiagnostic> problems)
    {
        for (int line = 0; line < lines.Length; line++)
        {
            string text = lines[line];
            if (text.Length > LineWidth)
            {
                Add(line, LineWidth, text.Length, "line-length", $"Line is over {LineWidth} columns, the Editor's.");
            }

            int tab = text.IndexOf('\t', StringComparison.Ordinal);
            if (tab >= 0)
            {
                Add(line, tab, tab + 1, "tab", "Indent with spaces: the Editor has no tabs.");
            }
        }

        // A .TEXT file is one for a disk, whose name the disk keeps; a .pas file is the editor's own.
        string name = Path.GetFileName(path);
        bool forDisk = name.EndsWith(".TEXT", StringComparison.OrdinalIgnoreCase);
        if (forDisk && name.Length > FileNameLength)
        {
            Add(0, 0, 0, "file-name", $"'{name}' is over {FileNameLength} characters, the longest a disk keeps.");
        }
        else if (forDisk && HasUpperDifference(name))
        {
            Add(0, 0, 0, "file-name", "Name the file as the disk does, in capitals ending .TEXT.");
        }

        // A line too long for a page has no disk form, which line-length reports; its size is counted in pieces.
        int stored = StoredTextLength(lines);

        if (stored > EditorBytes)
        {
            Add(
                0,
                0,
                0,
                "file-size",
                $"The file is {stored:N0} bytes on a disk; Apple Pascal 1.1's Editor holds {EditorBytes:N0}. "
                    + "Move procedures to another (*$I*) file.");
        }

        void Add(int line, int column, int end, string rule, string message) =>
            problems.Add(new(path, line, column, end, IsError: false, rule, message));
    }

    /// <summary>
    ///  Gets the bytes of text a <c>.TEXT</c> file holds, as the Editor reads them: each page after the header, without
    ///  the padding that ends it.
    /// </summary>
    /// <param name="file">The file, as <see cref="PascalTextFile.Write"/> makes it.</param>
    /// <returns>The bytes.</returns>
    public static int StoredLength(ReadOnlySpan<byte> file)
    {
        int total = 0;
        for (int page = PageSize; page < file.Length; page += PageSize)
        {
            ReadOnlySpan<byte> text = file[page..Math.Min(page + PageSize, file.Length)];
            total += text.TrimEnd((byte)0).Length;
        }

        return total;
    }

    /// <summary>
    ///  Counts the exact non-padding disk bytes <see cref="PascalTextFile.Write"/> and <see cref="StoredLength"/>
    ///  produce for lines split into page-safe pieces, without joining lines or allocating a disk image.
    /// </summary>
    /// <param name="lines">The file's lines without endings.</param>
    /// <returns>The non-padding text byte count.</returns>
    internal static int StoredTextLength(string[] lines)
    {
        const int Piece = PageSize / 2;
        int count = lines.Length;
        if (count > 0 && lines[^1].Length == 0) { count--; }

        int total = 0;
        for (int index = 0; index < count; index++)
        {
            ReadOnlySpan<char> line = lines[index];
            if (line.Length <= Piece)
            {
                total += PieceStoredLength(line);
                continue;
            }

            for (int start = 0; start < line.Length; start += Piece)
            {
                int length = Math.Min(Piece, line.Length - start);
                total += PieceStoredLength(line.Slice(start, length));
            }
        }

        return total;
    }

    private static int PieceStoredLength(ReadOnlySpan<char> piece)
    {
        ReadOnlySpan<char> trimmed = piece.TrimEnd();
        int spaces = 0;
        while (spaces < trimmed.Length && trimmed[spaces] == ' ')
        {
            spaces++;
        }

        return spaces > 0
            ? 3 + trimmed.Length - Math.Min(spaces, 223)
            : trimmed.Length + 1;
    }

    private static bool HasUpperDifference(string text)
    {
        for (int index = 0; index < text.Length; index++)
        {
            char character = text[index];
            if (char.IsSurrogate(character))
            {
                return text != text.ToUpperInvariant();
            }

            if (char.ToUpperInvariant(character) != character)
            {
                return true;
            }
        }

        return false;
    }

    private static void CheckIncludes(PascalProgram program, List<PascalDiagnostic> problems)
    {
        foreach (PascalInclude include in program.Includes)
        {
            if (include.Path is not null) { continue; }
            string message = $"There is no file '{include.Name}' to include, beside this one or in its include folders.";
            problems.Add(Diagnostic(include.Token, "include", message) with { IsError = true });
        }
    }

    // Reserved words and standard identifiers in capitals.
    private static void CheckCase(PascalProgram program, List<PascalDiagnostic> problems)
    {
        foreach (PascalSourceFile file in program.Files)
        {
            foreach (PascalToken token in file.Tokens)
            {
                if (token.Kind is not (PascalTokenKind.Keyword or PascalTokenKind.Identifier)
                    || !HasUpperDifference(token.Text))
                {
                    continue;
                }

                bool keyword = token.Kind == PascalTokenKind.Keyword;

                // A standard identifier the source redeclares is the source's own name, in its own case.
                // After a ".", a name is a field's, which the source's record or another unit's declares.
                bool standard = !keyword
                    && PascalNames.IsStandard(token.Text)
                    && !program.IsDeclaredToken(token)
                    && (!program.TryGetReference(token, out PascalReference? reference)
                        || reference is null
                        || (!reference.AfterDot && program.Resolve(reference) is null));

                if (keyword || standard)
                {
                    string what = keyword ? "reserved word" : "standard identifier";
                    problems.Add(new(
                        token.File,
                        token.Line,
                        token.Column,
                        token.EndColumn,
                        IsError: false,
                        "case",
                        $"Write the {what} {token.Text.ToUpperInvariant()} in capitals."));
                }
            }
        }
    }

    // Names the source defines: PascalCase, no underscores, and distinct in their first 8 letters from what they
    // might be taken for.
    private static void CheckNames(PascalProgram program, List<PascalDiagnostic> problems)
    {
        foreach (PascalDeclaration declaration in program.Declarations)
        {
            if (PascalNames.IsLaterKeyword(declaration.Name))
            {
                Add(declaration, "name", $"'{declaration.Name}' is a reserved word of Apple Pascal 1.3: choose another.");
            }
            else if (declaration.Name.Contains('_', StringComparison.Ordinal))
            {
                Add(declaration, "name-style", $"'{declaration.Name}' has an underscore, which the Compiler leaves out.");
            }
            else if (!declaration.NameIsKept && !IsPascalCase(declaration.Name))
            {
                Add(declaration, "name-style", $"Write '{declaration.Name}' in PascalCase, in full words.");
            }
        }

        // The Compiler reads 8 letters, so a name that differs only after them means one it can see.
        Dictionary<PascalScope, Dictionary<string, (PascalDeclaration First, PascalDeclaration? Second)>> scopeMaps =
            new(program.Scopes.Count, ReferenceEqualityComparer.Instance);

        List<PascalDeclaration?[]?> localMatches = [with(program.Scopes.Count)];
        foreach (PascalScope scope in program.Scopes)
        {
            if (scope.Declarations.Count == 0)
            {
                localMatches.Add(item: null);
                continue;
            }

            Dictionary<string, (PascalDeclaration First, PascalDeclaration? Second)> byKey =
                new(scope.Declarations.Count, StringComparer.Ordinal);

            PascalDeclaration?[] matches = new PascalDeclaration?[scope.Declarations.Count];
            for (int index = 0; index < scope.Declarations.Count; index++)
            {
                PascalDeclaration declaration = scope.Declarations[index];
                matches[index] = FindDifferentName(byKey, declaration);
                RecordByKey(byKey, declaration);
            }

            scopeMaps[scope] = byKey;
            localMatches.Add(matches);
        }

        for (int scopeIndex = 0; scopeIndex < program.Scopes.Count; scopeIndex++)
        {
            PascalScope scope = program.Scopes[scopeIndex];
            PascalDeclaration?[]? matches = localMatches[scopeIndex];
            if (matches is null) { continue; }

            for (int index = 0; index < scope.Declarations.Count; index++)
            {
                PascalDeclaration declaration = scope.Declarations[index];
                PascalDeclaration? other = matches[index] ?? (scope.IsRecord ? null : OuterSameKey(scope.Parent, declaration, scopeMaps));
                if (other is not null)
                {
                    Add(
                        declaration,
                        "name-8",
                        $"'{declaration.Name}' and '{other.Name}' are one name to the Compiler, which reads "
                            + $"{PascalNames.Significant} letters ({declaration.Key}).");
                }
            }
        }

        void Add(PascalDeclaration declaration, string rule, string message)
        {
            PascalToken token = declaration.Token;
            problems.Add(new(token.File, token.Line, token.Column, token.EndColumn, IsError: false, rule, message));
        }
    }

    private static PascalDeclaration? OuterSameKey(
        PascalScope? outer,
        PascalDeclaration declaration,
        Dictionary<PascalScope, Dictionary<string, (PascalDeclaration First, PascalDeclaration? Second)>> scopeMaps)
    {
        for (PascalScope? current = outer; current is not null; current = current.Parent)
        {
            if (scopeMaps.TryGetValue(current, out Dictionary<string, (PascalDeclaration First, PascalDeclaration? Second)>? byKey)
                && FindDifferentName(byKey, declaration) is { } other)
            {
                return other;
            }
        }

        return null;
    }

    private static PascalDeclaration? FindDifferentName(
        Dictionary<string, (PascalDeclaration First, PascalDeclaration? Second)> byKey,
        PascalDeclaration declaration)
    {
        if (!byKey.TryGetValue(declaration.Key, out (PascalDeclaration First, PascalDeclaration? Second) pair))
        {
            return null;
        }

        if (pair.First != declaration
            && !string.Equals(pair.First.Name, declaration.Name, StringComparison.OrdinalIgnoreCase))
        {
            return pair.First;
        }

        if (pair.Second is not null
            && pair.Second != declaration
            && !string.Equals(pair.Second.Name, declaration.Name, StringComparison.OrdinalIgnoreCase))
        {
            return pair.Second;
        }

        return null;
    }

    private static void RecordByKey(
        Dictionary<string, (PascalDeclaration First, PascalDeclaration? Second)> byKey,
        PascalDeclaration declaration)
    {
        if (!byKey.TryGetValue(declaration.Key, out (PascalDeclaration First, PascalDeclaration? Second) pair))
        {
            byKey[declaration.Key] = (declaration, null);
        }
        else if (pair.Second is null
            && !string.Equals(pair.First.Name, declaration.Name, StringComparison.OrdinalIgnoreCase))
        {
            byKey[declaration.Key] = (pair.First, declaration);
        }
    }

    // PascalCase: starts with a capital, and is not all capitals unless it is one letter and digits.
    private static bool IsPascalCase(string name)
    {
        if (!char.IsUpper(name[0])) { return false; }
        bool allDigitsAfterFirst = true;
        for (int index = 1; index < name.Length; index++)
        {
            char character = name[index];
            if (char.IsLower(character)) { return true; }
            if (!char.IsDigit(character)) { allDigitsAfterFirst = false; }
        }

        return allDigitsAfterFirst;
    }

    // Documentation comments: each documents something, with known sections, Also: items with known keys, and
    // links that reach a declaration.
    private static void CheckDocs(
        PascalProgram program,
        DocumentationBibliography? bibliography,
        List<PascalDiagnostic> problems)
    {
        foreach (PascalDocComment stray in program.StrayDocs)
        {
            Add(stray.Token, "doc-placement", "This (** *) comment documents nothing: make it (* *).");
        }

        IEnumerable<PascalDocComment> docs = program.Declarations
            .Select(declaration => declaration.Doc)
            .Concat(program.Files.Select(file => file.Doc))
            .OfType<PascalDocComment>()
            .Distinct();

        HashSet<string>? declaredNames = null;
        string sections = string.Join(", ", PascalDocComment.Sections.Select(section => section + ":"));
        foreach (PascalDocComment doc in docs)
        {
            foreach ((int line, string name) in doc.UnknownSections)
            {
                problems.Add(new(
                    doc.Token.File,
                    line,
                    0,
                    0,
                    IsError: false,
                    "doc-section",
                    $"'{name}:' is not a section: use {sections}"));
            }

            CheckAlso(program, ref declaredNames, bibliography, doc, problems);

            foreach (PascalDocLink link in doc.Links)
            {
                if (program.FindLink(link.Target) is not null) { continue; }
                problems.Add(new(
                    doc.Token.File,
                    link.Line,
                    link.Column,
                    link.EndColumn,
                    IsError: false,
                    "link",
                    $"No declaration is named '{link.Target}'."));
            }
        }

        foreach ((string name, List<PascalDeclaration> owners) in program.OldNames.Where(pair => pair.Value.Count > 1))
        {
            PascalToken at = owners[1].Doc?.Token ?? owners[1].Token;
            Add(at, "also", $"The historical name {name} is {owners[0].QualifiedName}'s too: give it to one.");
        }

        void Add(PascalToken token, string rule, string message) => problems.Add(Diagnostic(token, rule, message));
    }

    private static void CheckAlso(
        PascalProgram program,
        ref HashSet<string>? declaredNames,
        DocumentationBibliography? bibliography,
        PascalDocComment doc,
        List<PascalDiagnostic> problems)
    {
        HashSet<string> given = [with(StringComparer.OrdinalIgnoreCase)];
        foreach ((string item, DocumentationAlso? also) in doc.Also)
        {
            if (also is not null && !given.Add(also.Name))
            {
                Add($"The historical name {also.Name} is given twice: give its documents in one item.");
            }

            if (also is null)
            {
                Add($"Write the historical name '{item}' as NAME (KEYS), such as GENLDC (UCSD20).");
                continue;
            }

            if (also.Sources.Count == 0)
            {
                Add($"Give the documents that call it {also.Name}, by their keys.");
            }

            if (bibliography is not null)
            {
                foreach (string key in also.Sources)
                {
                    if (bibliography.Find(key) is null)
                    {
                        Add($"'{key}' is not a document in the bibliography (docs/Bibliography.md).");
                    }
                }
            }

            // A use of a reserved word or standard identifier would otherwise find the declaration that gives it.
            if (PascalNames.IsKeyword(also.Name) || PascalNames.IsLaterKeyword(also.Name) || PascalNames.IsStandard(also.Name))
            {
                Add($"The historical name {also.Name} is Pascal's own: give it in prose.");
            }

            if (declaredNames is null)
            {
                declaredNames = new HashSet<string>(program.Declarations.Count, StringComparer.OrdinalIgnoreCase);
                foreach (PascalDeclaration declaration in program.Declarations)
                {
                    declaredNames.Add(declaration.Name);
                }
            }

            if (declaredNames.Contains(also.Name))
            {
                Add($"The historical name {also.Name} is a name the source declares: give it in prose.");
            }
        }

        void Add(string message) => problems.Add(Diagnostic(doc.Token, "also", message));
    }

    // A warning on a token, or on the opening of one that runs over lines.
    private static PascalDiagnostic Diagnostic(PascalToken token, string rule, string message) => new(
        token.File,
        token.Line,
        token.Column,
        token.Line == token.EndLine ? token.EndColumn : token.Column + 3,
        IsError: false,
        rule,
        message);
}
