// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  What an IBM Personal Computer AT, or a clone of one, has.
/// </summary>
public sealed record AtOptions
{
    /// <summary>
    ///  The most RAM above the first megabyte, in kilobytes.
    /// </summary>
    public const int MostExtendedKilobytes = 14_848;

    /// <summary>
    ///  Gets the processor's clock in hertz: 6 MHz, or 8 MHz for the last model, and more for a clone.
    /// </summary>
    public int ClockHertz { get; init; } = 6_000_000;

    /// <summary>
    ///  Gets the clock in hertz of a clone's expansion channel, or null for an AT, whose channel runs on the processor's.
    /// </summary>
    public int? ChannelClockHertz { get; init; }

    /// <summary>
    ///  Gets the RAM below the display adapter in kilobytes: 256 or 512 on the board, or 640 with the 128 KB option.
    /// </summary>
    public int RamKilobytes { get; init; } = 640;

    /// <summary>
    ///  Gets the RAM from the first megabyte up in kilobytes: up to 14,848, in steps of 512.
    /// </summary>
    public int ExtendedKilobytes { get; init; }

    /// <summary>
    ///  Gets the diskette drives, one or two.
    /// </summary>
    public IReadOnlyList<AtDriveKind> Drives { get; init; } = [AtDriveKind.HighCapacity, AtDriveKind.DoubleSided];

    /// <summary>
    ///  Gets whether the fixed disks have their images' own cylinders, heads and sectors, for a BIOS that takes them from
    ///  the battery's memory as Retrocore's own does, and not those of a type in IBM's table.
    /// </summary>
    public bool HasFixedDisksOfAnySize { get; init; }

    /// <summary>
    ///  Gets the display adapter.
    /// </summary>
    public PcAdapter Adapter { get; init; } = PcAdapter.Ega;

    /// <summary>
    ///  Gets the memory of an Enhanced Graphics Adapter in kilobytes: 64, 128 or 256.
    /// </summary>
    public int EgaKilobytes { get; init; } = 256;

    /// <summary>
    ///  Gets the color/graphics adapter's version.
    /// </summary>
    public CgaVersion CgaVersion { get; init; }

    /// <summary>
    ///  Gets the monitor on an Enhanced Graphics Adapter.
    /// </summary>
    public EgaMonitor EgaMonitor { get; init; }

    /// <summary>
    ///  Gets the monitor on a VGA.
    /// </summary>
    public VgaMonitor VgaMonitor { get; init; }

    /// <summary>
    ///  Gets whether a slot has IBM's Printer Adapter. The monochrome adapter has a printer port of its own.
    /// </summary>
    public bool HasPrinterAdapter { get; init; }

    /// <summary>
    ///  Gets whether a slot has IBM's Game Control Adapter, for two joysticks.
    /// </summary>
    public bool HasGameAdapter { get; init; }

    /// <summary>
    ///  Gets whether a slot has IBM's Asynchronous Communications Adapter, a serial port.
    /// </summary>
    public bool HasSerialAdapter { get; init; }

    /// <summary>
    ///  Gets whether a mouse is on the serial port.
    /// </summary>
    public bool HasSerialMouse { get; init; }

    /// <summary>
    ///  Gets the sound card.
    /// </summary>
    public PcSoundCard SoundCard { get; init; }

    /// <summary>
    ///  Gets whether a slot has Roland's MIDI interface, an MPU-401.
    /// </summary>
    public bool HasMidiCard { get; init; }

    /// <summary>
    ///  Gets the time that the battery's clock starts at, or null for the host's.
    /// </summary>
    public DateTime? StartTime { get; init; }
}
