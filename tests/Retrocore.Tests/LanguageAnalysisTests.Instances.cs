// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Debug;
using Retrocore.Debug.Language;

namespace Retrocore.Tests;

// The hover on an assembled 6502 instruction's mnemonic: that instruction, with its operand, not every form.
public sealed partial class LanguageAnalysisTests
{
    // A letter test expanded twice, a pointer increment, an indexed load that may cross a page, and a branch that a
    // label lets other code reach.
    private const string InstanceProbe = """
        ; retrocore: style=strict
        ;; A probe.

        .cpu Mos6502
        .org $0300

        ;; The text's address.
        TextPointer = $B8

        ;; Emits the letter test.
        .macro LetterTest
            ;; Tests for a letter.
            .proc IsLetter
            cmp #$41
            bcc Done
            sbc #$5B
            sec
            sbc #$A5
        ;; Returns.
        Done:
            rts
            .endproc
        .endmacro

        ;; The first copy.
        .scope First
            LetterTest
        .endscope

        ;; The second copy.
        .scope Second
            LetterTest
        .endscope

        ;; Advances the pointer.
        Advance:
            inc TextPointer
            lda $12F0,x
            cmp TextPointer
            cpx #3
        ;; Reached from elsewhere too.
        Again:
            bne Advance
            rts

        ;; Branches when Z is set.
        .macro IfEqual target
            beq target
        .endmacro

        ;; Branches once after a compare and once after a load.
        Twice:
            cmp #1
            IfEqual Twice
            lda #2
            IfEqual Twice
            rts

        ;; Compares, then a routine others call starts at the branch.
        Entered:
            cmp #4
            .proc Check
            bne Entered
            rts
            .endproc

        ;; The skip trick: falling through runs the compare as BIT's operand.
        Skip:
            lda #0
            .byte $2C
        Alternative:
            cmp #5
            bne Skip
            rts

        ;; A row.
        Row = $10

        ;; A column.
        Col = $20

        ;; Subtracts from a cell.
        Grid:
            lda (Row)*2+(Col)
            sbc #1
            bmi Grid
            rts

        ;; Data that reads as a compare.
        Table:
            .byte $C9, $05
            bne Table
            rts

        .cpu Wdc65C02

        ;; The 65C02 sets the flags from the decimal result too.
        Corrected:
            sbc #2
            rts
        """;

