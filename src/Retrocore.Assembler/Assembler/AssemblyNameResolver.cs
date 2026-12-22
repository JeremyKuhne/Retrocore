// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Isa;

namespace Retrocore.Assembler;

/// <summary>
///  Collects lexical definitions before translating references into one compiler namespace.
/// </summary>
internal sealed partial class AssemblyNameResolver
{
    private readonly AssemblyProject _source;
    private readonly List<AssemblyError> _errors;
    private readonly Site[] _sites;
    private readonly string?[] _definitions;
    private readonly Scope _root = new(parent: null, name: "", opening: -1, procedure: false);
    private readonly string _privatePrefix;
    private readonly Dictionary<string, (int Start, int End, long? FixedSize, bool Contiguous)> _sizes = [with(StringComparer.Ordinal)];

    // Statements that define each label, for .sizeof on a label: the size of the statement on its line.
    private readonly Dictionary<string, int> _labelLines = [with(StringComparer.Ordinal)];
    private Dictionary<string, int>? _labelSizes;
    private Dictionary<string, int>? _scopeOffsets;
    private CancellationToken _cancellation;
    private List<Using> _usings = [];
    private readonly HashSet<(int Index, string Name)> _ambiguous = [];

    private AssemblyNameResolver(AssemblyProject source, List<AssemblyError> errors, CancellationToken cancellation)
    {
        _source = source;
        _errors = errors;
        _cancellation = cancellation;
        _sites = new Site[source.Statements.Count];
        _definitions = new string?[source.Statements.Count];
        _privatePrefix = "__retro_scope_";
        while (Mentions(source, _privatePrefix)) { _privatePrefix += "_"; }
    }

    /// <summary>
    ///  Gets the lowered project without changing caller-owned nodes.
    /// </summary>
    internal AssemblyProject Project { get; private set; } = new();

    /// <summary>
    ///  Gets bindings from plain export names to resolved compiler symbol names.
    /// </summary>
    internal Dictionary<string, string> Exports { get; } = [with(StringComparer.Ordinal)];

    /// <summary>
    ///  Detects name-resolution syntax during the compiler's existing declaration-count scan.
    /// </summary>
    /// <param name="node">The original statement.</param>
    /// <returns>Whether a resolution pass is necessary.</returns>
    internal static bool RequiresResolution(AssemblyStatement node)
    {
        return IsScopeDirective(node.Kind)
            || node.Kind == AssemblyStatementKind.Using
            || (node.Label is { Length: > 0 } name && name[0] is '@' or ':')
            || (node.Operand.MayReferenceScopes && HasScopedReference(node.Operand.Memory));
    }

    private static readonly AssemblyOperand s_emptyOperand = new("");

    /// <summary>
    ///  Determines whether an operand uses <c>.sizeof</c> of a name the preprocessor left for the resolver: a scope,
    ///  a procedure or a label, whose size is known only once the program is assembled.
    /// </summary>
    /// <param name="text">The operand text.</param>
    /// <returns>Whether the operand contains a <c>.sizeof</c> reference.</returns>
    internal static bool HasSizeReference(ReadOnlyMemory<char> text)
    {
        if (text.Span.IndexOf('.') < 0) { return false; }
        AssemblyNameReferences references = new(text);
        while (references.MoveNext())
        {
            if (references.Current.Span.Equals(".sizeof", StringComparison.OrdinalIgnoreCase)) { return true; }
        }

        return false;
    }

    private static bool HasScopedReference(ReadOnlyMemory<char> text)
    {
        AssemblyNameReferences references = new(text);
        while (references.MoveNext())
        {
            ReadOnlySpan<char> token = references.Current.Span;
            if (token[0] is '@' or ':' || token.IndexOf("::") >= 0) { return true; }
            if (token.Equals(".sizeof", StringComparison.OrdinalIgnoreCase)) { return true; }
        }

        return false;
    }

    /// <summary>
    ///  Collects all definitions, then resolves the source-ordered stream.
    /// </summary>
    /// <param name="source">The original editable model.</param>
    /// <param name="options">CPU defaults.</param>
    /// <param name="sets">The existing opcode maps.</param>
    /// <param name="errors">Receives structural and reference errors.</param>
    /// <param name="cancellationToken">Cancellation.</param>
    /// <returns>The lowered stream and public-name mappings.</returns>
    internal static AssemblyNameResolver Resolve(
        AssemblyProject source,
        AssemblyOptions options,
        IReadOnlyDictionary<string, InstructionSet> sets,
        List<AssemblyError> errors,
        CancellationToken cancellationToken)
    {
        AssemblyNameResolver resolver = new(source, errors, cancellationToken);
        resolver.Collect();
        resolver.Lower(options, sets);
        return resolver;
    }

