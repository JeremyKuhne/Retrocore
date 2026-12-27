// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Debug.Language;
using Retrocore.Hosting;

namespace Retrocore.Tests;

// The hover on an assembled 6502 instruction's mnemonic: that instruction, with its operand, not every form.
public sealed partial class LanguageAnalysisTests
{
    /// <summary>
    ///  The SDK's compact lookup still counts the bytes of a macro invocation and of the source it includes.
    /// </summary>
    [TestMethod]
    public void SdkLookupRetainsOutputLinesOfMacrosAndIncludes()
    {
        string root = Path.GetFullPath("IndexProbe.asm");
        string include = Path.GetFullPath("IndexProbe.inc");
        SourceAnalysis analysis = SourceAnalysis.Assemble(root, path => path == root
            ? ".include \"IndexProbe.inc\"\nEmitByte\n"
            : path == include ? ".macro EmitByte\n  .byte 1\n.endmacro\n.byte 2\n; No output\n" : null);

        analysis.Result.Success.Should().BeTrue();
        analysis.KeepSdkLookupData();

        analysis.HasEmitted(root, 1).Should().BeTrue("the invocation emitted a byte");
        analysis.HasEmitted(include, 1).Should().BeTrue("the macro body emitted a byte");
        analysis.HasEmitted(include, 3).Should().BeTrue("the included statement emitted a byte");
        analysis.HasEmitted(include, 4).Should().BeFalse("the comment emitted no bytes");
    }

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

        .cpu Mos6502
        .org $0451
        AlignSkip:
            lda #0
            .align 4,$2C
            cmp #5
            bne AlignSkip
        CrossCpuSkip:
        .cpu Wdc65C02
            .byte $2C
        .cpu Mos6502
            cmp #6
            bne CrossCpuSkip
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
            (await HoverAt("bne AlignSkip")).Should().NotContain("taken when", "alignment padding can also hide the compare");
            (await HoverAt("bne CrossCpuSkip")).Should().NotContain("taken when", "data can be written under a different CPU");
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

