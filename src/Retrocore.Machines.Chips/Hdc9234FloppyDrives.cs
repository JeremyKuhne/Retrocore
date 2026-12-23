// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Chips;

/// <summary>
///  The floppy drives on one of an <see cref="Hdc9234"/>'s drive selects, whose user outputs, a bit for each, pick the
///  drive.
/// </summary>
/// <remarks>
///  <para>
///   The drives have two heads and turn at 300 rpm. Their READY and SEEK COMPLETE lines are always active: 5¼-inch
///   drives have no such outputs, so the board ties them.
///  </para>
/// </remarks>
public sealed partial class Hdc9234FloppyDrives : IFloppyController
{
    /// <summary>
    ///  The most drives, one for each user output.
    /// </summary>
    public const int MaximumDrives = 4;

    private readonly Hdc9234 _controller;
    private readonly int _select;
    private readonly Mechanism[] _drives;

    /// <summary>
    ///  Creates the drives, empty, with their heads on cylinder 0.
    /// </summary>
    /// <param name="controller">The controller.</param>
    /// <param name="select">The drive select they are on.</param>
    /// <param name="lastCylinder">The last cylinder their heads step to.</param>
    public Hdc9234FloppyDrives(Hdc9234 controller, int select, int lastCylinder = 79)
    {
        _controller = controller;
        _select = select;
        _drives = [.. Enumerable.Range(0, MaximumDrives).Select(_ => new Mechanism(this, lastCylinder))];
    }

    /// <inheritdoc/>
    public bool MotorOn { get; set; }

    /// <summary>
    ///  Gets or sets the board's data rate, which its data separator needs to read what the controller asks for:
    ///  whether it is set for FM at 125 kilobits a second, for MFM at 250, or for neither (<see langword="null"/>), and
    ///  reads nothing.
    /// </summary>
    public bool? ReadsSingleDensity { get; set; }

    /// <inheritdoc/>
    public int SelectedDrive => _controller.SelectedDrive == _select ? DriveOf(_controller.UserOutputs) : -1;

    /// <inheritdoc/>
    public int Side => _controller.Head & 1;

    /// <inheritdoc/>
    public bool IsBusy => SelectedDrive >= 0 && _controller.IsBusy;

    /// <inheritdoc/>
    public byte Sector => _controller.Sector;

    /// <summary>
    ///  Gets the drive the user outputs pick, the lowest when more than one does.
    /// </summary>
    /// <param name="userOutputs">The user outputs.</param>
    /// <returns>The drive, or null for none.</returns>
    public IHdc9234Drive? Drive(int userOutputs) => DriveOf(userOutputs) is >= 0 and int drive ? _drives[drive] : null;

    /// <inheritdoc/>
    public void Insert(int drive, FloppyDisk? disk) => At(drive).Disk = disk;

    /// <inheritdoc/>
    public FloppyDisk? Disk(int drive) => At(drive).Disk;

    /// <inheritdoc/>
    public int Cylinder(int drive) => At(drive).Cylinder;

    /// <inheritdoc/>
    public DeviceActivity Activity(int drive) =>
        drive == SelectedDrive ? _controller.Activity : DeviceActivity.Idle;

    private static int DriveOf(int userOutputs) =>
        (userOutputs & 0x0F) == 0 ? -1 : BitOperations.TrailingZeroCount(userOutputs);

    private Mechanism At(int drive)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(drive);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(drive, MaximumDrives);
        return _drives[drive];
    }
}