    /// <summary>
    ///  Removes symbols named through private unnamed labels, anonymous scopes or anonymous cheap-local contexts,
    ///  and restores original syntax for immutable source mappings.
    /// </summary>
    /// <param name="image">Successful transient compiler output.</param>
    internal void Publish(AssemblyImage image)
    {
        List<string>? hidden = null;
        foreach (string name in image.Symbols.Keys)
        {
            if (name.Contains(_privatePrefix, StringComparison.Ordinal))
            {
                (hidden ??= []).Add(name);
            }
        }

        if (hidden is not null)
        {
            foreach (string name in hidden) { image.Symbols.Remove(name); }
        }

        image.Project = _source;
        image.SymbolExports = new(Exports.Values, StringComparer.Ordinal);
        image.Information = UnusedUsings();
        image.Usings = _usings.Count == 0 ? null : [.. _usings.Select(Published)];
    }

    // The directives from one in effect down to, but not including, the one in effect again, end at a statement.
    private static void EndUsings(Using? from, Using? to, int index)
    {
        for (Using? directive = from; directive is not null && !ReferenceEquals(directive, to); directive = directive.Next)
        {
            if (directive.End < 0) { directive.End = index; }
        }
    }

    // A .using as the result reports it. One a macro gives applies from the invoking line unless its extent ends
    // inside the same expansion, as when the expansion opens and closes the scope it is in.
    private AssemblyUsing Published(Using directive)
    {
        AssemblyLocation? location = _source.Statements[directive.Index].Location;
        bool atInvocation = true;
        AssemblyLocation? end = directive.End < 0 ? null : _source.Statements[directive.End].Location;
        if (location is { IsMacroExpansion: true } && end is { IsMacroExpansion: true })
        {
            atInvocation = !SameLocation(Invocation(end), Invocation(location));
        }

        return new(location, directive.Names, atInvocation);
    }

    private static AssemblyLocation Invocation(AssemblyLocation location)
    {
        while (location.IsMacroExpansion && location.ExpandedFrom is { } from) { location = from; }
        return location;
    }

    private static bool SameLocation(AssemblyLocation first, AssemblyLocation second) =>
        first.Line == second.Line && first.Column == second.Column && string.Equals(first.Path, second.Path, StringComparison.Ordinal);

    private static bool Mentions(AssemblyProject source, string prefix)
    {
        foreach (AssemblyStatement node in source.Statements)
        {
            if (node.Label?.StartsWith(prefix, StringComparison.Ordinal) == true
                || node.Operand.Memory.Span.IndexOf(prefix.AsSpan(), StringComparison.Ordinal) >= 0)
            {
                return true;
            }
        }

        return false;
    }

