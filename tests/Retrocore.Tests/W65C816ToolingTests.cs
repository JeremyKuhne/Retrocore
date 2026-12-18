// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using System.Diagnostics;

namespace Retrocore.Tests;

/// <summary>
///  The fixed-width W65C816 toolchain as invoked on the command line.
/// </summary>
[TestClass]
public sealed class W65C816ToolingTests
{
    private static readonly TimeSpan s_timeout = TimeSpan.FromSeconds(30);
    private string _folder = "";

    /// <summary>
    ///  Gives each subprocess test its own files.
    /// </summary>
    [TestInitialize]
    public void Initialize() => _folder = Directory.CreateTempSubdirectory("retrocore-816-cli-").FullName;

    /// <summary>
    ///  Removes the subprocess inputs and outputs.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  A named CPU assembles above 64 KiB, exports a native CPU header, and reproduces all bytes, including an
    ///  immediate whose width cannot be decoded. The CLI still needs the starting CPU for the supplied origin.
    /// </summary>
    /// <returns>The test task.</returns>
    [TestMethod]
    public async Task LinearBankRoundTripsThroughCommands()
    {
        File.WriteAllText(Path.Join(_folder, "input.asm"), """
            .cpu W65C816
            .org $128000
                lda l:$123456
                bra Next
            Next:
                sep #$20
                .byte $A9, $EA, $DB
            """);

        byte[] expected = [0xAF, 0x56, 0x34, 0x12, 0x80, 0x00, 0xE2, 0x20, 0xA9, 0xEA, 0xDB];
        var assemble = await Run("--assemble", "input.asm", "input.bin", "--cpu", "w65c816", "--origin", "$128000");
        assemble.Code.Should().Be(0, assemble.Error);
        File.ReadAllBytes(Path.Join(_folder, "input.bin")).Should().Equal(expected);
        File.ReadAllText(Path.Join(_folder, "input.dbg")).Should().Contain("0x128000");

        var export = await Run("--disassemble", "input.bin", "export.asm", "--cpu", "W65C816", "--origin", "$128000");
        export.Code.Should().Be(0, export.Error);
        export.Output.Should().Contain("It assembles to the same bytes.");
        string source = File.ReadAllText(Path.Join(_folder, "export.asm"));
        source.Should().Contain(".cpu W65C816").And.Contain(".org $128000")
            .And.Contain("BRA L_128006").And.Contain(".byte $A9, $EA, $DB").And.NotContain("STP");

        var defaultCpu = await Run("--assemble", "export.asm", "rejected.bin", "--origin", "$128000");
        defaultCpu.Code.Should().Be(1);
        defaultCpu.Error.Should().Contain("Mos6502").And.Contain("$128000");
        NoOutput("rejected");

        var reassemble = await Run("--assemble", "export.asm", "export.bin", "--cpu", "W65C816", "--origin", "$128000");
        reassemble.Code.Should().Be(0, reassemble.Error);
        File.ReadAllBytes(Path.Join(_folder, "export.bin")).Should().Equal(expected);
    }

    /// <summary>
    ///  Explicit source assertions choose accumulator and index operand widths independently.
    /// </summary>
    /// <returns>The test task.</returns>
    [TestMethod]
    public async Task ExplicitWidthAssertionsAssembleImmediateOperands()
    {
        File.WriteAllText(Path.Join(_folder, "widths.asm"), """
            .cpu W65C816
            .a16
            .i8
                bra End
                lda #$1234
                ldx #$56
            .A8
            .i16
                lda #$78
                ldy #$9ABC
            End:
                stp
            """);

        var assemble = await Run("--assemble", "widths.asm", "widths.bin", "--cpu", "W65C816", "--origin", "$128000");
        assemble.Code.Should().Be(0, assemble.Error);
        File.ReadAllBytes(Path.Join(_folder, "widths.bin")).Should()
            .Equal(0x80, 0x0A, 0xA9, 0x34, 0x12, 0xA2, 0x56, 0xA9, 0x78, 0xA0, 0xBC, 0x9A, 0xDB);
    }

