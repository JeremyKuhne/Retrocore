// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Pc;

/// <summary>
///  The PCjr's diskette drive adapter: an NEC µPD765 at ports <c>F4h</c> and <c>F5h</c> that the processor polls, and a
///  register at <c>F2h</c> that runs the drive, the controller's reset and a watchdog timer on interrupt 6.
/// </summary>
/// <remarks>
///  <para>
///   From "IBM PCjr Diskette Drive Adapter" and its diagrams in the <i>IBM PCjr Technical Reference</i> (November 1983).
///   The controller's interrupt goes nowhere, its DMA lines go to the I/O channel, where nothing answers, its terminal
///   count is held low and its drive is always ready, so a transfer ends only at the last sector of the track or with
///   an error. The adapter doesn't see A3, and
///   looks at A1 for the controller and at A2 for the register, so both are there more than once.
///  </para>
///  <para>
///   The register's bit 0 selects the drive and turns its motor, whichever unit the controller names. Bit 7 while 0
///   resets the controller. Bit 6 fires the watchdog, an LM555 whose output stays on for three seconds, and for as
///   long as the bit is 1. Bit 5 while 0 holds the LM555 in its reset, and while 1 lets the watchdog interrupt, which it
///   does whenever its output is off: also when it was never fired. The three seconds are the manual's block diagram's;
///   its text says one to three.
///  </para>
/// </remarks>
public sealed class PcjrDisketteAdapter
{
    /// <summary>
    ///  The processor's clocks that the watchdog waits for, three seconds.
    /// </summary>
    public const int WatchdogClocks = 3 * PcTiming.ClockHertz;

    private const int DriveEnable = 0x01;
    private const int WatchdogEnable = 0x20;
    private const int WatchdogStrobe = 0x40;
    private const int NotReset = 0x80;

    private int _watchdog;

    /// <summary>
    ///  Creates the adapter, with its drive empty.
    /// </summary>
    public PcjrDisketteAdapter()
    {
        Drives = new(PcTiming.ClockHertz, new Upd765DriveKind(LastCylinder: 41));
        Slot = new(Drives, 0, new DeviceInfo
        {
            Name = "Drive A",
            ShortName = "A:",
            Description = "5¼-inch double-sided floppy drive, 360K",
            Controller = "µPD765 on the diskette drive adapter",
            FloppySize = FloppySize.Inch525,
            Formats = ["img", "ima", "dmk", "imd", "td0", "hfe", "a2r", "scp", "raw"],
            SaveFormats = ["img", "ima", "dmk", "imd", "hfe"],
            Operations = MediaOperations.Insert
                | MediaOperations.Eject
                | MediaOperations.WriteProtect
                | MediaOperations.Save,
            Tracks = 40,
            Sides = 2
        });

        Write(value: 0);
    }

    /// <summary>
    ///  Gets the controller and the drive.
    /// </summary>
    public Upd765FloppyDrives Drives { get; }

    /// <summary>
    ///  Gets the drive as the host sees it.
    /// </summary>
    public FloppyDrive Slot { get; }

    /// <summary>
    ///  Gets the digital output register, port <c>F2h</c>, which can't be read.
    /// </summary>
    public byte Control { get; private set; }

    /// <summary>
    ///  Gets interrupt 6, the watchdog's.
    /// </summary>
    public bool Interrupt => (Control & (WatchdogEnable | WatchdogStrobe)) == WatchdogEnable && _watchdog == 0;

    /// <summary>
    ///  Reads one of the ports <c>F0h</c> to <c>FFh</c>.
    /// </summary>
    /// <param name="port">The port; its low three bits count.</param>
    /// <returns>The value; <c>FFh</c> for a port that can't be read.</returns>
    internal byte ReadPort(int port) => (port & 3) switch
    {
        0 => Drives.Controller.ReadStatus(),
        1 => Drives.Controller.ReadData(),
        _ => 0xFF
    };

    /// <summary>
    ///  Writes one of the ports <c>F0h</c> to <c>FFh</c>.
    /// </summary>
    /// <param name="port">The port; its low three bits count.</param>
    /// <param name="value">The value.</param>
    internal void WritePort(int port, byte value)
    {
        if ((port & 4) == 0) { Write(value); }
        if ((port & 3) == 1) { Drives.Controller.WriteData(value); }
    }

    /// <summary>
    ///  Runs one of the processor's clocks.
    /// </summary>
    internal void Clock()
    {
        Drives.Controller.Advance(1);
        if (_watchdog > 0) { _watchdog--; }
    }

    /// <summary>
    ///  Takes the board's reset line, which clears the register.
    /// </summary>
    internal void Reset() => Write(value: 0);

    private void Write(byte value)
    {
        // One trigger that goes on has its three seconds once, and one while they run changes nothing.
        const int Trigger = WatchdogEnable | WatchdogStrobe;
        bool isStrobed = (value & Trigger) == Trigger && (Control & Trigger) != Trigger;
        Control = value;
        bool isDriven = (value & DriveEnable) != 0;
        Drives.SetMotor(0, isDriven);
        Drives.Select(isDriven ? 0 : -1);
        Drives.Controller.ResetLine = (value & NotReset) == 0;
        if ((value & WatchdogEnable) == 0)
        {
            _watchdog = 0;
        }
        else if (isStrobed && _watchdog == 0)
        {
            _watchdog = WatchdogClocks;
        }
    }
}