    private void Collect()
    {
        Scope scope = _root;
        AssemblyDialect dialect = AssemblyDialect.Native;
        int anonymous = 0;
        int contexts = 0;
        List<(int Index, string Name)> unnamed = [];
        HashSet<string> defined = [with(StringComparer.Ordinal)];

        // As in ca65, one cheap-local context spans scopes: the first definition of an ordinary symbol starts a
        // context, entering a scope keeps it, and leaving a scope or switching dialect starts an anonymous one.
        string cheap = "";
        string FreshContext() => $"{_privatePrefix}cheap_{++contexts}";

        // The scope a .dum opened in, while its storage map is open. A scope whose end falls in a map it opened,
        // or that a map opened outside ends inside, has its ends in two address spaces, so it has no one size.
        Scope? dummy = null;

        // A .using applies to the end of its scope, or of its file at file level: each scope opened, and each
        // file included, starts from the directives in effect where it opens and gives them back where it ends.
        Using? usings = null;
        List<Using> directives = [];
        Stack<Using?> scopeUsings = [];
        Stack<(Using? Usings, int Depth)> files = [];
        List<(int Index, bool Enter)> marks = FileMarks();
        int mark = 0;

        for (int index = 0; index < _source.Statements.Count; index++)
        {
            _cancellation.ThrowIfCancellationRequested();
            AssemblyStatement node = _source.Statements[index];
            // Each file the preprocessor read, top-level or included, starts with no .using and gives back the
            // ones in effect where it was included when it ends.
            for (; mark < marks.Count && marks[mark].Index <= index; mark++)
            {
                if (marks[mark].Enter)
                {
                    files.Push((usings, scopeUsings.Count));
                    usings = null;
                }
                else if (files.Count != 0)
                {
                    // A file that closed scopes it did not open has already given back their .using directives.
                    (Using? saved, int depth) = files.Pop();
                    if (scopeUsings.Count >= depth)
                    {
                        EndUsings(usings, saved, index);
                        usings = saved;
                    }
                }
            }

            // An .org only moves forward, filling the gap, so like .align it keeps one run of addresses.
            if (node.Kind is AssemblyStatementKind.Section or AssemblyStatementKind.LogicalOrigin)
            {
                for (Scope? enclosing = scope; enclosing is not null; enclosing = enclosing.Parent)
                {
                    enclosing.Contiguous = false;
                }
            }
            else if (node.Kind == AssemblyStatementKind.DummyStart)
            {
                dummy = scope;
            }
            else if (node.Kind == AssemblyStatementKind.DummyEnd && dummy is not null)
            {
                for (Scope? enclosing = scope; enclosing is not null && !Encloses(enclosing, dummy); enclosing = enclosing.Parent)
                {
                    enclosing.Contiguous = false;
                }

                dummy = null;
            }

            if (index != 0 && node.Dialect != dialect)
            {
                unnamed = [];
                cheap = FreshContext();
            }

            dialect = node.Dialect;
            if (node.Kind == AssemblyStatementKind.Using)
            {
                // The directive's own line is outside its extent.
                _sites[index] = new(scope, cheap, unnamed, usings);
                if (UsingNames(node, index) is { } names)
                {
                    usings = new(usings, index, scope, names);
                    directives.Add(usings);
                }

                continue;
            }

            if (node.Kind is AssemblyStatementKind.Procedure or AssemblyStatementKind.Scope)
            {
                bool procedure = node.Kind == AssemblyStatementKind.Procedure;
                string name = node.Operand.Text.Trim();

                // ".scope Name continued" goes on with a scope this one already opened and closed.
                if (!procedure && AssemblySyntax.ContinuedScope(name) is { } continuedName)
                {
                    _sites[index] = new(scope, cheap, unnamed, usings);
                    if (node.Label is not null
                        || !scope.Children.TryGetValue(continuedName, out Scope? continued)
                        || continued.Procedure)
                    {
                        string message = node.Label is not null
                            ? "A scope requires an unqualified name; .proc requires a name and neither takes a label."
                            : $"No .scope {continuedName} here to continue: it must be opened earlier, in the same scope.";

                        _errors.Add(new(index, message));
                        _definitions[index] = scope.Qualify($"{_privatePrefix}continued_{index}");
                        scope = new(scope, $"{_privatePrefix}continued_{index}", index, procedure: false);
                        scopeUsings.Push(usings);
                        continue;
                    }

                    // The scope is in pieces now, so it has no one size.
                    continued.Contiguous = false;
                    continued.Pieces++;
                    _definitions[index] = continued.Qualify($"{_privatePrefix}continued_{index}");
                    scope = continued;
                    scopeUsings.Push(usings);
                    continue;
                }

                if (node.Label is not null || (name.Length == 0 ? procedure : !AssemblySyntax.IsPlainIdentifier(name)))
                {
                    _errors.Add(new(index, "A scope requires an unqualified name; .proc requires a name and neither takes a label."));
                }
                else
                {
                    if (name.Length == 0)
                    {
                        name = $"{_privatePrefix}anonymous_{index}";
                    }
                    else if (scope.Children.ContainsKey(name))
                    {
                        _errors.Add(new(index, $"Duplicate scope '{name}'."));
                    }

                    if (procedure)
                    {
                        scope.Definitions.Add(name);
                        string entry = scope.Qualify(name);
                        _definitions[index] = entry;
                        if (defined.Add(entry)) { cheap = entry; }
                    }
                    else
                    {
                        _definitions[index] = scope.Qualify($"{name}::{_privatePrefix}start");
                    }

                    _sites[index] = new(scope, cheap, unnamed, usings);
                    Scope child = new(scope, name, index, procedure);
                    scope.Children[name] = child;
                    scope = child;
                    scopeUsings.Push(usings);
                    continue;
                }
            }
            else if (node.Kind is AssemblyStatementKind.EndProcedure or AssemblyStatementKind.EndScope)
            {
                _sites[index] = new(scope, cheap, unnamed, usings);
                if (scope.Parent is null || scope.Procedure != (node.Kind == AssemblyStatementKind.EndProcedure))
                {
                    _errors.Add(new(index, "Scope terminator does not match an open .proc or .scope."));
                }
                else
                {
                    if (node.Operand.Memory.Length != 0 || node.Label is not null)
                    {
                        _errors.Add(new(index, "A scope terminator takes no operand or label."));
                    }

                    if (dummy is not null && Encloses(scope, dummy)) { scope.Contiguous = false; }

                    // Each later piece of a continued scope ends with its own label.
                    string end = scope.Qualify(scope.Pieces == 0 ? $"{_privatePrefix}end" : $"{_privatePrefix}end_{index}");
                    _definitions[index] = end;
                    _sizes[scope.Prefix] = (scope.Opening, index, _source.Statements[scope.Opening].TypeSize, scope.Contiguous);

                    scope = scope.Parent;
                    cheap = FreshContext();
                    if (scopeUsings.Count != 0)
                    {
                        Using? restored = scopeUsings.Pop();
                        EndUsings(usings, restored, index);
                        usings = restored;
                    }
                }

                continue;
            }
            else if (node.Label is { } label)
            {
                if (label == ":")
                {
                    string name = scope.Qualify($"{_privatePrefix}label_{++anonymous}");
                    _definitions[index] = name;
                    unnamed.Add((index, name));
                }
                else if (label[0] == '@')
                {
                    _definitions[index] = QualifyCheap(cheap, label);
                }
                else
                {
                    // Symbols and scopes occupy separate namespaces, so a scope may share a symbol's name.
                    scope.Definitions.Add(label);
                    string qualified = scope.Qualify(label);
                    _definitions[index] = qualified;
                    if (defined.Add(qualified)) { cheap = qualified; }
                }
            }

            _sites[index] = new(scope, cheap, unnamed, usings);
            if (_definitions[index] is { } sized && node.Label is not (null or ":") && HasSize(node.Kind))
            {
                _labelLines.TryAdd(sized, index);
            }
        }

        while (scope.Parent is not null)
        {
            _errors.Add(new(scope.Opening, "Unterminated .proc or .scope."));
            scope = scope.Parent;
        }

        ResolveUsings(directives);
    }

