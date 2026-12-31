// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Documentation;

/// <summary>
///  The lint's rules, by ID (docs/DocComments.md, section 5). The IDs are a public contract: a rule may be split,
///  with the old ID still covering both, but not renamed.
/// </summary>
public static class DocumentationRules
{
    /// <summary>
    ///  A line over the style guide's width.
    /// </summary>
    public const string LineLength = "line-length";

    /// <summary>
    ///  A character outside plain ASCII.
    /// </summary>
    public const string Ascii = "ascii";

    /// <summary>
    ///  A trailing <c>;;</c> comment in a file that follows the style guide.
    /// </summary>
    public const string TrailingDoc = "trailing-doc";

    /// <summary>
    ///  A label with code after it on the same line.
    /// </summary>
    public const string LabelAlone = "label-alone";

    /// <summary>
    ///  A name that is only an address.
    /// </summary>
    public const string AddressName = "address-name";

    /// <summary>
    ///  A definition, label or block directive that is not at column 0.
    /// </summary>
    public const string ColumnZero = "column-zero";

    /// <summary>
    ///  An instruction, data or macro line at the wrong indentation.
    /// </summary>
    public const string Indent = "indent";

    /// <summary>
    ///  A comment line not indented like the code it describes.
    /// </summary>
    public const string CommentIndent = "comment-indent";

    /// <summary>
    ///  A documented definition that prose names without a link.
    /// </summary>
    public const string UnlinkedName = "unlinked-name";

    /// <summary>
    ///  A link to nothing.
    /// </summary>
    public const string Link = "link";

    /// <summary>
    ///  A link that names definitions in more than one place.
    /// </summary>
    public const string AmbiguousLink = "ambiguous-link";

    /// <summary>
    ///  An <c>Also:</c> section's form, documents or clashes.
    /// </summary>
    public const string Also = "also";

    /// <summary>
    ///  The form of a topic's sections, entries and <c>{name}</c> references.
    /// </summary>
    public const string Sections = "sections";

    /// <summary>
    ///  A use of a historical name in code.
    /// </summary>
    public const string HistoricalName = "historical-name";

    /// <summary>
    ///  A use of a deprecated definition.
    /// </summary>
    public const string Deprecated = "deprecated";

    /// <summary>
    ///  A historical name that a <c>.using</c> makes mean another definition where code uses it.
    /// </summary>
    public const string UsingShadow = "using-shadow";

    /// <summary>
    ///  An exported name without documentation.
    /// </summary>
    public const string UndocumentedExport = "undocumented-export";

    /// <summary>
    ///  A <c>;;</c> comment that documents nothing it can: errors only.
    /// </summary>
    public const string Placement = "placement";

    /// <summary>
    ///  A problem with an exclusion itself, which an exclusion cannot turn off.
    /// </summary>
    public const string Exclusion = "exclusion";

    /// <summary>
    ///  A register or flag a routine's <c>Keeps:</c> lists that a path to its return surely changes.
    /// </summary>
    public const string Keeps = "keeps";

    /// <summary>
    ///  A register a routine with a <c>Uses:</c> section surely changes that <c>Uses:</c>, <c>Out:</c> and
    ///  <c>Keeps:</c> do not list.
    /// </summary>
    public const string Uses = "uses";

    /// <summary>
    ///  A conditional branch, call or return that the flags it tests always decide against.
    /// </summary>
    public const string NeverTaken = "never-taken";

    /// <summary>
    ///  Code that only the way a condition never goes reaches.
    /// </summary>
    public const string Unreachable = "unreachable";

    /// <summary>
    ///  A <c>.warning</c> directive's message.
    /// </summary>
    public const string UserWarning = "user-warning";

    /// <summary>
    ///  An NMOS 6502 <c>JMP ($xxFF)</c>, which reads its target's high byte from <c>$xx00</c>.
    /// </summary>
    public const string IndirectPageWrap = "indirect-page-wrap";

