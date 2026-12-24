// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the source of the Super Serial Card's firmware.
/// </summary>
[TestClass]
public sealed class SuperSerialSourceTests
{
    /// <summary>
    ///  The source builds byte-identically to the 341-0065-A ROM, pinned by digest so no ROM is needed.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheChip()
    {
        ReadOnlySpan<byte> bytes = Assemble();
        bytes.Length.Should().Be(Apple2SuperSerialCard.RomSize);
        Convert.ToHexString(SHA256.HashData(bytes)).Should().Be("4FA1323BA31F4BD562486838397B7744257C126806766E360876720DACA6E2AA");
    }

    /// <summary>
    ///  With the chip in <c>%USERPROFILE%\Retrocore\apple2-card-roms</c> (or <c>RETROCORE_APPLE2_CARD_ROMS</c>), the
    ///  source also compares byte for byte, which names the first difference.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheDump()
    {
        string directory = Environment.GetEnvironmentVariable("RETROCORE_APPLE2_CARD_ROMS")
            ?? Path.Join(ExternalTestData.Root, "apple2-card-roms");

        string path = Path.Join(directory, Apple2SuperSerialCard.RomFileName);
        if (!File.Exists(path)) { Assert.Inconclusive($"The Super Serial Card's ROM dump ({path}) is missing."); }

        byte[] expected = File.ReadAllBytes(path);
        int first = Assemble().CommonPrefixLength(expected);
        first.Should().Be(expected.Length, $"the first difference is at offset ${first:X3}");
    }

    private static ReadOnlySpan<byte> Assemble() =>
        SdkModules.AssembleSuperSerial(Path.Join(AppContext.BaseDirectory, "Inputs")).Sections[0].Bytes.Span;
}
