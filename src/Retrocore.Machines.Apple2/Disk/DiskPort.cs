// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.States;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The drives on an IWM's disk port: two 5.25-inch ones, with two 3.5-inch ones as well on an Apple IIgs and up
///  to three on an Apple IIc Plus, and any UniDisk 3.5 drives.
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
///  <para>
///   An Apple IIc Plus has a 3.5-inch drive inside, on the IWM's second enable line while its MIG gives it that
///   (<see cref="Apple2cMig"/>), and the connector then has neither the line nor phase 0. There is no DSIC, but a 555 on the
///   board that keeps the drive enabled in the same way, for 1.1 times 220 kilohms and 4.7 microfarads, until either of
///   the connector's drives is enabled or the machine is reset (its schematic, sheet 5). While the drive inside has the
///   line, the UniDisk 3.5 drives' bus is taken to be off.
///  </para>
///  <para>
///   UniDisk 3.5 drives (<see cref="AddUniDisks"/>) are chained between the computer and the external 5.25-inch drives. With
///   phases 1 and 3 on, they answer as the SmartPort bus (<see cref="SmartPortBus"/>), and hold back the enable line of the
///   drives after them [2 ch. 7].
///  </para>
/// </remarks>
[Stateful]
public sealed partial class DiskPort : IIwmDrives
{
    /// <summary>
    ///  The 5.25-inch drives.
    /// </summary>
    public const int Drives525 = 2;

    // The IWM's clock, 7.159 MHz.
    private static readonly ClockRate s_clock = new(Numerator: 78_750_000, Denominator: 11);

    // 0.45 times 220 kilohms times 10 microfarads, 0.99 second.
    private const ulong HoldClocks = 7_087_500;

    // 1.1 times 220 kilohms times 4.7 microfarads, 1.137 seconds.
    private const ulong InternalHoldClocks = 8_142_750;

    // The IWM's second enable line, which an Apple IIc Plus's own drive shares.
    private const int InternalLine = 2;

    private const int Phase0 = 1;
    private const int Strobe = 8;

    // The phases that enable the SmartPort bus, and those that reset it. Phase 0 is REQ.
    private const int BusEnable = 0b1010;
    private const int BusReset = 0b0101;
    private const int BusRequest = 0b0001;

    /// <summary>
    ///  The most UniDisk 3.5 drives there can be. With the IIgs's two 3.5-inch drives they make the six devices that the
    ///  <em>Apple IIgs Firmware Reference</em> (ch. 6) allows on the port, not counting the 5.25-inch drives.
    /// </summary>
    public const int MaximumUniDisks = 4;

    private readonly DiskIIDrive[] _drives = [new(), new()];
    private SonyDrive[] _drives35;
    [NotState("Set as the machine is built")]
    private readonly Iwm _iwm;
    private readonly Func<ulong> _now;
    private readonly DiskPortKind _kind;
    private SmartPortBus? _bus;
    private bool _is35;
    private bool _isInternal;
    private bool _select;
    private int _phases;
    private int _enabled;

    // The number of the 3.5-inch drive that is on, or 0, though it may be deselected, and how long for in that case.
    private int _onDrive;
    private ulong _hold;

    /// <summary>
    ///  Creates the port's drives, and puts them on the IWM.
    /// </summary>
    /// <param name="iwm">The IWM.</param>
    /// <param name="now">Gives the time in the IWM's clocks.</param>
    /// <param name="kind">The machine that the port is on.</param>
    internal DiskPort(Iwm iwm, Func<ulong> now, DiskPortKind kind = DiskPortKind.AppleIIgs)
    {
        _iwm = iwm;
        _now = now;
        _kind = kind;
        if (kind == DiskPortKind.AppleIIc)
        {
            _drives35 = [];
            Devices =
            [
                new DiskPort525Drive(this, 1, "disk1", "Built-in drive", "The Apple IIc's own 5.25-inch drive"),
                new DiskPort525Drive(this, 2, "disk2", "External drive", "Disk IIc, a 5.25-inch drive")
            ];
        }
        else if (kind == DiskPortKind.AppleIIcPlus)
        {
            _drives35 = [new(s_clock)];
            Devices =
            [
                new DiskPort35Drive(this, 1, "S5,D1", "Built-in drive", "The Apple IIc Plus's own 3.5-inch drive"),
                new DiskPort525Drive(this, 1, "disk525d1", "5.25 drive 1", "Apple 5.25 Drive"),
                new DiskPort525Drive(this, 2, "disk525d2", "5.25 drive 2", "Apple 5.25 Drive")
            ];
        }
        else
        {
            _drives35 = [new(s_clock), new(s_clock)];
            Devices =
            [
                new DiskPort35Drive(this, 1, "S5,D1", "3.5 drive 1", "Apple 3.5 Drive"),
                new DiskPort35Drive(this, 2, "S5,D2", "3.5 drive 2", "Apple 3.5 Drive"),
                new DiskPort525Drive(this, 1, "disk525d1", "5.25 drive 1", "Apple 5.25 Drive"),
                new DiskPort525Drive(this, 2, "disk525d2", "5.25 drive 2", "Apple 5.25 Drive")
            ];
        }

        iwm.Drives = this;
    }

