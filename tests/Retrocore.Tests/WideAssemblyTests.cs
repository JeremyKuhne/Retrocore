// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Isa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  Layout, sections and linker regions bounded by the CPU's address width rather than 64 KiB, as the 68000's 24-bit
///  bus needs, while 16-bit CPUs keep their 64 KiB.
/// </summary>
[TestClass]
public class WideAssemblyTests
{
    private static readonly InstructionSet s_wide = Set(24);

    private static InstructionSet Set(int bits) => IsaParser.Parse($"""
        [isa]
        endian big
        address-bits {bits}
        [forms]
        Implied ""
        [Wide]
        4E NOP Implied
        """).InstructionSets["Wide"];

    private static NativeAssembler Assembler(InstructionSet set) => new(new Dictionary<string, InstructionSet>(
        StringComparer.OrdinalIgnoreCase)
        {
            ["Wide"] = set,
            ["Mos6502"] = CpuCatalog.Get("Mos6502")
        });

    /// <summary>
    ///  An image and its labels sit above 64 KiB.
    /// </summary>
    [TestMethod]
    public void AssemblesAboveSixtyFourKilobytes()
    {
        AssemblyResult result = Assembler(s_wide).Assemble(
            new AssemblySource("Start: nop\n.byte 1\n.align 4\nEnd:"),
            new("Wide", origin: 0xFC0000, imageSize: 4));

        result.Diagnostics.Should().BeEmpty();
        result.Symbols["Start"].Should().Be(0xFC0000);
        result.Symbols["End"].Should().Be(0xFC0004);
        result.Sections[0].Origin.Should().Be(0xFC0000);
        result.Sections[0].Bytes.ToArray().Should().Equal(0x4E, 0x01, 0x00, 0x00);
    }

    /// <summary>
    ///  A section reaches the top of a 24-bit address space and no further.
    /// </summary>
    /// <param name="text">The source.</param>
    /// <param name="message">The expected diagnostic fragment, or null for none.</param>
    /// <param name="origin">The section's expected origin when there is no diagnostic.</param>
    [TestMethod]
    [DataRow(".section High, $FFFFFE, 2\nnop\n.byte 2", null, 0xFFFFFE)]
    [DataRow(".section High, $FFFFFE, 3", "24-bit address space", 0)]
    [DataRow(".section High, $FFFFF0, 16\n.org $FFFFFF\nnop", null, 0xFFFFF0)]
    [DataRow(".section High, $FFFFF0, 16\n.org $1000001", "exceeds the current section", 0)]
    [DataRow(".logicalorg $1000000", "24-bit address range", 0)]
    public void SectionsAreBoundedByTheAddressWidth(string text, string? message, int origin)
    {
        AssemblyResult result = Assembler(s_wide).Assemble(
            new AssemblySource(text),
            new("Wide", origin: 0, imageSize: 4));

        if (message is null)
        {
            result.Diagnostics.Should().BeEmpty();
            result.Sections.Single(section => section.Name == "High").Origin.Should().Be(origin);
        }
        else
        {
            result.Diagnostics.Single().Message.Should().Contain(message);
        }
    }

    /// <summary>
    ///  A 16-bit CPU's image must still fit 64 KiB, although options allow the widest CPU's.
    /// </summary>
    [TestMethod]
    public void SixteenBitImagesStillFitSixtyFourKilobytes()
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource("nop"),
            new("Mos6502", origin: 0xFFFF, imageSize: 2));

        Action variant = () => _ = new AssemblyOptions(Cpu.M6502.ProcessorVariant.Mos6502, 0xFFFF, imageSize: 2);
        variant.Should().Throw<ArgumentOutOfRangeException>();

        result.Diagnostics.Single().Message.Should().Contain("Mos6502's 16-bit address space");
    }

    /// <summary>
    ///  A 16-bit CPU's instructions stay within its 64 KiB even when the source's other CPU reaches further.
    /// </summary>
    [TestMethod]
    public void SixteenBitInstructionsStayWithinTheirOwnSpace()
    {
        NativeAssembler assembler = Assembler(s_wide);
        AssemblyOptions options = new("Wide", origin: 0xFFFF, imageSize: 4);
        assembler.Assemble(new AssemblySource(".cpu Wide\nnop\n.cpu Mos6502\nnop"), options).Diagnostics
            .Single().Message.Should().Contain("exceeds the current section");

        AssemblySource wide = new(".cpu Wide\nnop\n.cpu Mos6502\n.cpu Wide\nnop");
        assembler.Assemble(wide, options).Diagnostics.Should().BeEmpty();
    }

    /// <summary>
    ///  A 16-bit instruction admitted while instructions shrink is still checked against its own CPU's 64 KiB.
    /// </summary>
    [TestMethod]
    public void ShrinkingDoesNotLetSixteenBitInstructionsPastTheirSpace()
    {
        AssemblyResult result = Assembler(s_wide).Assemble(
            new AssemblySource(".cpu Wide\n.cpu Mos6502\nlda Later\n.org $FFFE\njmp $1234\nLater = $10"),
            new("Wide", origin: 0xFFF0, imageSize: 0x20));

        result.Diagnostics.Single().Message.Should().Contain("exceeds the current section");
    }

    /// <summary>
    ///  A section aligned past a 16-bit CPU's space is refused rather than placed at zero.
    /// </summary>
    [TestMethod]
    public void SixteenBitSectionsRefuseWideAlignment()
    {
        AssemblyProject project = NativeAssembler.Parse(new AssemblySource(".section Aligned\nnop")).Project;
        project.SectionDefinitions.Add(new("Aligned") { Alignment = 0x20000 });
        AssemblyResult result = new NativeAssembler().Assemble(project, new AssemblyOptions("Mos6502", 0, imageSize: 1));

        result.Diagnostics.Should().ContainSingle(diagnostic => diagnostic.Message.Contains("16-bit address space"));
    }

    /// <summary>
    ///  Options refuse an image past the addresses code can be placed at.
    /// </summary>
    [TestMethod]
    public void OptionsRefuseImagesPastThePlaceableAddresses()
    {
        Action origin = () => _ = new AssemblyOptions("Wide", origin: int.MaxValue, imageSize: 1);
        origin.Should().Throw<ArgumentOutOfRangeException>();
        Action size = () => _ = new AssemblyOptions("Wide", origin: int.MaxValue - 1, imageSize: 2);
        size.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  Code for a CPU with 32-bit addresses can be placed at any address below $7FFFFFFF.
    /// </summary>
    [TestMethod]
    public void WiderCpusArePlacedBelowTwoGigabytes()
    {
        AssemblyResult result = Assembler(Set(32)).Assemble(
            new AssemblySource("nop"),
            new("Wide", origin: int.MaxValue - 1, imageSize: 1));

        result.Diagnostics.Should().BeEmpty();
        result.Sections[0].Origin.Should().Be(int.MaxValue - 1);
    }
}
