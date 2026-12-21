// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using BenchmarkDotNet.Attributes;
using Retrocore.Basic;
using Retrocore.Pascal.Source;

namespace Retrocore.Perf;

/// <summary>
///  Benchmarks <see cref="BasicSource"/> parsing, scanning, and site lookup alongside <see cref="PascalProgram"/>
///  multi-file analysis, main-file discovery, navigation queries, and <see cref="PascalLint"/> checks.
/// </summary>
[MemoryDiagnoser]
public class BasicAndPascalBenchmarks
{
    private string _labeledAppleSoft = "";
    private string _businessBasic = "";
    private string _bbcBasic = "";
    private string _pascalRoot = "";
    private Dictionary<string, string> _pascalFiles = [];
    private string[] _mainDiscoveryTexts = [];
    private PascalProgram? _warmPascalProgram;
    private (string Path, int Line, int Column)[] _warmPositions = [];
    private string[] _warmLinkTargets = [];

    /// <summary>
    ///  Initializes benchmark inputs and warm Pascal analysis indexes.
    /// </summary>
    [GlobalSetup]
    public void Setup()
    {
        _labeledAppleSoft = BuildLabeledAppleSoftProgram(blocks: 35);
        _businessBasic = BuildBusinessBasicProgram(linesCount: 200);
        _bbcBasic = BuildBbcBasicProgram(routines: 28);

        _pascalRoot = Path.Join("SRC", "BENCHUNIT.TEXT");
        _pascalFiles = BuildMultiFilePascalProgram(_pascalRoot);
        _warmPascalProgram = PascalProgram.Analyze(_pascalRoot, _pascalFiles.GetValueOrDefault);

        List<(string Path, int Line, int Column)> positions = [];
        foreach (PascalDeclaration declaration in _warmPascalProgram.Declarations)
        {
            PascalToken token = declaration.Token;
            positions.Add((token.File, token.Line, token.Column));
        }

        foreach (PascalReference reference in _warmPascalProgram.References)
        {
            PascalToken token = reference.Token;
            positions.Add((token.File, token.Line, token.Column));
        }

        _warmPositions = [.. positions];

        List<string> links = [];
        foreach (PascalDeclaration declaration in _warmPascalProgram.Declarations)
        {
            links.Add(declaration.QualifiedName);
            links.Add(declaration.Name);
        }

        _warmLinkTargets = [.. links];

        string mainBody = _pascalFiles[_pascalRoot];
        string includeBody = _pascalFiles[Path.Join("SRC", "PART1.TEXT")];
        _mainDiscoveryTexts = new string[64];
        for (int index = 0; index < _mainDiscoveryTexts.Length; index++)
        {
            _mainDiscoveryTexts[index] = (index & 1) == 0 ? mainBody : includeBody;
        }
    }

    /// <summary>
    ///  Parses, numbers labels, crunches, scans sites, and runs <see cref="BasicSource.SiteAt"/> across a ~250-line
    ///  mixed labeled/numbered AppleSoft BASIC program.
    /// </summary>
    /// <returns>Site and line hit checksum.</returns>
    [Benchmark]
    public int BasicAnalyzeLabeledAppleSoft()
    {
        BasicSource source = BasicSource.Analyze(_labeledAppleSoft);
        int hits = source.Sites.Count + source.NumberedLines.Count;
        for (int line = 0; line < source.Lines.Count; line += 3)
        {
            if (source.SiteAt(line, 6) is not null) { hits++; }
            if (source.SiteAt(line, 16) is not null) { hits++; }
        }

        return hits;
    }

    /// <summary>
    ///  Analyzes a 200-line Apple III Business BASIC program and a ~170-line BBC BASIC program with inline 6502
    ///  assembly blocks.
    /// </summary>
    /// <returns>Total sites and numbered lines analyzed.</returns>
    [Benchmark]
    public int BasicAnalyzeBusinessAndBbc()
    {
        BasicSource business = BasicSource.Analyze(_businessBasic, BasicDialect.BusinessBasic);
        BasicSource bbc = BasicSource.Analyze(_bbcBasic, BasicDialect.BbcBasic);
        return business.Sites.Count + bbc.Sites.Count + business.NumberedLines.Count + bbc.NumberedLines.Count;
    }

    /// <summary>
    ///  Runs full multi-file <see cref="PascalProgram.Analyze(string, Func{string, string?})"/> and
    ///  <see cref="PascalLint.Check"/> across a 4-file (~600-line) Apple Pascal unit with nested scopes, records,
    ///  <c>WITH</c> blocks, doc links, and <c>Also:</c> historical names.
    /// </summary>
    /// <returns>Total declarations, references, and diagnostics.</returns>
    [Benchmark]
    public int PascalAnalyzeAndLintMultiFile()
    {
        PascalProgram program = PascalProgram.Analyze(_pascalRoot, _pascalFiles.GetValueOrDefault);
        List<PascalDiagnostic> diagnostics = PascalLint.Check(program, bibliography: null);
        return program.Declarations.Count + program.References.Count + diagnostics.Count;
    }

