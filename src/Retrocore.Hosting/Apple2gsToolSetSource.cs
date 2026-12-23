// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Apple2gs;

namespace Retrocore.Hosting;

/// <summary>
///  The SDK's source of a part of the Apple IIgs's ROM 03 that is not where ROM 01 has it, or not in ROM 01 at
///  all: a tool set, a part of one, or the credits' sampled sound.
/// </summary>
/// <param name="Name">The source's name, without <c>.asm</c>.</param>
/// <param name="Bank">The address of the source's ROM bank, <c>$FC0000</c>, <c>$FD0000</c> or <c>$FF0000</c>.</param>
/// <param name="Origin">The source's first address in the bank.</param>
/// <param name="Size">The source's size, in bytes.</param>
internal sealed record Apple2gsToolSetSource(string Name, int Bank, ushort Origin, int Size)
{
    /// <summary>
    ///  The parts with a source of their own, by address.
    /// </summary>
    internal static readonly Apple2gsToolSetSource[] All =
    [
        new("Apple2gsSane", Bank: 0xFC_0000, Origin: 0x1AE7, Size: 0x2C7E),
        new("Apple2gsLineEdit", Bank: 0xFC_0000, Origin: 0x4765, Size: 0x1EF1),
        new("Apple2gsDialogManager", Bank: 0xFC_0000, Origin: 0x6656, Size: 0x2D2C),
        new("Apple2gsScrapManager", Bank: 0xFC_0000, Origin: 0x9382, Size: 0xA9C),
        new("Apple2gsFontManager", Bank: 0xFC_0000, Origin: 0x9E1E, Size: 0x2D35),
        new("Apple2gsScheduler", Bank: 0xFC_0000, Origin: 0xDBDF, Size: 0xB22),
        new("Apple2gsListManager", Bank: 0xFC_0000, Origin: 0xE701, Size: 0x13EA),
        new("Apple2gsToolCalls", Bank: 0xFC_0000, Origin: 0xFAEB, Size: 0x497),
        new("Apple2gsWindowManager", Bank: 0xFD_0000, Origin: 0x0000, Size: 0x554A),
        new("Apple2gsMenuManager", Bank: 0xFD_0000, Origin: 0x554A, Size: 0x3AD6),
        new("Apple2gsControlManager", Bank: 0xFD_0000, Origin: 0x9020, Size: 0x2F95),
        new("Apple2gsToolLocator", Bank: 0xFD_0000, Origin: 0xBFB5, Size: 0x193B),
        new("Apple2gsSamples", Bank: 0xFF_0000, Origin: 0x1000, Size: 0x2C00)
    ];

    /// <summary>
    ///  Gets the path of the source's root.
    /// </summary>
    /// <param name="directory">The ROM source directory; by default the copy beside the host.</param>
    /// <returns>The path.</returns>
    internal string SourcePath(string? directory = null) => SdkModules.Apple2gsToolSetPath(Name, directory);

    /// <summary>
    ///  Assembles the source, byte-identical to its part of ROM 03, the only ROM the source builds.
    /// </summary>
    /// <param name="path">The source's root.</param>
    /// <param name="version">The ROM, given to the source as <c>ROM_VERSION</c>.</param>
    /// <returns>The assembly, at its addresses in bank $00.</returns>
    /// <exception cref="InvalidDataException">The source has errors, as it does for any other ROM.</exception>
    internal AssemblyResult Assemble(string path, Apple2gsRomVersion version) =>
        SdkModules.AssembleApple2gsRom(path, version, Origin, Size);
}