    /// <summary>
    ///  Gets the drives as the host sees them: any 3.5-inch ones, a <see cref="DiskPort35Drive"/> each, then
    ///  the two 5.25-inch ones, a <see cref="DiskPort525Drive"/> each, and then the <see cref="UniDisks"/>.
    /// </summary>
    [NotState("What shows the drives")]
    public IReadOnlyList<IDevice> Devices { get; private set; }

    /// <summary>
    ///  Gets the UniDisk 3.5 drives, the nearest to the computer first.
    /// </summary>
    [NotState("The bus saves them")]
    public IReadOnlyList<UniDisk35Drive> UniDisks { get; private set; } = [];

    /// <summary>
    ///  Gets whether the IWM is writing, to whichever drive is enabled.
    /// </summary>
    internal bool IsWriting => _iwm.IsWriting;

    /// <inheritdoc/>
    public bool Sense
    {
        get
        {
            if (Enabled35 is { } sony) { return sony.Sense; }
            if (EnabledBus is { } bus) { return bus.Acknowledge; }
            return Enabled is not { } drive || IsPhase1On || (drive.Media?.IsWriteProtected ?? true);
        }
    }

    /// <summary>
    ///  Connects UniDisk 3.5 drives, in a chain. The computer finds them as it starts.
    /// </summary>
    /// <param name="count">How many.</param>
    /// <exception cref="InvalidOperationException">There are some already.</exception>
    public void AddUniDisks(int count)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(count, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(count, MaximumUniDisks);
        if (_bus is not null) { throw new InvalidOperationException("The UniDisk 3.5 drives are already connected."); }
        UniDisks = [.. Enumerable.Range(1, count).Select(drive => new UniDisk35Drive(drive, _now))];
        Devices = [.. Devices, .. UniDisks];
        _iwm.Run(_now());
        _bus = new(UniDisks);
        SetLines(_phases, _enabled);
    }

    /// <summary>
    ///  Connects Apple 3.5 Drives to an Apple IIc Plus, between it and its other drives. The computer finds them as it
    ///  starts.
    /// </summary>
    /// <param name="count">How many, one or two.</param>
    /// <exception cref="InvalidOperationException">It is another machine, or there are some already.</exception>
    public void AddDrives35(int count)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(count, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(count, 2);
        if (_kind != DiskPortKind.AppleIIcPlus || _drives35.Length != 1)
        {
            throw new InvalidOperationException("Only an Apple IIc Plus without external 3.5-inch drives takes some.");
        }

        // The firmware gives the first the second place in slot 5, and ProDOS moves the next to slot 2.
        string[] places = ["S5,D2", "S2,D1"];
        _iwm.Run(_now());
        _drives35 = [.. _drives35, .. Enumerable.Range(0, count).Select(_ => new SonyDrive(s_clock))];
        Devices =
        [
            Devices[0],
            .. Enumerable.Range(1, count)
                .Select(i => new DiskPort35Drive(this, i + 1, places[i - 1], $"External 3.5 drive {i}", "Apple 3.5 Drive")),
            .. Devices.Skip(1)
        ];
    }

    /// <summary>
    ///  Gets a 3.5-inch drive, turned to the present.
    /// </summary>
    /// <param name="drive">The drive, from 1. An Apple IIc Plus's own is the first.</param>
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
    /// <param name="drive">The drive, from 1.</param>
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
    /// <param name="isInternal">Whether an Apple IIc Plus's own drive has the IWM's second enable line.</param>
    internal void Select(bool is35, bool select, bool isInternal = false)
    {
        if (is35 == _is35 && select == _select && isInternal == _isInternal) { return; }
        _iwm.Run(_now());
        DiskIIDrive? was = Enabled;
        _is35 = is35;
        _isInternal = isInternal;
        _select = select;
        if (Enabled != was) { was?.EndWrite(); }
        SetLines();
    }

    /// <summary>
    ///  Lets go of an Apple IIc Plus's own drive, as a reset does.
    /// </summary>
    internal void EndInternalHold()
    {
        if (_kind != DiskPortKind.AppleIIcPlus || On != _drives35[0] || IsInternalEnabled) { return; }
        On = null;
        _hold = 0;
        SetLines();
    }

    /// <inheritdoc/>
    public void SetLines(int phases, int drive)
    {
        DiskIIDrive? was = Enabled;
        _phases = phases;
        _enabled = drive;
        if (Enabled != was) { was?.EndWrite(); }
        SetLines();
    }

