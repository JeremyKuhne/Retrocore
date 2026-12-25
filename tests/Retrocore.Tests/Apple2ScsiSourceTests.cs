// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the source of the Apple II SCSI Card's firmware.
/// </summary>
[TestClass]
public sealed class Apple2ScsiSourceTests
{
    /// <summary>
    ///  The source builds byte-identically to the 341-0437-A ROM, pinned by digest so no ROM is needed.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheChip()
    {
        byte[] bytes = Assemble();
        bytes.Length.Should().Be(Apple2ScsiCard.RomSize);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be("5E1EFE51B2C8BE901AB4283C671BD84364A574845B7269F92BDDDC4DAE9AE5D5");
    }

    /// <summary>
    ///  With the chip in <c>%USERPROFILE%\Retrocore\apple2-card-roms</c> (or <c>RETROCORE_APPLE2_CARD_ROMS</c>), the
    ///  source also compares byte for byte, which names the first difference.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheDump()
    {
        byte[] expected = Apple2ScsiTests.LoadDumpOrSkip();
        int first = Assemble().AsSpan().CommonPrefixLength(expected);
        first.Should().Be(expected.Length, $"the first difference is at offset ${first:X4}");
    }

    private static byte[] Assemble() =>
        SdkModules.ScsiRom(SdkModules.AssembleScsi(Path.Join(AppContext.BaseDirectory, "Inputs")));
}
