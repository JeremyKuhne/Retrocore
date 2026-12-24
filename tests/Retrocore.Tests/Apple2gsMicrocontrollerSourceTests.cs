// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2gs;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the SDK's native source of the Apple IIgs's keyboard microcontroller, for each of its two chips.
/// </summary>
[TestClass]
public sealed class Apple2gsMicrocontrollerSourceTests
{
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    /// <summary>
    ///  The source builds byte-identically to each chip, pinned by digest so no ROM is needed.
    /// </summary>
    /// <param name="version">The machine's ROM.</param>
    /// <param name="size">The size of the chip's ROM.</param>
    /// <param name="expectedHash">The SHA-256 of the chip's ROM: the 341S0345's or the 341S0632-2's.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00, 0xC00, "3AFBE899E4B4DE8013BAC5AF45CF5EE7ED7E3513F3D303FE4AD798E318964B7C")]
    [DataRow(Apple2gsRomVersion.Rom01, 0xC00, "3AFBE899E4B4DE8013BAC5AF45CF5EE7ED7E3513F3D303FE4AD798E318964B7C")]
    [DataRow(Apple2gsRomVersion.Rom03, 0x1000, "D7D2B0BBF3724B50AFCEBA9434CAB24E5F6CD3F9896DB3AF16A3A4D097A49F35")]
    public void SourceMatchesTheRom(Apple2gsRomVersion version, int size, string expectedHash)
    {
        AssemblyResult result = Assemble(version);

        result.Diagnostics.Should().BeEmpty();
        ReadOnlyMemory<byte> bytes = result.Sections[0].Bytes;
        bytes.Length.Should().Be(size);
        Convert.ToHexString(SHA256.HashData(bytes.Span)).Should().Be(expectedHash);
    }

    /// <summary>
    ///  With the user's dump, the source also compares byte for byte, which names the first difference.
    /// </summary>
    /// <param name="version">The machine's ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void SourceMatchesTheDump(Apple2gsRomVersion version)
    {
        ReadOnlySpan<byte> dump = Apple2gsRoms.LoadAdbFirmwareDumpOrSkip(version);
        ReadOnlySpan<byte> bytes = Assemble(version).Sections[0].Bytes.Span;

        int first = bytes.CommonPrefixLength(dump);
        first.Should().Be(dump.Length, $"the first difference is at ${first:X3}");
    }

    /// <summary>
    ///  The source refuses a <c>ROM_VERSION</c> that no digest checks.
    /// </summary>
    [TestMethod]
    public void UncheckedBuildIsRefused()
    {
        Action assemble = () => SdkModules.AssembleApple2gsRom(
            Path.GetFullPath(SdkModules.Apple2gsMicrocontrollerPath(s_inputs)),
            Apple2gsRomVersion.Rom00,
            origin: 0x1400,
            size: 0xC00);

        assemble.Should().Throw<InvalidDataException>().WithMessage("*ROM_VERSION is 1 or 3.*");
    }

    /// <summary>
    ///  Each chip's links reach what it assembles.
    /// </summary>
    /// <param name="version">The machine's ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void LinksOnlyWhatItsBuildAssembles(Apple2gsRomVersion version) =>
        BuildLinkTests.AssertLinksAssembled(Assemble(version), "Apple2gsMicrocontroller", sdkBuild: true);

    private static AssemblyResult Assemble(Apple2gsRomVersion version) =>
        SdkModules.AssembleApple2gsMicrocontroller(
            Path.GetFullPath(SdkModules.Apple2gsMicrocontrollerPath(s_inputs)),
            version);
}
