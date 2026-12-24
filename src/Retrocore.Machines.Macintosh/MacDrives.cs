// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Media;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  The classic Macintosh's disk drives on the IWM: the one inside, another that can be plugged in, and the
///  Macintosh SE's second internal drive. They are 400K on the 128K and 512K, 800K on the later models, and 1.4 MB on
///  the Macintosh SE FDHD and Classic, whose SWIM has the IWM's place.
/// </summary>
/// <remarks>
///  <para>
///   The IWM's first drive is the internal one and its second the external one, both on its phases and on the SEL line
///   from the VIA's PA5 (<em>Inside Macintosh</em>, "The Macintosh Hardware", second draft, 1985, "The Disk
///   Interface"). Without an external drive its lines float to 1. On the Macintosh SE the first is the lower or the
///   upper internal drive, by the VIA's PA4 (<em>Guide to the Macintosh Family Hardware</em>, second edition, table
///   4-3).
///  </para>
///  <para>
///   Hard disks of the Hard Disk 20's kind (<see cref="HardDisks"/>) come before the external drive on its port, each
///   with a way through to what is after it: the first one answers when the port is enabled, and each pulse on phase 3
///   passes the port on to the next (<em>Rigid Disk Interface Spec</em>, version 1.2a, figure 2).
///  </para>
/// </remarks>
public sealed class MacDrives : IIwmDrives
{
    private const int ExternalPort = 2;
    private const int Phase3 = 0x08;
    private const int NoDevice = int.MaxValue;

    // The least change of speed, in revolutions a minute, passed on to the drives.
    private const double SpeedStep = 0.1;

    private readonly ClockRate _clock;
    private readonly int _clocksPerSecond;
    private readonly Iwm _iwm;
    private readonly Swim? _swim;
    private readonly Func<ulong> _now;
    private readonly MacFloppyDrive[] _drives;
    private readonly List<MacHardDisk20Slot> _hardDisks = [];
    private int _phases;
    private int _enabled;
    private bool _select;
    private bool _selectsUpper;

    // How many of the hard disks have passed the external drive port on, or NoDevice when what had it is gone.
    private int _passed;

    // The hard disk that has the port, if it is enabled and not passed on by them all.
    private MacHardDisk20? _enabledHardDisk;

    /// <summary>
    ///  Creates the drives, empty, and puts them on the IWM.
    /// </summary>
    /// <param name="iwm">The IWM.</param>
    /// <param name="swim">The SWIM that the IWM is a half of, or null for an IWM alone.</param>
    /// <param name="now">Gets the IWM's clock.</param>
    /// <param name="clocksPerSecond">The rate of the IWM's clock.</param>
    /// <param name="kind">Which of Sony's drives they are.</param>
    /// <param name="hasUpper">Whether there is a place for a second internal drive, as in the Macintosh SE.</param>
    /// <param name="mostHardDisks">The most hard disks on the external drive port.</param>
    internal MacDrives(
        Iwm iwm,
        Swim? swim,
        Func<ulong> now,
        int clocksPerSecond,
        SonyDriveKind kind,
        bool hasUpper,
        int mostHardDisks)
    {
        _iwm = iwm;
        _swim = swim;
        _now = now;
        _clock = ClockRate.FromHertz(clocksPerSecond);
        _clocksPerSecond = clocksPerSecond;
        (string inside, string outside) = kind switch
        {
            SonyDriveKind.SuperDrive => (
                "3½-inch 1.4 MB floppy drive (SuperDrive), two sides, 80 tracks",
                "Apple FDHD External Drive, 3½-inch, 1.4 MB, two sides, 80 tracks"),
            SonyDriveKind.DoubleSided => (
                "3½-inch 800K floppy drive, two sides, 80 tracks",
                "Macintosh 800K External Drive, 3½-inch, two sides, 80 tracks"),
            _ => (
                "3½-inch 400K floppy drive, one side, 80 tracks",
                "Macintosh External Disk Drive, 3½-inch, 400K, one side, 80 tracks")
        };

        _drives =
        [
            Create(kind, "disk1", "Internal drive", "1", inside),
            Create(kind, "disk2", "External drive", "2", outside)
        ];

        if (hasUpper) { _drives = [.. _drives, Create(kind, "disk3", "Upper internal drive", "3", inside)]; }

        if (swim is not null) { swim.Drives = this; }
        else { iwm.Drives = this; }

        MostHardDisks = mostHardDisks;
        SetHardDiskCount(Math.Min(mostHardDisks, 1));
    }

