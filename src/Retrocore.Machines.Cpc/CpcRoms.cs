// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Cpc;

/// <summary>
///  A CPC's ROMs: 32K with the firmware and Locomotive BASIC, and for its disk drives 16K with AMSDOS.
/// </summary>
public sealed class CpcRoms
{
    /// <summary>
    ///  The size of what the Z80 sees of a ROM at once.
    /// </summary>
    public const int RomSize = 0x4000;

    /// <summary>
    ///  Creates a ROM set.
    /// </summary>
    /// <param name="system">
    ///  The 32K ROM, copied: the firmware, for <c>$0000</c>, then BASIC, for <c>$C000</c>, as in MAME's
    ///  <c>cpc464.rom</c>, <c>cpc664.rom</c> and <c>cpc6128.rom</c>.
    /// </param>
    /// <param name="disk">
    ///  The disk interface's 16K ROM, copied, which is MAME's <c>cpcados.rom</c>, or empty for a machine without one.
    ///  A 464 with one has Amstrad's DDI-1 disk interface.
    /// </param>
    /// <exception cref="ArgumentException">A ROM hasn't its size.</exception>
    public CpcRoms(ReadOnlySpan<byte> system, ReadOnlySpan<byte> disk = default)
    {
        if (system.Length != RomSize * 2)
        {
            throw new ArgumentException($"A CPC's system ROM is 32K, not {system.Length} bytes.", nameof(system));
        }

        if (disk.Length is not (0 or RomSize))
        {
            throw new ArgumentException($"A CPC's disk ROM is 16K, not {disk.Length} bytes.", nameof(disk));
        }

        Firmware = system[..RomSize].ToArray();
        Basic = system[RomSize..].ToArray();
        Disk = disk.ToArray();
    }

    /// <summary>
    ///  Gets the lower ROM, the firmware.
    /// </summary>
    public ReadOnlyMemory<byte> Firmware { get; }

    /// <summary>
    ///  Gets the upper ROM, BASIC.
    /// </summary>
    public ReadOnlyMemory<byte> Basic { get; }

    /// <summary>
    ///  Gets the disk interface's ROM, or nothing.
    /// </summary>
    public ReadOnlyMemory<byte> Disk { get; }
}
