// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The drives on an IWM's disk port: two 5.25-inch ones, with two 3.5-inch ones as well on an Apple IIgs.
/// </summary>
/// <remarks>
///  <para>
///   An Apple IIc's port has its own drive, the first, inside the case and the second on the connector at the back, on
///   the same lines but for the two drive enables (its schematic, 050-0093-A, sheets 3 and 5).
///  </para>
///  <para>
///   On the Apple IIgs, bit 6 of the Disk Interface register gives the port to the 3.5-inch drives, and bit 7 is their SEL line [1 ch.
///   7], by the numbers of <c>docs/AppleIIgsHardware.md</c>. A 5.25-inch drive's stepper is on the four phases, and its
///   write protection on SENSE, which phase 1 also sets, as on the Disk II's card. It reads and writes only while it is
///   enabled, but its disk is taken to stand still in between.
///  </para>
///  <para>
///   Phase 1 also stops a 5.25-inch drive's writing. This is inferred: on Apple's schematic of a like drive's analog
///   board, the Disk III's (050-0031-00, 1980), the write protection line gates the write request, though phase 1 does
///   not reach that line there as it does in a Disk II; and the ROM relies on it. The ROM looks for SmartPort devices,
///   such as a UniDisk 3.5, by sending on the port with phases 1 and 3 on [2 ch. 7], and with none there to hold the
///   enable line back, a 5.25-inch drive is enabled meanwhile.
///  </para>
///  <para>
///   An Apple 3.5 Drive has a chip between the port and Sony's drive, the DSIC, that keeps the drive enabled, and so
///   its motor on, for a second after it is deselected, or until another drive is selected. A strobe reaches the drive
///   only while it is selected. The schematics of the chip (<c>apple-3.5-drive-schematic</c>) are Apple's of 1985,
///   which times the second with a 74LS123, 220 kilohms and 10 microfarads, and Sony's gate array of 1986, whose
///   counter is reset while the drive is selected, so that the second starts again each time. The array is followed,
///   with the 74LS123's time, as the rate of its clock is not given.
///  </para>
/// </remarks>
public sealed class DiskPort : IIwmDrives
{
    /// <summary>
    ///  The 5.25-inch drives.
    /// </summary>
    public const int Drives525 = 2;

    // The IWM's clock, 7.159 MHz.
    private static readonly ClockRate s_clock = new(Numerator: 78_750_000, Denominator: 11);

    // 0.45 times 220 kilohms times 10 microfarads, 0.99 second.
    private const ulong HoldClocks = 7_087_500;

    private const int Strobe = 8;

    private readonly DiskIIDrive[] _drives = [new(), new()];
    private readonly SonyDrive[] _drives35;
    private readonly Iwm _iwm;
    private readonly Func<ulong> _now;
    private bool _is35;
    private bool _select;
    private int _phases;
    private int _enabled;

    // The 3.5-inch drive that is on, though it may be deselected, and how long for in that case.
    private SonyDrive? _on;
    private ulong _hold;

    /// <summary>
    ///  Creates the port's drives, and puts them on the IWM.
    /// </summary>
    /// <param name="iwm">The IWM.</param>
    /// <param name="now">Gives the time in the IWM's clocks.</param>
    /// <param name="isAppleIIc">
    ///  Whether the port is an Apple IIc's, without 3.5-inch drives, not an Apple IIgs's.
    /// </param>
    internal DiskPort(Iwm iwm, Func<ulong> now, bool isAppleIIc = false)
    {
        _iwm = iwm;
        _now = now;
        if (isAppleIIc)
        {
            _drives35 = [];
            Devices =
            [
                new DiskPort525Drive(this, 1, "disk1", "Built-in drive", "The Apple IIc's own 5.25-inch drive"),
                new DiskPort525Drive(this, 2, "disk2", "External drive", "Disk IIc, a 5.25-inch drive")
            ];
        }
        else
        {
            _drives35 = [new(s_clock), new(s_clock)];
            Devices =
            [
                new DiskPort35Drive(this, 1),
                new DiskPort35Drive(this, 2),
                new DiskPort525Drive(this, 1, "disk525d1", "5.25 drive 1", "Apple 5.25 Drive"),
                new DiskPort525Drive(this, 2, "disk525d2", "5.25 drive 2", "Apple 5.25 Drive")
            ];
        }

        iwm.Drives = this;
    }

    /// <summary>
    ///  Gets the drives as the host sees them: any 3.5-inch ones, a <see cref="DiskPort35Drive"/> each, then
    ///  the two 5.25-inch ones, a <see cref="DiskPort525Drive"/> each.
    /// </summary>
    public IReadOnlyList<IDevice> Devices { get; }

    /// <summary>
    ///  Gets whether the IWM is writing, to whichever drive is enabled.
    /// </summary>
    internal bool IsWriting => _iwm.IsWriting;

    /// <summary>
    ///  Gets whether a 5.25-inch drive is enabled, and so turning.
    /// </summary>
    internal bool IsAny525Enabled => IsEnabled525(1) || IsEnabled525(2);

    /// <inheritdoc/>
    public bool Sense
    {
        get
        {
            if (Enabled35 is { } sony) { return sony.Sense; }
            return Enabled is not { } drive || IsPhase1On || (drive.Media?.IsWriteProtected ?? true);
        }
    }

    /// <summary>
    ///  Gets a 3.5-inch drive, turned to the present.
    /// </summary>
    /// <param name="drive">The drive, 1 or 2.</param>
    /// <returns>The drive.</returns>
    public SonyDrive Drive35(int drive)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(drive, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(drive, _drives35.Length);
        _iwm.Run(_now());
        _drives35[drive - 1].Store();
        return _drives35[drive - 1];
    }