            string checksum = ".cpu Mos6502\n.org $0300\n.byte $2C\nChecksumSkip:\n.checksum\ncmp #5\nbne ChecksumSkip\n";
            workspace.Update(path, checksum);
            lines = checksum.Split('\n');
            (await SettledHoverAt("bne ChecksumSkip", "Target:")).Should().NotContain("taken when", "the checksum byte hides CMP");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Hovers for the other supported processors use their own operand forms, conditions, and effective-address
    ///  limits while the 8080 and 8085 remain distinguishable.
    /// </summary>
    /// <returns>The test.</returns>
    [TestMethod]
    public async Task HoverDescribesZ80IntelAndM6809Instructions()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-other-instances").FullName;
        try
        {
            string text = """
                .cpu Z80
                .org $1000
                    cp 5
                    jr nz, ZDone
                    ld a,[ix+5]
                    ret nz
                    ld a,5
                    ld a,[ZDone]
                    ld [ZDone],a
                    pop af
                    inc a
                    dec b
                    in a,[$20]
                    out [$20],a
                    jp [hl]
                    rst 8
                    cp 7
                ZEntry:
                    jr nz,ZEntry
                .macro BranchWhen condition
                    cp 5
                    jr condition,ZDone
                .endmacro
                    BranchWhen nz
                    BranchWhen z
                    .byte $DD,$CB,$00
                    cp 8
                    jr nz,ZDone
                    scf
                    cpi
                    jr c,ZBlock
                ZBlock:
                    ini
                    outd
                    inir
                    otir
                    cpi
                    jr nz,ZBlockDone
                ZBlockDone:
                ZDone:
                    nop

                .cpu I8080
                .org $2000
                    ldax b
                    ldax d
                    stax b
                    mvi a,5
                    pop psw
                    cpi 5
                    jnz I8080Done
                    cpi 7
                IEntry:
                    jnz IEntry
                    jpo I8080Done
                    in 5
                    out 6
                    pchl
                    rst 1
                    cpi ','
                    jnz IChar
                IChar:
                    nop
                    cp IChar
                    jnz ICallDone
                ICallDone:
                    nop
                I8080Done:
                    nop

                .cpu I8085
                .org $3000
                    cpi 6
                    jnz I8085Done
                    rstv
                    PCHL
                    RST 2
                I8085Done:
                    nop

                .cpu M6809
                .org $4000
                    cmpa #5
                    bhi MDone
                    lda <$12
                    lda [5,y]
                    lda $4100,pcr
                    jmp $4100,pcr
                    jsr $4100,pcr
                    lda [$4100,pcr]
                    cmpx >$9000
                    bne MDone
                    cmpa 5,y
                    beq MDone
                    cmpx <$12
                    beq MDirectDone
                MDirectDone:
                    lda #5
                    cmpa #6
                    bhs MDone
                    cmpa #7
                    blo MDone
                    lsla
                    andcc #$FE
                    orcc #$01
                    tfr a,cc
                    puls cc
                MDone:
                    nop

                .cpu HD6309
                .org $5000
                Flags = $4100
                    cmpw #5
                    bhi HDone
                    oim #$80,Flags
                    tim #1,[5,y]
                    ldbt a,7,$20,2
                    ldq #$12345678
                    tfm x+,y+
                    ldbt cc,0,$20,7
                    andr a,cc
                HDone:
                    nop
                """.ReplaceLineEndings("\n");

            string[] lines = text.Split('\n');
            string path = Path.GetFullPath(Path.Join(folder, "OtherCpus.asm"));
            File.WriteAllText(path, text);

            await SdkIndex.For(SdkModules.RomDirectory).Completion;
            RecordingLanguageClient client = new();
            LanguageWorkspace workspace = new(client);
            workspace.Update(path, text);
            (await workspace.AnalysisOfAsync(path, CancellationToken.None)).Should().NotBeNull();
            await workspace.IdleAsync(path, CancellationToken.None);
            DocumentUri uri = DocumentUri.FromFileSystemPath(path);
            HoverHandler handler = new(workspace, new BasicDocuments(client));

            async Task<string> HoverAt(string statement)
            {
                int line = Array.FindIndex(lines, each => each.Trim() == statement);
                line.Should().BeGreaterThanOrEqualTo(0);
                int column = lines[line].IndexOf(statement[..3], StringComparison.Ordinal);
                Hover? hover = await handler.Handle(Request(uri, line, column + 1));
                return hover?.Contents.Value ?? "";
            }

            (await HoverAt("jr nz, ZDone")).Should().Contain("After `CP 5`, taken when A ≠ `5`.")
                .And.Contain("Target: `ZDone`")
                .And.Contain("[All JR modes](command:retrocore.instructionModes?");

            (await HoverAt("bhi HDone")).Should().Contain("After `CMPW #5`, taken when W > `5` (unsigned).");
            (await HoverAt("oim #$80,Flags")).Should().Contain("immediate, extended")
                .And.Contain("Mask: `$80` · Address: `Flags` = `$4100`");

            (await HoverAt("tim #1,[5,y]")).Should().Contain("Mask: `$01` · Effective address depends on the indexed operand: `[5,y]`.");
            (await HoverAt("ldbt a,7,$20,2")).Should().Contain("Direct-page offset: `$20`; effective address depends on DP.");
            (await HoverAt("ldq #$12345678")).Should().Contain("Value: `$12345678` = 305419896");
            (await HoverAt("ldbt cc,0,$20,7")).Should().Contain("- **C**: the bit of memory").And.NotContain("- **V**");
            (await HoverAt("andr a,cc")).Should().Contain("- **V**: bit 1 of the result");
            (await HoverAt("tfm x+,y+")).Should().Contain("registers, both up");

            (await HoverAt("ld a,[ix+5]")).Should().Contain("indexed memory")
                .And.Contain("Displacement: +5");

            (await HoverAt("ret nz")).Should().Contain("Taken when Z is clear.")
                .And.NotContain("Target:");

            (await HoverAt("ld a,5")).Should().Contain("Value: `$05` = 5")
                .And.NotContain("`a,5` =");

            (await HoverAt("ld a,[ZDone]")).Should().Contain("Address: `ZDone` =");
            (await HoverAt("ld [ZDone],a")).Should().Contain("Address: `ZDone` =");
            (await HoverAt("pop af")).Should().Contain("- **S**: restored from the stack")
                .And.Contain("- **N**: restored from the stack");

            (await HoverAt("inc a")).Should().Contain("- **PV**: signed overflow");
            (await HoverAt("dec b")).Should().Contain("- **PV**: signed overflow");
            (await HoverAt("in a,[$20]")).Should().Contain("I/O port").And.NotContain("absolute memory");
            (await HoverAt("out [$20],a")).Should().Contain("I/O port").And.NotContain("absolute memory");
            (await HoverAt("jp [hl]")).Should().Contain("register-indirect").And.NotContain("memory operand");
            (await HoverAt("rst 8")).Should().Contain("Target: `$0008`");
            (await HoverAt("jr condition,ZDone")).Should().Contain("2 expansions")
                .And.NotContain("taken when", "the expansions have opposite branch conditions")
                .And.NotContain("offset", "the expansions have different offsets");

            (await HoverAt("jr nz,ZDone")).Should().Contain("Taken when Z is clear.")
                .And.NotContain("After `CP 8`", "a four-byte Z80 instruction can hide the compare");

            (await HoverAt("jr c,ZBlock")).Should().Contain("Taken when C is set.")
                .And.NotContain("After `CPI`", "CPI leaves carry unchanged");

            (await HoverAt("ini")).Should().Contain("- **N**: bit 7 of the transferred byte")
                .And.Contain("- **PV**: derived from the transferred byte and register state");

            (await HoverAt("outd")).Should().Contain("- **N**: bit 7 of the transferred byte");
            (await HoverAt("inir")).Should().Contain("- **PV**: derived from the transferred byte and register state");
            (await HoverAt("otir")).Should().Contain("- **N**: bit 7 of the transferred byte");
            (await HoverAt("jr nz,ZBlockDone")).Should().Contain("After `CPI`, taken when A ≠ memory.");

            (await HoverAt("jr nz,ZEntry")).Should().Contain("Taken when Z is clear.")
                .And.NotContain("After `CP 7`");

            (await HoverAt("ldax b")).Should().Contain("register-indirect memory")
                .And.Contain("Memory operand: `B` (the byte at BC).");

            (await HoverAt("ldax d")).Should().Contain("Memory operand: `D` (the byte at DE).");
            (await HoverAt("stax b")).Should().Contain("Memory operand: `B` (the byte at BC).");
            (await HoverAt("mvi a,5")).Should().Contain("Value: `$05` = 5")
                .And.NotContain("`a,5` =");

            (await HoverAt("pop psw")).Should().Contain("- **S**: restored from the stack")
                .And.Contain("- **CY**: restored from the stack");

            string i8080 = await HoverAt("cpi 5");
            string i8085 = await HoverAt("cpi 6");
            i8080.Should().Contain("[All CPI modes](command:retrocore.instructionModes?")
                .And.Contain("%22I8080%22")
                .And.Contain("- **Z**")
                .And.Contain("- **CY**")
                .And.Contain("· 2 bytes · 7 cycles");

            i8085.Should().Contain("[All CPI modes](command:retrocore.instructionModes?")
                .And.Contain("%22I8085%22")
                .And.Contain("· 2 bytes · 7 cycles");

            (await HoverAt("jnz I8080Done")).Should().Contain("After `CPI 5`, taken when A ≠ `5`.")
                .And.Contain("Target: `I8080Done`");

            (await HoverAt("jnz IEntry")).Should().Contain("Taken when Z is clear.")
                .And.NotContain("After `CPI 7`");

            (await HoverAt("jpo I8080Done")).Should().Contain("Taken when P is clear.");
            (await HoverAt("in 5")).Should().Contain("I/O port");
            (await HoverAt("out 6")).Should().Contain("I/O port");
            (await HoverAt("pchl")).Should().Contain("register-indirect").And.Contain("Target: the address in `HL`.");
            (await HoverAt("rst 1")).Should().Contain("Target: `$0008`");
            (await HoverAt("jnz IChar")).Should().Contain("A ≠ `','`");
            (await HoverAt("jnz ICallDone")).Should().Contain("Taken when Z is clear.")
                .And.NotContain("After `CP IChar`", "CP is a conditional call on the 8080");

            (await HoverAt("jnz I8085Done")).Should().Contain("After `CPI 6`, taken when A ≠ `6`.")
                .And.Contain("Target: `I8085Done`");

            (await HoverAt("bhi MDone")).Should().Contain(
                    "After `CMPA #5`, taken when A > `5` (unsigned).")
                .And.Contain("Target: `MDone`");

            (await HoverAt("lda <$12")).Should().Contain("direct `<dp`")
                .And.Contain("Direct-page offset:")
                .And.Contain("effective address depends on DP");

            (await HoverAt("lda [5,y]")).Should().Contain("indexed `,R` / `[...]`")
                .And.Contain("Effective address depends on the indexed operand");

            (await HoverAt("lda $4100,pcr")).Should().Contain("Effective address: `$4100`").And.NotContain("Target:");
            (await HoverAt("jmp $4100,pcr")).Should().Contain("Target: `$4100`");
            (await HoverAt("jsr $4100,pcr")).Should().Contain("Target: `$4100`");
            (await HoverAt("lda [$4100,pcr]")).Should().Contain("Pointer address").And.NotContain("Target:");
            (await HoverAt("rstv")).Should().Contain("Taken when V is set.").And.Contain("Target: `$0040`");
            (await HoverAt("PCHL")).Should().Contain("register-indirect").And.Contain("Target: the address in `HL`.");
            (await HoverAt("RST 2")).Should().Contain("Target: `$0010`");

            (await HoverAt("bne MDone")).Should().Contain("X ≠ the word at `>$9000`");
            (await HoverAt("beq MDone")).Should().Contain("A = the byte addressed by `5,y`");
            (await HoverAt("beq MDirectDone")).Should().Contain("the word at direct-page offset `<$12`")
                .And.Contain("address depends on DP");

            (await HoverAt("lda #5")).Should().Contain("Loads A from the operand.").And.NotContain("from memory");
            (await HoverAt("cmpa #6")).Should().Contain("Compares A with the operand").And.NotContain("with memory");
            (await HoverAt("bhs MDone")).Should().StartWith("**BHS**").And.Contain("taken when A ≥ `6` (unsigned)");
            (await HoverAt("blo MDone")).Should().StartWith("**BLO**").And.Contain("taken when A < `7` (unsigned)");
            (await HoverAt("lsla")).Should().StartWith("**LSLA**");
            (await HoverAt("andcc #$FE")).Should().Contain("- **C**: cleared").And.Contain("- **Z**: unchanged");
            (await HoverAt("orcc #$01")).Should().Contain("- **C**: set").And.Contain("- **Z**: unchanged");
            (await HoverAt("tfr a,cc")).Should().Contain("- **Z**: copied from a register");
            (await HoverAt("puls cc")).Should().Contain("- **N**: restored from the stack")
                .And.Contain("- **Z**: restored from the stack");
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