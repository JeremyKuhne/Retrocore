// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal.Source;

/// <summary>
///  A program or unit, its main file with the files it includes: its scopes, declarations and the names it uses.
/// </summary>
public sealed partial class PascalProgram
{
    private readonly List<PascalToken> _tokens = [];
    private IReadOnlyList<string> _includeFolders = [];
    private readonly Dictionary<string, List<PascalDeclaration>> _oldNames = [with(StringComparer.Ordinal)];
    private Tuple<int, Dictionary<string, PascalSourceFile>>? _fileIndex;
    private Tuple<
        int,
        Dictionary<PascalToken, PascalDeclaration>,
        Dictionary<string, PascalDeclaration>,
        Dictionary<string, List<PascalDeclaration>>>? _declarationIndex;

    private Tuple<int, Dictionary<PascalToken, PascalReference>>? _referenceIndex;

    private PascalProgram(string root) => Root = root;

    /// <summary>
    ///  Gets the main file's path.
    /// </summary>
    public string Root { get; }

    /// <summary>
    ///  Gets the files, the main file first, then each included file in the order it is included.
    /// </summary>
    public List<PascalSourceFile> Files { get; } = [];

    /// <summary>
    ///  Gets the include directives.
    /// </summary>
    public List<PascalInclude> Includes { get; } = [];

    /// <summary>
    ///  Gets the outermost scope.
    /// </summary>
    public PascalScope Outer { get; } = new(parent: null, owner: null, isRecord: false);

    /// <summary>
    ///  Gets every scope, the outermost first.
    /// </summary>
    public List<PascalScope> Scopes { get; } = [];

    /// <summary>
    ///  Gets every declaration, in source order.
    /// </summary>
    public List<PascalDeclaration> Declarations { get; } = [];

    /// <summary>
    ///  Gets every name the source uses outside a declaration.
    /// </summary>
    public List<PascalReference> References { get; } = [];

    /// <summary>
    ///  Gets the documentation comments that document nothing: neither a file nor a declaration.
    /// </summary>
    public List<PascalDocComment> StrayDocs { get; } = [];

    /// <summary>
    ///  Analyzes a program from its main file, reading the files it includes from the same folder.
    /// </summary>
    /// <param name="root">The main file's path.</param>
    /// <param name="read">
    ///  Reads a file's text by path, or gives null when there is none: an open editor's text, or else the file's.
    /// </param>
    /// <returns>The program.</returns>
    public static PascalProgram Analyze(string root, Func<string, string?> read) => Analyze(root, read, []);

    /// <summary>
    ///  Analyzes a program from its main file, reading the files it includes from the same folder, or else from other
    ///  folders, in order.
    /// </summary>
    /// <param name="root">The main file's path.</param>
    /// <param name="read">
    ///  Reads a file's text by path, or gives null when there is none: an open editor's text, or else the file's.
    /// </param>
    /// <param name="includeFolders">
    ///  The folders to look in for an included file that isn't beside the file that includes it, such as the
    ///  system's globals beside SYSTEM.PASCAL's source.
    /// </param>
    /// <returns>The program.</returns>
    public static PascalProgram Analyze(string root, Func<string, string?> read, IReadOnlyList<string> includeFolders)
    {
        ArgumentNullException.ThrowIfNull(read);
        ArgumentNullException.ThrowIfNull(includeFolders);
        PascalProgram program = new(root) { _includeFolders = includeFolders };
        program.Scopes.Add(program.Outer);
        program.Read(root, read(root) ?? "", read, []);
        List<PascalToken> scanned =
        [
            .. program._tokens.Where(token => !token.IsComment || token.Kind == PascalTokenKind.DocComment)
        ];

        new Scanner(program, scanned).Run();
        program.IndexOldNames();
        program.EnsureIndexes();
        return program;
    }

