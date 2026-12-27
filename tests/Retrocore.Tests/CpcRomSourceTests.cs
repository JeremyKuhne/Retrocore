// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Cpc;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's CPC sources assemble to the firmware and the BASIC of the 464, the 664 and the 6128 and to the disk
///  interface's ROM, and the debugger shows them where the machine runs them.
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

    // Where BASIC's and the disk interface's ROMs are, over the screen.
    private const int UpperOrigin = 0xC000;

    private const double SecondsToThePrompt = 1.5;

    private static string Inputs => Path.Join(AppContext.BaseDirectory, "Inputs", "Cpc");

    private static ReadOnlyMemory<byte> Firmware(CpcModel model)
    {
        AssemblySection section = CpcSdkModules.AssembleFirmware(CpcSdkModules.FirmwarePath(Inputs), model).Sections[0];
        section.Origin.Should().Be(0);
        section.Bytes.Length.Should().Be(CpcRoms.RomSize);
        return section.Bytes;
    }

    private static ReadOnlyMemory<byte> Basic(CpcModel model)
    {
        AssemblySection section = CpcSdkModules.AssembleBasic(CpcSdkModules.BasicPath(Inputs), model).Sections[0];
        section.Origin.Should().Be(UpperOrigin);
        section.Bytes.Length.Should().Be(CpcRoms.RomSize);
        return section.Bytes;
    }

    private static ReadOnlyMemory<byte> Amsdos()
    {
        AssemblySection section = CpcSdkModules.AssembleAmsdos(CpcSdkModules.AmsdosPath(Inputs)).Sections[0];
        section.Origin.Should().Be(UpperOrigin);
        section.Bytes.Length.Should().Be(CpcRoms.RomSize);
        return section.Bytes;
    }

    /// <summary>
    ///  The source assembles to the disk interface's ROM, which all three computers use.
    /// </summary>
    [TestMethod]
    public void AmsdosMatchesTheRom() =>
        Convert.ToHexString(SHA256.HashData(Amsdos().Span)).Should().Be(
            "EA65E0FB44EE93EDE4B6C507509B7E5DDF497FB7155023BEA91EF229469FA04D");

    /// <summary>
    ///  The sources assemble to each computer's lower and upper ROM.
    /// </summary>
    /// <param name="model">The computer.</param>
    /// <param name="firmware">The SHA-256 of its ROM's first 16K.</param>
    /// <param name="basic">The SHA-256 of the second 16K.</param>
    [TestMethod]
    [DataRow(
        CpcModel.Cpc464,
        "EDCA8A0BEDDC281F2C72D74D783356FA670833CBDEDDA167C544264F1876C85D",
        "4B650A78149B1C679224621473594C0E15B97A0113BBE73C0C8D51EF14BFB77E")]
    [DataRow(
        CpcModel.Cpc664,
        "07F854D62530FE4348C20853D0FC045F2394297886414D5AA5C6ED8CD3CFA8A5",
        "BC3828A25DD8C528D2B000D6B9B3625DC9A152797552C484DCCA372D8D03BC7A")]
    [DataRow(
        CpcModel.Cpc6128,
        "CE133EA170940147F6C73D6C9F9E7A05BE81FC8FF9AAE8386011C47E593852BF",
        "58503070D553D7152A2DBCE40976418281A8BF1F4A5A7EDE75269F2E39275977")]
    public void SourcesMatchTheRoms(CpcModel model, string firmware, string basic)
    {
        Convert.ToHexString(SHA256.HashData(Firmware(model).Span)).Should().Be(firmware);
        Convert.ToHexString(SHA256.HashData(Basic(model).Span)).Should().Be(basic);
    }

    /// <summary>
    ///  With the dumps present, the sources are byte for byte the ROMs, or the first address that differs is named.
    /// </summary>
    /// <param name="model">The computer.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464)]
    [DataRow(CpcModel.Cpc664)]
    [DataRow(CpcModel.Cpc6128)]
    public void SourcesMatchTheDump(CpcModel model)
    {
        CpcRoms dump = CpcMameTraces.LoadRomsOrSkip(model);
        Firmware(model).Span.CommonPrefixLength(dump.Firmware.Span).Should().Be(CpcRoms.RomSize, "the source is the ROM's");
        Basic(model).Span.CommonPrefixLength(dump.Basic.Span).Should().Be(CpcRoms.RomSize, "the source is the ROM's");
        if (model != CpcModel.Cpc464)
        {
            Amsdos().Span.CommonPrefixLength(dump.Disk.Span).Should().Be(CpcRoms.RomSize, "the source is the ROM's");
        }
    }

    /// <summary>
    ///  Each computer starts on the sources' builds, up to BASIC's prompt, and the debugger maps their lines in the ROMs
    ///  and, once the firmware has copied them there, in the RAM. A machine with other ROMs doesn't get the sources.
    /// </summary>
    /// <param name="model">The computer.</param>
    /// <param name="version">The version of its BASIC.</param>
    [TestMethod]
    [DataRow(CpcModel.Cpc464, "BASIC 1.0")]
    [DataRow(CpcModel.Cpc664, "BASIC 1.1")]
    [DataRow(CpcModel.Cpc6128, "BASIC 1.1")]
    public void TheDebuggerShowsTheSources(CpcModel model, string version)
    {
        byte[] system = [.. Firmware(model).Span, .. Basic(model).Span];
        byte[] disk = [.. Amsdos().Span];
        using (CpcDebugTarget target = new(new CpcMachine(model, new CpcRoms(system, disk))))
        {
            DebugInfo debug = new();
            target.AddSdkModules(debug, Inputs);
            debug.Modules.Should().HaveCount(4);
            debug.Modules[0].Position(target, 0x0000).Should().NotBeNull();
            debug.Modules[1].Position(target, HighKernel).Should().BeNull("the firmware hasn't copied it yet");
            target.Boot(SecondsToThePrompt);
            DebugPosition? kernel = debug.Modules[1].Position(target, HighKernel);
            Path.GetFileName(kernel?.Chain[0].Path).Should().Be("HighKernel.asm");

            // The Z80 waits for a key in the firmware, which BASIC has called, so the upper ROM is off now and then.
            string screen = string.Join('\n', target.ReadTextSurface("visibleText")?.Rows ?? []);
            screen.Should().Contain(version).And.Contain("Ready");
        }

        system[CpcRoms.RomSize - 1] ^= 1;
        system[^1] ^= 1;
        disk[^1] ^= 1;
        using CpcDebugTarget other = new(new CpcMachine(model, new CpcRoms(system, disk)));
        DebugInfo none = new();
        other.AddSdkModules(none, Inputs);
        none.Modules.Should().BeEmpty("the sources are not those ROMs'");
    }
}