    /// <summary>
    ///  The CLI checks a wrapped export's bytes using mapped layout, but cannot write them as a linear binary.
    /// </summary>
    /// <param name="origin">The last address in the selected bank.</param>
    /// <param name="dataAddress">The corresponding wrapped address inside that bank.</param>
    /// <returns>The test task.</returns>
    [TestMethod]
    [DataRow("$12FFFF", "$120000")]
    [DataRow("$FFFFFF", "$FF0000")]
    public async Task WrappedImageExportsButCannotBecomeRawOutput(string origin, string dataAddress)
    {
        File.WriteAllBytes(Path.Join(_folder, "wrapped.bin"), [0xEA, 0xDB]);
        File.WriteAllText(Path.Join(_folder, "hints.json"), $$"""{"data":[{"start":"{{dataAddress}}","length":1}]}""");
        var export = await Run("--disassemble", "wrapped.bin", "wrapped.asm", "--cpu", "W65C816", "--origin", origin, "--hints", "hints.json");
        export.Code.Should().Be(0, export.Error);
        export.Output.Should().Contain("It assembles to the same bytes.").And.Contain($"{dataAddress}-{dataAddress}");
        File.ReadAllText(Path.Join(_folder, "wrapped.asm")).Should().Contain("NOP").And.Contain(".byte $DB").And.NotContain("STP");

        var reassemble = await Run("--assemble", "wrapped.asm", "rejected.bin", "--cpu", "W65C816", "--origin", origin);
        reassemble.Code.Should().Be(1);
        reassemble.Error.Should().Contain("nonlinear load addresses");
        NoOutput("rejected");
    }

    /// <summary>
    ///  A code hint at the wrap can pin a branch without publishing a mnemonic that assembly could not place there.
    /// </summary>
    /// <returns>The test task.</returns>
    [TestMethod]
    public async Task CodeHintClaimsInstructionThatWrapsInTheTopBank()
    {
        File.WriteAllBytes(Path.Join(_folder, "wrap.bin"), [0x80, 0x00, 0xDB]);
        File.WriteAllText(Path.Join(_folder, "hints.json"), """{"entries":["$FFFFFF"]}""");
        var export = await Run("--disassemble", "wrap.bin", "wrap.asm", "--cpu", "W65C816", "--origin", "$FFFFFF", "--hints", "hints.json");
        export.Code.Should().Be(0, export.Error);
        File.ReadAllText(Path.Join(_folder, "wrap.asm")).Should().Contain(".byte $80").And.Contain("L_FF0001:").And.Contain("STP");
    }

    /// <summary>
    ///  Known accumulator and index widths are stated explicitly in byte-exact exported source.
    /// </summary>
    /// <returns>The test task.</returns>
    [TestMethod]
    public async Task ModeHintsExportByteExactImmediateInstructions()
    {
        byte[] image = [0xA9, 0x34, 0x12, 0xA2, 0x07, 0xA9, 0x78, 0xA0, 0xBC, 0x9A, 0xA9, 0x56, 0xDB];
        File.WriteAllBytes(Path.Join(_folder, "mode.bin"), image);
        File.WriteAllText(Path.Join(_folder, "hints.json"), """
            {
                "modes": {
                    "$128000": { "e": false, "m": false },
                    "$128003": { "x": true },
                    "$128005": { "m": true },
                    "$128007": { "e": false, "x": false },
                    "$12800A": { "m": true },
                    "aux:$0400": { "e": true }
                }
            }
            """);

        var export = await Run("--disassemble", "mode.bin", "mode.asm", "--cpu", "W65C816", "--origin", "$128000", "--hints", "hints.json");
        export.Code.Should().Be(0, export.Error);
        export.Output.Should().Contain("It assembles to the same bytes.");
        string source = File.ReadAllText(Path.Join(_folder, "mode.asm"));
        source.Should().Contain(".a16\n    LDA #$1234\n").And.Contain(".i8\n    LDX #$07\n")
            .And.Contain(".a8\n    LDA #$78\n").And.Contain(".i16\n    LDY #$9ABC\n    LDA #$56\n    STP");

        var rebuild = await Run("--assemble", "mode.asm", "rebuilt.bin", "--cpu", "W65C816", "--origin", "$128000");
        rebuild.Code.Should().Be(0, rebuild.Error);
        File.ReadAllBytes(Path.Join(_folder, "rebuilt.bin")).Should().Equal(image);
    }

