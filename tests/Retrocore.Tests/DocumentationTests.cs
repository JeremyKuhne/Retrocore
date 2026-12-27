// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Documentation;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The <c>;;</c> documentation comment format (docs/DocComments.md): placement, sections, links, inheritance and
///  checks.
/// </summary>
[TestClass]
public class DocumentationTests
{
    /// <summary>
    ///  A source splits into lines at LF and CRLF only, as replacing CRLF with LF and splitting at LF does: a lone CR
    ///  stays in its line, and a terminator at the end leaves an empty last line.
    /// </summary>
    /// <param name="text">The source text.</param>
    [TestMethod]
    [DataRow("")]
    [DataRow("one")]
    [DataRow("one\ntwo")]
    [DataRow("one\r\ntwo\r\n")]
    [DataRow("\r\n\r\n")]
    [DataRow("\n\n")]
    [DataRow("one\rtwo\r")]
    [DataRow("one\r\r\ntwo")]
    [DataRow("\r")]
    [DataRow("one\n\r\ntwo\r\n\r")]
    public void LinesSplitAtLineFeedsLessOneCarriageReturn(string text) =>
        CollectionAssert.AreEqual(text.Replace("\r\n", "\n").Split('\n'), DocumentationParser.Lines(text));

    /// <summary>
    ///  The editor's documentation parse reads a file's lines as joining them with line feeds and splitting again
    ///  gives, as it did when it parsed the joined text: a carriage return left at the end of a line before the last,
    ///  from a stray one before a CR LF, is taken off. Lines that need nothing taken off are not copied.
    /// </summary>
    /// <param name="text">The source text.</param>
    [TestMethod]
    [DataRow("")]
    [DataRow("one\r\ntwo\r\n")]
    [DataRow("one\r\r\ntwo")]
    [DataRow("one\r\r\r\ntwo\r\r\n")]
    [DataRow(";; doc\r\r\nLabel:\r\n")]
    [DataRow("one\rtwo\r")]
    [DataRow("one\n\r\ntwo\r\n\r")]
    public void EditorLinesAreTheRejoinedLines(string text)
    {
        string[] lines = DocumentationParser.Lines(text);
        string[] rejoined = Retrocore.Debug.Language.SourceText.Rejoined(lines);
        CollectionAssert.AreEqual(DocumentationParser.Lines(string.Join("\n", lines)), rejoined);
        if (CollectionsEqual(lines, rejoined)) { Assert.AreSame(lines, rejoined); }

        static bool CollectionsEqual(string[] left, string[] right) => left.AsSpan().SequenceEqual(right);
    }

    /// <summary>
    ///  A compact comment documents the label below it, with its summary and sections.
    /// </summary>
    [TestMethod]
    public void CompactSectionsParse()
    {
        DocumentationFile file = Parse("""
            ;; Plots one lo-res block in the current color.
            ;; In:    A = row (0-47), Y = column (0-39), COLOR = the color, in both nibbles
            ;; Uses:  A, GBASL, GBASH, MASK
            ;; Keeps: X, Y
            ;; See:   <SCRN>, <SETCOL>
            PLOT:
                lsr a                           ; $F800
            """);

        file.Diagnostics.Should().BeEmpty();
        DocumentationComment comment = file.Comments.Single();
        comment.Name.Should().Be("PLOT");
        comment.Kind.Should().Be(DocumentationKind.Routine);
        comment.TargetLine.Should().Be(5);
        comment.Summary.Should().Be("Plots one lo-res block in the current color.");
        Required(comment.Section("In")).Entries.Select(entry => (entry.Name, entry.Meaning)).Should().Equal(
            ("A", "row (0-47)"),
            ("Y", "column (0-39)"),
            ("COLOR", "the color, in both nibbles"));

        Required(comment.Section("Keeps")).Items.Should().Equal("X", "Y");
        Required(comment.Section("See")).Items.Should().Equal("<SCRN>", "<SETCOL>");
    }

    /// <summary>
    ///  Names that start a section and share a meaning, as "X, Y = the offset", are an entry each.
    /// </summary>
    [TestMethod]
    public void SharedMeaningsParseAsEntries()
    {
        DocumentationComment comment = Parse("""
            ;; Finds a file.
            ;; In:    HL, DE = the names
            ;; Out:   X, Y = its offset, carry = set when found, A = 0
            FIND:
                rts
            """).Comments.Single();

        Required(comment.Section("In")).Entries.Select(entry => (entry.Name, entry.Meaning)).Should().Equal(
            ("HL", "the names"),
            ("DE", "the names"));

        Required(comment.Section("Out")).Entries.Select(entry => (entry.Name, entry.Meaning)).Should().Equal(
            ("X", "its offset"),
            ("Y", "its offset"),
            ("carry", "set when found"),
            ("A", "0"));
    }

