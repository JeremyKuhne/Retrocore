// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Coco;

/// <summary>
///  A disk controller cartridge: a Western Digital controller with four drives, a DOS in ROM, and a latch that selects
///  the drive, the motors and the density and lets the controller's INTRQ raise NMI.
/// </summary>
/// <remarks>
///  <para>
///   The two kinds differ in where the registers are, what the latch's bits mean and what DRQ drives: the Color
///   Computer's (<see cref="CocoDiskController"/>) holds the CPU at HALT, and the Dragon's
///   (<see cref="DragonDiskController"/>) drives CART. Both let INTRQ raise NMI with the latch's bit 5.
///  </para>
/// </remarks>
public abstract class CocoDiskPak : CocoPak
{
    /// <summary>
    ///  The bytes of a controller's ROM.
    /// </summary>
    public const int RomSize = 0x2000;

    /// <summary>
    ///  The latch's bit that lets INTRQ raise NMI.
    /// </summary>
    private protected const byte NonMaskableInterruptEnable = 0x20;

    private readonly byte _haltEnable;

    /// <summary>
    ///  Creates the parts the controllers share.
    /// </summary>
    /// <param name="rom">The DOS, 8 KB.</param>
    /// <param name="board">The board whose clock drives the cartridge.</param>
    /// <param name="chip">The floppy disk controller chip, ticked at the board's time rate.</param>
    /// <param name="haltEnable">The latch's bit that holds HALT while DRQ is low, or 0 for none.</param>
    /// <param name="info">Describes a drive by its number.</param>
    /// <exception cref="ArgumentException">The ROM is not 8 KB.</exception>
    private protected CocoDiskPak(
        ReadOnlySpan<byte> rom,
        CocoBoard board,
        WesternDigitalFloppyDiskController chip,
        byte haltEnable,
        Func<int, DeviceInfo> info)
    {
        if (rom.Length != RomSize) { throw new ArgumentException("A disk controller's ROM is 8 KB.", nameof(rom)); }

        Rom = new(rom, autostart: false);
        TimeRate = board.TimeRate;
        Chip = chip;
        _haltEnable = haltEnable;
        FloppyDrive[] drives = new FloppyDrive[WesternDigitalFloppyDiskController.DriveCount];
        for (int drive = 0; drive < drives.Length; drive++) { drives[drive] = new(Chip, drive, info(drive)); }
        Drives = drives;
    }

    /// <summary>
    ///  Gets the cartridge's ROM.
    /// </summary>
    public CocoCartridge Rom { get; }

    /// <summary>
    ///  Gets the clock the controller counts time by, its board's.
    /// </summary>
    internal ClockRate TimeRate { get; }

    /// <inheritdoc/>
    internal override CocoCartridge CtsRom => Rom;

    /// <summary>
    ///  Gets the floppy disk controller chip.
    /// </summary>
    public WesternDigitalFloppyDiskController Chip { get; }

    /// <summary>
    ///  Gets the four drives.
    /// </summary>
    public IReadOnlyList<FloppyDrive> Drives { get; }

    /// <summary>
    ///  Gets the latch's last value.
    /// </summary>
    public byte Control { get; private protected set; }

    /// <summary>
    ///  Gets whether the controller holds NMI: INTRQ while the latch's bit 5 is set.
    /// </summary>
    public bool NonMaskableInterrupt => Chip.InterruptRequest && (Control & NonMaskableInterruptEnable) != 0;

    /// <summary>
    ///  Gets whether the controller holds HALT: the latch lets it, and the chip is not asking for a byte.
    /// </summary>
    public bool Halt => (Control & _haltEnable) != 0 && !Chip.DataRequest;
}
