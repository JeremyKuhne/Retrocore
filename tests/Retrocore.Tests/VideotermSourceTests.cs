// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  Verifies the sources of the Videoterm's firmware and character generator.
/// </summary>
[TestClass]
public sealed class VideotermSourceTests
{
    /// <summary>
    ///  The sources build byte-identically to the firmware's version 2.4, for 60 hertz, and to Videx's normal character
    ///  set, pinned by digest so no ROM is needed.
    /// </summary>
    [TestMethod]
    public void SourcesMatchTheChips()
    {
        var (firmware, characters) = SdkModules.AssembleVideoterm(Path.Join(AppContext.BaseDirectory, "Inputs"));
        ReadOnlySpan<byte> rom = firmware.Sections[0].Bytes.Span;
        rom.Length.Should().Be(Apple2VideotermCard.RomSize);
        Convert.ToHexString(SHA256.HashData(rom)).Should().Be("3DAA885E03E56FAA051574E223A3C10DB29BE5A734E8FB7104547265C26F903F");

        ReadOnlySpan<byte> glyphs = characters.Sections[0].Bytes.Span;
        glyphs.Length.Should().Be(Apple2VideotermCard.CharacterRomSize);
        Convert.ToHexString(SHA256.HashData(glyphs)).Should().Be("AD873CA47E09DEF4C942177C84809D853231D4774E8D824E1B834D2033B8199C");
    }
}