    /// <summary>
    ///  In the expanded form, names that share a meaning start a line; a wrapped meaning, indented deeper,
    ///  continues each of them, even where it reads as names and a meaning; a dash shares a meaning too.
    /// </summary>
    [TestMethod]
    public void SharedMeaningsWrapAndTakeDashes()
    {
        DocumentationComment expanded = Parse("""
            ;; Moves bytes.
            ;;
            ;; In:
            ;;   HL, DE = the names
            ;;     past the bytes
            ;;   A = the count of the
            ;;     bytes, carry = set
            MOVE:
                rts
            """).Comments.Single();

        Required(expanded.Section("In")).Entries.Select(entry => (entry.Name, entry.Meaning)).Should().Equal(
            ("HL", "the names past the bytes"),
            ("DE", "the names past the bytes"),
            ("A", "the count of the bytes, carry = set"));

        DocumentationComment dashed = Parse("""
            ;; Moves bytes.
            ;; In:    HL, DE - the names
            MOVE:
                rts
            """).Comments.Single();

        Required(dashed.Section("In")).Entries.Select(entry => (entry.Name, entry.Meaning)).Should().Equal(
            ("HL", "the names"),
            ("DE", "the names"));

        DocumentationComment both = Parse("""
            ;; Moves bytes.
            ;; In:    HL, DE - the names = their addresses
            MOVE:
                rts
            """).Comments.Single();

        Required(both.Section("In")).Entries.Select(entry => (entry.Name, entry.Meaning)).Should().Equal(
            ("HL", "the names = their addresses"),
            ("DE", "the names = their addresses"));
    }

    /// <summary>
    ///  The expanded form, remarks, wrapped lists and plain headings parse to the same model.
    /// </summary>
    [TestMethod]
    public void ExpandedSectionsAndRemarksParse()
    {
        DocumentationComment comment = Parse("""
            ;; Reads a line of input.
            ;;
            ;; Backspace deletes a character.
            ;; Control-X cancels the line.
            ;;
            ;; Out:
            ;;   X    = the line's length
            ;;   IN,X = a carriage return,
            ;;          ending the line
            ;; Uses:  A,
            ;;        Y
            ;;
            ;; Notes:
            ;; Anything here.
            GETLN:
                rts
            """).Comments.Single();

        comment.Remarks.Should().Equal("Backspace deletes a character.", "Control-X cancels the line.");
        Required(comment.Section("Out")).Entries.Select(entry => entry.Name).Should().Equal("X", "IN,X");
        Required(comment.Section("Out")).Entries[1].Meaning.Should().Be("a carriage return, ending the line");
        Required(comment.Section("Uses")).Items.Should().Equal("A", "Y");
        Required(comment.Section("Notes")).IsKnown.Should().BeFalse();
        Required(comment.Section("Notes")).Text.Should().Be("Anything here.");
    }

    /// <summary>
    ///  Only <c>;;</c> is documentation; placement mistakes are errors, and the file comment is exempt.
    /// </summary>
    [TestMethod]
    public void PlacementIsChecked()
    {
        DocumentationFile file = Parse("""
            ;; The file.

            ; An ordinary comment.
            LABEL:
                rts
            ;; Separated by a blank line.

            OTHER:
                rts
            ;; Above an instruction.
                nop
            ;; Above a plain comment.
            ; plain
            THIRD:
                rts
                nop                             ;; trailing on an instruction
            """);

        file.Comments.Single().Kind.Should().Be(DocumentationKind.File);
        file.Diagnostics.Select(diagnostic => diagnostic.Line).Should().Equal(5, 9, 11, 15);
        file.Diagnostics.Should().AllSatisfy(diagnostic => diagnostic.Severity.Should().Be(DocumentationSeverity.Error));
    }

    /// <summary>
    ///  A <c>;;</c> block above a definition with its own trailing <c>;;</c> comment is a group's heading written as
    ///  documentation, an error; as a plain comment it is fine, and the trailing comments still document.
    /// </summary>
    [TestMethod]
    public void HeadingsAboveTrailingCommentsAreChecked()
    {
        DocumentationFile file = Parse("""
            ;; The file.

            ;; Ports.
            DATA_PORT = $10                     ;; the data
            STATUS_PORT = $11                   ;; the status

            ; Memory.
            SCREEN = $3C00                      ;; video RAM
            """);

        file.Diagnostics.Should().ContainSingle().Which.Line.Should().Be(2);
        file.Comments.Where(comment => comment.Kind != DocumentationKind.File).Select(comment => comment.Name)
            .Should().Equal("DATA_PORT", "STATUS_PORT", "SCREEN");
    }

