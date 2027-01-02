// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Altair;

/// <summary>
///  An Altair 8800's boards and switches.
/// </summary>
public sealed class AltairConfiguration
{
    /// <summary>
    ///  The baud rates the 88-2SIO's and 88-SIO's jumpers offer.
    /// </summary>
    public static IReadOnlyList<int> BaudRates { get; } = [110, 150, 300, 600, 1200, 2400, 4800, 9600];

    /// <summary>
    ///  Gets or sets the RAM from address 0, in kilobytes: 1 to 64.
    /// </summary>
    public int RamKilobytes { get; set; } = 64;

    /// <summary>
    ///  Gets or sets the front panel's 16 switches; the high 8 are the sense switches <c>IN $FF</c> reads.
    /// </summary>
    public ushort Switches { get; set; }

    /// <summary>
    ///  Gets or sets the terminal's baud rate, on the 88-2SIO's two ports and the 88-SIO.
    /// </summary>
    public int BaudRate { get; set; } = 9600;

    /// <summary>
    ///  Gets or sets the serial board the terminal is on.
    /// </summary>
    public AltairConsole Console { get; set; } = AltairConsole.Serial2Sio;

    /// <summary>
    ///  Gets or sets whether the 88-ACR cassette interface, with its recorder, is at ports $06 and $07.
    /// </summary>
    public bool CassetteInterface { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether the 88-C700 printer interface is at ports $02 and $03.
    /// </summary>
    public bool LinePrinter { get; set; }

    /// <summary>
    ///  Gets or sets whether the terminal types lowercase letters as capitals, as Altair BASIC needs.
    /// </summary>
    public bool UpperCase { get; set; }

    /// <summary>
    ///  Gets or sets whether the terminal is a Teletype Model 33, which prints on paper, rather than one with a screen.
    /// </summary>
    public bool Teletype { get; set; }

    /// <summary>
    ///  Gets or sets the floppy controller's drives, 0 to 16, or 4 for the Minidisk's; with none, it is not there.
    /// </summary>
    public int DiskDrives { get; set; }

    /// <summary>
    ///  Gets or sets whether the floppy controller is the 88-MDS, with 5.25-inch Minidisk drives, rather than the 88-DCDD
    ///  with 8-inch ones. Both are at ports $08-$0A, so only one can be fitted.
    /// </summary>
    public bool Minidisk { get; set; }

    /// <summary>
    ///  Checks the settings.
    /// </summary>
    /// <exception cref="ArgumentException">A setting is out of range.</exception>
    public void Validate()
    {
        if (!Enum.IsDefined(Console)) { throw new ArgumentException("The console must be the 88-2SIO or the 88-SIO."); }
        int drives = Minidisk ? AltairMinidiskController.MaximumDrives : AltairDiskController.MaximumDrives;
        if (DiskDrives < 0 || DiskDrives > drives)
        {
            throw new ArgumentException($"The {(Minidisk ? "88-MDS" : "88-DCDD")} takes 0 to {drives} drives.");
        }

        if (RamKilobytes is < 1 or > 64) { throw new ArgumentException("RAM must be 1 to 64 KB."); }
        if (!BaudRates.Contains(BaudRate))
        {
            throw new ArgumentException($"The 88-2SIO's baud rate must be one of {string.Join(", ", BaudRates)}.");
        }
    }
}
