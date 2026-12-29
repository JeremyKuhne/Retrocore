// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.JupiterAce;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's Jupiter Ace source assembles to the ROM, and the debugger shows it where the machine runs that ROM.
/// </summary>
/// <remarks>
///  <para>
///   The dump is in <c>RETROCORE_JUPITER_ACE_ROMS</c> (<see cref="JupiterAceMameTraces"/>); the test that compares it is
///   inconclusive without it.
///  </para>
/// </remarks>
[TestClass]
public sealed class JupiterAceRomSourceTests
{
    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "JupiterAce");

    /// <summary>
    ///  The source assembles to the 8K.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheRom()
    {
        AssemblySection section = Assemble().Sections[0];
        section.Origin.Should().Be(0);
        section.Bytes.Length.Should().Be(JupiterAceRoms.Size);
        Convert.ToHexString(SHA256.HashData(section.Bytes.Span))
            .Should().Be("6C898799CD9782F24E98DFB4302D01984DAABB9CFFE353A2D491212BEA0B6D2D");
    }

    /// <summary>
    ///  With the dump present, the source is byte for byte the ROM, or the first address that differs is named.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheDump() =>
        Assemble().Sections[0].Bytes.Span
            .CommonPrefixLength(JupiterAceMameTraces.LoadRomsOrSkip().Rom.Span)
            .Should().Be(JupiterAceRoms.Size, "the source is the ROM's");

    /// <summary>
    ///  A launch with <c>roms: sdk</c> runs the source's build, whose lines the debugger maps in the ROM, and FORTH takes a
    ///  line.
    /// </summary>
    [TestMethod]
    public void TheDebuggerShowsTheSource()
    {
        using JupiterAceDebugTarget target = JupiterAceDebugTarget.Launch(new()
        {
            ["roms"] = "sdk",
            ["sdkRoms"] = Inputs
        });

        target.Machine.Bus.Rom.SequenceEqual(Assemble().Sections[0].Bytes.Span).Should().BeTrue();
        DebugInfo debug = new();
        target.AddSdkModules(debug, Inputs);
        debug.Modules.Should().ContainSingle();
        DebugPosition? interrupt = debug.Modules[0].Position(target, 0x0038);
        Path.GetFileName(interrupt?.Chain[0].Path).Should().Be("Restarts.asm");
        debug.Modules[0].Position(target, 0x4038).Should().BeNull("that is RAM");
        target.Boot(1);
        JupiterAceDebugTargetTests.Type(target, "2 3 + .\n");
        JupiterAceDebugTargetTests.Text(target).Should().Contain("5");
    }

    /// <summary>
    ///  A machine with another ROM doesn't get the source.
    /// </summary>
    [TestMethod]
    public void AnotherRomDoesNotGetTheSource()
    {
        DebugInfo debug = new();
        JupiterAceSdkModules.Add(debug, Inputs, new(new JupiterAceRoms(new byte[JupiterAceRoms.Size])));
        debug.Modules.Should().BeEmpty();
    }

    private static AssemblyResult Assemble() => JupiterAceSdkModules.Assemble(Path.Join(Inputs, JupiterAceSdkModules.Source));
}