    /// <summary>
    ///  Each kind of definition is recognized, with members, parameters, trailing comments and stacked labels.
    /// </summary>
    [TestMethod]
    public void DefinitionKindsAreRecognized()
    {
        DocumentationFile file = Parse("""
            ;; Return, with bit 7 set.
            KEY_CR = $8D
            KEY_ESC = $9B                       ;; Escape.
            ;; A counter.
            .set COUNT, 0
            ;; Packs two modes.
            ;; Parameters: low = the first mode, high = the second
            .macro PAIR low, high
                .byte low | high << 4
            .endmacro
            ;; Addressing modes.
            .enum AM
            IMP
            IMM                                 ;; #$nn
            .endenum
            ;; The table.
            TABLE:
                PAIR 1, 2
            ;; The routine.
            START:
            START1:
                rts
            """);

        file.Diagnostics.Should().BeEmpty();
        file.Comments.Select(comment => (comment.Name, comment.Kind)).Should().Equal(
            ("KEY_CR", DocumentationKind.Constant),
            ("KEY_ESC", DocumentationKind.Constant),
            ("COUNT", DocumentationKind.Variable),
            ("PAIR", DocumentationKind.Macro),
            ("AM", DocumentationKind.Enum),
            ("AM::IMM", DocumentationKind.Member),
            ("TABLE", DocumentationKind.Table),
            ("START", DocumentationKind.Routine));

        file.Comments.Single(comment => comment.Name == "PAIR").Parameters.Should().Equal("low", "high");
        file.Comments.Single(comment => comment.Name == "AM").Members.Should().Equal("IMP", "IMM");
        file.Comments.Single(comment => comment.Name == "START").Aliases.Should().Equal("START1");
        file.Comments.Single(comment => comment.Name == "AM::IMM").IsTrailing.Should().BeTrue();
    }

    /// <summary>
    ///  A constant or variable defined with a colon and <c>.equ</c> or <c>.set</c> is documented as one, not as a
    ///  routine, and a label with code after it is still a routine.
    /// </summary>
    [TestMethod]
    public void ColonDirectiveDefinitionsAreRecognized()
    {
        DocumentationFile file = Parse("""
            ;; Return, with bit 7 set.
            KEY_CR: .equ $8D
            ;; A counter.
            COUNT: .set 0
            ;; Escape, with bit 7 set.
            KEY_ESC: .EQU $9B
            ;; Another counter.
            TOTAL: .SET 0
            ;; The routine.
            START: rts
            ;; Not a constant: the assembler rejects the line.
            JOINED: .equ,3
            ;; A constant: the parenthesis starts the operand.
            PARENTHESIZED: .equ(4)
            """);

        file.Diagnostics.Should().BeEmpty();
        file.Comments.Select(comment => (comment.Name, comment.Kind)).Should().Equal(
            ("KEY_CR", DocumentationKind.Constant),
            ("COUNT", DocumentationKind.Variable),
            ("KEY_ESC", DocumentationKind.Constant),
            ("TOTAL", DocumentationKind.Variable),
            ("START", DocumentationKind.Routine),
            ("JOINED", DocumentationKind.Routine),
            ("PARENTHESIZED", DocumentationKind.Constant));
    }

    /// <summary>
    ///  A constant defined with a colon and <c>.equ</c> is named and kinded as one defined with <c>=</c>, in a scope
    ///  and in a type.
    /// </summary>
    /// <param name="open">The line that opens the block.</param>
    /// <param name="close">The line that closes it.</param>
    [TestMethod]
    [DataRow(".scope Outer", ".endscope")]
    [DataRow(".struct Outer", ".endstruct")]
    public void ColonDirectiveConstantsMatchEquals(string open, string close)
    {
        DocumentationFile colon = Parse($"{open}\n;; Three.\nVALUE: .equ 3\n{close}\n");
        DocumentationFile equals = Parse($"{open}\n;; Three.\nVALUE = 3\n{close}\n");

        List<(string Name, DocumentationKind Kind)> expected = [.. equals.Comments.Select(comment => (comment.Name, comment.Kind))];
        colon.Comments.Select(comment => (comment.Name, comment.Kind)).Should().Equal(expected);
        colon.Comments.Should().Contain(comment => comment.Name.EndsWith("VALUE", StringComparison.Ordinal));
    }

    /// <summary>
    ///  Links, URLs and references are found, and comparisons are not links.
    /// </summary>
    [TestMethod]
    public void LinksAndReferencesAreFound()
    {
        List<DocumentationLink> links = DocumentationText.Links(
            "See <COUT>, <the hook at CSWL>, https://example.com/x. and A < 10, X <= Y, <$FDED>.");

        links.Select(link => (link.Text, link.Target)).Should().Equal(
            ("COUT", "COUT"),
            ("the hook", "CSWL"),
            ("https://example.com/x", "https://example.com/x"),
            ("$FDED", "$FDED"));

        DocumentationText.References("Returns {A}, keeps {X}.").Select(reference => reference.Name).Should().Equal("A", "X");
    }

    /// <summary>
    ///  Topics documented in both branches of an .if merge, keeping what differs per branch.
    /// </summary>
    [TestMethod]
    public void ConditionalBranchesMerge()
    {
        DocumentationSet set = Set("""
            ENHANCED = 1
            .if ENHANCED
            ;; Gets a key.
            ;; Out:   A = the key
            ;; Keeps: X
            GETKEY:
                rts
            .else
            ;; Gets a key.
            ;; Out:   A = the key
            ;; Keeps: X, Y
            GETKEY:
                nop
                rts
            .endif
            """);

        DocumentationTopic topic = Required(set.Find("GETKEY"));
        topic.Comments.Should().HaveCount(2);
        topic.SectionsNamed("Out").Should().ContainSingle().Which.Condition.Should().BeNull();
        topic.SectionsNamed("Keeps").Select(section => section.Condition).Should().Equal("ENHANCED", "not ENHANCED");
        DocumentationResolver.ModelOf("not ENHANCED").Should().Be("Original");
        DocumentationResolver.ModelOf("MONITOR = MONITOR_IIE and not ENHANCED").Should().Be("Original");
        DocumentationResolver.ModelOf("MONITOR = MONITOR_IIE and ENHANCED").Should().Be("Enhanced");
        DocumentationResolver.ModelOf("MONITOR = MONITOR_II").Should().BeNull();
        topic.Value.Should().Be(0x1000);
    }

