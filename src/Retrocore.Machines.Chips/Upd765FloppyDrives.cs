// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Chips;

/// <summary>
///  An NEC µPD765 and up to four floppy drives, wired as on IBM's 5¼-inch diskette adapter and the boards made like it.
/// </summary>
/// <remarks>
///  <para>
///   The board selects the drive and runs the motors from a register of its own, and leaves the controller's unit
///   select outputs unconnected; READY is tied active, unless <see cref="IsReadyWired"/>. So every unit the
///   controller names is the drive the board has selected, and with no disk turning a command waits for an index
///   pulse until the board resets the controller.
///  </para>
///  <para>
///   A sector passes the head at the place its image gives, or else at its place among the track's sectors, spread
///   evenly over the turn. A drive with its motor just started is taken to be up to speed: the programs wait for it
///   themselves.
///  </para>
/// </remarks>
public sealed partial class Upd765FloppyDrives : IFloppyController, IUpd765Board
{
    private readonly int _clockHertz;
    private readonly Mechanism[] _drives;
    private int _selected = -1;

    /// <summary>
    ///  Creates the controller and its drives, empty, with their heads on cylinder 0 and none selected.
    /// </summary>
    /// <param name="clockHertz">The rate of the ticks the controller is advanced by.</param>
    /// <param name="drives">The drives' kinds, from drive 0 on; at most four.</param>
    public Upd765FloppyDrives(int clockHertz, params ReadOnlySpan<Upd765DriveKind> drives)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThan(drives.Length, 4, nameof(drives));
        _clockHertz = clockHertz;
        Controller = new(this, clockHertz);
        _drives = new Mechanism[drives.Length];
        for (int drive = 0; drive < drives.Length; drive++) { _drives[drive] = new(this, drives[drive]); }
    }

    /// <summary>
    ///  Gets the controller.
    /// </summary>
    public Upd765 Controller { get; }

    /// <summary>
    ///  Gets the number of drives.
    /// </summary>
    public int DriveCount => _drives.Length;

    /// <inheritdoc/>
    public bool MotorOn => _drives.Any(drive => drive.Motor);

    /// <inheritdoc/>
    public int SelectedDrive => _selected;

    /// <inheritdoc/>
    public int Side => Controller.Head;

    /// <inheritdoc/>
    public bool IsBusy => Controller.IsBusy;

    /// <inheritdoc/>
    public byte Sector => Controller.Sector;

    /// <summary>
    ///  Selects a drive, as the board's register does.
    /// </summary>
    /// <param name="drive">
    ///  The drive, 0-3, or -1 for none. One that isn't there may be selected, and doesn't answer.
    /// </param>
    public void Select(int drive) => _selected = drive < _drives.Length ? drive : -1;

    /// <summary>
    ///  Starts or stops a drive's motor, as the board's register does.
    /// </summary>
    /// <param name="drive">The drive, 0-3; one that isn't there takes no notice.</param>
    /// <param name="on">Whether the motor runs.</param>
    public void SetMotor(int drive, bool on)
    {
        if (drive < _drives.Length) { _drives[drive].Motor = on; }
    }

    /// <summary>
    ///  Gets whether a drive's motor runs.
    /// </summary>
    /// <param name="drive">The drive, from 0.</param>
    /// <returns>Whether it runs.</returns>
    public bool IsMotorOn(int drive) => _drives[drive].Motor;

    /// <summary>
    ///  Gets whether a drive says that its disk may be another: its door has been open since its heads last moved, or it
    ///  is empty.
    /// </summary>
    /// <param name="drive">The drive, from 0.</param>
    /// <returns>Whether it does.</returns>
    public bool IsDiskChanged(int drive) => _drives[drive].IsDiskChanged;

    /// <inheritdoc/>
    public void Insert(int drive, FloppyDisk? disk) => _drives[drive].Disk = disk;

    /// <inheritdoc/>
    public FloppyDisk? Disk(int drive) => _drives[drive].Disk;

    /// <inheritdoc/>
    public int Cylinder(int drive) => _drives[drive].Cylinder;

    /// <inheritdoc/>
    public DeviceActivity Activity(int drive) => drive == _selected ? Controller.Activity : DeviceActivity.Idle;

    /// <summary>
    ///  Gets or sets whether the controller's READY is the selected drive's own line, which is active while a disk turns
    ///  in it, and not tied active.
    /// </summary>
    public bool IsReadyWired { get; set; }

    /// <inheritdoc/>
    bool IUpd765Board.IsReady(int unit) =>
        !IsReadyWired || (_selected >= 0 && _drives[_selected].Position is not null);

    /// <inheritdoc/>
    IUpd765Drive? IUpd765Board.Drive(int unit) => _selected >= 0 ? _drives[_selected] : null;
}