    /// <summary>
    ///  Hovering an assembled instruction's mnemonic describes that instruction: its operand and mode, what each flag
    ///  it changes then says, its bytes and cycles, and each expansion's address, with a link to every form instead of
    ///  the table; a branch says when it is taken after the compare just before it, unless a label lets other code
    ///  reach it.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task HoverDescribesTheAssembledInstruction()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-instance").FullName;
        try
        {
            string text = InstanceProbe.ReplaceLineEndings("\n");
            string[] lines = text.Split('\n');
            string path = Path.GetFullPath(Path.Join(folder, "Probe.asm"));
            File.WriteAllText(path, text);

            // The SDK's index finishing reanalyzes every root; once it has, only edits do.
            await SdkIndex.For(SdkModules.RomDirectory).Completion;
            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            workspace.Update(path, text);
            (await workspace.AnalysisOfAsync(path, CancellationToken.None)).Should().NotBeNull();
            DocumentUri uri = DocumentUri.FromFileSystemPath(path);
            HoverHandler handler = new(workspace, new BasicDocuments(client));

            async Task<string> HoverAt(string statement)
            {
                int line = Array.FindIndex(lines, each => each.Trim() == statement);
                int column = lines[line].IndexOf(statement[..3], StringComparison.Ordinal);
                Hover? hover = await handler.Handle(Request(uri, line, column + 1));
                return hover?.Contents.Value ?? "";
            }

            // The analysis is stored before its attempt ends, so the hover describes the instance once the root is
            // idle, and the SDK index's own reanalysis may still be coming.
            async Task<string> SettledHoverAt(string statement, string expected)
            {
                for (int attempt = 0; ; attempt++)
                {
                    await workspace.IdleAsync(path, CancellationToken.None);
                    string found = await HoverAt(statement);
                    if (found.Contains(expected, StringComparison.Ordinal) || attempt == 100) { return found; }
                    await Task.Delay(100);
                }
            }

            string compare = await SettledHoverAt("cmp #$41", "**CMP** `#$41`");
            compare.Should().StartWith("**CMP** `#$41` · immediate")
                .And.Contain("Value: `$41` = 65 = `'A'`")
                .And.Contain("- **C**: set if A ≥ `$41` (unsigned)")
                .And.Contain("- **Z**: set if A = `$41`")
                .And.Contain("`C9 41` · 2 bytes · 2 cycles")
                .And.Contain("At `$0300`, `$030A` in Probe.asm, 2 expansions")
                .And.Contain("[All CMP modes](command:retrocore.instructionModes?%5B%22CMP%22%2C%22Mos6502%22%5D)")
                .And.NotContain("| Mode |");

            (await HoverAt("bcc Done")).Should().Contain("After `CMP #$41`, taken when A < `$41` (unsigned).")
                .And.Contain("Target: `Done` (offset +5)", "each expansion's Done has its own address")
                .And.Contain("2 cycles, 3 taken");

            (await HoverAt("inc TextPointer")).Should().Contain("Address: `TextPointer` = `$B8`")
                .And.Contain("At `$0314` in Probe.asm\n");

            (await HoverAt("lda $12F0,x")).Should().Contain("`BD F0 12` · 3 bytes · 4 cycles, 5 across a page");
            (await HoverAt("bne Advance")).Should().Contain("Target: `Advance` = `$0314` (offset -")
                .And.NotContain("taken when", "Again lets other code reach the branch with other flags");

            (await HoverAt("cmp TextPointer")).Should().Contain("- **C**: set if A ≥ the byte at `TextPointer` (unsigned)");
            (await HoverAt("beq target")).Should().Contain("2 expansions")
                .And.NotContain("taken when", "the second expansion follows a load, not the compare");

            (await HoverAt("bne Entered")).Should().NotContain("taken when", "Check starts at the branch, so callers reach it");
            (await HoverAt("bne Skip")).Should().NotContain("taken when", "falling through runs CMP #5 as BIT's operand");
            (await HoverAt("lda (Row)*2+(Col)")).Should().Contain("Address: `(Row)*2+(Col)` = `$40`");
            (await HoverAt("sbc #1")).Should().Contain("- **C**: set if the subtraction did not borrow\n")
                .And.Contain("- **N**: bit 7 of the result, in binary mode")
                .And.Contain("- **V**: set if the signed result overflows, in binary mode")
                .And.Contain("- **Z**: set if the result is zero, in binary mode");

            (await HoverAt("bmi Grid")).Should().Contain("After `SBC #1`, taken when bit 7 of the result is set, in binary mode.");
            (await HoverAt("sbc #2")).Should().Contain("- **N**: bit 7 of the result").And.NotContain("binary mode");
            (await HoverAt("bne Table")).Should().NotContain("taken when", ".byte $C9, $05 is data, not a compare");

            // An edit to another line leaves this line's text alone but moves it: the hover doesn't describe it at its
            // old address while the new analysis is pending (the mnemonic's forms stand in, with the line's bytes from
            // the last analysis, as before), and does at the new one after it.
            workspace.Update(path, text.Replace(".org $0300", ".org $0400", StringComparison.Ordinal));
            (await HoverAt("inc TextPointer")).Should().NotContain("At `$0314`");
            (await SettledHoverAt("inc TextPointer", "At `$0414`")).Should().Contain("At `$0414` in Probe.asm");

            // An edit that does not assemble leaves the last good analysis, whose lines are not the text's now.
            workspace.Update(path, $"    lda Undefined\n{text}");
            await workspace.IdleAsync(path, CancellationToken.None);
            lines = $"    lda Undefined\n{text}".Split('\n');
            (await HoverAt("cmp #$41")).Should().StartWith("**CMP**: ", "the mnemonic's forms, not another line's instance")
                .And.NotContain("Value:");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  An edit to an include two roots share reanalyzes only the root that owns it, so the other root's analysis is of
    ///  the old text: neither root's hover describes the instruction from the old text.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task HoverDoesNotDescribeFromAnOldSharedInclude()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-shared").FullName;
        try
        {
            string defs = Path.GetFullPath(Path.Join(folder, "defs.inc"));
            string first = Path.GetFullPath(Path.Join(folder, "first.asm"));
            string second = Path.GetFullPath(Path.Join(folder, "second.asm"));
            static string Root(int origin) => $".cpu Mos6502\n.org ${origin:X4}\n.include \"defs.inc\"\n    lda Buffer\n    rts\n";
            File.WriteAllText(defs, "Buffer = $0300\n");
            File.WriteAllText(first, Root(0x1000));
            File.WriteAllText(second, Root(0x2000));

            await SdkIndex.For(SdkModules.RomDirectory).Completion;
            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            HoverHandler handler = new(workspace, new BasicDocuments(client));
            async Task<string> HoverLoad(string root) =>
                (await handler.Handle(Request(DocumentUri.FromFileSystemPath(root), 3, 5)))?.Contents.Value ?? "";

            async Task<string> Settled(string root, string expected)
            {
                for (int attempt = 0; ; attempt++)
                {
                    await workspace.IdleAsync(root, CancellationToken.None);
                    string found = await HoverLoad(root);
                    if (found.Contains(expected, StringComparison.Ordinal) || attempt == 100) { return found; }
                    await Task.Delay(100);
                }
            }

            foreach (string root in new[] { first, second })
            {
                workspace.Update(root, File.ReadAllText(root));
                (await Settled(root, "Address: `Buffer` = `$0300`")).Should().Contain("Address: `Buffer` = `$0300`");
            }

            workspace.Update(defs, "Buffer = $0400\n");
            await workspace.IdleAsync(defs, CancellationToken.None);
            foreach (string root in new[] { first, second })
            {
                (await HoverLoad(root)).Should().NotContain("= `$0300`", $"{Path.GetFileName(root)} was assembled before the edit");
            }
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  The hover's link asks for every form of the mnemonic, which the table gives with each one's cycles: taken/not
    ///  for a branch, and a + where crossing a page costs one more.
    /// </summary>
    [TestMethod]
    public void InstructionModesListEveryFormWithItsCycles()
    {
        JsonObject request = new() { ["mnemonic"] = "LDA", ["cpu"] = "Mos6502" };
        string? modes = LanguageHost.InstructionModes(request)?["markdown"]?.GetValue<string>();
        modes.Should().Contain("| immediate `#value` | $A9 | 2 | N Z |")
            .And.Contain("| absolute,X `addr,x` | $BD | 4+ | N Z |")
            .And.Contain("| (zp),Y `(zp),y` | $B1 | 5+ | N Z |")
            .And.Contain("one cycle more when the index");

        InstructionDocs.Describe("STA", ProcessorVariant.Mos6502).Should().Contain("| absolute,X `addr,x` | $9D | 5 | none |");
        InstructionDocs.Describe("BNE", ProcessorVariant.Mos6502).Should().Contain("| relative `label` | $D0 | 3+/2 | none |");
        JsonObject unknown = new() { ["mnemonic"] = "LDA", ["cpu"] = "Nonesuch" };
        LanguageHost.InstructionModes(unknown)?["markdown"].Should().BeNull();
    }
}