    /// <summary>
    ///  A conditional section applies to a build whose symbol values make its condition hold, as the TRS-80's
    ///  MODEL, ROMC and VERSION switches select; the IIe's model switch still goes by the launched model, and a
    ///  condition that cannot be evaluated applies.
    /// </summary>
    [TestMethod]
    public void ConditionsApplyByTheBuildsSymbols()
    {
        Dictionary<string, long> model1 = new() { ["MODEL"] = 1, ["REVISION"] = 13 };
        Dictionary<string, long> model3 = new() { ["MODEL"] = 3, ["ROMC"] = 'B' };
        long? One(string name) => model1.TryGetValue(name, out long value) ? value : null;
        long? Three(string name) => model3.TryGetValue(name, out long value) ? value : null;

        DocumentationResolver.Applies(condition: null, "Level2", One).Should().BeTrue();
        DocumentationResolver.Applies("MODEL = 1", "Level2", One).Should().BeTrue();
        DocumentationResolver.Applies("not MODEL = 1", "Level2", One).Should().BeFalse();
        DocumentationResolver.Applies("not MODEL = 1", "Model3", Three).Should().BeTrue();
        DocumentationResolver.Applies("MODEL != 1", "Model3", Three).Should().BeTrue();
        DocumentationResolver.Applies("REVISION = 13 and not MODEL = 1", "Level2", One).Should().BeFalse();
        DocumentationResolver.Applies("ROMC = 'B'", "Model3", Three).Should().BeTrue();
        long? Version2(string name) => name == "VERSION" ? 2 : null;
        long? Version5(string name) => name == "VERSION" ? 5 : null;
        DocumentationResolver.Applies("VERSION = 1 || VERSION = 2", "Model2", Version2).Should().BeTrue();
        DocumentationResolver.Applies("VERSION >= 2 && VERSION <= 3", "Model2", Version5).Should().BeFalse();
        Dictionary<string, long> model3Revision13 = new() { ["MODEL"] = 3, ["REVISION"] = 13 };
        long? Model3Revision13(string name) => model3Revision13.TryGetValue(name, out long value) ? value : null;
        const string Grouped = "MODEL = 1 && (REVISION = 12 || REVISION = 13)";
        DocumentationResolver.Applies(Grouped, "Level2", One).Should().BeTrue();
        DocumentationResolver.Applies(Grouped, "Model3", Model3Revision13).Should().BeFalse("the || is grouped under the &&");
        DocumentationResolver.Applies("(MODEL = 3 || MODEL = 4) && ROMC = 'B'", "Model3", Three).Should().BeTrue();
        DocumentationResolver.Applies("((MODEL = 1)) || MODEL = 4", "Model3", Three).Should().BeFalse();
        DocumentationResolver.Applies("ROMC = ')'", "Model3", Three).Should().BeFalse("a parenthesis literal is a value");
        DocumentationResolver.Applies("ROMC < '='", "Model3", Three).Should().BeFalse("an operator literal is a value");
        DocumentationResolver.Applies("(ROMC = '(' || ROMC = 'B')", "Model3", Three).Should().BeTrue();
        DocumentationResolver.Applies("(MODEL = 1", "Model3", Three).Should().BeTrue("an unbalanced test cannot be read");
        DocumentationResolver.Applies("MODEL4P", "Model4", name => name == "MODEL4P" ? 0 : null).Should().BeFalse();
        DocumentationResolver.Applies("UNKNOWN = 2", "Level2", One).Should().BeTrue("a symbol the build lacks cannot rule it out");
        DocumentationResolver.Applies("defined NAME", "Level2", One).Should().BeTrue("a test it cannot read applies");
        DocumentationResolver.Applies("not ENHANCED", "Enhanced", One).Should().BeFalse("the IIe's switch goes by model");
        DocumentationResolver.Applies("MODEL = 1", "Level2").Should().BeTrue("without symbols, conditions apply as before");
    }

