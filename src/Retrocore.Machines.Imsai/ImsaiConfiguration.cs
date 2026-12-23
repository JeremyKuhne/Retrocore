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
    ///  clocks a bit.
    /// </summary>
    public int BaudRate { get; set; } = 9600;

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

        if (!ImsaiSio2.BaudRates.Contains(BaudRate))
        {
            throw new ArgumentException(
                $"The SIO 2's baud rate must be one of {string.Join(", ", ImsaiSio2.BaudRates)}.");
        }
    }
}
