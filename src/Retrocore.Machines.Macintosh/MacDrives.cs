// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The classic Macintosh's disk drives on the IWM: the one inside, and another that can be plugged in, both 400K on
///  the 128K and 512K and 800K on the 512K enhanced and the Plus.
/// </summary>
/// <remarks>
///  <para>
///   The IWM's first drive is the internal one and its second the external one, both on its phases and on the SEL line
///   from the VIA's PA5 (<em>Inside Macintosh</em>, "The Macintosh Hardware", second draft, 1985, "The Disk
///   Interface"). Without an external drive its lines float to 1.
///  </para>
/// </remarks>
public sealed class MacDrives : IIwmDrives
{
    // The least change of speed, in revolutions a minute, passed on to the drives.
    private const double SpeedStep = 0.1;

    private static readonly ClockRate s_clock = ClockRate.FromHertz((int)MacintoshMachine.ClocksPerSecond);

    private readonly Iwm _iwm;
    private readonly Func<ulong> _now;
    private readonly MacFloppyDrive[] _drives;
    private int _phases;
    private int _enabled;
    private bool _select;

    /// <summary>
    ///  Creates the drives, empty, and puts them on the IWM.
    /// </summary>
    /// <param name="iwm">The IWM.</param>
    /// <param name="now">Gets the 68000 clock.</param>
    /// <param name="isDoubleSided">Whether they are the 800K drives, else the 400K ones.</param>
    internal MacDrives(Iwm iwm, Func<ulong> now, bool isDoubleSided)
    {
        _iwm = iwm;
        _now = now;
        string inside = isDoubleSided
            ? "3½-inch 800K floppy drive, two sides, 80 tracks"
            : "3½-inch 400K floppy drive, one side, 80 tracks";

        string outside = isDoubleSided
            ? "Macintosh 800K External Drive, 3½-inch, two sides, 80 tracks"
            : "Macintosh External Disk Drive, 3½-inch, 400K, one side, 80 tracks";

        SonyDriveKind kind = isDoubleSided ? SonyDriveKind.DoubleSided : SonyDriveKind.SingleSided;
        _drives =
        [
            Create(kind, "disk1", "Internal drive", inside),
            Create(kind, "disk2", "External drive", outside)
        ];

        iwm.Drives = this;
    }

    /// <summary>
    ///  Gets the internal drive.
    /// </summary>
    public MacFloppyDrive Internal => _drives[0];

    /// <summary>
    ///  Gets the external drive, which the computer finds only if <see cref="HasExternal"/>.
    /// </summary>
    public MacFloppyDrive External => _drives[1];

    /// <summary>
    ///  Gets or sets whether the external drive is plugged in.
    /// </summary>
    public bool HasExternal
    {
        get;
        set
        {
            Run();
            field = value;
            SetLines();
        }
    }

    /// <inheritdoc/>
    public bool Sense => Enabled?.Drive.Sense ?? true;

    /// <inheritdoc/>
    public void SetLines(int phases, int drive)
    {
        _phases = phases;
        _enabled = drive;
        SetLines();
    }

    /// <inheritdoc/>
    public int Read(int clocks, out bool pulse)
    {
        pulse = false;
        SonyDrive? enabled = Enabled?.Drive;
        int turned = enabled?.Read(clocks, out pulse) ?? clocks;
        WaitOthers(enabled, (ulong)turned);
        return turned;
    }

    /// <inheritdoc/>
    public void Write(int clocks, bool transition)
    {
        SonyDrive? enabled = Enabled?.Drive;
        enabled?.Write(clocks, transition);
        WaitOthers(enabled, (ulong)clocks);
    }

    /// <inheritdoc/>
    public void Wait(ulong clocks) => WaitOthers(enabled: null, clocks);

    /// <summary>
    ///  Sets the SEL line.
    /// </summary>
    /// <param name="select">Whether it is high.</param>
    internal void Select(bool select)
    {
        if (select == _select) { return; }
        Run();
        _select = select;
        SetLines();
    }

    /// <summary>
    ///  Sets the speed of the motors.
    /// </summary>
    /// <param name="speed">The speed, in revolutions a minute.</param>
    internal void SetSpeed(double speed)
    {
        if (Math.Abs(speed - Internal.Drive.Speed) < SpeedStep) { return; }
        Run();
        foreach (MacFloppyDrive drive in _drives) { drive.Drive.Speed = speed; }
    }

    /// <summary>
    ///  Turns the disks to the present.
    /// </summary>
    internal void Run() => _iwm.Run(_now());

    /// <summary>
    ///  Gets whether the IWM has a drive enabled.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <returns>Whether it does.</returns>
    internal bool IsEnabled(MacFloppyDrive drive) => drive == Enabled;

    private MacFloppyDrive Create(SonyDriveKind kind, string id, string name, string description) =>
        new(this, new SonyDrive(s_clock, kind), id, name, description);

    private MacFloppyDrive? Enabled => _enabled switch
    {
        1 => Internal,
        2 when HasExternal => External,
        _ => null
    };

    private void SetLines()
    {
        MacFloppyDrive? enabled = Enabled;
        foreach (MacFloppyDrive drive in _drives)
        {
            drive.Drive.SetLines(_phases, _select, enabled: drive == enabled);
            drive.KeepEjected();
        }
    }

    private void WaitOthers(SonyDrive? enabled, ulong clocks)
    {
        foreach (MacFloppyDrive drive in _drives)
        {
            if (drive.Drive != enabled) { drive.Drive.Wait(clocks); }
        }
    }
}