    /// <summary>
    ///  Links resolve through scopes, modules, addresses, models and sections, and report what they cannot.
    /// </summary>
    [TestMethod]
    public void LinksResolve()
    {
        DocumentationSet monitor = DocumentationSet.Create(
            [DocumentationParser.Parse(";; Prints A.\nCOUT = $FDED\n", "Monitor.asm")],
            Assemble("COUT = $FDED\n"),
            module: "Monitor");

        DocumentationSet set = Set("""
            ;; Calls <COUT>.
            .proc Outer
            ;; Inner routine; see <Helper>, <::Top>, <Monitor:COUT>, <$1001>, <Top#Keeps>, <.byte>, <lda>, <Missing>.
            Inner:
                rts
            ;; A helper.
            Helper:
                rts
            .endproc
            ;; Top.
            Top:
                rts
            """);

        DocumentationResolver resolver = new(
            set,
            [monitor],
            isDirective: name => name == ".byte",
            isInstruction: name => name.Equals("lda", StringComparison.OrdinalIgnoreCase));

        DocumentationTopic inner = Required(set.Find("Outer::Inner"));
        Required(resolver.Resolve(inner, "COUT").Topic).Set.Should().BeSameAs(monitor);
        resolver.Resolve(inner, "Monitor:COUT").Value.Should().Be(0xFDED);
        resolver.Resolve(inner, "$1001").Name.Should().Be("Outer::Helper");
        resolver.Resolve(inner, "Top#Keeps").Section.Should().Be("Keeps");
        resolver.Resolve(inner, ".byte").Kind.Should().Be(DocumentationTargetKind.Directive);
        resolver.Resolve(inner, "lda").Kind.Should().Be(DocumentationTargetKind.Instruction);
        resolver.Resolve(inner, "Missing").Kind.Should().Be(DocumentationTargetKind.Unresolved);
        resolver.Check().Select(diagnostic => diagnostic.Message).Should().ContainSingle()
            .Which.Should().Contain("'Missing'");
    }

    /// <summary>
    ///  A plain name that is an instruction's means the instruction, not another module's macro of that name, which a
    ///  link reaches with its module; the source's own macro, and other names, still come first.
    /// </summary>
    [TestMethod]
    public void InstructionsComeBeforeOtherModulesMacros()
    {
        static bool IsInstruction(string name) => name.Equals("lda", StringComparison.OrdinalIgnoreCase);
        const string Macros = """
            ;; Loads an address of the interpreter's.
            .macro LDA level
            .endmacro
            ;; Pushes a value.
            .macro PushValue value
            .endmacro
            """;

        DocumentationSet interpreter = DocumentationSet.Create(
            [DocumentationParser.Parse(Macros, "Interpreter.asm")],
            Assemble(Macros),
            module: "Interpreter");

        DocumentationSet set = Set(";; See <LDA>, <Interpreter:LDA> and <PushValue>.\nTop:\n    rts\n");
        DocumentationResolver resolver = new(set, [interpreter], isInstruction: IsInstruction);
        DocumentationTopic top = Required(set.Find("Top"));
        resolver.Resolve(top, "LDA").Kind.Should().Be(DocumentationTargetKind.Instruction);
        Required(resolver.Resolve(top, "Interpreter:LDA").Topic).Set.Should().BeSameAs(interpreter);
        Required(resolver.Resolve(top, "PushValue").Topic).Set.Should().BeSameAs(interpreter);
        resolver.Check().Should().BeEmpty();

        DocumentationSet own = Set($"{Macros}\n;; See <LDA>.\nTop:\n    rts\n");
        DocumentationResolver ownResolver = new(own, [interpreter], isInstruction: IsInstruction);
        Required(ownResolver.Resolve(Required(own.Find("Top")), "LDA").Topic).Set.Should().BeSameAs(own);
    }

    /// <summary>
    ///  Inherit takes the target's documentation, the topic's own parts win, and sections can be chosen.
    /// </summary>
    [TestMethod]
    public void InheritMergesDocumentation()
    {
        DocumentationSet set = Set("""
            ;; Reads a line after printing the prompt.
            ;; In:   PROMPT = the prompt character
            ;; Out:  X = the length
            ;; Uses: A, Y
            ;; Entry: GETLN1 = skips the prompt
            GETLN:
                nop
            GETLN1:
                rts
            ;; Inherit:
            ;; Does not print the prompt first.
            ;; Uses: A
            GETLN2:
                rts
            ;; Inherit: <GETLN> Out
            ONLY:
                rts
            ;; Inherit: <LOOP2>
            LOOP1:
                rts
            ;; Inherit: <LOOP1>
            LOOP2:
                rts
            """);

        DocumentationResolver resolver = new(set);
        DocumentationTopic second = resolver.Effective(Required(set.Find("GETLN2")));
        second.Summary.Should().BeEmpty("a bare Inherit names the routine this label is an entry of");

        DocumentationTopic only = resolver.Effective(Required(set.Find("ONLY")));
        only.Summary.Should().Be("Reads a line after printing the prompt.");
        only.Sections.Select(section => section.Name).Should().Equal("Out");
        Required(only.InheritedFrom).Name.Should().Be("GETLN");

        List<DocumentationDiagnostic> diagnostics = resolver.Check();
        List<string> messages = [.. diagnostics.Select(diagnostic => diagnostic.Message)];
        messages.Should().Contain(message => message.Contains("documented routine", StringComparison.Ordinal));
        messages.Should().Contain(message => message.Contains("inherits from itself", StringComparison.Ordinal));
    }

