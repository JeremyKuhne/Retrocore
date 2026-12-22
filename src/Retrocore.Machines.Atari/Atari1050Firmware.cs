// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Atari;

/// <summary>
///  Finds and identifies the 1050's 4 KB firmware.
/// </summary>
/// <remarks>
///  <para>
///   Each revision has its letter in ASCII at <c>$FFF9</c>. H and J differ in two bytes besides it, and K and L in the
///   byte that evens out the ROM's checksum and in the FD279x read and write commands: K sends <c>$82</c> and
///   <c>$A2</c>, which compare the side, and L sends <c>$88</c> and <c>$A8</c>, which don't. L is MAME's default.
///  </para>
/// </remarks>
public static class Atari1050Firmware
{
    // The revision's letter, at $FFF9.
    private const int RevisionOffset = 0xFF9;

    private static readonly (char Revision, uint Crc)[] s_revisions =
        [('L', 0xFB4B8757), ('K', 0x3ABE7EF4), ('J', 0x91BA303D), ('H', 0x6D9D589B)];

    /// <summary>
    ///  Gets MAME's <c>atari1050</c> name for a revision's chip.
    /// </summary>
    /// <param name="revision">The revision, <c>'H'</c>, <c>'J'</c>, <c>'K'</c> or <c>'L'</c>.</param>
    /// <returns>The file's name.</returns>
    public static string File(char revision) => $"1050-rev{char.ToLowerInvariant(revision)}.rom";

    /// <summary>
    ///  Loads the firmware from a folder holding MAME's <c>atari1050</c> set, unzipped: revision L if it's there, else K,
    ///  J or H.
    /// </summary>
    /// <param name="directory">The folder.</param>
    /// <returns>The firmware, or null if no revision's chip is there.</returns>
    public static byte[]? LoadFromDirectory(string directory)
    {
        ArgumentNullException.ThrowIfNull(directory);
        foreach ((char revision, _) in s_revisions)
        {
            string path = Path.Join(directory, File(revision));
            if (System.IO.File.Exists(path)) { return System.IO.File.ReadAllBytes(path); }
        }

        return null;
    }

    /// <summary>
    ///  Identifies a firmware's revision.
    /// </summary>
    /// <param name="rom">The firmware.</param>
    /// <returns>
    ///  <c>'H'</c>, <c>'J'</c>, <c>'K'</c> or <c>'L'</c>, or <c>'?'</c> for one it doesn't know, such as an enhancement
    ///  board's.
    /// </returns>
    public static char Revision(ReadOnlySpan<byte> rom)
    {
        if (rom.Length != Atari1050.RomSize) { return '?'; }
        char letter = (char)rom[RevisionOffset];
        uint crc = Atari810Firmware.Crc32(rom);
        foreach ((char revision, uint known) in s_revisions)
        {
            if (known == crc && revision == letter) { return revision; }
        }

        return '?';
    }
}
