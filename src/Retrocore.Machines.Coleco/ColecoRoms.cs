// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The ColecoVision's ROM: OS7, the 8K BIOS that shows the start-up screen and holds the routines cartridges call.
/// </summary>
public sealed class ColecoRoms
{
    /// <summary>
    ///  OS7's size.
    /// </summary>
    public const int Os7Size = 0x2000;

    /// <summary>
    ///  Creates the ROM set.
    /// </summary>
    /// <param name="os7">
    ///  The 8K OS7 ROM, copied: MAME's <c>coleco</c> set's <c>313_10031-4005_73108a.u2</c>
    ///  (the Adam's <c>os7.u2</c>), or <c>colecop</c>'s <c>r72114a_8317.u2</c> for a PAL machine.
    /// </param>
    /// <exception cref="ArgumentException">The ROM is not 8K.</exception>
    public ColecoRoms(ReadOnlySpan<byte> os7)
    {
        if (os7.Length != Os7Size)
        {
            throw new ArgumentException("OS7 is 8K.", nameof(os7));
        }

        Os7 = os7.ToArray();
    }

    /// <summary>
    ///  Gets OS7.
    /// </summary>
    public ReadOnlyMemory<byte> Os7 { get; }
}