    /// <summary>
    ///  An entry label inherits from the routine that lists it.
    /// </summary>
    [TestMethod]
    public void EntryLabelsInheritTheirRoutine()
    {
        DocumentationSet set = Set("""
            ;; Reads a line.
            ;; Out:   X = the length
            ;; Entry: GETLN1 = skips the prompt
            GETLN:
                nop
            ;; Inherit:
            ;; Skips the prompt.
            GETLN1:
                rts
            """);

        DocumentationResolver resolver = new(set);
        DocumentationTopic topic = resolver.Effective(Required(set.Find("GETLN1")));
        topic.Summary.Should().Be("Reads a line.");
        topic.Remarks.Should().Equal("Skips the prompt.");
        Required(topic.Section("Out")).Entries.Single().Name.Should().Be("X");
        resolver.Check().Select(diagnostic => diagnostic.Message).Should().BeEmpty();
    }

    /// <summary>
    ///  Include takes a topic from a documentation text file.
    /// </summary>
    [TestMethod]
    public void IncludeReadsTextTopics()
    {
        Dictionary<string, string> files = new(StringComparer.OrdinalIgnoreCase)
        {
            [Path.GetFullPath("docs/shared.txt")] = "Routine: Shared\nShared summary.\nKeeps: X\n\nTopic: Other\nOther text.\n"
        };

        DocumentationSet set = Set(";; Include: <docs/shared.txt#Shared>\nUSES:\n    rts\n", "main.asm");
        DocumentationResolver resolver = new(
            set,
            readText: path => files.TryGetValue(path, out string? text) ? text : null);

        DocumentationTopic topic = resolver.Effective(Required(set.Find("USES")));
        topic.Summary.Should().Be("Shared summary.");
        Required(topic.Section("Keeps")).Items.Should().Equal("X");
        resolver.Check().Should().BeEmpty();
    }

    /// <summary>
    ///  Section entries are checked against registers, flags, symbols, parameters, members and references.
    /// </summary>
    [TestMethod]
    public void SectionsAreChecked()
    {
        DocumentationSet set = Set("""
            BUFFER = $0200
            ;; Fills {COUNT} bytes, {R}.
            ;; In:    A = the value, X = the count, BUFFER+1 = where, Q2 = unknown
            ;; Out:   C = set on error, zero = done
            ;; Flags: carry = set on error
            ;; Keeps: Y and X, none
            FILL:
                rts
            ;; A macro.
            ;; Parameters: value = what, missing = nothing
            .macro M value
            .endmacro
            """);

        List<string> messages = [.. new DocumentationResolver(set).Check().Select(diagnostic => diagnostic.Message)];
        messages.Should().Contain(message => message.Contains("{COUNT}", StringComparison.Ordinal));
        messages.Should().Contain(message => message.Contains("{R}", StringComparison.Ordinal));
        messages.Should().Contain(message => message.Contains("'Q2'", StringComparison.Ordinal));
        messages.Should().Contain("Out: name the C flag by its word, 'carry'; letters are only for registers.");
        messages.Should().Contain(message => message.StartsWith("Flags: name flags in In or Out", StringComparison.Ordinal));
        messages.Should().Contain(message => message.Contains("'Y and X'", StringComparison.Ordinal));
        messages.Should().Contain(message => message.Contains("'missing' is not a parameter", StringComparison.Ordinal));
        messages.Should().HaveCount(7);
    }

    /// <summary>
    ///  Registers and flags are the routine's own CPU's: on the Z80, C is a register and the flags are words; a
    ///  flag's letter, a branch condition and another CPU's register are not.
    /// </summary>
    [TestMethod]
    public void RegistersAndFlagsFollowTheCpu()
    {
        DocumentationSet set = Set("""
            .cpu Z80
            ;; Looks for a line.
            ;; In:    C = the count, C'H'L' = the mantissa
            ;; Out:   zero = found, carry = past the end, half-carry = a nibble carry, parity = even
            ROUTINE:
                ret
            ;; Looks again.
            ;; Out:   Z = found, NZ = not found, X = a 6502 register
            AGAIN:
                ret
            """);

        List<string> messages = [.. new DocumentationResolver(set).Check().Select(diagnostic => diagnostic.Message)];
        messages.Should().BeEquivalentTo(
            "Out: name the Z flag by its word, 'zero'; letters are only for registers.",
            "Out: 'NZ' is not a register, flag or symbol.",
            "Out: 'X' is not a register, flag or symbol.");
    }

    /// <summary>
    ///  On the 8086 an entry may name a segment and an offset together, which both have to be registers.
    /// </summary>
    [TestMethod]
    public void I8086AddressesNameTwoRegisters()
    {
        DocumentationSet set = Set("""
            .cpu I8086
            ;; Copies a line.
            ;; In: DS:SI = the line, ES:DI = where it goes, DS:QI = nothing
            ROUTINE:
                ret
            """);

        new DocumentationResolver(set).Check().Select(diagnostic => diagnostic.Message).Should().BeEquivalentTo(
            "In: 'DS:QI' is not a register, flag or symbol.");
    }

    /// <summary>
    ///  On the 6502, the Z80's words and registers are unknown.
    /// </summary>
    [TestMethod]
    public void M6502DoesNotTakeZ80Names()
    {
        DocumentationSet set = Set("""
            ;; Moves a byte.
            ;; In:    HL = the source
            ;; Out:   carry = set on error, overflow = signed overflow, subtract = no
            ROUTINE:
                rts
            """);

        List<string> messages = [.. new DocumentationResolver(set).Check().Select(diagnostic => diagnostic.Message)];
        messages.Should().BeEquivalentTo(
            "In: 'HL' is not a register, flag or symbol.",
            "Out: 'subtract' is not a register, flag or symbol.");
    }

