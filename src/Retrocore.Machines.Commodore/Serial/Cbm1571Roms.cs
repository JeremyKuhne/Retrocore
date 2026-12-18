// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.Serial;

/// <summary>
///  A 1571's DOS 3.0: one 32K ROM, at <c>$8000-$FFFF</c>.
/// </summary>
/// <remarks>
///  <para>
///   The chip is 310654, dumped in revisions 03 and 05; 05 is the later. Its <c>$C000-$FFFF</c> holds the 1541 mode's
///   routines (<em>1571 Internals</em>, 5.2.5).
///  </para>
/// </remarks>
public sealed class Cbm1571Roms
{
    private readonly byte[] _rom;

    /// <summary>
    ///  Constructs the ROMs from the chip's image.
    /// </summary>
    /// <param name="rom">310654, at <c>$8000-$FFFF</c>.</param>
    /// <exception cref="ArgumentException">The image is not 32K.</exception>
    public Cbm1571Roms(ReadOnlySpan<byte> rom)
    {
        if (rom.Length != 0x8000)
        {
            throw new ArgumentException("The 1571's ROM is 32,768 bytes.", nameof(rom));
        }

        _rom = rom.ToArray();
    }

    /// <summary>
    ///  Gets the ROM, from <c>$8000</c>.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Loads the ROM from a directory of MAME's <c>c1571</c> chip files.
    /// </summary>
    /// <param name="directory">The directory.</param>
    /// <param name="revision">310654's revision: 3 or 5, 5 being the later.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 3 or 5.</exception>
    public static Cbm1571Roms LoadFromDirectory(string directory, int revision = 5)
    {
        string file = revision switch
        {
            3 => "310654-03.u2",
            5 => "310654-05.u2",
            _ => throw new ArgumentOutOfRangeException(nameof(revision), "310654 is dumped in revisions 03 and 05.")
        };

        return new(File.ReadAllBytes(Path.Join(directory, file)));
    }
}
