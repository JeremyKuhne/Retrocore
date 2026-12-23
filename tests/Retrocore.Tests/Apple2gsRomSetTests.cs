// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2gs;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies that the SDK's sources make whole Apple IIgs ROMs, which a launch and the tests use without dumps.
/// </summary>
[TestClass]
public sealed class Apple2gsRomSetTests
{
    /// <summary>
    ///  The sources fill the ROM with every byte of the dump's, pinned by digest so no ROM is needed, and the character
    ///  generator is the 344S0047.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="expectedHash">
    ///  The SHA-256 of ROM 01's 342-0077-B, or of ROM 03's two chips in the order of their banks.
    /// </param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom01, "34CD454C6201BFD26839D6ACE2FF6B1231E09D6279E49B4890311756DC3825FB")]
    [DataRow(Apple2gsRomVersion.Rom03, "01398A51B3AA16C40BB3D5DF43494316CC12EEBB87871712CECC396E1BEB2DF8")]
    public void BuildMatchesTheRoms(Apple2gsRomVersion version, string expectedHash)
    {
        Apple2gsRomSet roms = Apple2gsRomSet.Build(version);
        roms.IsBuilt.Should().BeTrue();
        Digest(roms.Rom).Should().Be(expectedHash);
        Digest(roms.Characters).Should().Be("3B5FD244527DA93EF66E17F61DBE9465CE5174651B82D8E7B2AB19F75815E390");
        roms.AdbFirmware.Length.Should().Be(version == Apple2gsRomVersion.Rom03 ? 0x1000 : 0xC00);
        roms.Assembly(SdkModules.Apple2gsMonitorPath()).Should().NotBeNull("the debugger shows the sources");
    }

    /// <summary>
    ///  The SDK does not say that it has ROM 00, of which it has a part, and a missing source is named.
    /// </summary>
    [TestMethod]
    public void WhatIsMissingIsNamed()
    {
        Apple2gsRomSet.Has(Apple2gsRomVersion.Rom00).Should().BeFalse();
        Action build = () => Apple2gsRomSet.Build(Apple2gsRomVersion.Rom01, Path.Join(AppContext.BaseDirectory, "none"));
        build.Should().Throw<ArgumentException>().WithMessage("The SDK's *.asm is missing: set sdkRoms or roms.");
    }

    private static string Digest(byte[] bytes) => Convert.ToHexString(SHA256.HashData(bytes));
}
