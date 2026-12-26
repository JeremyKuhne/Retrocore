// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.Serial;

/// <summary>
///  A 1581's DOS 10: one 32K ROM, at <c>$8000-$FFFF</c>.
/// </summary>
/// <remarks>
///  <para>
///   The chip is 318045, dumped in revisions 01 and 02; 02 is the later. They differ in eight bytes.
///  </para>
/// </remarks>
public sealed class Cbm1581Roms
{
    private readonly byte[] _rom;

    /// <summary>
    ///  Constructs the ROMs from the chip's image.
    /// </summary>
    /// <param name="rom">318045, at <c>$8000-$FFFF</c>.</param>
    /// <exception cref="ArgumentException">The image is not 32K.</exception>
    public Cbm1581Roms(ReadOnlySpan<byte> rom)
    {
        if (rom.Length != 0x8000)
        {
            throw new ArgumentException("The 1581's ROM is 32,768 bytes.", nameof(rom));
        }

        _rom = rom.ToArray();
    }

    /// <summary>
    ///  Gets the ROM, from <c>$8000</c>.
    /// </summary>
    public ReadOnlySpan<byte> Rom => _rom;

    /// <summary>
    ///  Gets the name of a revision's file in MAME's <c>c1581</c> set.
    /// </summary>
    /// <param name="revision">318045's revision: 1 or 2, 2 being the later.</param>
    /// <returns>The file's name.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 1 or 2.</exception>
    public static string FileName(int revision = 2) => revision switch
    {
        1 => "318045-01.u2",
        2 => "318045-02.u2",
        _ => throw new ArgumentOutOfRangeException(nameof(revision), "318045 is dumped in revisions 01 and 02.")
    };

    /// <summary>
    ///  Loads the ROM from a directory of MAME's <c>c1581</c> chip files.
    /// </summary>
    /// <param name="directory">The directory.</param>
    /// <param name="revision">318045's revision: 1 or 2, 2 being the later.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 1 or 2.</exception>
    public static Cbm1581Roms LoadFromDirectory(string directory, int revision = 2) =>
        new(File.ReadAllBytes(Path.Join(directory, FileName(revision))));
}
