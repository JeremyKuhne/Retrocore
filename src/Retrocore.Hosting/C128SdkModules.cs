// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Assembles the SDK's sources for the 128's ROMs: so far the character ROM, 390059-01.
/// </summary>
internal static class C128SdkModules
{
    /// <summary>
    ///  The size of the character ROM: the 64's sets, then the 128's.
    /// </summary>
    internal const int CharacterRomSize = 0x2000;

    /// <summary>
    ///  Gets the 128's sources' directory beside the host.
    /// </summary>
    internal static string RomDirectory => Path.Join(SdkModules.RomDirectory, "Pet", "C128");

    /// <summary>
    ///  Assembles the character ROM, 390059-01.
    /// </summary>
    /// <param name="directory">The 128's sources' directory.</param>
    /// <returns>The ROM's bytes.</returns>
    /// <exception cref="InvalidDataException">The source has errors.</exception>
    internal static byte[] AssembleCharacters(string directory) => C64SdkModules.Assemble(
        Path.Join(directory, "CharacterGenerator.asm"),
        0,
        CharacterRomSize,
        []).Sections[0].Bytes.ToArray();
}
