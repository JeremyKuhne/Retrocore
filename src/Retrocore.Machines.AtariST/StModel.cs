// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.AtariST;

/// <summary>
///  An Atari ST model: what differs between the 68000 machines of the family.
/// </summary>
/// <param name="Id">The machine's id.</param>
/// <param name="Name">Its name.</param>
/// <param name="RamSize">The size of its memory, in bytes, unless it is given another.</param>
public sealed record StModel(string Id, string Name, int RamSize)
{
    private const int Megabyte = 0x10_0000;

    /// <summary>
    ///  The size of the ROM that holds TOS, at <c>$FC0000</c>.
    /// </summary>
    public const int RomSize = 0x3_0000;

    /// <summary>
    ///  The size of the first 520STs' boot ROM, which loads TOS from a disk.
    /// </summary>
    public const int BootRomSize = 0x4000;

    /// <summary>
    ///  Gets the 520ST and 1040ST of 1985 and 1986, with 512 KB of memory or, as the 1040ST has, 1 MB.
    /// </summary>
    public static StModel St { get; } = new("atarist", "Atari ST", Megabyte);

    /// <summary>
    ///  Gets the Mega ST 2 and Mega ST 4 of 1987, with 2 or 4 MB of memory, the blitter and a clock.
    /// </summary>
    public static StModel MegaSt { get; } = new("megast", "Atari Mega ST", 2 * Megabyte)
    {
        HasBlitter = true,
        HasClock = true,
        RamSizes = [2 * Megabyte, 4 * Megabyte]
    };

    /// <summary>
    ///  Gets the models.
    /// </summary>
    public static IReadOnlyList<StModel> All { get; } = [St, MegaSt];

    /// <summary>
    ///  Gets the sizes of memory the model takes, in bytes: one or two banks of 512 KB or 2 MB.
    /// </summary>
    public IReadOnlyList<int> RamSizes { get; init; } = [Megabyte / 2, Megabyte, 2 * Megabyte, 4 * Megabyte];

    /// <summary>
    ///  Gets whether the model has the bit-block transfer processor (<see cref="StBlitter"/>).
    /// </summary>
    public bool HasBlitter { get; init; }

    /// <summary>
    ///  Gets whether it has a clock that a battery keeps running.
    /// </summary>
    public bool HasClock { get; init; }
}
