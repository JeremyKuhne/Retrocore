// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's IBM PC sources assemble to its ROMs, and the debugger shows the BIOS's where the machine runs it.
/// </summary>
/// <remarks>
///  <para>
///   The dumps are in <c>RETROCORE_IBMPC_ROMS</c>; the tests that compare them are inconclusive without it.
///  </para>
/// </remarks>
[TestClass]
public sealed class PcRomSourceTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Pc");

    /// <summary>
    ///  Each version of the BIOS assembles to its ROM's 8K.
    /// </summary>
    /// <param name="version">The version.</param>
    /// <param name="hash">The ROM's SHA-256.</param>
    [TestMethod]
    [DataRow(1, "A259306C47B43E14EF6378D7BDEFF67331A2519D363BC36B3F354BC91A6874C8")]
    [DataRow(2, "0932D30F91DF12761E05BB0229508B4255329990E76264FDC8F1CDC3BF07C0E4")]
    [DataRow(3, "3700C345F3DCB76039986429ADE9FF0CFFBC2F0CAE535B987B95A5DE8AA0094F")]
    public void TheBiosMatchesItsRom(int version, string hash)
    {
        AssemblySection section = PcSdkModules.AssembleBios(Inputs, version).Sections[0];
        section.Origin.Should().Be(0xF_E000);
        Check(section, PcRoms.BiosSize, hash);
    }

    /// <summary>
    ///  The characters assemble to their ROM's 8K.
    /// </summary>
    [TestMethod]
    public void TheCharactersMatchTheirRom() => Check(
        PcSdkModules.AssembleCharacters(Inputs).Sections[0],
        PcRoms.CharacterSize,
        "37527F661580E5A09710051CEC67422ABFADF31C61B841537A91E7F27BE19304");

    /// <summary>
    ///  With the dumps present, each source is byte for byte its ROM, or the first address that differs is named.
    /// </summary>
    /// <param name="version">The BIOS's version, or 0 for the characters.</param>
    /// <param name="name">The dump.</param>
    [TestMethod]
    [DataRow(1, "ibm5150/5700051.u33")]
    [DataRow(2, "ibm5150/5700671.u33")]
    [DataRow(3, "ibm5150/1501476.u33")]
    [DataRow(0, "cga/5788005.u33")]
    public void TheSourceMatchesTheDump(int version, string name)
    {
        string? folder = Environment.GetEnvironmentVariable("RETROCORE_IBMPC_ROMS");
        if (string.IsNullOrEmpty(folder)) { Assert.Inconclusive("RETROCORE_IBMPC_ROMS isn't set."); }
        byte[] dump = File.ReadAllBytes(Path.Join(folder, name));
        AssemblyResult built = version == 0 ? PcSdkModules.AssembleCharacters(Inputs) : PcSdkModules.AssembleBios(Inputs, version);
        built.Sections[0].Bytes.Span.CommonPrefixLength(dump).Should().Be(dump.Length, "the source is the ROM's");
    }

    /// <summary>
    ///  A launch with <c>roms: sdk</c> runs the source's build, whose lines the debugger maps in the ROM; a machine with
    ///  another BIOS doesn't get the source.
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

        using (PcDebugTarget target = PcDebugTarget.Launch(launch))
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, Inputs);
            debug.Modules.Should().ContainSingle();
            DebugPosition? statement = debug.Modules[0].Position(target, 0xF_E82E);
            Path.GetFileName(statement?.Chain[0].Path).Should().Be("Keyboard.asm");
            debug.Modules[0].Position(target, 0x0_E82E).Should().BeNull("that is RAM");
        }

        string folder = PcDebugTargetTests.RomFolder();
        try
        {
            using PcDebugTarget other = PcDebugTarget.Launch(new()
            {
                ["romDirectory"] = folder,
                ["controllers"] = false
            });

            DebugInfo debug = new();
            other.AddSdkModules(debug, Inputs);
            debug.Modules.Should().BeEmpty("the source is not that BIOS's");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }

    private static void Check(AssemblySection section, int size, string hash)
    {
        section.Bytes.Length.Should().Be(size);
        Convert.ToHexString(SHA256.HashData(section.Bytes.Span)).Should().Be(hash);
    }
}