    /// <summary>
    ///  Gets the drives there are: the internal one, the external one if it is plugged in, and the upper internal one
    ///  if the computer has it.
    /// </summary>
    public IEnumerable<MacFloppyDrive> Present => _drives.Where((_, i) => i == 0 || (i == 1 ? HasExternal : HasUpper));

    /// <summary>
    ///  Gets the internal drive.
    /// </summary>
    public MacFloppyDrive Internal => _drives[0];

    /// <summary>
    ///  Gets the external drive, which the computer finds only if <see cref="HasExternal"/>.
    /// </summary>
    public MacFloppyDrive External => _drives[1];

    /// <summary>
    ///  Gets the Macintosh SE's second internal drive, above the first, or null on the others. The computer finds it
    ///  only if <see cref="HasUpper"/>.
    /// </summary>
    public MacFloppyDrive? Upper => _drives.Length > 2 ? _drives[2] : null;

    /// <summary>
    ///  Gets or sets whether the Macintosh SE has its second internal drive.
    /// </summary>
    /// <exception cref="InvalidOperationException">The computer has no place for one.</exception>
    public bool HasUpper
    {
        get;
        set
        {
            if (value && Upper is null) { throw new InvalidOperationException("There is no place for the drive."); }
            Run();
            field = value;
            SetLines();
        }
    }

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

    /// <summary>
    ///  Gets the most hard disks on the external drive port: as many as the driver looks for, four, or two on the
    ///  Macintosh SE, and none on the Macintosh 128K, where Apple's startup disk was seen not to load the driver.
    /// </summary>
    public int MostHardDisks { get; }

    /// <summary>
    ///  Gets the places for hard disks on the external drive port, in their order there: one at first, if it takes any.
    /// </summary>
    public IReadOnlyList<MacHardDisk20Slot> HardDisks => _hardDisks;