    private void Lower(AssemblyOptions options, IReadOnlyDictionary<string, InstructionSet> sets)
    {
        AssemblyProject project = new(_source.Statements.Count)
        {
            InitialSection = _source.InitialSection,
            SymbolAliases = _source.SymbolAliases,
            MerlinOutput = _source.MerlinOutput,
            Ca65ZeroPageImports = _source.Ca65ZeroPageImports,
            MemoryRegions = _source.MemoryRegions,
            LinkerSymbols = _source.LinkerSymbols
        };

        foreach (AssemblySource source in _source.Sources) { project.Sources.Add(source); }
        if (_source.DeclaredSections is { } sections)
        {
            foreach (AssemblySectionDefinition section in sections) { project.SectionDefinitions.Add(section); }
        }

        sets.TryGetValue(options.Cpu, out InstructionSet? codes);
        foreach (AssemblyStatement node in _source.Statements)
        {
            if (node.Kind == AssemblyStatementKind.Cpu
                && node.Label is null
                && AssemblyCompiler.TryCpu(node.Operand.Text, sets, out InstructionSet? first))
            {
                if (AssemblyCompiler.SelectsInitialInstructionSet(node.Dialect)) { codes = first; }
                break;
            }
        }

        for (int index = 0; index < _source.Statements.Count; index++)
        {
            _cancellation.ThrowIfCancellationRequested();
            AssemblyStatement node = _source.Statements[index];
            AssemblyStatementKind kind = node.Kind;
            ReadOnlyMemory<char> operation = node.OperationMemory;
            AssemblyOperand operand = node.Operand;
            bool opensScope = false;
            if (kind == AssemblyStatementKind.Cpu)
            {
                if (AssemblyCompiler.TryCpu(operand.Text, sets, out InstructionSet? selected))
                {
                    codes = selected;
                }
            }
            else if (IsScopeDirective(kind) || kind == AssemblyStatementKind.Using)
            {
                opensScope = kind == AssemblyStatementKind.Scope;
                kind = AssemblyStatementKind.Label;
                operation = default;
                operand = s_emptyOperand;
            }
            else if (kind == AssemblyStatementKind.Export)
            {
                try
                {
                    foreach (ReadOnlyMemory<char> name in new AssemblyOperands(operand.Memory, index))
                    {
                        if (!AssemblySyntax.IsPlainIdentifier(name.Span)) { continue; }
                        string exported = name.ToString();
                        Exports.TryAdd(exported, ResolveName(exported, _sites[index], index, usings: false));
                    }
                }
                catch (AssemblyError error)
                {
                    _errors.Add(error);
                }
            }
            else
            {
                operand = Rewrite(node, _sites[index], index, codes);
            }

            project.Statements.Add(new(kind, operation, operand, _definitions[index])
            {
                Location = node.Location,
                WidthPolicy = node.WidthPolicy,
                Dialect = node.Dialect,
                Ca65SectionAddressSize = node.Ca65SectionAddressSize,
                Ca65StatusSet = node.Ca65StatusSet,
                OpensScope = opensScope
            });
        }

        if (_labelSizes is not null)
        {
            project.LabelSizes ??= [with(StringComparer.Ordinal)];
            foreach (KeyValuePair<string, int> pair in _labelSizes) { project.LabelSizes[pair.Key] = pair.Value; }
        }

        project.ScopeOffsets = _scopeOffsets;
        Project = project;
    }

