// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Alto;

/// <summary>
///  A Diablo drive's pack as the controller selects it: a Model 31 drive, or the removable (0) or the fixed (1) pack of a
///  Model 44.
/// </summary>
/// <remarks>
///  <para>
///   From the Diablo <i>Series 30 Disk Drive Maintenance Manual</i> (81503-03, July 1978), section 3's interface
///   lines, the <i>Series 40 Disk Drives Maintenance Manual</i> (81603, April 1975), section 4.2's, and the <i>Alto
///   Hardware Manual</i>'s figure 7. A drive with a pack is File Ready. A seek to another cylinder, or a restore, takes
///   Ready to Seek, Read or Write away until the heads have settled, for figure 7's time
///   (<see cref="DiabloModel.SeekMilliseconds"/>); a seek to the cylinder the arm is on keeps it. The Model 31 takes
///   an 8-bit track address, so the controller's ninth line (the 256 bit) is lost and cylinders 256-511 alias 0-255; a
///   seek past the drive's last cylinder is refused with Logical Address Interlock and the arm stays.
///  </para>
///  <para>
///   A Model 44's packs share its arm, and it is File Ready only with the removable pack loaded. Its fixed pack is always
///   in a real one; here it is an image like any other, and without one the drive isn't ready when it is selected.
///  </para>
///  <para>
///   The pack's rotation, sector marks and bit cells are the controller's (<see cref="AltoDiskController"/>), as both
///   drives of a pair turn at the same speed; the drives' phases aren't modeled apart.
///  </para>
/// </remarks>
public sealed partial class DiabloDrive
{
    private readonly AltoDiskController _controller;
    private readonly DiabloArm _arm;

    /// <summary>
    ///  Creates a drive on a controller.
    /// </summary>
    /// <param name="controller">The controller.</param>
    /// <param name="number">The drive's number, 0 or 1, as <c>KADR&lt;-</c> selects it.</param>
    /// <param name="arm">The drive's arm.</param>
    internal DiabloDrive(AltoDiskController controller, int number, DiabloArm arm)
    {
        _controller = controller;
        _arm = arm;
        Number = number;
        Id = $"disk{number}";
    }

    /// <summary>
    ///  The drive's number, 0 or 1.
    /// </summary>
    public int Number { get; }

    /// <summary>
    ///  The drive's model.
    /// </summary>
    public DiabloModel Model => _controller.Model;

    /// <summary>
    ///  Whether this is a Model 44's fixed pack.
    /// </summary>
    public bool IsFixed => Number == 1 && Model == DiabloModel.Model44;

    /// <summary>
    ///  The pack in the drive, or <see langword="null"/> when it is empty.
    /// </summary>
    public DiabloPack? Pack { get; private set; }

    /// <summary>
    ///  Whether the drive is File Ready: it has a pack, and for a Model 44's fixed pack, the removable one is in.
    /// </summary>
    public bool Ready => Pack is not null && (!IsFixed || _controller.Drives[0].Pack is not null);

    /// <summary>
    ///  Whether the drive is Ready to Seek, Read or Write: File Ready, and not seeking.
    /// </summary>
    public bool ReadyToSeekReadWrite => Ready && !_arm.Seeking;

    /// <summary>
    ///  Whether a seek is under way.
    /// </summary>
    public bool Seeking => Ready && _arm.Seeking;

    /// <summary>
    ///  The cylinder the arm is on, or moving to.
    /// </summary>
    public int Cylinder => _arm.Cylinder;

    /// <summary>
    ///  Moves the arm: to <paramref name="cylinder"/>, or to cylinder 0 for a restore.
    /// </summary>
    /// <param name="cylinder">
    ///  The cylinder, KDATA[4-12]. The board drives nine lines (sheet 18, CYL(0) = KDATA[4]), but the Model 31 takes
    ///  eight ("Track Address", the maintenance manual's interface lines), so the 256 bit doesn't reach it.
    /// </param>
    /// <param name="restore">Whether this is a restore, KDATA[15].</param>
    /// <returns>
    ///  <see langword="false"/> for Logical Address Interlock: an address past the drive's last cylinder, not a restore.
    ///  The Series 30 manual's interface text says a restore with such an address interlocks too, but its circuit
    ///  description (section 4.7) says a restore takes precedence over the track address; the circuit description is
    ///  followed.
    /// </returns>
    public bool Seek(int cylinder, bool restore) => !Ready || _arm.Seek(cylinder, restore);
}
