// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Commodore.C64;

/// <summary>
///  A 64's ROMs: BASIC at <c>$A000</c>, the kernal at <c>$E000</c>, and the character ROM, which the processor sees at
///  <c>$D000</c> and the VIC-II in two of its banks.
/// </summary>
internal sealed class C64Roms
{
    private readonly byte[] _basic;
    private readonly byte[] _kernal;
    private readonly byte[] _characters;

    /// <summary>
    ///  Constructs the ROMs.
    /// </summary>
    /// <param name="basic">BASIC, 8K.</param>
    /// <param name="kernal">The kernal, 8K.</param>
    /// <param name="characters">The character ROM, 4K: two sets of 256 characters of 8 rows.</param>
    /// <exception cref="ArgumentException">A ROM is the wrong size.</exception>
    public C64Roms(ReadOnlySpan<byte> basic, ReadOnlySpan<byte> kernal, ReadOnlySpan<byte> characters)
    {
        if (basic.Length != 0x2000)
        {
            throw new ArgumentException("BASIC is 8,192 bytes.", nameof(basic));
        }

        if (kernal.Length != 0x2000)
        {
            throw new ArgumentException("The kernal is 8,192 bytes.", nameof(kernal));
        }

        if (characters.Length != 0x1000)
        {
            throw new ArgumentException("The character ROM is 4,096 bytes.", nameof(characters));
        }

        _basic = basic.ToArray();
        _kernal = kernal.ToArray();
        _characters = characters.ToArray();
    }

    /// <summary>
    ///  Gets BASIC.
    /// </summary>
    public ReadOnlySpan<byte> Basic => _basic;

    /// <summary>
    ///  Gets the kernal.
    /// </summary>
    public ReadOnlySpan<byte> Kernal => _kernal;

    /// <summary>
    ///  Gets the character ROM.
    /// </summary>
    public ReadOnlySpan<byte> Characters => _characters;

    /// <summary>
    ///  Gets a kernal revision's chip file in MAME's <c>c64</c> set: 901227-01.u4, -02 or -03.
    /// </summary>
    /// <param name="revision">The revision, 1-3; 3 is the last.</param>
    /// <returns>The file name.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The revision is not 1-3.</exception>
    public static string KernalFile(int revision)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(revision, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(revision, 3);
        return $"901227-0{revision}.u4";
    }

    /// <summary>
    ///  Loads the ROMs from a directory holding MAME's chip files, as its <c>c64</c> set unzipped does: BASIC
    ///  901226-01, a kernal 901227, and the characters 901225-01. The <c>c64p</c> set has the same chips.
    /// </summary>
    /// <param name="directory">The directory.</param>
    /// <param name="kernalRevision">The kernal's revision, 1-3.</param>
    /// <returns>The ROMs.</returns>
    public static C64Roms LoadFromDirectory(string directory, int kernalRevision = 3) => new(
        File.ReadAllBytes(Path.Join(directory, "901226-01.u3")),
        File.ReadAllBytes(Path.Join(directory, KernalFile(kernalRevision))),
        File.ReadAllBytes(Path.Join(directory, "901225-01.u5")));
}