    /// <summary>
    ///  Runs warm <see cref="PascalProgram.TokenAt"/>, <see cref="PascalProgram.DeclarationAt"/>,
    ///  <see cref="PascalProgram.FindLink"/>, and <see cref="PascalProgram.Resolve"/> across every declaration and
    ///  reference in the analyzed multi-file Pascal unit.
    /// </summary>
    /// <returns>Total resolved declarations and links.</returns>
    [Benchmark]
    public int PascalWarmNavigationAndResolution()
    {
        if (_warmPascalProgram is not { } program) { return 0; }
        int resolved = 0;
        for (int index = 0; index < _warmPositions.Length; index++)
        {
            (string path, int line, int column) = _warmPositions[index];
            if (program.DeclarationAt(path, line, column) is not null)
            {
                resolved++;
            }
        }

        for (int index = 0; index < _warmLinkTargets.Length; index++)
        {
            if (program.FindLink(_warmLinkTargets[index]) is not null)
            {
                resolved++;
            }
        }

        return resolved;
    }

    /// <summary>
    ///  Scans 64 multi-hundred-line Pascal main and include files via <see cref="PascalProgram.IsMainFile"/>.
    /// </summary>
    /// <returns>Number of main files detected.</returns>
    [Benchmark]
    public int PascalIsMainFileDiscovery()
    {
        int mainCount = 0;
        for (int index = 0; index < _mainDiscoveryTexts.Length; index++)
        {
            if (PascalProgram.IsMainFile(_mainDiscoveryTexts[index]))
            {
                mainCount++;
            }
        }

        return mainCount;
    }

    private static string BuildLabeledAppleSoftProgram(int blocks)
    {
        List<string> lines =
        [
            "REM retrocore applesoft step 5",
            "10 DIM BUFFER%(64), LABEL$(16)",
            "   DEF FN SCALE(X) = X * 3 + 1",
            "   GOSUB @setup",
        ];

        for (int block = 0; block < blocks; block++)
        {
            lines.Add($"@section_{block}");
            lines.Add($"   TOTAL = TOTAL + FN SCALE({block + 1})");
            lines.Add($"   BUFFER%({(block % 32) + 1}) = TOTAL + {block}");
            lines.Add($"   LABEL$({(block % 8) + 1}) = \"ITEM-{block}\"");
            lines.Add($"   IF BUFFER%({(block % 32) + 1}) > 500 THEN @next_{block}");
            lines.Add($"   GOSUB @helper_{block % 5}");
            lines.Add($"next_{block}:");
        }

        lines.Add("   GOTO @done");
        lines.Add("@setup");
        lines.Add("   TOTAL = 0");
        lines.Add("   RETURN");
        for (int helper = 0; helper < 5; helper++)
        {
            lines.Add($"@helper_{helper}");
            lines.Add($"   TOTAL = TOTAL + {helper + 1}");
            lines.Add("   RETURN");
        }

        lines.Add("@done");
        lines.Add("   PRINT \"TOTAL=\"; TOTAL");
        lines.Add("   END");
        return string.Join('\n', lines);
    }

    private static string BuildBusinessBasicProgram(int linesCount)
    {
        List<string> lines =
        [
            "10 DIM ACCOUNT.TOTAL&(32), RECORD.NAME$(32)",
        ];

        for (int index = 1; index < linesCount; index++)
        {
            int number = (index + 1) * 10;
            int slot = (index % 32) + 1;
            lines.Add(
                $"{number} ACCOUNT.TOTAL&({slot}) = ACCOUNT.TOTAL&({slot}) + {index} : RECORD.NAME$({slot}) = \"ACCT\" : IF ACCOUNT.TOTAL&({slot}) < 0 THEN 10");
        }

        return string.Join('\n', lines);
    }

