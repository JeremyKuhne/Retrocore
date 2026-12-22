// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Media;
using Retrocore.Pascal;
using Retrocore.Pascal.Source;

namespace Retrocore.Tests;

/// <summary>
///  Exactness, edge-case, and zero-allocation regression tests for the optimized <see cref="Retrocore.Basic"/> and
///  <see cref="Retrocore.Pascal"/> parsing, scanning, lookup, and lint paths.
/// </summary>
[TestClass]
public sealed class BasicAndPascalPerfTests
{
    /// <summary>
    ///  Verifies <see cref="BasicProgram.SplitLines"/>, linear unnumbered-line numbering and label binding, cached
    ///  stack tokens, <see cref="BasicSource.Analyze"/> token reuse across dialects, and <see cref="BasicSource.SiteAt"/>
    ///  binary-search boundary resolution.
    /// </summary>
    [TestMethod]
    public void BasicLineSplittingLabelNumberingAnalysisAndSiteLookupPreserveExactSemantics()
    {
        string[] lineInputs =
        [
            "",
            "10 PRINT \"HELLO\"",
            "10 A=1\r\n20 B=2\r30 C=3\n40 D=4\r\r\n50 E=5\n",
            "10 A=1\f20 B=2\u008530 C=3\u202840 D=4\u202950 E=5",
        ];

        foreach (string input in lineInputs)
        {
            string[] expected = input.ReplaceLineEndings("\n").Split('\n');
            BasicProgram.SplitLines(input).Should().Equal(expected);
        }

        // Prime lazy dialect stack tokens and verify zero allocations afterward.
        _ = BasicDialect.AppleSoft.StackForToken;
        _ = BasicDialect.AppleSoft.StackGosubToken;
        Allocations.During(() =>
        {
            _ = BasicDialect.AppleSoft.StackForToken;
            _ = BasicDialect.AppleSoft.StackGosubToken;
        }).Should().Be(0);

        List<string> appleSoftLines =
        [
            "REM retrocore applesoft step 10",
            "10 GOSUB @init",
            "   FOR I = 1 TO 20",
            "   VALUE%(I) = I * 2 : TITLE$ = \"ROW\"",
            "   IF VALUE%(I) > 20 THEN @finish",
            "   NEXT I",
            "60 PRINT \"TIGHT GAP\"",
            "   PRINT \"FALLBACK TO 61\"",
            "65 GOTO @finish",
            "@init",
            "   DIM VALUE%(32)",
            "   RETURN",
            "finish:",
            "   PRINT TITLE$; VALUE%(1)",
            "   END",
        ];

        string appleSoftText = string.Join("\r\n", appleSoftLines);
        BasicSource analyzed = BasicSource.Analyze(appleSoftText);
        BasicParseResult directParse = BasicProgram.Parse(appleSoftText);

        analyzed.Diagnostics.Should().BeEmpty();
        analyzed.NumberedLines.Select(line => line.Number).Should().Equal(
            directParse.Lines.Where(line => line.Number >= 0).Select(line => line.Number));

        BasicProgram parsedProgram = directParse.Program ?? throw new InvalidOperationException();
        for (int index = 0; index < analyzed.NumberedLines.Count; index++)
        {
            BasicSourceLine sourceLine = analyzed.NumberedLines[index];
            BasicLine parsedLine = parsedProgram.Lines.Single(line => line.Number == sourceLine.Number);
            sourceLine.Tokens.ToArray().Should().Equal(parsedLine.Tokens.ToArray());
        }

        // Verify tight-gap step-down from 60 -> 61 before pinned line 65.
        analyzed.NumberedLines.Select(line => line.Number).Should().Contain([60, 61, 65]);

        // Verify SiteAt binary-search boundary preference ("Just past one site and on the next: the next").
        BasicSource compact = BasicSource.Analyze("10PRINTA$(I)\n20END", BasicDialect.AppleSoft);
        for (int line = 0; line < compact.Lines.Count; line++)
        {
            string lineText = compact.Lines[line];
            for (int col = 0; col <= lineText.Length + 1; col++)
            {
                BasicSite? linear = LinearSiteAt(compact.Sites, line, col);
                compact.SiteAt(line, col).Should().Be(linear, $"line {line} col {col}");
            }
        }

        // Verify Business BASIC GluedWord distinguishes `10PRINT` (after line number: allowed) from `1THEN` (glued).
        BasicSource business = BasicSource.Analyze(
            "10PRINT \"OK\"\n20 IF COUNT = 1THEN 10\n",
            BasicDialect.BusinessBasic);

        business.Diagnostics.Should().ContainSingle(diagnostic => diagnostic.Message.Contains("THEN", StringComparison.Ordinal));

        // Verify BBC BASIC inline assembler mnemonics and case-sensitive variable scanning.
        BasicSource bbc = BasicSource.Analyze(
            """
            10 DIM code% 32
            20 FOR pass% = 0 TO 2 STEP 2
            30 P% = code%
            40 [OPT pass% : .entry lda #1 : sta &70 : rts : ]
            50 NEXT pass%
            60 CALL entry
            """,
            BasicDialect.BbcBasic);

        bbc.Diagnostics.Should().BeEmpty();
        bbc.Sites.Should().Contain(site => site.Kind == BasicSiteKind.Variable && site.Name == "entry");
    }