    /// <summary>
    ///  Gets whether a source is a program's main file: its first word, after comments, is <c>PROGRAM</c>,
    ///  <c>UNIT</c> or <c>SEPARATE</c>.
    /// </summary>
    /// <param name="text">The source's text.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsMainFile(string text)
    {
        ArgumentNullException.ThrowIfNull(text);
        int index = 0;
        while (index < text.Length)
        {
            char character = text[index];
            if (char.IsWhiteSpace(character))
            {
                index++;
                continue;
            }

            if (character == '(' && index + 1 < text.Length && text[index + 1] == '*')
            {
                int close = text.IndexOf("*)", index + 2, StringComparison.Ordinal);
                if (close < 0) { return false; }
                index = close + 2;
                continue;
            }

            if (character == '{')
            {
                int close = text.IndexOf('}', index + 1);
                if (close < 0) { return false; }
                index = close + 1;
                continue;
            }

            if (!char.IsLetter(character)) { return false; }

            int start = index;
            while (index < text.Length && (char.IsLetterOrDigit(text[index]) || text[index] == '_'))
            {
                index++;
            }

            ReadOnlySpan<char> word = text.AsSpan(start, index - start);
            Span<char> keyBuffer = stackalloc char[PascalNames.Significant];
            if (PascalNames.TryWriteKey(word, keyBuffer, out int keyLength, out _))
            {
                return keyBuffer[..keyLength] is "PROGRAM" or "UNIT" or "SEPARATE";
            }

            return PascalNames.Key(word.ToString()) is "PROGRAM" or "UNIT" or "SEPARATE";
        }

        return false;
    }

    /// <summary>
    ///  Gets a file of the program by path.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The file, or null.</returns>
    public PascalSourceFile? File(string path)
    {
        Dictionary<string, PascalSourceFile> byPath = EnsureFileIndex();
        return path is not null && byPath.TryGetValue(path, out PascalSourceFile? file) ? file : null;
    }

    /// <summary>
    ///  Gets the token at a position in a file.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="line">The line, from 0.</param>
    /// <param name="column">The column, from 0.</param>
    /// <returns>The token, or null.</returns>
    public PascalToken? TokenAt(string path, int line, int column)
    {
        // Where one token ends and the next starts, as in "First.Value", the one that starts there.
        if (File(path) is not { Tokens: { Count: > 0 } tokens }) { return null; }

        int low = 0;
        int high = tokens.Count;
        while (low < high)
        {
            int middle = low + ((high - low) >> 1);
            PascalToken candidate = tokens[middle];
            if (candidate.EndLine < line || (candidate.EndLine == line && candidate.EndColumn < column))
            {
                low = middle + 1;
            }
            else
            {
                high = middle;
            }
        }

        PascalToken? containing = null;
        for (int index = low; index < tokens.Count; index++)
        {
            PascalToken token = tokens[index];
            if (token.Line > line || (token.Line == line && token.Column > column)) { break; }
            if (!token.Contains(line, column)) { continue; }
            if (token.EndLine != line || token.EndColumn != column) { return token; }
            containing ??= token;
        }

        return containing;
    }

    /// <summary>
    ///  Finds the declaration a name at a position means: the one it declares, or the one it refers to, by its current
    ///  name or a historical one.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="line">The line, from 0.</param>
    /// <param name="column">The column, from 0.</param>
    /// <returns>The declaration and whether the name is a historical one; null when there is none.</returns>
    public (PascalDeclaration Declaration, bool Historical)? DeclarationAt(string path, int line, int column)
    {
        if (TokenAt(path, line, column) is not { Kind: PascalTokenKind.Identifier } token) { return null; }
        if (EnsureDeclarationIndexes().Item2.TryGetValue(token, out PascalDeclaration? declared))
        {
            return (declared, false);
        }

        return EnsureReferenceIndex().TryGetValue(token, out PascalReference? used) ? Resolve(used) : null;
    }