    /// <summary>
    ///  A known operand size cannot make its instruction swallow a label or cross a bank seam in the export.
    /// </summary>
    /// <param name="origin">The start of a 16-bit immediate instruction.</param>
    /// <param name="operandAddress">The address of its first operand byte.</param>
    /// <returns>The test task.</returns>
    [TestMethod]
    [DataRow("$128000", "$128001")]
    [DataRow("$12FFFF", "$120000")]
    public async Task KnownWidthsPreserveInteriorAnnotations(string origin, string operandAddress)
    {
        File.WriteAllBytes(Path.Join(_folder, "mode.bin"), [0xA9, 0x34, 0x12, 0xDB]);
        File.WriteAllText(Path.Join(_folder, "hints.json"), $$"""
            {
                "modes": { "{{origin}}": { "e": false, "m": false } },
                "names": { "{{operandAddress}}": "Operand" }
            }
            """);

        var export = await Run("--disassemble", "mode.bin", "mode.asm", "--cpu", "W65C816", "--origin", origin, "--hints", "hints.json");
        export.Code.Should().Be(0, export.Error);
        export.Output.Should().Contain("It assembles to the same bytes.");
        File.ReadAllText(Path.Join(_folder, "mode.asm")).Should().Contain(".byte $A9").And.Contain("Operand:").And.NotContain(".a16");
    }

    /// <summary>
    ///  An invalid width assertion does not silently become the default unknown state.
    /// </summary>
    /// <param name="hint">The malformed assertion.</param>
    /// <returns>The test task.</returns>
    [TestMethod]
    [DataRow("""{"modes":{"$128000":{"m":"16"}}}""")]
    [DataRow("""{"modes":{"$128000":{"mx":true}}}""")]
    [DataRow("""{"modes":{"$138000":{"e":true}}}""")]
    public async Task InvalidModeHintsRefuseExport(string hint)
    {
        File.WriteAllBytes(Path.Join(_folder, "bad.bin"), [0xA9, 0x42, 0xDB]);
        File.WriteAllText(Path.Join(_folder, "hints.json"), hint);
        var export = await Run("--disassemble", "bad.bin", "bad.asm", "--cpu", "W65C816", "--origin", "$128000", "--hints", "hints.json");
        export.Code.Should().Be(1);
        export.Error.Should().Contain("mode");
        File.Exists(Path.Join(_folder, "bad.asm")).Should().BeFalse();
    }

    /// <summary>
    ///  Opt-in flow follows the widths established by CLC, XCE, REP and SEP without changing export bytes.
    /// </summary>
    /// <param name="pinStart">Whether the first instruction also has an exact code mark.</param>
    /// <returns>The test task.</returns>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public async Task ModeFlowTracksBothImmediateWidths(bool pinStart)
    {
        // CLC; XCE; REP #$20; LDA #$1234; SEP #$10; LDX #$56; STP.
        File.WriteAllBytes(Path.Join(_folder, "flow.bin"), [0x18, 0xFB, 0xC2, 0x20, 0xA9, 0x34, 0x12, 0xE2, 0x10, 0xA2, 0x56, 0xDB]);
        File.WriteAllText(Path.Join(_folder, "hints.json"), pinStart
            ? """{"inferModes":true,"entries":["$128000"]}"""
            : """{"inferModes":true}""");

        var export = await Run("--disassemble", "flow.bin", "flow.asm", "--cpu", "W65C816", "--origin", "$128000", "--hints", "hints.json");
        export.Code.Should().Be(0, export.Error);
        export.Output.Should().Contain("It assembles to the same bytes.");
        File.ReadAllText(Path.Join(_folder, "flow.asm")).Should().Contain(".a16\n    LDA #$1234\n")
            .And.Contain(".i8\n    LDX #$56\n").And.Contain("    STP");
    }

    /// <summary>
    ///  A control-flow join can decode an immediate only if its incoming paths agree on the width.
    /// </summary>
    /// <param name="agree">Whether both paths set M rather than one path clearing it.</param>
    /// <returns>The test task.</returns>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public async Task ModeFlowJoinsBeforeChoosingAnImmediateWidth(bool agree)
    {
        // BNE Right; SEP #$20; BRA Join; Right: SEP/REP #$20; Join: LDA #$42; STP.
        File.WriteAllBytes(Path.Join(_folder, "join.bin"),
        [
            0xD0, 0x04, 0xE2, 0x20, 0x80, 0x02, agree ? (byte)0xE2 : (byte)0xC2, 0x20,
            0xA9, 0x42, 0xDB
        ]);

        File.WriteAllText(Path.Join(_folder, "hints.json"), """{"inferModes":true,"modes":{"$128000":{"e":false}}}""");
        var export = await Run("--disassemble", "join.bin", "join.asm", "--cpu", "W65C816", "--origin", "$128000", "--hints", "hints.json");
        export.Code.Should().Be(0, export.Error);
        export.Output.Should().Contain("It assembles to the same bytes.");
        string source = File.ReadAllText(Path.Join(_folder, "join.asm"));
        if (agree) { source.Should().Contain("    STP"); }
        else { source.Should().NotContain("    STP").And.Contain(".byte $A9, $42, $DB"); }
    }