    // Measure bytes in the section or dummy region, even when its run addresses wrap.
    private string SizeExpression((int Start, int End, long? FixedSize, bool Contiguous) scope)
    {
        if (!scope.Contiguous) { return ""; }
        if (scope.FixedSize is long size) { return size.ToString(CultureInfo.InvariantCulture); }

        string start = $"{_privatePrefix}offset_{scope.Start}";
        string end = $"{_privatePrefix}offset_{scope.End}";
        Dictionary<string, int> offsets = _scopeOffsets ??= [with(StringComparer.Ordinal)];
        offsets.TryAdd(start, scope.Start);
        offsets.TryAdd(end, scope.End);
        return $"({end}-{start})";
    }

    private static bool HasSize(AssemblyStatementKind kind) => kind switch
    {
        AssemblyStatementKind.Label => true,
        AssemblyStatementKind.Instruction => true,
        AssemblyStatementKind.Data => true,
        AssemblyStatementKind.Reserve => true,
        AssemblyStatementKind.Align => true,
        AssemblyStatementKind.Checksum => true,
        _ => false
    };

    // Whether a scope is another or one of its parents.
    private static bool Encloses(Scope outer, Scope inner)
    {
        for (Scope? scope = inner; scope is not null; scope = scope.Parent)
        {
            if (scope == outer) { return true; }
        }

        return false;
    }

    private static string QualifyCheap(string prefix, string name) => prefix.Length == 0 ? name : $"{prefix}::{name}";

    private static bool IsScopeDirective(AssemblyStatementKind kind) => kind switch
    {
        AssemblyStatementKind.Procedure => true,
        AssemblyStatementKind.EndProcedure => true,
        AssemblyStatementKind.Scope => true,
        AssemblyStatementKind.EndScope => true,
        _ => false
    };

    private string ResolveName(string name, Site site, int index, bool usings = true)
    {
        if (name.StartsWith("::", StringComparison.Ordinal)) { return name[2..]; }
        if (name[0] == '@') { return QualifyCheap(site.CheapPrefix, name); }
        int separator = name.IndexOf("::", StringComparison.Ordinal);
        if (separator < 0)
        {
            // Symbols resolve to the innermost scope that defines them anywhere, even later in source, then to the
            // scopes the .using directives in effect name.
            for (Scope? scope = site.Scope; scope is not null; scope = scope.Parent)
            {
                if (scope.Definitions.Contains(name)) { return scope.Qualify(name); }
            }

            return !usings || site.Usings is null ? name : FindUsed(name.AsSpan(), site, index) ?? name;
        }

        // As in ca65, a qualifying scope binds to one already opened at this point, so a later inner namespace
        // does not capture an earlier reference. Only without such a scope does a later one apply.
        string first = name[..separator];
        for (Scope? scope = site.Scope; scope is not null; scope = scope.Parent)
        {
            if (scope.Children.TryGetValue(first, out Scope? child) && child.Opening < index)
            {
                return scope.Qualify(name);
            }
        }

        for (Scope? scope = site.Scope; scope is not null; scope = scope.Parent)
        {
            if (scope.Children.ContainsKey(first)) { return scope.Qualify(name); }
        }

        return name;
    }

    // Resolves a span token without allocating a string when the token stays unchanged.
    private string? ResolveSpanIfChanged(ReadOnlySpan<char> token, Site site, int index)
    {
        if (token.StartsWith("::".AsSpan(), StringComparison.Ordinal)) { return token[2..].ToString(); }
        if (token[0] == '@')
        {
            if (site.CheapPrefix.Length == 0) { return null; }
#if NET
            return string.Concat(site.CheapPrefix, "::", token);
#else
            return site.CheapPrefix + "::" + token.ToString();
#endif
        }

        int separator = token.IndexOf("::".AsSpan(), StringComparison.Ordinal);
        if (separator < 0)
        {
            for (Scope? scope = site.Scope; scope is not null; scope = scope.Parent)
            {
                if (ContainsDefinition(scope.Definitions, token)) { return scope.QualifyIfScoped(token); }
            }

            if (site.Usings is null) { return null; }
            string? used = FindUsed(token, site, index);
            return used is not null && !token.Equals(used.AsSpan(), StringComparison.Ordinal) ? used : null;
        }

        ReadOnlySpan<char> first = token[..separator];
        for (Scope? scope = site.Scope; scope is not null; scope = scope.Parent)
        {
            if (TryGetChildScope(scope.Children, first, out Scope? child) && child is not null && child.Opening < index)
            {
                return scope.QualifyIfScoped(token);
            }
        }

        for (Scope? scope = site.Scope; scope is not null; scope = scope.Parent)
        {
            if (ContainsChildScope(scope.Children, first)) { return scope.QualifyIfScoped(token); }
        }

        return null;
    }

