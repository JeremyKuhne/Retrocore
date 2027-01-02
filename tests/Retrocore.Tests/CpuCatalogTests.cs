// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68030;
using Retrocore.Isa;

namespace Retrocore.Tests;

/// <summary>
///  The assembler's CPU names and the instruction sets they select.
/// </summary>
[TestClass]
public sealed class CpuCatalogTests
{
    /// <summary>
    ///  Every name selects one set, of that name, whatever its case.
    /// </summary>
    [TestMethod]
    public void EveryNameSelectsItsSet()
    {
        CpuCatalog.InstructionSets.Count.Should().BeGreaterThan(20);
        foreach ((string name, InstructionSet set) in CpuCatalog.InstructionSets)
        {
            set.Name.Should().Be(name);
            CpuCatalog.Get(name.ToLowerInvariant()).Should().BeSameAs(set);
            CpuCatalog.InstructionSets.ContainsKey(name).Should().BeTrue();
        }
    }

    /// <summary>
    ///  Every set of a processor with several is in the catalog.
    /// </summary>
    [TestMethod]
    public void EverySetOfADescriptionIsListed()
    {
        IsaDescription[] descriptions =
        [
            Cpu.M6502.M6502Isa.Description, Cpu.Z80.Z80Isa.Description, Cpu.M6800.M6800Isa.Description,
            Cpu.I8080.I8080Isa.Description, Cpu.M6809.M6809Isa.Description, M68030Isa.Description
        ];

        foreach (InstructionSet set in descriptions.SelectMany(description => description.InstructionSets.Values))
        {
            CpuCatalog.Get(set.Name).Should().BeSameAs(set);
        }
    }

    /// <summary>
    ///  A name no processor has is an error.
    /// </summary>
    [TestMethod]
    public void UnknownNamesAreErrors()
    {
        CpuCatalog.InstructionSets.TryGetValue("M68040", out _).Should().BeFalse();
        Action get = () => CpuCatalog.Get("M68040");
        get.Should().Throw<ArgumentException>().WithMessage("Unknown CPU 'M68040'*");
    }
}