    /// <summary>
    ///  An explicit linear origin gap keeps its load addresses even at a bank boundary.
    /// </summary>
    /// <param name="origin">The start address passed to the command.</param>
    /// <param name="padding">The expected number of zero bytes before the instruction.</param>
    /// <returns>The test task.</returns>
    [TestMethod]
    [DataRow("$12FFFF", 1)]
    [DataRow("$120000", 0x10000)]
    public async Task RawOutputCanCrossBanksWithAnExplicitLinearOrigin(string origin, int padding)
    {
        File.WriteAllText(Path.Join(_folder, "cross.asm"), ".org $130000\n    nop\n");
        var assemble = await Run("--assemble", "cross.asm", "cross.bin", "--cpu", "W65C816", "--origin", origin);
        assemble.Code.Should().Be(0, assemble.Error);
        byte[] bytes = File.ReadAllBytes(Path.Join(_folder, "cross.bin"));
        bytes.Length.Should().Be(padding + 1);
        bytes.AsSpan(0, padding).IndexOfAnyExcept((byte)0).Should().Be(-1);
        bytes[^1].Should().Be(0xEA);
    }

    /// <summary>
    ///  Raw bytes must load at the stated origin, even when their logical address is separate.
    /// </summary>
    /// <param name="load">The physical origin of the one nonempty section.</param>
    /// <param name="accepted">Whether that origin matches the command's load origin.</param>
    /// <returns>The test task.</returns>
    [TestMethod]
    [DataRow("$128000", true)]
    [DataRow("$138000", false)]
    public async Task RelocatedSectionRequiresItsPhysicalLoadOrigin(string load, bool accepted)
    {
        File.WriteAllText(Path.Join(_folder, "load.asm"), $"""
            .section Program, {load}, 4
            .logicalorg $348000
                jml $348000
            """);

        var assemble = await Run("--assemble", "load.asm", "load.bin", "--cpu", "W65C816", "--origin", "$128000");
        if (accepted)
        {
            assemble.Code.Should().Be(0, assemble.Error);
            File.ReadAllBytes(Path.Join(_folder, "load.bin")).Should().Equal(0x5C, 0, 0x80, 0x34);
            File.ReadAllText(Path.Join(_folder, "load.dbg")).Should().Contain("0x348000");
        }
        else
        {
            assemble.Code.Should().Be(1);
            assemble.Error.Should().Contain("$138000").And.Contain("$128000");
            NoOutput("load");
        }
    }

    /// <summary>
    ///  The raw command does not concatenate physically separate bank ranges as though they were one load.
    /// </summary>
    /// <param name="linked">Whether a linker configuration places the sections in the output file.</param>
    /// <returns>The test task.</returns>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public async Task DisjointSectionsHaveNoRawLoad(bool linked)
    {
        string section = linked ? ".section Tail" : ".section Tail, $138000, 1";
        File.WriteAllText(Path.Join(_folder, "split.asm"), $"    nop\n{section}\n    stp\n");
        string[] args = ["--assemble", "split.asm", "split.bin", "--cpu", "W65C816", "--origin", "$128000"];
        if (linked)
        {
            File.WriteAllText(Path.Join(_folder, "link.cfg"), """
                MEMORY {
                    Bank1: start = $128000, size = 1, file = %O;
                    Bank2: start = $138000, size = 1, file = %O;
                }
                SEGMENTS { CODE: load = Bank1, type = ro; Tail: load = Bank2, type = ro; }
                """);

            args = [.. args, "--config", "link.cfg"];
        }

        var assemble = await Run(args);
        assemble.Code.Should().Be(1);
        assemble.Error.Should().Contain("one linear native section");
        NoOutput("split");
    }

