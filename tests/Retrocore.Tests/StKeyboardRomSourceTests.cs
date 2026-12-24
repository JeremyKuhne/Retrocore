// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's source of the Atari ST's keyboard program, <c>IntelligentKeyboard.asm</c>, assembles to the keyboard's ROM.
/// </summary>
[TestClass]
public sealed class StKeyboardRomSourceTests
{
    // MAME's keyboard.u1 of the st set.
    private const string KeyboardHash = "B2C5C61BAC3DBD563206DDF4A4BCA14DB6D95575FE6892E59FFF621E5205311F";

    /// <summary>
    ///  The source assembles to 4K at $F000, the top of the HD6301's memory.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheRom()
    {
        string path = StSdkModules.SourcePath(directory: null, StSdkModules.KeyboardSource);
        AssemblyResult result = StSdkModules.AssembleKeyboard(path);
        result.Sections[0].Origin.Should().Be(StSdkModules.KeyboardOrigin);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(KeyboardHash);
    }

    /// <summary>
    ///  With the dump present, the source is byte for byte the keyboard's ROM.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheDump() =>
        StSdkModules.BuildKeyboard(directory: null).Should().Equal(StRoms.LoadDumpOrSkip("st/keyboard.u1"));
}