    private static bool ContainsDefinition(HashSet<string> definitions, ReadOnlySpan<char> token)
    {
#if NET
        return definitions.GetAlternateLookup<ReadOnlySpan<char>>().Contains(token);
#else
        return definitions.Contains(token.ToString());
#endif
    }

    private static bool TryGetChildScope(
        Dictionary<string, Scope> children,
        ReadOnlySpan<char> name,
        [MaybeNullWhen(returnValue: false)] out Scope? child)
    {
#if NET
        return children.GetAlternateLookup<ReadOnlySpan<char>>().TryGetValue(name, out child);
#else
        return children.TryGetValue(name.ToString(), out child);
#endif
    }

    private static bool ContainsChildScope(Dictionary<string, Scope> children, ReadOnlySpan<char> name)
    {
#if NET
        return children.GetAlternateLookup<ReadOnlySpan<char>>().ContainsKey(name);
#else
        return children.ContainsKey(name.ToString());
#endif
    }

    /// <summary>
    ///  Qualifies the names in an operand.
    /// </summary>
    /// <param name="node">The statement.</param>
    /// <param name="site">The statement's scope context.</param>
    /// <param name="index">The statement index.</param>
    /// <param name="codes">The CPU's opcodes, if known.</param>
    /// <returns>The statement's own operand when no name changes, otherwise the rewritten operand.</returns>
    private AssemblyOperand Rewrite(AssemblyStatement node, Site site, int index, InstructionSet? codes)
    {
        ReadOnlyMemory<char> operand = node.Operand.Memory;
        ReadOnlyMemory<char> compact = operand;
        bool instruction = node.Kind == AssemblyStatementKind.Instruction;
        Span<Range> expressions = stackalloc Range[OperandFormMatcher.MaximumHoles];
        int count = -1;
        int prefixLength = 0;
        bool bitBranch = false;
        OperandFormMatcher? matcher = null;
        if (instruction && codes is not null)
        {
            ReadOnlySpan<char> mnemonic = node.OperationMemory.Span;
            bool forcesAbsolute = !codes.HasOpcodePatterns && mnemonic.EndsWith(".W", StringComparison.OrdinalIgnoreCase);
            if (forcesAbsolute) { mnemonic = mnemonic[..^2]; }

            int id = codes.GetMnemonic(mnemonic);
            compact = AssemblySyntax.Compact(operand);
            count = AssemblyCompiler.OperandExpressionRanges(codes, id, compact, forcesAbsolute, expressions, out prefixLength);
            if (count == 0) { return node.Operand; }
            if (count < 0)
            {
                matcher = OperandFormMatcher.Get(codes.Description);
                if (IsSymbolFreeOperand(codes, matcher, id, compact.Span[prefixLength..])) { return node.Operand; }
                bitBranch = matcher.HasFieldList(codes, id);
            }
        }

        // Tokenize before compaction: a space can separate an unnamed reference from an operator.
        // Unchanged text is copied into the result only once a name actually changes.
        ReadOnlySpan<char> text = operand.Span;
        List<string>? result = null;
        int copied = 0;
        AssemblyNameReferences references = new(operand);
        while (references.MoveNext())
        {
            ReadOnlySpan<char> token = references.Current.Span;
            int start = references.Start;
            if (start < copied) { continue; }

            // Where a CPU writes an address as @Name, the @ is the addressing mode's and the name follows it; a cheap
            // local there is @@name.
            if (token[0] == '@'
                && count > 0
                && StartsExpression(expressions[..count], CompactedOffset(operand, compact, start) + 1))
            {
                token = token[1..];
                start++;
            }

            if (token.Equals(".sizeof", StringComparison.OrdinalIgnoreCase))
            {
                int nameStart = references.Start + token.Length;
                while (nameStart < text.Length && char.IsWhiteSpace(text[nameStart])) { nameStart++; }
                if (nameStart < text.Length && text[nameStart] == '(')
                {
                    nameStart++;
                }
                else
                {
                    _errors.Add(new(index, ".sizeof requires a parenthesized procedure name."));
                    continue;
                }

                while (nameStart < text.Length && char.IsWhiteSpace(text[nameStart])) { nameStart++; }
                int length = AssemblySyntax.IdentifierLength(text[nameStart..]);
                string sizeName = text.Slice(nameStart, length).ToString();
                int end = nameStart + length;
                while (end < text.Length && char.IsWhiteSpace(text[end])) { end++; }
                bool closed = length > 0 && end < text.Length && text[end] == ')';
                if (!closed)
                {
                    _errors.Add(new(index, ".sizeof requires a parenthesized scope or procedure name."));
                    continue;
                }

                const string SizeSuffix = "::__retro_size";
                string scopedName = ResolveName(sizeName + SizeSuffix, site, index);
                scopedName = scopedName[..^SizeSuffix.Length];

                // As in ca65, a label's size is that of the statement on its own line. A label the enclosing scopes
                // define wins over a scope a .using makes reachable by its plain name, which has its size too.
                string label = "";
                string size;
                if (_sizes.TryGetValue(scopedName, out var scopeSize)
                    || _sizes.TryGetValue(label = ResolveName(sizeName, site, index), out scopeSize))
                {
                    size = SizeExpression(scopeSize);
                }
                else if (_labelLines.TryGetValue(label, out int line))
                {
                    size = $"{label}::{_privatePrefix}size";
                    (_labelSizes ??= [with(StringComparer.Ordinal)])[size] = line;
                }
                else if (FindUsedScope(sizeName, site, index) is { } used && _sizes.TryGetValue(used, out scopeSize))
                {
                    size = SizeExpression(scopeSize);
                }
                else
                {
                    _errors.Add(new(index, $"Unknown size of '{sizeName}' in .sizeof."));
                    continue;
                }

                if (size.Length == 0)
                {
                    _errors.Add(new(index, ".sizeof requires a contiguous scope or procedure: no section or .logicalorg changes, no storage map across its ends, and not a continued scope."));
                    continue;
                }

                result ??= [];
                result.Add(text[copied..references.Start].ToString());
                result.Add(size);
                copied = end + 1;
                continue;
            }

            if (token[0] == '.') { continue; }
            if (node.Kind == AssemblyStatementKind.Section && text[..start].IndexOf(',') < 0) { continue; }
            if (instruction)
            {
                int at = CompactedOffset(operand, compact, start);
                bool syntax = at < prefixLength
                    || (count >= 0
                        ? !InExpression(expressions[..count], at, token.Length)
                        : IsOperandSyntaxWord(codes, matcher, bitBranch, compact.Span, at, token.Length));

                if (syntax) { continue; }
            }

            string? replacement;
            if (token.Length >= 2 && token[0] == ':' && token[1] is '+' or '-')
            {
                bool forward = token[1] == '+';
                int distance = token.Length - 1;
                int low = 0;
                int high = site.Anonymous.Count;
                while (low < high)
                {
                    int middle = low + ((high - low) / 2);
                    if (site.Anonymous[middle].Index <= index) { low = middle + 1; }
                    else { high = middle; }
                }

                int at = forward ? low + distance - 1 : low - distance;
                if ((uint)at < (uint)site.Anonymous.Count)
                {
                    replacement = site.Anonymous[at].Name;
                }
                else
                {
                    string tokenName = references.Current.ToString();
                    _errors.Add(new(index, $"No matching unnamed label for '{tokenName}'."));
                    continue;
                }
            }
            else if (token.IndexOf("::@".AsSpan(), StringComparison.Ordinal) >= 0)
            {
                string tokenName = references.Current.ToString();
                _errors.Add(new(index, $"Cheap local '{tokenName}' cannot be qualified."));
                continue;
            }
            else
            {
                replacement = ResolveSpanIfChanged(token, site, index);
            }

            if (replacement is null) { continue; }
            result ??= [];
            result.Add(text[copied..start].ToString());
            result.Add(replacement);
            copied = start + token.Length;
        }

        if (result is null) { return node.Operand; }
        result.Add(text[copied..].ToString());
        return new(string.Concat(result));
    }

