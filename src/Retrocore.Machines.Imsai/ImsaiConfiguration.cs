// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Imsai;

/// <summary>
///  An IMSAI 8080's boards and switches.
/// </summary>
public sealed class ImsaiConfiguration
{
    /// <summary>
    ///  Gets or sets the RAM from address 0, in kilobytes: 1 to 64.
    /// </summary>
    public int RamKilobytes { get; set; } = 64;

    /// <summary>
    ///  Gets or sets the front panel's 16 switches; <c>IN $FF</c> reads the high 8.
    /// </summary>
    public ushort Switches { get; set; }

    /// <summary>
    ///  Gets or sets the baud rate the SIO 2's jumpers give both channels, for software that sets its 8251s to 16
    ///  clocks a bit, and the MIO's its serial port.
    /// </summary>
    public int BaudRate { get; set; } = 9600;

    /// <summary>
    ///  Gets or sets whether the terminal is on the SIO 2's channel B, at ports 4 and 5, rather than its channel A, at 2
    ///  and 3. With a VIO-C, the CP/M 2.2 for the IMSAI reads its keyboard there, and IMDOS at channel A.
    /// </summary>
    public bool TerminalOnChannelB { get; set; }

    /// <summary>
    ///  Gets or sets whether the terminal types lowercase letters as capitals, as IMSAI's BASICs need.
    /// </summary>
    public bool UpperCase { get; set; }

    /// <summary>
    ///  Gets or sets the FIF floppy system's 2 KB of firmware, or empty for a machine without the FIF.
    /// </summary>
    public ReadOnlyMemory<byte> FloppyFirmware { get; set; }

    /// <summary>
    ///  Gets or sets the drives on the FIF: 1 to 4.
    /// </summary>
    public int FloppyDrives { get; set; } = 4;

    /// <summary>
    ///  Gets or sets whether the RAM is on RAM 4A boards, whose 1 KB blocks a program can protect from writes.
    /// </summary>
    public bool MemoryProtection { get; set; }

    /// <summary>
    ///  Gets or sets whether the PIC-8 priority interrupt and clock board is there. Without it nothing
    ///  interrupts the CPU: a RAM 4A jumpered to the bus's PINT line, pin 73, is not emulated.
    /// </summary>
    public bool PriorityInterrupts { get; set; }

    /// <summary>
    ///  Gets or sets the boards' interrupt jumpers, for the PIC-8.
    /// </summary>
    public ImsaiInterruptLevels InterruptLevels { get; set; } = new();

    /// <summary>
    ///  Gets or sets the three rates the PIC-8's clock can run at, in tenths of a millisecond, each one of
    ///  <see cref="ImsaiPic8.Intervals"/>.
    /// </summary>
    public IReadOnlyList<int> ClockIntervals { get; set; } = [10, 100, 1000];

    /// <summary>
    ///  Gets or sets where the MIO board is, if there is one.
    /// </summary>
    public ImsaiMioPlacement Mio { get; set; }

    /// <summary>
    ///  Gets or sets the bits a second that the MIO's jumpers give the cassette: one of
    ///  <see cref="ImsaiMio.CassetteBitRates"/>.
    /// </summary>
    public int CassetteBitRate { get; set; } = 1500;

    /// <summary>
    ///  Gets or sets whether the LIF line printer interface is there.
    /// </summary>
    public bool LinePrinter { get; set; }

    /// <summary>
    ///  Gets or sets whether the VIO-C video board is there, at $F000, over any RAM.
    /// </summary>
    public bool Vio { get; set; }

    /// <summary>
    ///  Gets or sets the VIO-C's 2 KB VIOROM firmware, or empty for a board without it.
    /// </summary>
    public ReadOnlyMemory<byte> VioFirmware { get; set; }

    /// <summary>
    ///  Gets or sets the VIO-C's 3 KB character generator: its chips U49, U48 and U47, one after the other.
    /// </summary>
    public ReadOnlyMemory<byte> VioCharacters { get; set; }

    /// <summary>
    ///  Checks the settings.
    /// </summary>
    /// <exception cref="ArgumentException">A setting is out of range.</exception>
    public void Validate()
    {
        if (RamKilobytes is < 1 or > 64) { throw new ArgumentException("RAM must be 1 to 64 KB."); }
        if (FloppyDrives is < 1 or > 4) { throw new ArgumentException("The FIF has 1 to 4 drives."); }
        if (FloppyFirmware.Length is not (0 or ImsaiFloppyController.FirmwareSize))
        {
            throw new ArgumentException(
                $"The FIF's firmware is {ImsaiFloppyController.FirmwareSize} bytes, not {FloppyFirmware.Length}.");
        }

        if (TerminalOnChannelB && Mio == ImsaiMioPlacement.Terminal)
        {
            throw new ArgumentException("The terminal is on the MIO, so it can't be on the SIO 2's channel B.");
        }

        if (VioFirmware.Length is not (0 or ImsaiVio.FirmwareSize))
        {
            throw new ArgumentException(
                $"The VIO-C's firmware is {ImsaiVio.FirmwareSize} bytes, not {VioFirmware.Length}.");
        }

        if (Vio && VioCharacters.Length != ImsaiVio.CharacterGeneratorSize)
        {
            throw new ArgumentException(
                $"The VIO-C's character generator is {ImsaiVio.CharacterGeneratorSize} bytes, not {VioCharacters.Length}.");
        }

        int[] levels =
        [
            InterruptLevels.MemoryProtection,
            InterruptLevels.Interval,
            InterruptLevels.SerialA,
            InterruptLevels.SerialB
        ];

        if (levels.Any(level => level is < 0 or > 7)) { throw new ArgumentException("Interrupt levels are 0 to 7."); }
        if (ClockIntervals.Count != 3 || ClockIntervals.Any(interval => !ImsaiPic8.Intervals.Contains(interval)))
        {
            string offered = string.Join(", ", ImsaiPic8.Intervals.Select(tenths => tenths / 10.0));
            throw new ArgumentException($"The PIC-8's clock has three intervals, each one of {offered} milliseconds.");
        }

        if (!ImsaiMio.CassetteBitRates.Contains(CassetteBitRate))
        {
            throw new ArgumentException(
                $"The cassette's bit rate must be one of {string.Join(", ", ImsaiMio.CassetteBitRates)}.");
        }

        if (!ImsaiSio2.BaudRates.Contains(BaudRate))
        {
            throw new ArgumentException(
                $"The SIO 2's baud rate must be one of {string.Join(", ", ImsaiSio2.BaudRates)}.");
        }
    }
}