    /// <summary>
    ///  Verifies <see cref="PascalLexer.Lines"/>, zero-allocation <see cref="PascalProgram.IsMainFile"/>,
    ///  zero-allocation <see cref="PascalLint.StoredTextLength"/>, <see cref="PascalNames"/> span lookups, and
    ///  <see cref="PascalLint"/> 8-character collision rules.
    /// </summary>
    [TestMethod]
    public void PascalLexerMainFileDetectionStoredLengthAndEightCharLintMatchReferenceAndZeroAlloc()
    {
        string[] lineInputs =
        [
            "",
            "PROGRAM Solo;",
            "A\r\nB\rC\nD\r\r\nE\n\rF\r",
            "KEEP\fFORMFEED\u2028AND_LS",
        ];

        foreach (string input in lineInputs)
        {
            string[] expected = input.Replace("\r\n", "\n", StringComparison.Ordinal).Replace('\r', '\n').Split('\n');
            PascalLexer.Lines(input).Should().Equal(expected);
        }

        string[] mainCandidates =
        [
            "",
            "   \r\n  ",
            "(** Header doc *)\n(*$R-*)\n{ brace }\nPROGRAM Demo;",
            "(* (*) still inside comment until here *) UNIT DiskIo;",
            "(* unclosed comment PROGRAM Demo;",
            "(\n* not a comment *) PROGRAM Demo;",
            "SEPARATE_EXTRA UNIT SegUnit;",
            "PROCEDURE IncludedHelper;",
            "123",
        ];

        foreach (string candidate in mainCandidates)
        {
            bool reference = PascalLexer.Tokenize(candidate, "").FirstOrDefault(token => !token.IsComment) is { } first
                && (first.Is("PROGRAM") || first.Is("UNIT") || first.Is("SEPARATE"));

            PascalProgram.IsMainFile(candidate).Should().Be(reference, $"input: {candidate}");
        }

        string realisticHeader = "(** Multi-line file header.\n    Second line. *)\n(*$S+*)\nUNIT SampleUnit;\nINTERFACE\n";
        _ = PascalProgram.IsMainFile(realisticHeader);
        Allocations.During(() => _ = PascalProgram.IsMainFile(realisticHeader)).Should().Be(0);

        // Verify StoredTextLength matches StoredLength(PascalTextFile.Write(...)) across all edge cases with 0 B alloc.
        string[][] textCases =
        [
            [""],
            ["PROGRAM EmptyEnd;", "BEGIN", "END.", ""],
            ["   ", "\t  ", new string(' ', 30) + "INDENTED   ", new string(' ', 235) + "DEEP"],
            [new string('A', 600), new string(' ', 20) + new string('B', 520), "END."],
            [.. Enumerable.Range(0, 80).Select(index => new string(' ', index % 40) + $"LineNumber{index}: Count := {index};")],
        ];

        foreach (string[] lines in textCases)
        {
            int expected = ReferenceStoredLength(lines);
            PascalLint.StoredTextLength(lines).Should().Be(expected);
        }

        string[] measuredLines = textCases[^1];
        _ = PascalLint.StoredTextLength(measuredLines);
        Allocations.During(() => _ = PascalLint.StoredTextLength(measuredLines)).Should().Be(0);

        // Verify zero-allocation PascalNames / PascalToken.Is / PascalScope.Find / PascalProgram.TokenAt lookups.
        PascalProgram sampleProgram = AnalyzeSampleWithCollisionCases();
        PascalToken keywordToken = sampleProgram.Files[0].Tokens.First(token => token.Kind == PascalTokenKind.Keyword);
        PascalScope innerScope = sampleProgram.Scopes.First(scope => scope.Owner?.Name == "OuterRoutine");

        _ = PascalNames.IsKeyword("PROCEDURE");
        _ = PascalNames.IsStandard("WRITELN");
        _ = PascalNames.IsLaterKeyword("OTHERWISE");
        _ = keywordToken.Is("PROGRAM");
        _ = innerScope.Find("SharedPrefixAlpha");
        _ = sampleProgram.TokenAt(sampleProgram.Root, 2, 0);

        Allocations.During(() =>
        {
            _ = PascalNames.IsKeyword("procedure");
            _ = PascalNames.IsStandard("writeln");
            _ = PascalNames.IsLaterKeyword("otherwise");
            _ = keywordToken.Is("PROGRAM");
            _ = innerScope.Find("SharedPrefixAlpha");
            _ = sampleProgram.TokenAt(sampleProgram.Root, 2, 0);
        }).Should().Be(0);

        // Verify analyzed PascalProgram and PascalScope collections are genuinely read-only so precomputed indexes
        // cannot drift out of sync with collection contents.
        ((ICollection<PascalSourceFile>)sampleProgram.Files).IsReadOnly.Should().BeTrue();
        ((ICollection<PascalInclude>)sampleProgram.Includes).IsReadOnly.Should().BeTrue();
        ((ICollection<PascalScope>)sampleProgram.Scopes).IsReadOnly.Should().BeTrue();
        ((ICollection<PascalDeclaration>)sampleProgram.Declarations).IsReadOnly.Should().BeTrue();
        ((ICollection<PascalReference>)sampleProgram.References).IsReadOnly.Should().BeTrue();
        ((ICollection<PascalDocComment>)sampleProgram.StrayDocs).IsReadOnly.Should().BeTrue();
        ((ICollection<PascalDeclaration>)innerScope.Declarations).IsReadOnly.Should().BeTrue();

        // Verify PascalSourceFile record equality, stable hash code across lazy Lines access, and `with` invalidation.
        IReadOnlyList<PascalToken> sharedTokens = sampleProgram.Files[0].Tokens;
        PascalSourceFile recordA = new("A.TEXT", "ONE\nTWO", sharedTokens);
        PascalSourceFile recordB = new("A.TEXT", "ONE\nTWO", sharedTokens);
        int hashBefore = recordA.GetHashCode();
        recordA.Should().Be(recordB);
        recordA.Lines.Should().Equal("ONE", "TWO");
        recordA.GetHashCode().Should().Be(hashBefore);
        recordA.Should().Be(recordB);
        PascalSourceFile updatedRecord = recordA with { Text = "ONE\nTWO\nTHREE" };
        updatedRecord.Lines.Should().Equal("ONE", "TWO", "THREE");

        // Verify TokenAt binary search matches linear `StartsHere ?? Contains` at every (line, column) in Sample
        // (including "First.Value" dot boundaries and multi-line doc comments).
        PascalProgram classicSample = PascalProgram.Analyze(
            Path.Join("SRC", "SAMPLE.TEXT"),
            new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
            {
                [Path.Join("SRC", "SAMPLE.TEXT")] = PascalSourceTests.Sample,
                [Path.Join("SRC", "PART.TEXT")] = PascalSourceTests.Part,
            }.GetValueOrDefault);

        PascalSourceFile mainFile = classicSample.Files[0];
        for (int line = 0; line < mainFile.Lines.Length; line++)
        {
            int maxCol = mainFile.Lines[line].Length + 1;
            for (int col = 0; col <= maxCol; col++)
            {
                PascalToken? expectedToken = LinearTokenAt(mainFile.Tokens, line, col);
                classicSample.TokenAt(mainFile.Path, line, col).Should().Be(expectedToken, $"line {line} col {col}");
            }
        }

        // Verify FindLink and CheckNames name-8 edge cases.
        List<PascalDiagnostic> diagnostics = PascalLint.Check(sampleProgram, bibliography: null);
        List<PascalDiagnostic> name8 = [.. diagnostics.Where(diagnostic => diagnostic.Rule == "name-8")];

        // 1) SharedPrefixBeta collides with SharedPrefixAlpha, AND a 3rd declaration SharedPrefixAlpha (duplicate name
        //    of First) still reports collision against SharedPrefixBeta (Second)!
        // 2) Inner scope's LaterOuter2 collides with LaterOuter1 declared LATER in the enclosing scope!
        // 3) Record field SharedPrefixRec does NOT collide with enclosing scope!
        name8.Select(diagnostic => diagnostic.Message).Should().Contain(
            message => message.Contains("'SharedPrefixBeta' and 'SharedPrefixAlpha'", StringComparison.Ordinal));

        name8.Select(diagnostic => diagnostic.Message).Should().Contain(
            message => message.Contains("'SharedPrefixAlpha' and 'SharedPrefixBeta'", StringComparison.Ordinal));

        name8.Select(diagnostic => diagnostic.Message).Should().Contain(
            message => message.Contains("'LaterOuter2' and 'LaterOuter1'", StringComparison.Ordinal));

        name8.Select(diagnostic => diagnostic.Message).Should().NotContain(
            message => message.Contains("SharedPrefixRec", StringComparison.Ordinal));

        sampleProgram.FindLink("OuterRoutine.NestedHelper")?.Name.Should().Be("NestedHelper");
        sampleProgram.FindLink("utine.NestedHelper").Should().BeNull("partial scope name must not match");
        sampleProgram.FindLink("HISTNAME")?.Name.Should().Be("OuterRoutine");

        // Verify PcodeSourceWriter formats non-printable segment names via the stackalloc hex formatter.
        byte[] codeBlock = new byte[1024];
        codeBlock[0] = 1;
        codeBlock[2] = 4;
        codeBlock[64] = 0x01;
        codeBlock[65] = 0xFF;
        codeBlock[512] = 0xD7; // RNP 0
        codeBlock[513] = 0x00;
        codeBlock[514] = 0x02;
        codeBlock[515] = 0x01;
        PcodeSource written = PcodeSourceWriter.Write(codeBlock);
        written.Text.Should().Contain(".byte $01, $FF, $00, $00, $00, $00, $00, $00");
    }