    /// <summary>
    ///  An <c>Entry:</c> meaning's keeps clause names items as <c>Keeps:</c> does, with notes in parentheses, split
    ///  at commas and, unlike <c>Keeps:</c>, "and" outside them, in any case and with a final period; the check
    ///  reports an item it does not know.
    /// </summary>
    [TestMethod]
    public void EntryKeepsClausesAreRead()
    {
        DocumentationSet set = Set("""
            ;; Moves a byte.
            ;; Keeps: X, Y
            ;; Entry:
            ;;   Later = skips the first; Keeps X (the index) And Y.
            ;;   Last = skips both; keeps nothing
            ;;   Wrong = skips all; keeps the carry
            ;;   Nothing = skips all; keeps none
            ;;   Section = skips all; keeps: A
            ROUTINE:
                nop
            Later:
                nop
            Last:
                nop
            Wrong:
            Nothing:
            Section:
                rts
            """);

        DocumentationTopic topic = set.Find("ROUTINE") ?? throw new AssertFailedException("ROUTINE");
        List<DocumentationEntry> entries = [.. topic.SectionsNamed("Entry").SelectMany(section => section.Entries)];
        entries[0].Keeps.Should().Equal("X", "Y");
        entries[1].Keeps.Should().BeEmpty();
        entries[2].Keeps.Should().Equal("the carry");
        new DocumentationEntry("Plain", "skips the first", 0).Keeps.Should().BeNull();
        new DocumentationEntry("Noted", "skips; keeps X (the index, or the count) and Y (and so on)", 0).Keeps
            .Should().Equal("X", "Y");

        // A note left open keeps the rest as one item, which the check reports; a stray ")" closes nothing.
        new DocumentationEntry("Open", "skips; keeps X (the index", 0).Keeps.Should().Equal("X (the index");
        new DocumentationEntry("Stray", "skips; keeps X), Y", 0).Keeps.Should().Equal("X)", "Y");

        List<string> messages = [.. new DocumentationResolver(set).Check().Select(diagnostic => diagnostic.Message)];
        messages.Should().Equal(
            "Entry: 'Wrong' keeps 'the carry', which is not a register, flag or symbol.",
            "Entry: 'Section' has '; keeps' not followed by items, as '; keeps X, Y'.");

        // Whether a label's own comment has a contract follows the sections that apply.
        topic.HasContract(_ => true).Should().BeTrue();
        topic.HasContract(_ => false).Should().BeFalse();
    }

    /// <summary>
    ///  Each CPU's flags have words and a description, which hover text shows with the CPU's own letter.
    /// </summary>
    [TestMethod]
    public void FlagsHaveWordsAndDescriptions()
    {
        // The undocumented flags, the Z80's X and Y and the 8085's K and V, have no words.
        foreach ((Retrocore.Isa.IsaDescription description, string[] undocumented) in
            (ValueTuple<Retrocore.Isa.IsaDescription, string[]>[])[
                (Retrocore.Cpu.M6502.M6502Isa.Description, []),
                (Retrocore.Cpu.Z80.Z80Isa.Description, ["X", "Y"]),
                (Retrocore.Cpu.M6809.M6809Isa.Description, []),
                (Retrocore.Cpu.M6809.HD6309Isa.Description, []),
                (Retrocore.Cpu.M740.M740Isa.Description, []),
                (Retrocore.Cpu.I8080.I8080Isa.Description, ["K", "V"])])
        {
            foreach (Retrocore.Isa.IsaFlag flag in description.Flags.Where(flag => !undocumented.Contains(flag.Name)))
            {
                flag.Words.Should().NotBeEmpty(flag.Name);
                flag.Description.Should().NotBeEmpty(flag.Name);
            }
        }

        DocumentationCpu z80 = DocumentationCpu.For(Retrocore.Cpu.Z80.Z80Isa.Description);
        Retrocore.Isa.IsaFlag parity = z80.Flag("parity") ?? throw new AssertFailedException("parity");
        z80.Flag("overflow").Should().BeSameAs(parity);
        DocumentationCpu.Describe("parity", parity).Should().StartWith("**parity (P/V) flag**: ");
        Retrocore.Isa.IsaFlag negative = z80.Flag("negative") ?? throw new AssertFailedException("negative");
        DocumentationCpu.Describe("negative", negative).Should().StartWith("**negative (S) flag**: ");
    }

    /// <summary>
    ///  Exported symbols need documentation, their own or as an entry of a documented routine.
    /// </summary>
    [TestMethod]
    public void UndocumentedExportsAreReported()
    {
        DocumentationSet set = Set("""
            .export Documented, Entered, Bare
            ;; A routine.
            ;; Entry: Entered = skips a byte
            Documented:
                nop
            Entered:
                rts
            Bare:
                rts
            """);

        new DocumentationResolver(set).Check().Select(diagnostic => (diagnostic.Message, diagnostic.Line)).Should().Equal(
            ("Exported 'Bare' has no ;; documentation.", 7));
    }

