// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Spectrum;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's Spectrum sources assemble to the machines' ROMs, and the debugger shows them where the machine runs those ROMs.
/// </summary>
/// <remarks>
///  <para>
///   The dumps are in <c>RETROCORE_SPECTRUM_ROMS</c> (<see cref="SpectrumMameTraces"/>); the test that compares them is inconclusive
///   without them.
///  </para>
/// </remarks>
[TestClass]
public sealed partial class SpectrumRomSourceTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Spectrum");

    /// <summary>
    ///  Each source assembles to its ROM's 16K.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="number">The ROM's number in the machine.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow(SpectrumModel.Spectrum48K, 0, "D55DAA439B673B0E3F5897F99AC37ECB45F974D1862B4DADB85DEC34AF99CB42")]
    [DataRow(SpectrumModel.Spectrum128, 0, "3BA308F23B9471D13D9BA30C23030059A9CE5D4B317B85B86274B132651D1425")]
    [DataRow(SpectrumModel.Spectrum128, 1, "8D93C3342321E9D1E51D60AFCD7D15F6A7AFD978C231B43435A7C0757C60B9A3")]
    [DataRow(SpectrumModel.Plus2, 0, "51DC881D1D3E8242972390224E7CFD8650987D9A620E086ACA9DFDF6988FCBF1")]
    [DataRow(SpectrumModel.Plus2, 1, "AE6D95F1E6D16C3D1C947B77E6087952F3204B7930C6CADAE3769289A1F5A1B9")]
    [DataRow(SpectrumModel.Plus3, 0, "841D54545C743A7202FB9B068534ED906A08CC657A19955AE20A8DE5AF8AB185")]
    [DataRow(SpectrumModel.Plus3, 1, "6D6CCAB28F255B01C8CD89CEAB9E7B60247F4610471118092F290F6C7768B7E3")]
    [DataRow(SpectrumModel.Plus3, 2, "C5590212A269117657CE611ACBAC582E41E9DB87DC78DB480DA2615E413B2DA6")]
    [DataRow(SpectrumModel.Plus3, 3, "8EC5CB9FD7EC24A041800314BB5A2C99BE02F7E50745194EB649ED6D9085BD1F")]
    public void SourceMatchesTheRom(SpectrumModel model, int number, string hash)
    {
        AssemblyResult result = Assemble(model, number);
        AssemblySection section = result.Sections[0];
        section.Origin.Should().Be(0);
        section.Bytes.Length.Should().Be(SpectrumRoms.RomSize);
        Convert.ToHexString(SHA256.HashData(section.Bytes.Span)).Should().Be(hash);
    }

    /// <summary>
    ///  With the dumps present, each source is byte for byte its ROM, or the first address that differs is named.
    /// </summary>
    /// <param name="model">The model.</param>
    [TestMethod]
    [DataRow(SpectrumModel.Spectrum48K)]
    [DataRow(SpectrumModel.Spectrum128)]
    [DataRow(SpectrumModel.Plus2)]
    [DataRow(SpectrumModel.Plus2A)]
    [DataRow(SpectrumModel.Plus3)]
    public void SourceMatchesTheDump(SpectrumModel model)
    {
        IReadOnlyList<ReadOnlyMemory<byte>> dumps = SpectrumMameTraces.LoadRomsOrSkip(model).Roms;
        for (int number = 0; number < dumps.Count; number++)
        {
            Assemble(model, number).Sections[0].Bytes.Span.CommonPrefixLength(dumps[number].Span)
                .Should().Be(SpectrumRoms.RomSize, $"the source is ROM {number}'s");
        }
    }

    /// <summary>
    ///  The files in which a ROM names what it calls in another one have the addresses of that ROM's source.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="model">The model that has the other ROM.</param>
    /// <param name="number">The other ROM's number in the machine.</param>
    [TestMethod]
    [DataRow("Basic128/Basic48.asm", SpectrumModel.Spectrum128, 1)]
    [DataRow("Basic128/Basic48.asm", SpectrumModel.Plus2, 1)]
    [DataRow("Basic128/Basic48.asm", SpectrumModel.Plus3, 3)]
    [DataRow("Plus3/EditorRom.asm", SpectrumModel.Plus3, 0)]
    [DataRow("Plus3/SyntaxRom.asm", SpectrumModel.Plus3, 1)]
    [DataRow("Plus3/Dos.asm", SpectrumModel.Plus3, 2)]
    public void OtherRomsAddressesAreRight(string file, SpectrumModel model, int number)
    {
        IReadOnlyDictionary<string, long> symbols = Assemble(model, number).Symbols;
        ReadOnlySpan<byte> rom = Assemble(model, number).Sections[0].Bytes.Span;
        Dictionary<string, int> addresses = Equate().Matches(File.ReadAllText(Path.Join(Inputs, file)))
            .ToDictionary(match => match.Groups["name"].Value, match => Convert.ToInt32(match.Groups["address"].Value, 16));

        // This one is in the middle of a routine, where there is no name: the code that calls it is a leftover.
        addresses.Remove("ReadKeypadMore");
        addresses.Should().NotBeEmpty();
        List<string> wrong = [];
        foreach ((string name, int address) in addresses)
        {
            // Some are in a table of jumps to the routines of those names, as +3DOS's are.
            int target = address < rom.Length && rom[address] == Jump ? rom[address + 1] | (rom[address + 2] << 8) : address;
            string plain = Plain(name);
            if (!symbols.Any(symbol => (symbol.Value == target || symbol.Value == address) && Plain(symbol.Key) == plain))
            {
                wrong.Add($"{name} = {address:X4}");
            }
        }

        wrong.Should().BeEmpty();
    }

    /// <summary>
    ///  A launch with <c>roms: sdk</c> runs the source's build, whose lines the debugger maps in the ROM; a machine with
    ///  another ROM doesn't get the source.
    /// </summary>
    [TestMethod]
    public void TheDebuggerShowsTheSource()
    {
        JsonObject launch = new()
        {
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs,
            ["controllers"] = false,
            ["sound"] = "off"
        };

        using (SpectrumDebugTarget target = SpectrumDebugTarget.Launch(launch))
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, Inputs);
            debug.Modules.Should().ContainSingle();
            DebugPosition? statement = debug.Modules[0].Position(target, 0x1CF0);
            Path.GetFileName(statement?.Chain[0].Path).Should().Be("Statements.asm");
            target.Boot(2);
            debug.Modules[0].Position(target, 0x5CF0).Should().BeNull("that is RAM");
        }

        launch["model"] = "plus3";
        using (SpectrumDebugTarget target = SpectrumDebugTarget.Launch(launch))
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, Inputs);
            debug.Modules.Should().HaveCount(4);
            debug.Modules[0].Position(target, 0).Should().NotBeNull("the editor's ROM is there after a reset");
            debug.Modules[1].Position(target, 0).Should().BeNull("the other ROMs are not");
            debug.Modules[2].Position(target, 0x0100).Should().BeNull();
            debug.Modules[3].Position(target, 0x1CF0).Should().BeNull();
        }

        string folder = Directory.CreateTempSubdirectory("retrocore-spectrum").FullName;
        try
        {
            File.WriteAllBytes(Path.Join(folder, "spectrum.rom"), new byte[SpectrumRoms.RomSize]);
            using SpectrumDebugTarget other = SpectrumDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false
            });

            DebugInfo debug = new();
            other.AddSdkModules(debug, Inputs);
            debug.Modules.Should().BeEmpty("the source is not that ROM's");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    // The Z80's JP.
    private const byte Jump = 0xC3;

    private static AssemblyResult Assemble(SpectrumModel model, int number) =>
        SpectrumSdkModules.Assemble(Path.Join(Inputs, SpectrumSdkModules.Sources(model)[number]), model);

    // A name without the scope or the routine that it is in, as the files put those before it, without a sign.
    private static string Plain(string name) => name.Replace("::", "", StringComparison.Ordinal);

    [GeneratedRegex(@"^\s*(?<name>\w+) = \$(?<address>[0-9A-F]{4})\r?$", RegexOptions.Multiline)]
    private static partial Regex Equate();
}
