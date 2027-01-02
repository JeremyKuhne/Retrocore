// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Pc;

/// <summary>
///  The diskette half of the IBM Personal Computer AT's Fixed Disk and Diskette Drive Adapter: a µPD765 with two drives
///  and three data rates.
/// </summary>
/// <remarks>
///  <para>
///   From the adapter's section of IBM's <i>Technical Reference: Options and Adapters</i>, volume 2 (August 31, 1984).
///   It runs on the 4.77 MHz clock of <see cref="PcTiming"/>.
///  </para>
///  <para>
///   The 3½-inch drives are those of IBM's <i>Personal System/2 Hardware Interface Technical Reference</i> (May 1988):
///   250,000 bits a second for 720 KB and 500,000 for 1.44 MB, with the line that says that a diskette was changed.
///  </para>
///  <para>
///   Known limits: bits 0 to 6 of port <c>3F7h</c>, which show the fixed disk's select lines to diagnostics for 50 µs,
///   read as ones.
///  </para>
/// </remarks>
public sealed class AtDisketteAdapter
{
    private static readonly int[] s_rates = [500_000, 300_000, 250_000, 250_000];

    // The controller looks for a sector a byte at a time, and a turn has up to 10,417.
    private const int MostQuickEvents = 64;

    private readonly FloppyDrive[] _slots;
    private readonly AtDriveKind[] _kinds;

    /// <summary>
    ///  Creates the adapter.
    /// </summary>
    /// <param name="drives">Its drives, one or two.</param>
    public AtDisketteAdapter(params ReadOnlySpan<AtDriveKind> drives)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan(drives.Length, 2, nameof(drives));
        Upd765DriveKind[] kinds = new Upd765DriveKind[drives.Length];
        for (int drive = 0; drive < kinds.Length; drive++)
        {
            kinds[drive] = drives[drive] switch
            {
                AtDriveKind.HighCapacity => new(LastCylinder: 81, RotationsPerMinute: 360, IsHalfPitch: true),
                AtDriveKind.DoubleSided => new(LastCylinder: 41),
                _ => new(LastCylinder: 81)
            };
        }

        _kinds = drives.ToArray();
        Drives = new(PcTiming.ClockHertz, kinds);
        _slots = new FloppyDrive[kinds.Length];
        for (int drive = 0; drive < kinds.Length; drive++)
        {
            bool isSmall = drives[drive] is AtDriveKind.Inch35 or AtDriveKind.Inch35HighDensity;
            string letter = ((char)('A' + drive)).ToString();
            _slots[drive] = new(Drives, drive, new DeviceInfo
            {
                Name = $"Drive {letter}",
                ShortName = $"{letter}:",
                Description = drives[drive] switch
                {
                    AtDriveKind.HighCapacity => "5¼-inch high-capacity floppy drive, 1.2 MB, 80 tracks",
                    AtDriveKind.DoubleSided => "5¼-inch double-sided floppy drive, 40 tracks",
                    AtDriveKind.Inch35 => "3½-inch double-sided floppy drive, 720 KB, 80 tracks",
                    _ => "3½-inch high-density floppy drive, 1.44 MB, 80 tracks"
                },
                Controller = "µPD765 on the fixed disk and diskette drive adapter",
                FloppySize = isSmall ? FloppySize.Inch35 : FloppySize.Inch525,
                Formats = ["img", "ima", "dmk", "imd", "td0", "hfe", "a2r", "scp", "raw"],
                SaveFormats = ["img", "ima", "dmk", "imd", "hfe"],
                Operations = MediaOperations.Insert
                    | MediaOperations.Eject
                    | MediaOperations.WriteProtect
                    | MediaOperations.Save,
                Tracks = drives[drive] == AtDriveKind.DoubleSided ? 40 : 80,
                Sides = 2
            });
        }

