// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="AltoProms"/>: the PROM layouts from the 2K control board's sheets, and the dumps read through them.
/// </summary>
/// <remarks>
///  <para>
///   The dump tests read the Alto II XM set's files from the folder <c>RETROCORE_ALTO_ROMS</c> names, or from its
///   <c>Alto_II_XM_Firmware</c> folder (the plans repository's <c>alto-roms</c>), and are inconclusive without them.
///  </para>
/// </remarks>
[TestClass]
public class AltoPromsTests
{
    /// <summary>
    ///  The microcode's chips hold the complemented address, bits 0-3 in the first chip's Q0-Q3 (image bits 3-0), and
    ///  every bit complemented but F1's and F2's high-order bits and LOADL.
    /// </summary>
    [TestMethod]
    public void MicrocodeLayout()
    {
        uint[] microcode = new uint[AltoProms.MicrocodeWords];
        microcode[0] = 0x80000000;
        microcode[1] = AltoMicroinstruction.ControlRamComplementedBits;
        microcode[0x3FF] = 0x00000001;

        byte[][] chips = AltoProms.MicrocodeToProms(microcode);

        chips.Should().HaveCount(8);
        chips[0][0x3FF].Should().Be(0x7, "address 0 is at 1777B, and RSELECT's top bit is Q0, stored complemented");
        chips[1][0x3FF].Should().Be(0xF);
        chips[3][0x3FE].Should().Be(0xF, "F1's high bit is stored as it is, so a 1 there is a 1");
        chips[4][0x3FE].Should().Be(0xF, "and F2's");
        chips[5][0x3FE].Should().Be(0xF, "and LOADL (bit 21, U60's Q1)");
        chips[3][0x3FD].Should().Be(0x7, "a 0 in F1's high bit is a 0; its other bits are complemented");
        chips[7][0x000].Should().Be(0xE, "address 1777B is at 0, and NEXT's low bit is U62's Q3");
        chips.SelectMany(chip => chip).Should().OnlyContain(value => value <= 0xF);

        AltoProms.MicrocodeFromProms(chips).Should().Equal(microcode);
    }

    /// <summary>
    ///  The constants are complemented, each group's most significant bit in image bit 0, at the scrambled address.
    /// </summary>
    [TestMethod]
    public void ConstantLayout()
    {
        ushort[] constants = Enumerable.Repeat((ushort)0xFFFF, AltoProms.ConstantWords).ToArray();
        constants[1] = 0x7FFF;
        constants[(1 << 3) | 4] = 0xFFFE;

        byte[][] chips = AltoProms.ConstantsToProms(constants);

        chips.Should().HaveCount(4);
        chips[0][0x80].Should().Be(0x1, "BS's low bit is A7, and bit 0, complemented, is image bit 0");
        chips[3][0x03].Should().Be(0x8, "RSELECT's low bit is A0 and BS's high bit A1; bit 15 is image bit 3");
        chips[0][0x00].Should().Be(0x0, "all ones is stored as zeros");

        AltoProms.ConstantsFromProms(chips).Should().Equal(constants);
    }

    /// <summary>
    ///  Images of the wrong count or size are refused.
    /// </summary>
    [TestMethod]
    public void WrongShapesAreRefused()
    {
        Action fewChips = () => AltoProms.MicrocodeFromProms([new byte[AltoProms.MicrocodeWords]]);
        Action shortChip = () => AltoProms.ConstantsFromProms(
            [new byte[AltoProms.ConstantWords], new byte[AltoProms.ConstantWords], new byte[AltoProms.ConstantWords],
                new byte[10]]);

        Action shortBank = () => AltoProms.MicrocodeToProms(new uint[10]);
        Action shortConstants = () => AltoProms.ConstantsToProms(new ushort[10]);

        fewChips.Should().Throw<ArgumentException>();
        shortChip.Should().Throw<ArgumentException>();
        shortBank.Should().Throw<ArgumentException>();
        shortConstants.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  The dumped ROM0 and constants read through the layouts and write back to the same bytes, and the microcode
    ///  reads as microcode: most NEXT fields point near their own address.
    /// </summary>
    [TestMethod]
    public void DumpsReadAndWriteBack()
    {
        string directory = RomDirectory();
        byte[][] rom0Chips =
            AltoProms.Rom0Files.Select(file => File.ReadAllBytes(Path.Join(directory, file))).ToArray();

        byte[][] constantChips =
            AltoProms.ConstantFiles.Select(file => File.ReadAllBytes(Path.Join(directory, file))).ToArray();

        uint[] rom0 = AltoProms.ReadRom0(directory);
        ushort[] constants = AltoProms.ReadConstants(directory);

        AltoProms.MicrocodeToProms(rom0).Should().BeEquivalentTo(rom0Chips, options => options.WithStrictOrdering());
        AltoProms.ConstantsToProms(constants)
            .Should().BeEquivalentTo(constantChips, options => options.WithStrictOrdering());

        int near = Enumerable.Range(0, AltoProms.MicrocodeWords)
            .Count(address => Math.Abs(new AltoMicroinstruction(rom0[address]).Next - address) <= 16);

        near.Should().BeGreaterThan(600, "microcode mostly runs on to nearby addresses");

        // The first constants, as listed with the 1997 dump.
        constants.Take(4).Should().Equal(0, 1, 2, 0xFFFE);
    }

    /// <summary>
    ///  The dumped ROM0 disassembles, and runs in the engine from the boot for a thousand cycles, ending in ROM0.
    /// </summary>
    [TestMethod]
    public void DumpedRom0Runs()
    {
        string directory = RomDirectory();
        uint[] rom0 = AltoProms.ReadRom0(directory);
        ushort[] constants = AltoProms.ReadConstants(directory);
        AltoMicrocodeDisassembler disassembler = new(AltoControlStoreConfiguration.OneKRam, constants);
        for (int address = 0; address < AltoProms.MicrocodeWords; address++)
        {
            disassembler.Disassemble(new AltoMicroinstruction(rom0[address]), task: 0).Should().NotBeNullOrEmpty();
        }

        AltoEngine<AltoTestHost> alto =
            new(AltoControlStoreConfiguration.OneKRam, rom0, [], constants, new AltoTestHost());

        for (int cycle = 0; cycle < 1000; cycle++)
        {
            alto.Step();
        }

        alto.InstructionBank.Should().Be(AltoMicrocodeBank.Rom0);
    }

    /// <summary>
    ///  Finds the Alto II XM dump's folder from <c>RETROCORE_ALTO_ROMS</c>, or marks the test inconclusive.
    /// </summary>
    /// <returns>The folder that holds the dump's files.</returns>
    internal static string RomDirectory()
    {
        string? configured = Environment.GetEnvironmentVariable("RETROCORE_ALTO_ROMS");
        if (configured is { Length: > 0 })
        {
            foreach (string candidate in (string[])[configured, Path.Join(configured, "Alto_II_XM_Firmware")])
            {
                if (File.Exists(Path.Join(candidate, AltoProms.Rom0Files[0])))
                {
                    return candidate;
                }
            }
        }

        Assert.Inconclusive("Set RETROCORE_ALTO_ROMS to the Alto II XM PROM dumps (the plans repository's alto-roms).");
        return "";
    }
}
