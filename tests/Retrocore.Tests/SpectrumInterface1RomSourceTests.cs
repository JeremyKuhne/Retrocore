// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Spectrum;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's source of the ZX Interface 1's ROM assembles to both versions of it, and the debugger shows it where the
///  machine has one.
/// </summary>
/// <remarks>
///  <para>
///   The dumps are in <c>RETROCORE_SPECTRUM_ROMS</c> (<see cref="SpectrumInterface1Tests"/>); the test that compares them is
///   inconclusive without them.
///  </para>
/// </remarks>
[TestClass]
public sealed class SpectrumInterface1RomSourceTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Spectrum");

    /// <summary>
    ///  The source assembles to each version's 8K.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow(1, "6BB2EB282723E539F627A33002C2C31B633B4D3B712755F28696F0C4E49470F2")]
    [DataRow(2, "AD392DF2BD366A3412F186240A40DD6FD2750C96A1779FFAE77CF10AA1FAF7EE")]
    public void SourceMatchesTheRom(int version, string hash)
    {
        AssemblySection section = Assemble(version).Sections[0];
        section.Origin.Should().Be(0);
        section.Bytes.Length.Should().Be(SpectrumInterface1.RomSize);
        Convert.ToHexString(SHA256.HashData(section.Bytes.Span)).Should().Be(hash);
    }

    /// <summary>
    ///  With the dumps present, the source is byte for byte the ROM, or the first address that differs is named.
    /// </summary>
    /// <param name="version">The version.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    public void SourceMatchesTheDump(int version)
    {
        byte[] dump = SpectrumInterface1Tests.FindRom(version) ?? throw new AssertInconclusiveException(
            "Set RETROCORE_SPECTRUM_ROMS to a folder with MAME's spectrum_intf1 set unzipped.");

        Assemble(version).Sections[0].Bytes.Span.CommonPrefixLength(dump)
            .Should().Be(SpectrumInterface1.RomSize, "the source is the ROM's");
    }

    /// <summary>
    ///  The addresses that the source gives for the Spectrum's ROM are those of that ROM's source.
    /// </summary>
    [TestMethod]
    public void MainRomsAddressesAreRight()
    {
        const string Scope = "MainRom::";
        IReadOnlyDictionary<string, long> main =
            SpectrumSdkModules.Assemble(Path.Join(Inputs, SpectrumSdkModules.Source)).Symbols;

        // The names there have no `::` between a routine and its label.
        HashSet<(string, long)> names =
            [.. main.Select(symbol => (symbol.Key.Replace("::", "", StringComparison.Ordinal), symbol.Value))];

        (string Key, long Value)[] used =
        [
            .. Assemble(2).Symbols
                .Where(symbol => symbol.Key.StartsWith(Scope, StringComparison.Ordinal))
                .Select(symbol => (symbol.Key[Scope.Length..], symbol.Value))
        ];

        used.Should().NotBeEmpty();
        used.Except(names).Should().BeEmpty();
    }

    /// <summary>
    ///  A launch with <c>roms: sdk</c> runs the source's build of a version of the interface's ROM, whose lines the
    ///  debugger shows while it is in the Spectrum's ROM's place, and only then.
    /// </summary>
    /// <param name="version">The version.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    public void TheDebuggerShowsTheSource(int version)
    {
        using SpectrumDebugTarget target = SpectrumDebugTarget.Launch(new()
        {
            ["interface1"] = true,
            ["interface1Rom"] = version,
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["controllers"] = false,
            ["sound"] = "off"
        });

        SpectrumMachine machine = target.Machine;
        machine.Bus.Interface1?.Rom.SequenceEqual(Assemble(version).Sections[0].Bytes.Span).Should().BeTrue();
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().HaveCount(2, "the Spectrum's ROM has a source too");
        Shown(0x1CF0).Should().Be("Statements.asm");

        target.Boot(1);
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with { PC = 8 };
        machine.StepInstruction();
        Shown(0x0114).Should().Be("FindStatement.asm");
        Shown(0x5CBA).Should().BeNull("that is RAM, where a few instructions are copied to");

        string? Shown(uint address) => debug.Modules
            .Select(module => module.Position(target, address))
            .OfType<DebugPosition>()
            .Select(position => Path.GetFileName(position.Chain[0].Path))
            .SingleOrDefault();
    }

    /// <summary>
    ///  A ROM that is neither version doesn't get the source.
    /// </summary>
    [TestMethod]
    public void AnotherRomDoesNotGetTheSource()
    {
        SpectrumMachine machine = new(SpectrumModel.Spectrum48K, new(new byte[SpectrumRoms.RomSize]));
        machine.AddInterface1(new(new byte[SpectrumInterface1.RomSize], drives: 1, machine.Bus.Ula.Timing.ClockHertz));
        DebugInfo debug = new();
        SpectrumSdkModules.Add(debug, Inputs, machine);
        debug.Modules.Should().BeEmpty();
    }

    private static AssemblyResult Assemble(int version) =>
        SpectrumSdkModules.AssembleInterface1(Path.Join(Inputs, SpectrumSdkModules.Interface1Source), version);
}
