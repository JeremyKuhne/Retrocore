// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  TI's disk controller card for the Peripheral Expansion System: a Western Digital FD1771 for up to three
///  single-density 5¼-inch drives, double sided, with its DSR ROM and its CRU bits at <c>&gt;1100</c>.
/// </summary>
/// <remarks>
///  <para>
///   From the <i>Peripheral Expansion System Theory of Operation</i> (§11-12) and the card's schematic (sheet 1):
///  </para>
///  <list type="bullet">
///   <item>
///    <description>
///     The DSR ROM is 8 KB, two 4 KB chips at <c>&gt;4000</c> and <c>&gt;5000</c>, the second's top 16 bytes,
///     from <c>&gt;5FF0</c>, trapped for the 1771 (§11.6, §12.2.1, §12.2.4).
///    </description>
///   </item>
///   <item>
///    <description>
///     The 1771 answers even bytes only (A15 gates its read and write enables, §12.2.2), A13 and A14 on its A1 and A0.
///     Its read and write enables come from a decoder of WE and A12 (sheet 1, U24), so it is read at
///     <c>&gt;5FF0</c>-<c>&gt;5FF6</c> (status, track, sector, data) and written at <c>&gt;5FF8</c>-<c>&gt;5FFE</c>
///     (command, track, sector, data); the other half selects nothing in it. Its data lines are inverted (FD1771
///     manual, DAL0-DAL7) and wired D0 to DAL7 (sheet 1), so the processor reads and writes each register's complement.
///    </description>
///   </item>
///   <item>
///    <description>
///     CRU outputs (§11.7.1): 0 the DSR ROM and the LED, 1 the motor keep-alive strobe, 2 the wait enable, 3 the
///     head load timing to the 1771, 4-6 drive 1-3 selects, 7 the side select. Inputs (§11.7.2): 0 the 1771's head
///     load, 1-3 drive 1-3 connected (0 = connected), 4 the motor on (0 = on), 5-6 Vcc, 7 ground. System RESET
///     clears the outputs (§11.7).
///    </description>
///   </item>
///   <item>
///    <description>
///     The strobe keeps the drives' motors on for 5 seconds (§11.10). With the wait enabled, an access to the 1771
///     holds READY low until the 1771's DRQ or IRQ, unless the keep-alive has run out (§12.2.3).
///    </description>
///   </item>
///   <item>
///    <description>
///     The 1771 has a 1 MHz clock (§11.11, §12.2.10): one for every three of the processor's.
///    </description>
///   </item>
///   <item>
///    <description>
///     The card interrupts on level B (§11.12, §12.2.9), which the 99/4A's port doesn't carry (only INTA, §3.3),
///     so it has no interrupt here.
///    </description>
///   </item>
///  </list>
///  <para>
///   The model's reading where the documents are silent: the strobe starts the keep-alive as its bit goes to 1; with
///   more than one drive select set, the lowest is the drive; the 1771's head load output, CRU input 0, shows while
///   it runs a command; the head load timing input isn't modeled; a read in the 1771's write half, or of its odd
///   bytes, drives nothing; and the console's RESET stops the 1771's command as a Force Interrupt would.
///  </para>
/// </remarks>
public sealed class Ti99DiskController : Ti99StrobedFloppyCard
{
    /// <summary>
    ///  The drives the card controls.
    /// </summary>
    public const int MaximumDrives = 3;

    // The first drive select's CRU output bit, and the outputs.
    private const int FirstDriveBit = 4;
    private const int OutputBits = 8;

    /// <summary>
    ///  Creates the card with its DSR ROM.
    /// </summary>
    /// <param name="dsrRom">The DSR ROM's image from <c>&gt;4000</c>, up to 8 KB.</param>
    /// <param name="connectedDrives">The drives connected to the card, 1 to 3, from drive 1.</param>
    /// <exception cref="ArgumentException"><paramref name="dsrRom"/> is longer than 8 KB.</exception>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="connectedDrives"/> is not 1 to 3.</exception>
    public Ti99DiskController(ReadOnlyMemory<byte> dsrRom, int connectedDrives = MaximumDrives)
        : base(
            dsrRom,
            new(ControllerHz, fd1771At1Megahertz: true),
            connectedDrives,
            [FirstDriveBit, FirstDriveBit + 1, FirstDriveBit + 2],
            OutputBits,
            DriveInfo)
    {
    }

    /// <inheritdoc/>
    private protected override byte Inversion => 0xFF;

    /// <inheritdoc/>
    protected override bool? ReadBlockBit(int bit) => bit switch
    {
        0 => Controller.IsBusy,
        >= 1 and <= MaximumDrives => bit > ConnectedDrives,
        4 => !MotorOn,
        5 or 6 => true,
        7 => false,
        _ => null
    };

    private static DeviceInfo DriveInfo(int drive) => DescribeDrive(
        drive,
        "5¼-inch double-sided single-density floppy drive",
        $"FD1771 on the disk controller card, CRU >1100 bit {FirstDriveBit + drive}");
}