    /// <inheritdoc/>
    public int Read(int clocks, out bool pulse)
    {
        SonyDrive? sony = Enabled35;
        pulse = false;
        if (EnabledBus is { } bus)
        {
            int passed = bus.Read(clocks, out pulse);
            WaitOthers(sony, (ulong)passed);
            return passed;
        }

        int turned = sony?.Read(clocks, out pulse) ?? Enabled?.Read(clocks, out pulse) ?? clocks;
        WaitOthers(sony, (ulong)turned);
        _bus?.Wait((ulong)turned);
        return turned;
    }

    /// <inheritdoc/>
    public void Write(int clocks, bool transition)
    {
        SonyDrive? sony = Enabled35;
        sony?.Write(clocks, transition);
        Enabled?.Write(clocks, transition, isInhibited: IsPhase1On);
        WaitOthers(sony, (ulong)clocks);
        if (EnabledBus is { } bus) { bus.Write(clocks, transition); }
        else { _bus?.Wait((ulong)clocks); }
    }

    /// <inheritdoc/>
    public void Wait(ulong clocks)
    {
        _bus?.Wait(clocks);
        if (On is not null)
        {
            ulong held = Math.Min(clocks, _hold);
            WaitOthers(enabled: null, held);
            clocks -= held;
            _hold -= held;
            if (_hold > 0) { return; }
            On = null;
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

    private SonyDrive? On
    {
        get => _onDrive == 0 ? null : _drives35[_onDrive - 1];
        set => _onDrive = value is null ? 0 : Array.IndexOf(_drives35, value) + 1;
    }

    private bool IsPhase1On => (_phases & 2) != 0;

    // The phases on the connector, which has not phase 0 while an Apple IIc Plus's own drive has the second enable line.
    private int ConnectorPhases => _isInternal ? _phases & ~Phase0 : _phases;

    private bool IsInternalEnabled => _isInternal && _enabled == InternalLine;

    private SmartPortBus? EnabledBus => !_is35 && !_isInternal && (_phases & BusEnable) == BusEnable ? _bus : null;

    // The bus holds back the enable of the drives after it, which the Apple IIc's built-in drive is not.
    private DiskIIDrive? Enabled =>
        _is35 || _enabled == 0 || IsInternalEnabled || IsBehindBus ? null : _drives[_enabled - 1];

    // Whether the drives after the UniDisk 3.5 drives have no enable line. An Apple IIc's own drive is before them.
    private bool IsBehindBus => EnabledBus is not null && !(_kind == DiskPortKind.AppleIIc && _enabled == 1);

    private SonyDrive? Enabled35
    {
        get
        {
            if (IsInternalEnabled) { return _drives35[0]; }
            if (!_is35 || _enabled == 0) { return null; }
            int drive = _kind == DiskPortKind.AppleIIcPlus ? _enabled : _enabled - 1;
            return drive < _drives35.Length ? _drives35[drive] : null;
        }
    }

    private void SetLines()
    {
        Enabled?.Attract((byte)ConnectorPhases);
        if (!_is35 && !_isInternal && (_phases & (BusEnable | BusReset)) == BusReset) { _bus?.Reset(); }
        _bus?.SetRequest(EnabledBus is not null && (_phases & BusRequest) != 0);
        SonyDrive? enabled = Enabled35;
        if (_enabled != 0)
        {
            On = enabled;
            _hold = IsInternalEnabled ? InternalHoldClocks : HoldClocks;
        }

        foreach (SonyDrive drive in _drives35)
        {
            int phases = IsInternalEnabled && drive == enabled ? _phases : ConnectorPhases;
            drive.SetLines(drive == enabled ? phases : phases & ~Strobe, _select, enabled: drive == On);
        }
    }

    /// <summary>
    ///  Turns the disk of the 5.25-inch drive that is on at once to just before a sector's address field, while the
    ///  IWM reads.
    /// </summary>
    /// <param name="sector">The number in the address field.</param>
    /// <returns>Whether the disk turned.</returns>
    internal bool TurnTo525(int sector)
    {
        _iwm.Run(_now());
        return !_iwm.IsWriting && Enabled is { } drive && drive.TurnTo(sector);
    }

    /// <summary>
    ///  Brings the disks to the present, and gets the 3.5-inch drive that is on.
    /// </summary>
    /// <returns>The drive, or null for none, or while the IWM writes.</returns>
    internal SonyDrive? Running35()
    {
        _iwm.Run(_now());
        return _iwm.IsWriting ? null : Enabled35;
    }

    private DiskIIDrive GetDrive(int drive)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(drive, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(drive, Drives525);
        return _drives[drive - 1];
    }
}