    /// <summary>
    ///  Puts a disk in a 5.25-inch drive, in place of any there.
    /// </summary>
    /// <param name="drive">The drive, 1 or 2.</param>
    /// <param name="disk">The disk.</param>
    public void Mount525(int drive, WozDisk disk)
    {
        ArgumentNullException.ThrowIfNull(disk);
        DiskIIDrive target = GetDrive(drive);
        _iwm.Run(_now());
        target.SetMedia(disk);
    }

    /// <summary>
    ///  Takes the disk out of a 5.25-inch drive, with any changes unsaved.
    /// </summary>
    /// <param name="drive">The drive, 1 or 2.</param>
    /// <returns>The disk, or null for an empty drive.</returns>
    public WozDisk? Eject525(int drive)
    {
        DiskIIDrive target = GetDrive(drive);
        _iwm.Run(_now());
        WozDisk? disk = target.Media;
        target.SetMedia(media: null);
        return disk;
    }

    /// <summary>
    ///  Gets the disk in a 5.25-inch drive, turned to the present.
    /// </summary>
    /// <param name="drive">The drive, 1 or 2.</param>
    /// <returns>The disk, or null for an empty drive.</returns>
    internal WozDisk? Disk525(int drive)
    {
        DiskIIDrive target = GetDrive(drive);
        _iwm.Run(_now());
        return target.Media;
    }

    /// <summary>
    ///  Gets the number of a 5.25-inch drive's mount (see <see cref="IMediumSlot.MountGeneration"/>).
    /// </summary>
    /// <param name="drive">The drive, 1 or 2.</param>
    /// <returns>The number.</returns>
    internal int MountGeneration525(int drive) => GetDrive(drive).MountGeneration;

    /// <summary>
    ///  Gets whether a 5.25-inch drive is enabled, and so turning.
    /// </summary>
    /// <param name="drive">The drive, 1 or 2.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsEnabled525(int drive)
    {
        DiskIIDrive target = GetDrive(drive);
        _iwm.Run(_now());
        return Enabled == target;
    }

    /// <summary>
    ///  Gets whether a 3.5-inch drive is selected.
    /// </summary>
    /// <param name="drive">The drive, 1 or 2.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsEnabled35(int drive) => Enabled35 is { } enabled && enabled == Drive35(drive);

    /// <summary>
    ///  Gets a 5.25-inch drive's track, in quarters.
    /// </summary>
    /// <param name="drive">The drive, 1 or 2.</param>
    /// <returns>The quarter track.</returns>
    public int QuarterTrack(int drive) => GetDrive(drive).QuarterTrack;

    /// <summary>
    ///  Gives the port to the 3.5-inch drives or the 5.25-inch ones.
    /// </summary>
    /// <param name="is35">Whether it is the 3.5-inch drives.</param>
    /// <param name="select">Their SEL line.</param>
    internal void Select(bool is35, bool select)
    {
        if (is35 == _is35 && select == _select) { return; }
        _iwm.Run(_now());
        if (is35 != _is35) { Enabled?.EndWrite(); }
        _is35 = is35;
        _select = select;
        SetLines();
    }

    /// <inheritdoc/>
    public void SetLines(int phases, int drive)
    {
        if (drive != _enabled) { Enabled?.EndWrite(); }
        _phases = phases;
        _enabled = drive;
        SetLines();
    }

    /// <inheritdoc/>
    public int Read(int clocks, out bool pulse)
    {
        SonyDrive? sony = Enabled35;
        pulse = false;
        int turned = sony?.Read(clocks, out pulse) ?? Enabled?.Read(clocks, out pulse) ?? clocks;
        WaitOthers(sony, (ulong)turned);
        return turned;
    }

    /// <inheritdoc/>
    public void Write(int clocks, bool transition)
    {
        SonyDrive? sony = Enabled35;
        sony?.Write(clocks, transition);
        Enabled?.Write(clocks, transition, isInhibited: IsPhase1On);
        WaitOthers(sony, (ulong)clocks);
    }

    /// <inheritdoc/>
    public void Wait(ulong clocks)
    {
        if (_on is not null)
        {
            ulong held = Math.Min(clocks, _hold);
            WaitOthers(enabled: null, held);
            clocks -= held;
            _hold -= held;
            if (_hold > 0) { return; }
            _on = null;
            SetLines();
        }

        WaitOthers(enabled: null, clocks);
    }

    private void WaitOthers(SonyDrive? enabled, ulong clocks)
    {
        foreach (SonyDrive drive in _drives35)
        {
            if (drive != enabled) { drive.Wait(clocks); }
        }
    }

    private bool IsPhase1On => (_phases & 2) != 0;

    private DiskIIDrive? Enabled => _is35 || _enabled == 0 ? null : _drives[_enabled - 1];

    private SonyDrive? Enabled35 => !_is35 || _enabled == 0 ? null : _drives35[_enabled - 1];

    private void SetLines()
    {
        Enabled?.Attract((byte)_phases);
        SonyDrive? enabled = Enabled35;
        if (_enabled != 0)
        {
            _on = enabled;
            _hold = HoldClocks;
        }

        foreach (SonyDrive drive in _drives35)
        {
            drive.SetLines(drive == enabled ? _phases : _phases & ~Strobe, _select, enabled: drive == _on);
        }
    }

    private DiskIIDrive GetDrive(int drive)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(drive, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(drive, Drives525);
        return _drives[drive - 1];
    }
}
