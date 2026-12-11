// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Documentation;

namespace Retrocore.Tests;

/// <summary>
///  The assembler's warnings (<see cref="AssemblyResult.Warnings"/>): each under a lint rule, on a successful
///  assembly, at its line.
/// </summary>
[TestClass]
public class AssemblyWarningTests
{
    /// <summary>
    ///  A <c>.warning</c> directive's message is a warning at its line, in native syntax and ca65's, and not where
    ///  conditional assembly leaves it out; the bytes are the same.
    /// </summary>
    [TestMethod]
    public void WarningDirectivesWarn()
    {
        const string Source = """
            .cpu Mos6502
            .org $1000
            .warning "Check the timing"
            .if 0
            .warning "Not assembled"
            .endif
                rts
            """;

        AssemblyResult result = Assemble(Source, "Mos6502");
        AssemblyDiagnostic warning = result.Warnings.Should().ContainSingle().Subject;
        warning.Severity.Should().Be(AssemblyDiagnosticSeverity.Warning);
        warning.Rule.Should().Be(DocumentationRules.UserWarning);
        warning.Message.Should().Be("Check the timing");
        (warning.Location?.Line ?? -1).Should().Be(2);
        result.Sections.Single().Bytes.Span[0].Should().Be(0x60);

        AssemblyResult ca65 = new Retrocore.Assembler.Assembler().Assemble(
            new AssemblySource(".warning \"From ca65\"\n    rts\n", "Warning.s", AssemblyDialect.Ca65),
            new AssemblyOptions("Mos6502", 0x1000, 0x100));

        ca65.Diagnostics.Should().BeEmpty();
        ca65.Warnings.Should().ContainSingle().Which.Message.Should().Be("From ca65");
    }

    /// <summary>
    ///  An NMOS 6502 <c>JMP ($xxFF)</c> warns, as it reads its high byte from <c>$xx00</c>; the 65C02 fixed that,
    ///  and a pointer that does not end a page is fine.
    /// </summary>
    [TestMethod]
    public void NmosIndirectJumpsAcrossAPageWarn()
    {
        const string Source = """
            .org $1000
                jmp ($12FF)
                jmp ($1234)
            """;

        AssemblyDiagnostic warning = Assemble(Source, "Mos6502").Warnings.Should().ContainSingle().Subject;
        warning.Rule.Should().Be(DocumentationRules.IndirectPageWrap);
        (warning.Location?.Line ?? -1).Should().Be(1);
        warning.Message.Should().Be("JMP ($12FF) reads its target's high byte from $1200 on the NMOS 6502, not from $1300.");
        Assemble(Source, "Wdc65C02").Warnings.Should().BeEmpty();

        // The next page after the last is the first, as the address bus wraps.
        Assemble(".org $1000\n    jmp ($FFFF)\n", "Mos6502").Warnings.Should().ContainSingle().Which.Message
            .Should().Be("JMP ($FFFF) reads its target's high byte from $FF00 on the NMOS 6502, not from $0000.");
    }

    /// <summary>
    ///  A source that does not assemble has its errors and no warnings.
    /// </summary>
    [TestMethod]
    public void AFailedAssemblyHasNoWarnings()
    {
        AssemblyResult result = new Retrocore.Assembler.Assembler().Assemble(
            new AssemblySource(".warning \"Early\"\n    not_an_instruction\n", "Failed.asm"),
            new AssemblyOptions("Mos6502", 0x1000, 0x100));

        result.Success.Should().BeFalse();
        result.Warnings.Should().BeEmpty();
    }

    /// <summary>
    ///  A warning a <c>.repeat</c> gives each time round is there once; a macro invoked from two lines gives one for
    ///  each.
    /// </summary>
    [TestMethod]
    public void RepeatedWarningsAreThereOnce()
    {
        const string Source = """
            .cpu Mos6502
            .org $1000
            .repeat 3
                jmp ($12FF)
            .endrepeat
            .macro Far
                jmp ($13FF)
            .endmacro
                Far
                Far
            """;

        Assemble(Source, "Mos6502").Warnings.Select(warning => (warning.Message[..10], warning.Location?.ExpandedFrom?.Line))
            .Should().Equal(("JMP ($12FF", (int?)null), ("JMP ($13FF", (int?)8), ("JMP ($13FF", (int?)9));
    }

    /// <summary>
    ///  A warning in a file included from two lines is there once, as it is one line to fix; a macro that file invokes
    ///  from two lines still gives one for each.
    /// </summary>
    [TestMethod]
    public void WarningsInAFileIncludedTwiceAreThereOnce()
    {
        string folder = Path.Join(Path.GetTempPath(), Path.GetRandomFileName());
        Directory.CreateDirectory(folder);
        try
        {
            File.WriteAllText(Path.Join(folder, "twice.inc"), """
                .warning "Included"
                    Far
                    Far
                """);

            const string Main = """
                .org $1000
                .macro Far
                    jmp ($13FF)
                .endmacro
                .include "twice.inc"
                .include "twice.inc"
                """;

            AssemblyResult result = new Retrocore.Assembler.Assembler().Assemble(
                new AssemblySource(Main, Path.Join(folder, "main.asm")),
                new AssemblyOptions("Mos6502", 0x1000, 0x100) { SourceResolver = new FileAssemblySourceResolver() });

            result.Diagnostics.Should().BeEmpty();
            result.Warnings.Select(warning => (warning.Message[..8], warning.Location?.Line, warning.Location?.ExpandedFrom?.Line))
                .Should().Equal(("Included", (int?)0, (int?)4), ("JMP ($13", (int?)2, (int?)1), ("JMP ($13", (int?)2, (int?)2));
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    /// <summary>
    ///  Notes about a successful assembly, as a <c>.using</c> nothing needs, are information, not errors or warnings.
    /// </summary>
    [TestMethod]
    public void NotesAreInformation()
    {
        const string Source = """
            .cpu Mos6502
            .org $1000
            .scope Inner
            Value = 1
            .endscope
            .using Inner
                rts
            """;

        AssemblyDiagnostic note = Assemble(Source, "Mos6502").Information.Should().ContainSingle().Subject;
        note.Severity.Should().Be(AssemblyDiagnosticSeverity.Information);
        note.Rule.Should().BeNull();
    }

    private static AssemblyResult Assemble(string source, string cpu)
    {
        AssemblyResult result = new Retrocore.Assembler.Assembler().Assemble(
            new AssemblySource(source, "Warnings.asm"),
            new AssemblyOptions(cpu, 0x1000, 0x100));

        result.Diagnostics.Should().BeEmpty();
        return result;
    }
}