    /// <summary>
    ///  Finds what a name used in the source means.
    /// </summary>
    /// <param name="reference">The name.</param>
    /// <returns>The declaration and whether the name is a historical one; null when there is none.</returns>
    public (PascalDeclaration Declaration, bool Historical)? Resolve(PascalReference reference)
    {
        ArgumentNullException.ThrowIfNull(reference);
        PascalDeclaration? found = reference.AfterDot ? null : reference.Scope.Find(reference.Token.Text);

        // A field: after a ".", or inside a WITH, whose record the scan does not follow; any record's field of that
        // name. Elsewhere a bare name is never a field.
        if (found is null && (reference.AfterDot || reference.InWith))
        {
            Dictionary<string, PascalDeclaration> fields = EnsureDeclarationIndexes().Item3;
            Span<char> keyBuffer = stackalloc char[PascalNames.Significant];
            if (PascalNames.TryWriteKey(reference.Token.Text, keyBuffer, out int keyLength, out _))
            {
                Dictionary<string, PascalDeclaration>.AlternateLookup<ReadOnlySpan<char>> fieldLookup =
                    fields.GetAlternateLookup<ReadOnlySpan<char>>();

                fieldLookup.TryGetValue(keyBuffer[..keyLength], out found);
            }
            else
            {
                fields.TryGetValue(PascalNames.Key(reference.Token.Text), out found);
            }
        }

        if (found is not null) { return (found, false); }

        // Pascal's own names are never historical ones, whatever a comment says.
        if (PascalNames.IsStandard(reference.Token.Text)
            || PascalNames.IsKeyword(reference.Token.Text)
            || PascalNames.IsLaterKeyword(reference.Token.Text))
        {
            return null;
        }

        return OldName(reference.Token.Text) is { } old ? (old, true) : null;
    }

    /// <summary>
    ///  Finds the declaration a historical name belongs to.
    /// </summary>
    /// <param name="name">The historical name.</param>
    /// <returns>The declaration, or null when no declaration, or more than one, gives it.</returns>
    public PascalDeclaration? OldName(string name) =>
        _oldNames.TryGetValue(name.ToUpperInvariant(), out List<PascalDeclaration>? owners) && owners.Count == 1
            ? owners[0]
            : null;

    /// <summary>
    ///  Gets the declarations that give each historical name.
    /// </summary>
    public IReadOnlyDictionary<string, List<PascalDeclaration>> OldNames => _oldNames;

    /// <summary>
    ///  Finds a declaration a link names: a name, or one qualified by the routines and records it is in
    ///  (<c>Outer.Inner</c>), or a historical name.
    /// </summary>
    /// <param name="target">The link's target.</param>
    /// <returns>The declaration, or null.</returns>
    public PascalDeclaration? FindLink(string target)
    {
        ArgumentNullException.ThrowIfNull(target);
        Dictionary<string, List<PascalDeclaration>> byKey = EnsureDeclarationIndexes().Item4;
        int lastDot = target.LastIndexOf('.');
        if (lastDot < 0)
        {
            Span<char> keyBuffer = stackalloc char[PascalNames.Significant];
            if (PascalNames.TryWriteKey(target, keyBuffer, out int keyLength, out _))
            {
                Dictionary<string, List<PascalDeclaration>>.AlternateLookup<ReadOnlySpan<char>> lookup =
                    byKey.GetAlternateLookup<ReadOnlySpan<char>>();

                if (lookup.TryGetValue(keyBuffer[..keyLength], out List<PascalDeclaration>? matches) && matches.Count > 0)
                {
                    return matches[0];
                }
            }
            else if (byKey.TryGetValue(PascalNames.Key(target), out List<PascalDeclaration>? matches)
                && matches.Count > 0)
            {
                return matches[0];
            }

            return OldName(target);
        }

        string[] parts = target.Split('.');
        string key = PascalNames.Key(parts[^1]);
        if (!byKey.TryGetValue(key, out List<PascalDeclaration>? candidates))
        {
            return null;
        }

        string path = string.Join('.', parts[..^1].Select(PascalNames.Key));
        foreach (PascalDeclaration declaration in candidates)
        {
            string full = declaration.Scope.PathKey;
            if (full == path
                || (full.Length > path.Length
                    && full[full.Length - path.Length - 1] == '.'
                    && full.EndsWith(path, StringComparison.Ordinal)))
            {
                return declaration;
            }
        }

        return null;
    }

    /// <summary>
    ///  Tests whether a token is the name token of a declaration in this program.
    /// </summary>
    /// <param name="token">The token to check.</param>
    /// <returns>Whether a declaration owns it.</returns>
    internal bool IsDeclaredToken(PascalToken token) => EnsureDeclarationIndexes().Item2.ContainsKey(token);