        Write(value: 0);
        Drives.Controller.DataRate = s_rates[0];
    }

    /// <summary>
    ///  Gets the controller and the drives.
    /// </summary>
    public Upd765FloppyDrives Drives { get; }

    /// <summary>
    ///  Gets the drives as the host sees them.
    /// </summary>
    public IReadOnlyList<FloppyDrive> Slots => _slots;

    /// <summary>
    ///  Gets the digital output register, port <c>3F2h</c>, which can't be read.
    /// </summary>
    public byte Output { get; private set; }

    /// <summary>
    ///  Gets or sets whether the diskettes' turns and the heads' moves take almost no time.
    /// </summary>
    internal bool IsQuick { get; set; }

    /// <summary>
    ///  Gets interrupt 6.
    /// </summary>
    public bool Interrupt => IsGated && Drives.Controller.Interrupt;

    /// <summary>
    ///  Gets the request on DMA channel 2.
    /// </summary>
    public bool DataRequest => IsGated && Drives.Controller.DataRequest;

    private bool IsGated => (Output & 0x08) != 0;

    private bool IsTurning => Drives.SelectedDrive is >= 0 and int drive
        && Drives.IsMotorOn(drive)
        && Drives.Disk(drive) is not null;

    // The selected drive's line, which it drives only with its motor on, as that is what selects it. The 360 KB drive
    // has none: its pin 34 is reserved.
    private bool IsDiskChanged => Drives.SelectedDrive is >= 0 and int drive
        && _kinds[drive] != AtDriveKind.DoubleSided
        && Drives.IsDiskChanged(drive);

    /// <summary>
    ///  Reads one of the ports <c>3F0h</c> to <c>3F7h</c>.
    /// </summary>
    /// <param name="port">The port; its low three bits count.</param>
    /// <returns>The value; <c>FFh</c> for a port that can't be read.</returns>
    internal byte ReadPort(int port) => (port & 7) switch
    {
        4 => Drives.Controller.ReadStatus(),
        5 => Drives.Controller.ReadData(),
        7 => (byte)(IsDiskChanged ? 0xFF : 0x7F),
        _ => 0xFF
    };

    /// <summary>
    ///  Writes one of the ports <c>3F0h</c> to <c>3F7h</c>.
    /// </summary>
    /// <param name="port">The port; its low three bits count.</param>
    /// <param name="value">The value.</param>
    internal void WritePort(int port, byte value)
    {
        switch (port & 7)
        {
            case 2:
                Write(value);
                break;
            case 5:
                Drives.Controller.WriteData(value);
                break;
            case 7:
                Drives.Controller.DataRate = s_rates[value & 3];
                break;
        }
    }

    /// <summary>
    ///  Runs the controller.
    /// </summary>
    /// <param name="clocks">The clocks.</param>
    internal void Advance(int clocks)
    {
        Upd765 controller = Drives.Controller;
        controller.Advance(clocks);
        if (!IsQuick) { return; }

        // What comes next comes now, until the DMA controller or the program has to answer. Without a diskette that turns
        // the controller looks for a sector until a reset, so only its seeks are worth the host's work.
        for (int step = 0; step < MostQuickEvents; step++)
        {
            bool isWaiting = controller.IsBusy && !controller.DataRequest && !controller.Interrupt;
            if (!isWaiting || controller.NextEvent == long.MaxValue) { return; }
            if (controller.Activity != DeviceActivity.Seeking && !IsTurning) { return; }
            controller.Advance(controller.NextEvent - controller.Time);
        }
    }

    /// <summary>
    ///  Takes the channel's RESET DRV line, which clears the register.
    /// </summary>
    internal void Reset() => Write(value: 0);

    private void Write(byte value)
    {
        Output = value;
        for (int drive = 0; drive < 2; drive++) { Drives.SetMotor(drive, (value & (0x10 << drive)) != 0); }
        int selected = value & 1;
        Drives.Select((value & (0x10 << selected)) != 0 ? selected : -1);
        Drives.Controller.ResetLine = (value & 0x04) == 0;
    }
}
