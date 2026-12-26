// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Cpc;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's CPC source assembles to the firmware of the 464, the 664 and the 6128, and the debugger shows it where the
///  machine runs it.
/// </summary>
/// <remarks>
///  <para>
///   The dumps are in <c>RETROCORE_CPC_ROMS</c> (<see cref="CpcMameTraces"/>); the test that compares them is
///   inconclusive without them.
///  </para>
/// </remarks>
[TestClass]
public sealed class CpcRomSourceTests
{
    // Where the firmware copies its high kernel in the RAM: the entry KL U ROM ENABLE.
    private const ushort HighKernel = 0xB900;

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Cpc");

    private static ReadOnlyMemory<byte> Firmware(CpcModel model)
    {
        AssemblySection section = CpcSdkModules.AssembleFirmware(CpcSdkModules.FirmwarePath(Inputs), model).Sections[0];
        section.Origin.Should().Be(0);
        section.Bytes.Length.Should().Be(CpcRoms.RomSize);
        return section.Bytes;
    }

    /// <summary>
    ///  The source assembles to each computer's lower ROM.
    /// </summary>
    /// <param name="model">The computer.</param>
    /// <param name="hash">The SHA-256 of its ROM's first 16K.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464, "EDCA8A0BEDDC281F2C72D74D783356FA670833CBDEDDA167C544264F1876C85D")]
    [DataRow(CpcModel.Cpc664, "07F854D62530FE4348C20853D0FC045F2394297886414D5AA5C6ED8CD3CFA8A5")]
    [DataRow(CpcModel.Cpc6128, "CE133EA170940147F6C73D6C9F9E7A05BE81FC8FF9AAE8386011C47E593852BF")]
    public void SourceMatchesTheRom(CpcModel model, string hash) =>
        Convert.ToHexString(SHA256.HashData(Firmware(model).Span)).Should().Be(hash);

    /// <summary>
    ///  With the dumps present, the source is byte for byte the ROM, or the first address that differs is named.
    /// </summary>
    /// <param name="model">The computer.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464)]
    [DataRow(CpcModel.Cpc664)]
    [DataRow(CpcModel.Cpc6128)]
    public void SourceMatchesTheDump(CpcModel model)
    {
        ReadOnlyMemory<byte> dump = CpcMameTraces.LoadRomsOrSkip(model).Firmware;
        Firmware(model).Span.CommonPrefixLength(dump.Span).Should().Be(dump.Length, "the source is the ROM's");
    }

    /// <summary>
    ///  Each computer starts on the source's build, up to where the firmware would enter BASIC, and the debugger maps its
    ///  lines in the ROM and, once the firmware has copied them there, in the RAM. A machine with another ROM doesn't get
    ///  the source.
    /// </summary>
    /// <param name="model">The computer.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464)]
    [DataRow(CpcModel.Cpc664)]
    [DataRow(CpcModel.Cpc6128)]
    public void TheDebuggerShowsTheSource(CpcModel model)
    {
        byte[] system = new byte[CpcRoms.RomSize * 2];
        Firmware(model).Span.CopyTo(system);

        // In BASIC's place a foreground ROM, of kind $80 as the computer's own is, whose entry loops.
        byte[] loops = [0x80, 0, 0, 0, 0, 0, 0x18, 0xFE];
        loops.CopyTo(system, CpcRoms.RomSize);

        // The disk ROM, which a 664 and 6128 need, is empty: $FF is no kind that the firmware starts.
        byte[] disk = new byte[CpcRoms.RomSize];
        disk.AsSpan().Fill(0xFF);
        using (CpcDebugTarget target = new(new CpcMachine(model, new CpcRoms(system, disk))))
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, Inputs);
            debug.Modules.Should().HaveCount(2);
            debug.Modules[0].Position(target, 0x0000).Should().NotBeNull();
            debug.Modules[1].Position(target, HighKernel).Should().BeNull("the firmware hasn't copied it yet");
            target.Boot(1);
            target.ProgramCounter.Should().Be(0xC006, "the firmware enters the program in the upper ROM");
            DebugPosition? kernel = debug.Modules[1].Position(target, HighKernel);
            Path.GetFileName(kernel?.Chain[0].Path).Should().Be("HighKernel.asm");
        }

        system[CpcRoms.RomSize - 1] ^= 1;
        using CpcDebugTarget other = new(new CpcMachine(model, new CpcRoms(system, disk)));
        DebugInfo none = new();
        other.AddSdkModules(none, Inputs);
        none.Modules.Should().BeEmpty("the source is not that ROM's");
    }
}