    private static PascalToken? LinearTokenAt(IReadOnlyList<PascalToken> tokens, int line, int column) =>
        tokens.FirstOrDefault(token => token.Contains(line, column) && (token.EndLine != line || token.EndColumn != column))
            ?? tokens.FirstOrDefault(token => token.Contains(line, column));

    private static BasicSite? LinearSiteAt(IReadOnlyList<BasicSite> sites, int line, int column)
    {
        BasicSite? found = null;
        foreach (BasicSite site in sites)
        {
            if (site.Line > line) { break; }
            if (site.Line != line || !site.Contains(column)) { continue; }
            found = site;
            if (column < site.End) { break; }
        }

        return found;
    }

    private static int ReferenceStoredLength(string[] lines)
    {
        const int Piece = 512;
        List<string> pieces = [];
        foreach (string line in lines)
        {
            if (line.Length <= Piece)
            {
                pieces.Add(line);
                continue;
            }

            for (int start = 0; start < line.Length; start += Piece)
            {
                pieces.Add(line[start..Math.Min(start + Piece, line.Length)]);
            }
        }

        return PascalLint.StoredLength(PascalTextFile.Write(string.Join('\n', pieces)));
    }

    private static PascalProgram AnalyzeSampleWithCollisionCases()
    {
        const string Source = """
            (** Test program for 8-char collision and link resolution. *)

            PROGRAM TestProg;

            TYPE
              Holder = RECORD
                SharedPrefixRec: INTEGER (** Field in record scope does not collide with outer variable. *)
              END;

            VAR
              SharedPrefixAlpha: INTEGER;
              SharedPrefixBeta: INTEGER;
              SharedPrefixAlpha: INTEGER;

            (** Outer routine.

                Also: HISTNAME (UCSD20) *)
            PROCEDURE OuterRoutine;
            VAR
              LaterOuter2: INTEGER;

              (** Nested helper. *)
              PROCEDURE NestedHelper;
              BEGIN
              END;

            BEGIN
              NestedHelper
            END;

            VAR
              LaterOuter1: INTEGER;

            BEGIN
              OuterRoutine
            END.
            """;

        Dictionary<string, string> files = new(StringComparer.OrdinalIgnoreCase)
        {
            [Path.Join("SRC", "TESTPROG.TEXT")] = Source,
        };

        return PascalProgram.Analyze(Path.Join("SRC", "TESTPROG.TEXT"), files.GetValueOrDefault);
    }
}
