// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  A Diablo Model 31 drive: the pack in it and the arm's cylinder.
/// </summary>
/// <remarks>
///  <para>
///   From the Diablo <i>Series 30 Disk Drive Maintenance Manual</i> (81503-03, July 1978), section 3's interface
///   lines, and the <i>Alto Hardware Manual</i>'s figure 7. A drive with a pack is File Ready. A seek to another
///   cylinder, or a restore, takes Ready to Seek, Read or Write away until the heads have settled, for figure 7's
///   15 + 8.6 √dt milliseconds, dt the cylinders crossed; a seek to the cylinder the arm is on keeps it. The drive
///   takes an 8-bit track address, so the controller's ninth line (the 256 bit) is lost and cylinders 256-511 alias
///   0-255; a seek to 203-255 is refused with Logical Address Interlock and the arm stays.
///  </para>
///  <para>
///   The pack's rotation, sector marks and bit cells are the controller's (<see cref="AltoDiskController"/>), as
///   both drives of a pair turn at the same 1500 RPM; the drives' phases aren't modeled apart.
///  </para>
/// </remarks>
public sealed partial class DiabloDrive
{
    /// <summary>
    ///  The highest cylinder a seek may name (section 3, Logical Address Interlock).
    /// </summary>
    public const int LastCylinder = DiabloPack.Cylinders - 1;

    private readonly AltoDiskController _controller;
    private long _settleCycles;

    /// <summary>
    ///  Creates a drive on a controller.
    /// </summary>
    /// <param name="controller">The controller.</param>
    /// <param name="number">The drive's number, 0 or 1, as <c>KADR&lt;-</c> selects it.</param>
    internal DiabloDrive(AltoDiskController controller, int number)
    {
        _controller = controller;
        Number = number;
        Id = $"disk{number}";
    }

    /// <summary>
    ///  The drive's number, 0 or 1.
    /// </summary>
    public int Number { get; }

    /// <summary>
    ///  The pack in the drive, or <see langword="null"/> when it is empty.
    /// </summary>
    public DiabloPack? Pack { get; private set; }

    /// <summary>
    ///  Whether the drive is File Ready: it has a pack.
    /// </summary>
    public bool Ready => Pack is not null;

    /// <summary>
    ///  Whether the drive is Ready to Seek, Read or Write: File Ready, and not seeking.
    /// </summary>
    public bool ReadyToSeekReadWrite => Ready && _settleCycles == 0;

    /// <summary>
    ///  Whether a seek is under way.
    /// </summary>
    public bool Seeking => Ready && _settleCycles != 0;

    /// <summary>
    ///  The cylinder the arm is on, or moving to.
    /// </summary>
    public int Cylinder { get; private set; }

    /// <summary>
    ///  Moves the arm: to <paramref name="cylinder"/>, or to cylinder 0 for a restore.
    /// </summary>
    /// <param name="cylinder">
    ///  The cylinder, KDATA[4-12]. The board drives nine lines (sheet 18, CYL(0) = KDATA[4]), but the Model 31 takes
    ///  eight ("Track Address", the maintenance manual's interface lines), so the 256 bit doesn't reach it.
    /// </param>
    /// <param name="restore">Whether this is a restore, KDATA[15].</param>
    /// <returns>
    ///  <see langword="false"/> for Logical Address Interlock: an address past 202, not a restore. The manual's
    ///  interface text says a restore with such an address interlocks too, but its circuit description (section 4.7)
    ///  says a restore takes precedence over the track address; the circuit description is followed.
    /// </returns>
    public bool Seek(int cylinder, bool restore)
    {
        if (!Ready)
        {
            return true;
        }

        cylinder &= 0xFF;
        if (restore)
        {
            cylinder = 0;
        }
        else if (cylinder > LastCylinder)
        {
            return false;
        }

        int crossed = Math.Abs(cylinder - Cylinder);
        if (crossed != 0 || restore)
        {
            // Figure 7: 15 + 8.6 √dt ms, in 170 ns cycles.
            double milliseconds = 15 + (8.6 * Math.Sqrt(crossed));
            _settleCycles = (long)(milliseconds * 1_000_000 / AltoDiskController.NanosecondsPerCycle);
        }

        Cylinder = cylinder;
        return true;
    }

    /// <summary>
    ///  Runs the drive for one processor cycle.
    /// </summary>
    public void Step()
    {
        if (_settleCycles > 0)
        {
            _settleCycles--;
        }
    }
}
