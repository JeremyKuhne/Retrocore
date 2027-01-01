// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Pc;

/// <summary>
///  IBM's diskette drive adapter: an NEC µPD765 at ports <c>3F4h</c> and <c>3F5h</c>, and a register at
///  <c>3F2h</c> that selects a drive, turns the motors, resets the controller and lets it reach interrupt 6 and DMA
///  channel 2.
/// </summary>
/// <remarks>
///  <para>
///   From "IBM 5-1/4" Diskette Drive Adapter" in the <i>IBM Personal Computer Technical Reference</i> (April 1983). A
///   drive is selected only while its motor turns.
///  </para>
/// </remarks>
public sealed class PcDisketteAdapter
{
    private readonly FloppyDrive[] _slots;

    /// <summary>
    ///  Creates the adapter.
    /// </summary>
    /// <param name="drives">Its drives, up to 4.</param>
    public PcDisketteAdapter(params ReadOnlySpan<PcDriveKind> drives)
    {
        Upd765DriveKind[] kinds = new Upd765DriveKind[drives.Length];
        for (int drive = 0; drive < kinds.Length; drive++)
        {
            kinds[drive] = new(LastCylinder: drives[drive] == PcDriveKind.Inch35 ? 81 : 41);
        }

        Drives = new(PcTiming.ClockHertz, kinds);
        _slots = new FloppyDrive[kinds.Length];
        for (int drive = 0; drive < kinds.Length; drive++)
        {
            bool isSmall = drives[drive] == PcDriveKind.Inch35;
            string letter = ((char)('A' + drive)).ToString();
            _slots[drive] = new(Drives, drive, new DeviceInfo
            {
                Name = $"Drive {letter}",
                ShortName = $"{letter}:",
                Description = isSmall
                    ? "3½-inch double-sided floppy drive, 720 KB, 80 tracks"
                    : "5¼-inch double-sided floppy drive, 40 tracks",
                Controller = "µPD765 on the diskette drive adapter",
                FloppySize = isSmall ? FloppySize.Inch35 : FloppySize.Inch525,
                Formats = ["img", "ima", "dmk", "imd", "td0", "hfe", "a2r", "scp", "raw"],
                SaveFormats = ["img", "ima", "dmk", "imd", "hfe"],
                Operations = MediaOperations.Insert
                    | MediaOperations.Eject
                    | MediaOperations.WriteProtect
                    | MediaOperations.Save,
                Tracks = isSmall ? 80 : 40,
                Sides = 2
            });
        }

        Write(value: 0);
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
    ///  Gets interrupt 6.
    /// </summary>
    public bool Interrupt => IsGated && Drives.Controller.Interrupt;

    /// <summary>
    ///  Gets the request on DMA channel 2.
    /// </summary>
    public bool DataRequest => IsGated && Drives.Controller.DataRequest;

    private bool IsGated => (Output & 0x08) != 0;

    /// <summary>
    ///  Reads one of the ports <c>3F0h</c> to <c>3F7h</c>.
    /// </summary>
    /// <param name="port">The port; its low three bits count.</param>
    /// <returns>The value; <c>FFh</c> for a port that can't be read.</returns>
    internal byte ReadPort(int port) => (port & 7) switch
    {
        4 => Drives.Controller.ReadStatus(),
        5 => Drives.Controller.ReadData(),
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
        }
    }

    /// <summary>
    ///  Takes the channel's RESET DRV line, which clears the register.
    /// </summary>
    internal void Reset() => Write(value: 0);

    private void Write(byte value)
    {
        Output = value;
        for (int drive = 0; drive < 4; drive++) { Drives.SetMotor(drive, (value & (0x10 << drive)) != 0); }
        int selected = value & 3;
        Drives.Select((value & (0x10 << selected)) != 0 ? selected : -1);
        Drives.Controller.ResetLine = (value & 0x04) == 0;
    }
}