    /// <summary>
    ///  The CLI refuses an input bigger than the program bank instead of wrapping onto bytes it has already read.
    /// </summary>
    /// <returns>The test task.</returns>
    [TestMethod]
    public async Task OversizeImageHasNoSingleBankExport()
    {
        File.WriteAllBytes(Path.Join(_folder, "oversize.bin"), new byte[0x10001]);
        var export = await Run("--disassemble", "oversize.bin", "oversize.asm", "--cpu", "W65C816", "--origin", "$128000");
        export.Code.Should().Be(1);
        export.Error.Should().Contain("one W65C816 program bank (65536 bytes)");
        File.Exists(Path.Join(_folder, "oversize.asm")).Should().BeFalse();
    }

    /// <summary>
    ///  An immediate whose width requires M or X diagnoses even after a status instruction.
    /// </summary>
    /// <param name="mnemonic">An operation with a state-dependent immediate.</param>
    /// <returns>The test task.</returns>
    [TestMethod]
    [DataRow("lda")]
    [DataRow("ldx")]
    public async Task UnknownWidthDoesNotWriteOutput(string mnemonic)
    {
        File.WriteAllText(Path.Join(_folder, "mode.asm"), $"    sep #$30\n    {mnemonic} #$12\n");
        var assemble = await Run("--assemble", "mode.asm", "mode.bin", "--cpu", "W65C816", "--origin", "$128000");
        assemble.Code.Should().Be(1);
        assemble.Error.Should().Contain("M/X CPU mode");
        NoOutput("mode");
    }

    /// <summary>
    ///  The Pascal code-file consumer is not a W65C816 output format.
    /// </summary>
    /// <returns>The test task.</returns>
    [TestMethod]
    public async Task PascalCodeFileRefusesBankedSource()
    {
        File.WriteAllText(Path.Join(_folder, "pascal.asm"), ".cpu W65C816\n    nop\n");
        var assemble = await Run("--pascal", "assemble", "pascal.asm", "pascal.code");
        assemble.Code.Should().Be(1);
        assemble.Error.Should().Contain("banked W65C816");
        File.Exists(Path.Join(_folder, "pascal.code")).Should().BeFalse();
    }

    /// <summary>
    ///  Existing flat CPUs still use their own address limits and default padding.
    /// </summary>
    /// <param name="cpu">The CPU's command-line name.</param>
    /// <param name="origin">A load origin near the top of its address space.</param>
    /// <param name="source">Its instruction.</param>
    /// <param name="hex">The instruction and expected padding bytes.</param>
    /// <returns>The test task.</returns>
    [TestMethod]
    [DataRow("Mos6502", "$FFFD", "nop", "EA0000")]
    [DataRow("Z80", "$FFFD", "ret", "C90000")]
    [DataRow("M68000", "$FFFFFC", "nop", "4E710000")]
    public async Task FlatRawOutputKeepsItsPadding(string cpu, string origin, string source, string hex)
    {
        File.WriteAllText(Path.Join(_folder, "flat.asm"), source);
        var assemble = await Run("--assemble", "flat.asm", "flat.bin", "--cpu", cpu, "--origin", origin);
        assemble.Code.Should().Be(0, assemble.Error);
        File.ReadAllBytes(Path.Join(_folder, "flat.bin")).Should().Equal(Convert.FromHexString(hex));
    }

    private void NoOutput(string stem)
    {
        File.Exists(Path.Join(_folder, stem + ".bin")).Should().BeFalse();
        File.Exists(Path.Join(_folder, stem + ".dbg")).Should().BeFalse();
    }

    private async Task<(int Code, string Output, string Error)> Run(params string[] args)
    {
        ProcessStartInfo start = new("dotnet")
        {
            ArgumentList = { typeof(DisassembleCommand).Assembly.Location },
            WorkingDirectory = _folder,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            UseShellExecute = false,
            CreateNoWindow = true
        };

        foreach (string arg in args) { start.ArgumentList.Add(arg); }
        using Process host = Process.Start(start) ?? throw new AssertFailedException("Could not start the Retrocore host.");
        Task<string> output = host.StandardOutput.ReadToEndAsync();
        Task<string> error = host.StandardError.ReadToEndAsync();
        try
        {
            await host.WaitForExitAsync().WaitAsync(s_timeout);
            return (host.ExitCode, await output, await error);
        }
        finally
        {
            if (!host.HasExited)
            {
                host.Kill();
                await host.WaitForExitAsync().WaitAsync(s_timeout);
            }
        }
    }
}