    /// <summary>
    ///  Gets every rule, in the order the documentation lists them.
    /// </summary>
    public static IReadOnlyList<DocumentationRule> All { get; } =
    [
        new(LineLength, "A line is at most 120 columns. Off by default in the editor.", TakesNames: false, Ignorable: true, Style: true),
        new(Ascii, "Comments and strings are plain ASCII: 'times' rather than a multiplication sign, '-' rather than a dash. Off by default in the editor.", TakesNames: false, Ignorable: true, Style: true),
        new(TrailingDoc, "`;;` documentation goes above the definition, not after it; a type's member may have a trailing `;;`. Off by default in the editor.", TakesNames: false, Ignorable: true, Style: true),
        new(LabelAlone, "A label is on its own line. Narrow it to labels: `label-alone:Loop`. Off by default in the editor.", TakesNames: true, Ignorable: true, Style: true),
        new(AddressName, "A definition is named for what it is, not for its address (`L_F8C2`). Narrow it to names: `address-name:L_F8C2`. Off by default in the editor.", TakesNames: true, Ignorable: true, Style: true),
        new(ColumnZero, "Definitions, labels and block directives outside a routine are at column 0. Off by default in the editor.", TakesNames: false, Ignorable: true, Style: true),
        new(Indent, "Instructions and data are indented 4 columns, a routine's lines one level in from its .proc, a macro's body one level per block, and a type's members one level per type. Off by default in the editor.", TakesNames: false, Ignorable: true, Style: true),
        new(CommentIndent, "A comment line is indented like the code it describes. Off by default in the editor.", TakesNames: false, Ignorable: true, Style: true),
        new(UnlinkedName, "Prose that names a documented definition links it as `<Name>`. Narrow it to names: `unlinked-name:Run`. Off by default.", TakesNames: true, Ignorable: true, OptIn: true),
        new(Link, "A `<link>` names a definition, file or address. Narrow it to targets: `link:Name`.", TakesNames: true, Ignorable: true),
        new(AmbiguousLink, "A `<link>` names one definition; qualify one that several modules or models define. Narrow it to targets: `ambiguous-link:Name`.", TakesNames: true, Ignorable: true),
        new(Also, "An `Also:` section gives each historical name with the documents it comes from, and the name is not taken. Off by default in the editor.", TakesNames: false, Ignorable: true, Style: true),
        new(Sections, "The sections' form: `Entry:`, `Members:`, `Parameters:`, `Inherit:`, `Include:`, `Flags:`, register lists, `name = meaning` entries and `{name}` references.", TakesNames: false, Ignorable: true),
        new(HistoricalName, "Code uses a definition's current name, not a historical one from its `Also:` section. Narrow it to names: `historical-name:COUT`. Off by default.", TakesNames: true, Ignorable: true, OptIn: true),
        new(Deprecated, "Code does not use a definition with a `Deprecated:` section. Narrow it to names: `deprecated:Name`.", TakesNames: true, Ignorable: true),
        new(UsingShadow, "Code does not use a historical name that a `.using` makes mean another definition there; it writes the name it means. Narrow it to names: `using-shadow:IBCMD`.", TakesNames: true, Ignorable: true),
        new(UndocumentedExport, "An exported name has `;;` documentation. Off by default in the editor.", TakesNames: false, Ignorable: true, Style: true),
        new(Placement, "A `;;` comment documents a definition directly below it. Its errors can't be ignored. Off by default in the editor.", TakesNames: false, Ignorable: false, Style: true),
        new(Exclusion, "An `ignore=` exclusion names known rules and turns something off. Its diagnostics can't be ignored.", TakesNames: false, Ignorable: false),
        new(Keeps, "A routine keeps what its `Keeps:` lists on every path to its return. Narrow it to registers and flags: `keeps:X`.", TakesNames: true, Ignorable: true),
        new(Uses, "A routine with a `Uses:` section changes only what `Uses:`, `Out:` and `Keeps:` list. Narrow it to registers: `uses:Y`.", TakesNames: true, Ignorable: true),
        new(NeverTaken, "A conditional branch, call or return can go both ways: one whose flags are always the same there is never taken.", TakesNames: false, Ignorable: true),
        new(Unreachable, "Code runs: code that only the way a condition never goes leads to is unreachable.", TakesNames: false, Ignorable: true),
        new(UserWarning, "A `.warning` directive's message, which the assembler reports and the build prints.", TakesNames: false, Ignorable: true),
        new(IndirectPageWrap, "On the NMOS 6502, `JMP ($xxFF)` reads its target's high byte from `$xx00`, not the next page.", TakesNames: false, Ignorable: true)
    ];

    /// <summary>
    ///  Gets the rules the documentation lint does not run itself, on code rather than documentation: the editor's and
    ///  the assembler's. A caller of <c>DocumentationResolver.Lint</c> passes their problems in.
    /// </summary>
    public static IReadOnlyCollection<string> EditorRules { get; } =
        [HistoricalName, Deprecated, UsingShadow, Keeps, Uses, NeverTaken, Unreachable, UserWarning, IndirectPageWrap];

    /// <summary>
    ///  Gets the editor's rules on how code uses names, which it checks with the documentation.
    /// </summary>
    public static IReadOnlyCollection<string> NameRules { get; } = [HistoricalName, Deprecated, UsingShadow];

    /// <summary>
    ///  Gets the editor's rules from the static analysis of the assembled code, which it checks after the others, off
    ///  the edit path (<c>AnalysisLint</c>).
    /// </summary>
    public static IReadOnlyCollection<string> AnalysisRules { get; } = [Keeps, Uses, NeverTaken, Unreachable];

    /// <summary>
    ///  Gets the assembler's warnings' rules (<c>AssemblyResult.Warnings</c>), which a caller passes to
    ///  <c>DocumentationResolver.Lint</c> as it does the editor's.
    /// </summary>
    public static IReadOnlyCollection<string> AssemblerRules { get; } = [UserWarning, IndirectPageWrap];

    /// <summary>
    ///  Gets the rules the resolver checks in each topic's <c>;;</c> blocks, and so only in the build that assembles
    ///  the topic's definition.
    /// </summary>
    public static IReadOnlyCollection<string> TopicRules { get; } = [UnlinkedName, Link, AmbiguousLink, Also, Sections];

    /// <summary>
    ///  Gets the rules that are off by default everywhere, which <c>DocumentationResolver.EnabledRules</c> turns on.
    /// </summary>
    public static IReadOnlyCollection<string> OptInRules { get; } =
        [.. All.Where(rule => rule.OptIn).Select(rule => rule.Id)];

    /// <summary>
    ///  Gets the rules about style, which the editor turns off with <c>DocumentationResolver.DisabledRules</c> unless
    ///  its settings name them. They run everywhere else, so every check of the repository's sources has them.
    /// </summary>
    public static IReadOnlyCollection<string> StyleRules { get; } =
        [.. All.Where(rule => rule.Style).Select(rule => rule.Id)];

    private static readonly Dictionary<string, DocumentationRule> s_byId = All.ToDictionary(rule => rule.Id, StringComparer.Ordinal);

    /// <summary>
    ///  Finds a rule by its ID.
    /// </summary>
    /// <param name="id">The ID.</param>
    /// <returns>The rule, or null when no rule has that ID.</returns>
    public static DocumentationRule? Find(string id) => s_byId.TryGetValue(id, out DocumentationRule? rule) ? rule : null;
}