    private static string BuildBbcBasicProgram(int routines)
    {
        List<string> lines =
        [
            "10 DIM code% 256, table%(32)",
            "20 FOR pass% = 0 TO 2 STEP 2",
            "30 P% = code%",
            "40 [OPT pass%",
            "50 .entry lda #0 : tax : .clear sta &70,X : inx : cpx #16 : bne clear : rts",
            "60 ]",
            "70 NEXT pass%",
        ];

        int lineNumber = 80;
        for (int index = 0; index < routines; index++)
        {
            lines.Add($"{lineNumber} PROCstep{index}(index%, {index + 1})");
            lineNumber += 10;
        }

        lines.Add($"{lineNumber} END");
        lineNumber += 10;

        for (int index = 0; index < routines; index++)
        {
            lines.Add($"{lineNumber} DEF PROCstep{index}(slot%, delta%)");
            lineNumber += 10;
            lines.Add($"{lineNumber} table%(slot% AND 31) = FNclamp(table%(slot% AND 31) + delta%)");
            lineNumber += 10;
            lines.Add($"{lineNumber} ENDPROC");
            lineNumber += 10;
        }

        lines.Add($"{lineNumber} DEF FNclamp(value%) = value% AND &FFFF");
        return string.Join('\n', lines);
    }

    private static Dictionary<string, string> BuildMultiFilePascalProgram(string root)
    {
        string folder = Path.GetDirectoryName(root) ?? "SRC";
        List<string> mainLines =
        [
            "(** Benchmark unit exercising Apple Pascal lexical, structural, and style analysis. *)",
            "",
            "UNIT BenchUnit;",
            "",
            "INTERFACE",
            "",
            "CONST",
            "  (** Maximum buffered blocks. *)",
            "  MaxBlocks = 64;",
            "",
            "TYPE",
            "  (** Block header descriptor. *)",
            "  BlockHeader = RECORD",
            "    BlockNumber: INTEGER; (** Logical block index. *)",
            "    ByteCount: INTEGER; (** Active byte length. *)",
            "    DirtyFlag: BOOLEAN (** Needs flush to disk. *)",
            "  END;",
            "",
        ];

        for (int index = 0; index < 18; index++)
        {
            mainLines.Add($"(** Reads or updates block slot {index} using <BlockHeader>.");
            mainLines.Add("");
            mainLines.Add("    Parameters: Slot = slot index; Count = byte count");
            mainLines.Add("    Returns: updated count.");
            mainLines.Add($"    Also: BSLOT{index:D2} (UCSD20) *)");
            mainLines.Add($"FUNCTION Slot{index:D2}Process(Slot, Count: INTEGER): INTEGER;");
            mainLines.Add("");
        }

        mainLines.Add("IMPLEMENTATION");
        mainLines.Add("");
        mainLines.Add("VAR");
        mainLines.Add("  Headers: ARRAY[0..MaxBlocks] OF BlockHeader; (** Cached headers. *)");
        mainLines.Add("  ActiveSlot: INTEGER; (** Current slot cursor. *)");
        mainLines.Add("");
        mainLines.Add("(*$I PART1*)");
        mainLines.Add("(*$I PART2*)");
        mainLines.Add("(*$I PART3*)");
        mainLines.Add("");
        mainLines.Add("BEGIN");
        mainLines.Add("  ActiveSlot := 0");
        mainLines.Add("END.");
        mainLines.Add("");

        Dictionary<string, string> files = new(StringComparer.OrdinalIgnoreCase)
        {
            [root] = string.Join('\n', mainLines),
        };

        for (int part = 1; part <= 3; part++)
        {
            List<string> partLines =
            [
                $"(** Implementation part {part} of <BenchUnit>. *)",
                "",
            ];

            int start = (part - 1) * 6;
            for (int index = start; index < start + 6; index++)
            {
                partLines.Add($"FUNCTION Slot{index:D2}Process;");
                partLines.Add("VAR");
                partLines.Add("  LocalTotal: INTEGER; (** Running total. *)");
                partLines.Add("");
                partLines.Add($"  (** Clamps a byte count inside <Slot{index:D2}Process>. *)");
                partLines.Add($"  FUNCTION Fn{index:D2}Clamp(Value: INTEGER): INTEGER;");
                partLines.Add("  BEGIN");
                partLines.Add($"    IF Value < 0 THEN Fn{index:D2}Clamp := 0");
                partLines.Add($"    ELSE IF Value > 512 THEN Fn{index:D2}Clamp := 512");
                partLines.Add($"    ELSE Fn{index:D2}Clamp := Value");
                partLines.Add("  END;");
                partLines.Add("");
                partLines.Add("BEGIN");
                partLines.Add($"  LocalTotal := Fn{index:D2}Clamp(Count);");
                partLines.Add("  WITH Headers[Slot] DO");
                partLines.Add("  BEGIN");
                partLines.Add("    BlockNumber := Slot;");
                partLines.Add("    ByteCount := LocalTotal;");
                partLines.Add("    DirtyFlag := LocalTotal > 0");
                partLines.Add("  END;");
                partLines.Add($"  Slot{index:D2}Process := Headers[Slot].ByteCount");
                partLines.Add("END;");
                partLines.Add("");
            }

            files[Path.Join(folder, $"PART{part}.TEXT")] = string.Join('\n', partLines);
        }

        return files;
    }
}