    /// <summary>
    ///  Gets whether an instruction operand token belongs to its syntax rather than an expression.
    /// </summary>
    /// <param name="codes">The instruction set.</param>
    /// <param name="mnemonic">The instruction's mnemonic ID.</param>
    /// <param name="text">The instruction's operand.</param>
    /// <param name="start">The token's offset in the operand.</param>
    /// <param name="length">The token's length.</param>
    /// <param name="forcesAbsolute">Whether the mnemonic has a forced-absolute suffix.</param>
    /// <returns>Whether the token cannot name a symbol.</returns>
    internal static bool IsInstructionOperandSyntax(
        InstructionSet codes, int mnemonic, ReadOnlyMemory<char> text, int start, int length, bool forcesAbsolute)
    {
        ReadOnlyMemory<char> compact = AssemblySyntax.Compact(text);
        int at = CompactedOffset(text, compact, start);
        Span<Range> expressions = stackalloc Range[OperandFormMatcher.MaximumHoles];
        int count = AssemblyCompiler.OperandExpressionRanges(codes, mnemonic, compact, forcesAbsolute, expressions, out int prefix);
        if (at < prefix) { return true; }
        if (count >= 0) { return !InExpression(expressions[..count], at, length); }

        OperandFormMatcher matcher = OperandFormMatcher.Get(codes.Description);
        return IsSymbolFreeOperand(codes, matcher, mnemonic, compact.Span[prefix..])
            || IsOperandSyntaxWord(codes, matcher, matcher.HasFieldList(codes, mnemonic), compact.Span, at, length);
    }