    /// <summary>
    ///  Looks up the reference recorded for an identifier token.
    /// </summary>
    /// <param name="token">The identifier token.</param>
    /// <param name="reference">Receives the reference when found.</param>
    /// <returns>Whether the token is a recorded reference.</returns>
    internal bool TryGetReference(PascalToken token, out PascalReference? reference) =>
        EnsureReferenceIndex().TryGetValue(token, out reference);

    private void Read(string path, string text, Func<string, string?> read, HashSet<string> reading)
    {
        string[] lines = PascalLexer.Lines(text);
        List<PascalToken> tokens = PascalLexer.Tokenize(lines, path);
        PascalSourceFile file = new(path, text, tokens, lines);
        Files.Add(file);
        reading.Add(path.ToUpperInvariant());

        // The file's own documentation: its first (** *), after any ordinary comments and options, with a blank line or
        // the end after it.
        PascalToken? fileDoc = null;
        int first = tokens.FindIndex(token => !token.IsComment || token.Kind == PascalTokenKind.DocComment);
        if (first >= 0 && tokens[first].Kind == PascalTokenKind.DocComment)
        {
            bool blankAfter = first + 1 == tokens.Count || tokens[first + 1].Line > tokens[first].EndLine + 1;
            if (blankAfter)
            {
                fileDoc = tokens[first];
                file.Doc = PascalDocComment.Parse(fileDoc);
            }
        }

        foreach (PascalToken token in tokens)
        {
            if (token == fileDoc) { continue; }
            bool option = token.Kind is PascalTokenKind.Option or PascalTokenKind.BraceComment;
            if (option && IncludeName(token.Text) is { } name)
            {
                string? found = _includeFolders
                    .Prepend(System.IO.Path.GetDirectoryName(path) ?? "")
                    .Select(folder => Locate(folder, name, read))
                    .FirstOrDefault(located => located is not null);

                Includes.Add(new(token, name, found));
                if (found is not null && !reading.Contains(found.ToUpperInvariant()) && read(found) is { } included)
                {
                    Read(found, included, read, reading);
                }

                continue;
            }

            _tokens.Add(token);
        }

        reading.Remove(path.ToUpperInvariant());
    }

    // The name an include option gives, without its volume: (*$I NAME*), (*$I VOL:NAME.TEXT*) or {$I NAME}, not
    // (*$I+*) or (*$I-*).
    private static string? IncludeName(string text)
    {
        // An option still being typed has no "*)" or "}" yet.
        string body;
        if (text.StartsWith("{$", StringComparison.Ordinal))
        {
            body = text.EndsWith('}') && text.Length >= 3 ? text[2..^1] : text[2..];
        }
        else if (text.StartsWith("(*$", StringComparison.Ordinal))
        {
            body = text.EndsWith("*)", StringComparison.Ordinal) && text.Length >= 5 ? text[3..^2] : text[3..];
        }
        else
        {
            return null;
        }

        body = body.Trim();
        if (body.Length < 2 || char.ToUpperInvariant(body[0]) != 'I' || body[1] is '+' or '-' or ',') { return null; }
        // A name ends at a blank: an option still being typed has the rest of the text after it.
        string name = body[1..].Trim();
        int blank = name.IndexOfAny([' ', '\t', '\n']);
        name = blank >= 0 ? name[..blank] : name;
        int colon = name.IndexOf(':');
        name = colon >= 0 ? name[(colon + 1)..] : name;
        return name.Length > 0 ? name : null;
    }