    /// <summary>
    ///  Sets how many places for hard disks the external drive port has.
    /// </summary>
    /// <param name="count">From 0 to <see cref="MostHardDisks"/>.</param>
    /// <exception cref="ArgumentOutOfRangeException"><paramref name="count"/> is another number.</exception>
    public void SetHardDiskCount(int count)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(count);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(count, MostHardDisks);
        const int CellsPerSecond = 489_600;
        int cell = (int)Math.Round((double)_clocksPerSecond / CellsPerSecond);
        Change(() =>
        {
            if (count < _hardDisks.Count) { _hardDisks.RemoveRange(count, _hardDisks.Count - count); }
            while (_hardDisks.Count < count)
            {
                _hardDisks.Add(new(this, _hardDisks.Count, cell, (ulong)_clocksPerSecond, _now));
            }
        });
    }

    /// <inheritdoc/>
    public bool Sense => _enabledHardDisk?.Sense ?? Enabled?.Drive.Sense ?? true;

    /// <inheritdoc/>
    public void SetLines(int phases, int drive)
    {
        // The end of the pulse passes the port on, so that what answers next doesn't see the pulse as its own.
        if (drive != ExternalPort) { _passed = 0; }
        else if ((_phases & ~phases & Phase3) != 0 && _enabledHardDisk is not null) { _passed++; }
        _phases = phases;
        _enabled = drive;
        SetLines();
    }

    /// <inheritdoc/>
    public int Read(int clocks, out bool pulse)
    {
        pulse = false;
        if (_enabledHardDisk is { } disk)
        {
            int passed = disk.Read(clocks, out pulse);
            WaitOthers(enabled: null, disk, (ulong)passed);
            return passed;
        }

        SonyDrive? enabled = Enabled?.Drive;
        int turned = enabled?.Read(clocks, out pulse) ?? clocks;
        WaitOthers(enabled, hardDisk: null, (ulong)turned);
        return turned;
    }

    /// <inheritdoc/>
    public void Write(int clocks, bool transition)
    {
        _enabledHardDisk?.Write(clocks, transition);
        SonyDrive? enabled = Enabled?.Drive;
        enabled?.Write(clocks, transition);
        WaitOthers(enabled, _enabledHardDisk, (ulong)clocks);
    }

    /// <inheritdoc/>
    public void Wait(ulong clocks) => WaitOthers(enabled: null, hardDisk: null, clocks);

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
    ///  Sets which internal drive the Macintosh SE's gate array gives the internal drive's enable to.
    /// </summary>
    /// <param name="upper">Whether it is the upper one.</param>
    internal void SelectUpper(bool upper)
    {
        if (upper == _selectsUpper) { return; }
        Run();
        _selectsUpper = upper;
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
    ///  Changes which hard disks are connected, at the present. What has the external drive port keeps it. When that
    ///  is taken out or has another disk now, nothing has the port until it is enabled anew: a write that is under way
    ///  must not go on to another disk.
    /// </summary>
    /// <param name="change">What makes the change.</param>
    internal void Change(Action change)
    {
        Run();
        MacHardDisk20? holder = _enabledHardDisk;
        IBlockDevice? blocks = holder?.Blocks;
        bool isPassedByAll = _enabled == ExternalPort && _passed == ConnectedCount;
        change();
        if (holder is not null)
        {
            int place = 0;
            while (ConnectedAt(place) is { } disk && disk != holder) { place++; }
            _passed = ConnectedAt(place) is not null && holder.Blocks == blocks ? place : NoDevice;
        }
        else if (isPassedByAll) { _passed = ConnectedCount; }

        SetLines();
    }

    /// <summary>
    ///  Turns the disks to the present.
    /// </summary>
    internal void Run()
    {
        if (_swim is not null) { _swim.Run(_now()); }
        else { _iwm.Run(_now()); }
    }

    /// <summary>
    ///  Gets whether the IWM has a drive enabled.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <returns>Whether it does.</returns>
    internal bool IsEnabled(MacFloppyDrive drive) => drive == Enabled;

    /// <summary>
    ///  Gets the chip that the drives and the external port are on, as a device's description says it.
    /// </summary>
    internal string Controller => _swim is null ? "IWM on the logic board" : "SWIM on the logic board";

    private MacFloppyDrive Create(SonyDriveKind kind, string id, string name, string shortName, string description) =>
        new(this, new SonyDrive(_clock, kind), id, name, shortName, description);

    private MacFloppyDrive? Enabled => _enabled switch
    {
        1 when _selectsUpper => HasUpper ? Upper : null,
        1 => Internal,
        ExternalPort when HasExternal && _passed == ConnectedCount => External,
        _ => null
    };

    // How many hard disks are there. This and ConnectedAt can run at each access to the external port, so they allocate
    // nothing.
    private int ConnectedCount
    {
        get
        {
            int count = 0;
            foreach (MacHardDisk20Slot place in _hardDisks)
            {
                if (place.Drive.Blocks is not null) { count++; }
            }

            return count;
        }
    }

    // A hard disk that is there, by its place in their order from 0, or null when there are not so many.
    private MacHardDisk20? ConnectedAt(int index)
    {
        if (index < 0) { return null; }
        foreach (MacHardDisk20Slot place in _hardDisks)
        {
            if (place.Drive.Blocks is not null && index-- == 0) { return place.Drive; }
        }

        return null;
    }

    private void SetLines()
    {
        _enabledHardDisk = _enabled == ExternalPort ? ConnectedAt(_passed) : null;
        foreach (MacHardDisk20Slot place in _hardDisks)
        {
            place.Drive.SetLines(_phases, enabled: place.Drive == _enabledHardDisk);
        }

        MacFloppyDrive? enabled = Enabled;
        foreach (MacFloppyDrive drive in _drives)
        {
            drive.Drive.SetLines(_phases, _select, enabled: drive == enabled);
            drive.KeepEjected();
        }
    }

    private void WaitOthers(SonyDrive? enabled, MacHardDisk20? hardDisk, ulong clocks)
    {
        foreach (MacHardDisk20Slot place in _hardDisks)
        {
            if (place.Drive != hardDisk) { place.Drive.Wait(clocks); }
        }

        foreach (MacFloppyDrive drive in _drives)
        {
            if (drive.Drive != enabled) { drive.Drive.Wait(clocks); }
        }
    }
}