    private static int CompactedOffset(ReadOnlyMemory<char> text, ReadOnlyMemory<char> compact, int offset) =>
        compact.Length == text.Length ? offset : AssemblySyntax.Compact(text[..offset]).Length;

    private static bool InExpression(ReadOnlySpan<Range> expressions, int start, int length)
    {
        foreach (Range range in expressions)
        {
            if (start >= range.Start.Value && start + length <= range.End.Value) { return true; }
        }

        return false;
    }

    private static bool StartsExpression(ReadOnlySpan<Range> expressions, int start)
    {
        foreach (Range range in expressions)
        {
            if (range.Start.Value == start) { return true; }
        }

        return false;
    }

    private static bool IsSymbolFreeOperand(InstructionSet codes, OperandFormMatcher matcher, int mnemonic, ReadOnlySpan<char> text)
    {
        return matcher.IsLiteral(codes, mnemonic, text) || IsRegisterOnlyOperand(codes, mnemonic, text);
    }

    private static bool IsOperandSyntaxWord(
        InstructionSet? codes, OperandFormMatcher? matcher, bool fieldList, ReadOnlySpan<char> text, int start, int length)
    {
        return IsWidthPrefix(text, start, length)
            || codes?.Postbytes?.IsRegisterToken(text, start, length) == true
            || (!fieldList && (matcher?.IsPatternWord(text, start, length) ?? IsIndex(text, start, length)));
    }

    private static bool IsIndex(ReadOnlySpan<char> text, int start, int length)
    {
        if (length != 1 || text[start] is not ('x' or 'X' or 'y' or 'Y')) { return false; }
        int before = start - 1;
        while (before >= 0 && char.IsWhiteSpace(text[before])) { before--; }
        int after = start + length;
        while (after < text.Length && char.IsWhiteSpace(text[after])) { after++; }
        return before >= 0 && text[before] == ',' && (after == text.Length || text[after] == ')');
    }

    private static bool IsWidthPrefix(ReadOnlySpan<char> text, int start, int length)
    {
        if (length != 1 || text[start] is not ('a' or 'A' or 'z' or 'Z')) { return false; }
        if (!text[..start].Trim().IsEmpty) { return false; }
        int end = start + length;
        while (end < text.Length && char.IsWhiteSpace(text[end])) { end++; }
        return end < text.Length && text[end] == ':' && (end + 1 == text.Length || text[end + 1] != ':');
    }

    private static bool IsRegisterOnlyOperand(InstructionSet codes, int mnemonic, ReadOnlySpan<char> trimmed)
    {
        if (mnemonic < 0) { return false; }
        foreach (OperandForm form in codes.Forms)
        {
            if (form.FieldCount != 1
                || (!form.Exclusive && !form.HasPostbyte)
                || !codes.Has(mnemonic, form.Id))
            {
                continue;
            }

            OperandFieldKind field = form.Field(0);
            if (field is OperandFieldKind.RegisterPair
                or OperandFieldKind.RegisterOperands
                or OperandFieldKind.BlockUp
                or OperandFieldKind.BlockDown
                or OperandFieldKind.BlockOut
                or OperandFieldKind.BlockIn)
            {
                return true;
            }

            if (field is OperandFieldKind.SystemStackMask or OperandFieldKind.UserStackMask)
            {
                return !trimmed.StartsWith("#".AsSpan(), StringComparison.Ordinal);
            }
        }

        return false;
    }
}