    // Finds an included file in a folder, its case left out, with .TEXT added when the name has no dot.
    private static string? Locate(string folder, string name, Func<string, string?> read)
    {
        string wanted = name.Contains('.', StringComparison.Ordinal) ? name : name + ".TEXT";
        string direct = System.IO.Path.Join(folder, wanted);
        if (read(direct) is not null) { return direct; }
        try
        {
            if (Directory.Exists(folder))
            {
                foreach (string candidate in Directory.EnumerateFiles(folder))
                {
                    string candidateName = System.IO.Path.GetFileName(candidate);
                    if (string.Equals(candidateName, wanted, StringComparison.OrdinalIgnoreCase))
                    {
                        return candidate;
                    }
                }
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // A folder that can't be listed has no include to find.
        }

        return null;
    }

    private void IndexOldNames()
    {
        foreach (PascalDeclaration declaration in Declarations)
        {
            if (declaration.Doc is not { } doc) { continue; }
            foreach ((_, Documentation.DocumentationAlso? also) in doc.Also)
            {
                if (also is null) { continue; }
                string name = also.Name.ToUpperInvariant();
                if (!_oldNames.TryGetValue(name, out List<PascalDeclaration>? owners))
                {
                    _oldNames[name] = owners = [];
                }

                if (!owners.Contains(declaration)) { owners.Add(declaration); }
            }
        }
    }

    private void EnsureIndexes()
    {
        _ = EnsureFileIndex();
        _ = EnsureDeclarationIndexes();
        _ = EnsureReferenceIndex();
        foreach (PascalScope scope in Scopes)
        {
            scope.WarmIndexes();
        }
    }

    private Dictionary<string, PascalSourceFile> EnsureFileIndex()
    {
        int count = Files.Count;
        Tuple<int, Dictionary<string, PascalSourceFile>>? current = Volatile.Read(ref _fileIndex);
        if (current is not null && current.Item1 == count)
        {
            return current.Item2;
        }

        Dictionary<string, PascalSourceFile> byPath = [with(count, StringComparer.OrdinalIgnoreCase)];
        for (int index = 0; index < count; index++)
        {
            PascalSourceFile file = Files[index];
            byPath.TryAdd(file.Path, file);
        }

        Volatile.Write(ref _fileIndex, Tuple.Create(count, byPath));
        return byPath;
    }

    private Tuple<
        int,
        Dictionary<PascalToken, PascalDeclaration>,
        Dictionary<string, PascalDeclaration>,
        Dictionary<string, List<PascalDeclaration>>> EnsureDeclarationIndexes()
    {
        int count = Declarations.Count;
        Tuple<
            int,
            Dictionary<PascalToken, PascalDeclaration>,
            Dictionary<string, PascalDeclaration>,
            Dictionary<string, List<PascalDeclaration>>>? current = Volatile.Read(ref _declarationIndex);

        if (current is not null && current.Item1 == count)
        {
            return current;
        }

        Dictionary<PascalToken, PascalDeclaration> byToken = [with(count)];
        Dictionary<string, PascalDeclaration> fields = [with(StringComparer.Ordinal)];
        Dictionary<string, List<PascalDeclaration>> byKey = [with(count, StringComparer.Ordinal)];
        for (int index = 0; index < count; index++)
        {
            PascalDeclaration declaration = Declarations[index];
            byToken.TryAdd(declaration.Token, declaration);
            if (declaration.Kind == PascalDeclarationKind.Field)
            {
                fields.TryAdd(declaration.Key, declaration);
            }

            if (!byKey.TryGetValue(declaration.Key, out List<PascalDeclaration>? list))
            {
                byKey[declaration.Key] = list = [];
            }

            list.Add(declaration);
        }

        Tuple<
            int,
            Dictionary<PascalToken, PascalDeclaration>,
            Dictionary<string, PascalDeclaration>,
            Dictionary<string, List<PascalDeclaration>>> snapshot = Tuple.Create(count, byToken, fields, byKey);

        Volatile.Write(ref _declarationIndex, snapshot);
        return snapshot;
    }

    private Dictionary<PascalToken, PascalReference> EnsureReferenceIndex()
    {
        int count = References.Count;
        Tuple<int, Dictionary<PascalToken, PascalReference>>? current = Volatile.Read(ref _referenceIndex);
        if (current is not null && current.Item1 == count)
        {
            return current.Item2;
        }

        Dictionary<PascalToken, PascalReference> byToken = [with(count)];
        for (int index = 0; index < count; index++)
        {
            PascalReference reference = References[index];
            byToken.TryAdd(reference.Token, reference);
        }

        Volatile.Write(ref _referenceIndex, Tuple.Create(count, byToken));
        return byToken;
    }
}