    /// <summary>
    ///  An Entry: label of a .proc names its own local, even when the local has a ;; block of its own and other
    ///  documented locals come before it.
    /// </summary>
    [TestMethod]
    public void ProcEntriesAreItsLocals()
    {
        DocumentationSet set = Set("""
            .cpu Mos6502
            ;; Plots a block.
            ;; Entry:
            ;;   SameRow = plots in the row already set up
            ;;   Done = returns
            .proc Plot
                lsr a
            ;; Stores the mask.
            Mask:
                sta $2E
            ;; Plots in the row already set up.
            SameRow:
                lda $30
            Done:
                rts
            .endproc

            ;; The next routine.
            .proc Other
                rts
            .endproc
            """);

        new DocumentationResolver(set).Check().Should().BeEmpty();
        Required(set.FindRoutine("Plot::SameRow")).Name.Should().Be("Plot::SameRow");
        Required(set.FindRoutine("Plot::Done")).Name.Should().Be("Plot");

        // A routine written once per build lists each build's entries; only the assembled build's are checked.
        DocumentationSet builds = Set("""
            .cpu Mos6502
            WIDE = 1
            .if WIDE
            ;; Scrolls, wide.
            ;; Entry:
            ;;   Wide = the wide loop
            .proc Scroll
            Wide:
                rts
            .endproc
            .else
            ;; Scrolls, narrow.
            ;; Entry:
            ;;   Narrow = the narrow loop
            .proc Scroll
            Narrow:
                rts
            .endproc
            .endif
            """);

        new DocumentationResolver(builds).Check().Should().BeEmpty();

        // In banked code another bank's routine can lie between a routine's start and its own local.
        DocumentationSet banked = Set("""
            .cpu Mos6502
            ;; Pushes a value.
            ;; Entry:
            ;;   Late = pushes it from A
            .proc Push
                nop
                nop
            Late:
                rts
            .endproc

                .logicalorg $1001
            ;; The other bank's routine.
            .proc Other
                rts
            .endproc
                .logicalorg
            """);

        new DocumentationResolver(banked).Check().Should().BeEmpty();
    }

    /// <summary>
    ///  A routine's Entry: section under a condition the build doesn't take is not checked, for the conditions the
    ///  assembler writes: a negated test (<c>.not</c>) joined to another, and <c>.ifdef</c> and <c>.ifndef</c>, which
    ///  count a macro as defined as the assembler does, but only one defined before them.
    /// </summary>
    [TestMethod]
    public void EntriesOfOtherBuildsAreNotChecked()
    {
        foreach (string text in (string[])[
            """
            .cpu Mos6502
            WIDE = 1
            FAST = 1
            .if WIDE && .not FAST
            ;; Scrolls, slowly.
            ;; Entry:
            ;;   Slow = the slow loop
            .proc Scroll
            Slow:
                rts
            .endproc
            .else
            ;; Scrolls.
            .proc Scroll
                rts
            .endproc
            .endif
            """,
            """
            .cpu Mos6502
            .ifdef NARROW
            ;; Scrolls, narrow.
            ;; Entry:
            ;;   Narrow = the narrow loop
            .proc Scroll
            Narrow:
                rts
            .endproc
            .endif
            ;; The next routine.
            .proc Other
                rts
            .endproc
            """,
            """
            .cpu Mos6502
            ;; Marks a feature.
            .macro WIDE
            .endmacro
            .ifdef WIDE
            ;; Scrolls, wide.
            ;; Entry:
            ;;   Wide = the wide loop
            .proc Scroll
            Wide:
                rts
            .endproc
            .else
            ;; Scrolls, narrow.
            ;; Entry:
            ;;   Narrow = the narrow loop
            .proc Scroll
            Narrow:
                rts
            .endproc
            .endif
            """,
            """
            .cpu Mos6502
            .ifdef WIDE
            ;; Scrolls, wide.
            ;; Entry:
            ;;   Wide = the wide loop
            .proc Scroll
            Wide:
                rts
            .endproc
            .else
            ;; Scrolls, narrow.
            ;; Entry:
            ;;   Narrow = the narrow loop
            .proc Scroll
            Narrow:
                rts
            .endproc
            .endif

            ;; Marks a feature, after the .ifdef has been read: the assembler takes the narrow branch.
            .macro WIDE
            .endmacro
            """])
        {
            new DocumentationResolver(Set(text)).Check().Should().BeEmpty(text);
        }
    }

    private static T Required<T>(T? value) where T : class =>
        value ?? throw new AssertFailedException("Expected a value.");

    private static DocumentationFile Parse(string text) => DocumentationParser.Parse(text, "test.asm");

    private static DocumentationSet Set(string text, string path = "test.asm") =>
        DocumentationSet.Create([DocumentationParser.Parse(text, path)], Assemble(text));

    private static AssemblyResult Assemble(string text) =>
        new NativeAssembler().Assemble(
            new AssemblySource(text, "test.asm"),
            new AssemblyOptions(ProcessorVariant.Mos6502, origin: 0x1000, imageSize: 0x100));
}
