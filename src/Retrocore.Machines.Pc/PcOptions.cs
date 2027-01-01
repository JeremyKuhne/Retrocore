// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  What an IBM PC or PC XT has.
/// </summary>
public sealed record PcOptions
{
    /// <summary>
    ///  Gets the computer.
    /// </summary>
    public PcModel Model { get; init; }

    /// <summary>
    ///  Gets the RAM in kilobytes: 16, 32, 48, or 64 to 640 in steps of 32 in an IBM PC, and 128, 192, or 256 to 640 in
    ///  steps of 32 in a PC XT.
    /// </summary>
    public int RamKilobytes { get; init; } = 640;

    /// <summary>
    ///  Gets the diskette drives, up to 4. A PC XT's switches have no setting for none.
    /// </summary>
    public IReadOnlyList<PcDriveKind> Drives { get; init; } = [PcDriveKind.Inch525, PcDriveKind.Inch525];

    /// <summary>
    ///  Gets the keyboard.
    /// </summary>
    public PcKeyboardModel Keyboard { get; init; }

    /// <summary>
    ///  Gets the display adapter.
    /// </summary>
    public PcAdapter Adapter { get; init; }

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
    ///  Gets the display the switches name for a color/graphics adapter. With a monochrome adapter they name that, and
    ///  with an Enhanced Graphics Adapter or a VGA none, as those have a BIOS of their own.
    /// </summary>
    public PcDisplay Display { get; init; } = PcDisplay.Color80;
}
