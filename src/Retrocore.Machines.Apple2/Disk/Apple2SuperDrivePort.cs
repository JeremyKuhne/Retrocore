// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.States;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The two drives on the port of an <see cref="Apple2SuperDriveCard"/>, as its SWIM's pins reach them.
/// </summary>
/// <remarks>
///  <para>
///   The SWIM's 3.5SEL output gives the enable lines to these drives, and otherwise to the SmartPort bus, which has
///   nothing on it here. Its HDSEL output, on a pin of its own, gives it the crystal's 15.6672 MHz as its clock when
///   high, for MFM, and half that for GCR. No document says so; the firmware sets the output for MFM, with the SWIM's
///   timer slowed to match, and its timing parameters and IWM mode fit those two clocks. MAME's a2superdrive.cpp has
///   it as well.
///  </para>
///  <para>
///   A drive stays enabled for about a second after the SWIM deselects it, or until the other is selected, as the
///   circuit in an Apple 3.5 Drive has it (<c>apple-3.5-drive-schematic</c>); a strobe reaches it only while it is
///   selected. The firmware depends on that: it deselects a drive for a moment whenever it switches the SWIM's halves.
///  </para>
/// </remarks>
[Stateful]
internal sealed partial class Apple2SuperDrivePort : IIwmDrives
{
    /// <summary>
    ///  How many drives there are.
    /// </summary>
    public const int DriveCount = 2;

    private const int CrystalHertz = 15_667_200;

    // 0.45 times 220 kilohms times 10 microfarads, 0.99 second.
    private const ulong HoldClocks = CrystalHertz / 100 * 99;
    private const int Strobe = 8;

    private static readonly ClockRate s_crystal = new(CrystalHertz, Denominator: 1);
    private readonly SonyDrive[] _drives = [new(s_crystal, SonyDriveKind.SuperDrive), new(s_crystal, SonyDriveKind.SuperDrive)];
    [NotState("Set as the machine is built")]
    private readonly Swim _swim;
    private int _phases;
    private bool _isSelect;
    private int _selected;

    // The number of the drive that is on, or 0.
    private int _onDrive;
    private ulong _hold;

    // The crystal's clocks that the drives have still to turn for.
    private int _owed;

    /// <summary>
    ///  Creates the drives and puts them on the SWIM.
    /// </summary>
    /// <param name="swim">The SWIM.</param>
    public Apple2SuperDrivePort(Swim swim)
    {
        _swim = swim;
        swim.Drives = this;
    }

    /// <summary>
    ///  Gets or sets the drives' SEL line.
    /// </summary>
    public bool Select
    {
        get => _isSelect;
        set
        {
            _isSelect = value;
            SetLines();
        }
    }

    /// <summary>
    ///  Gets the crystal's clocks in one of the SWIM's.
    /// </summary>
    public int ClockDivider => (_swim.Mode & IsmModes.HeadSelect) != 0 ? 1 : 2;

    /// <inheritdoc/>
    public bool Sense => Selected?.Sense ?? true;

    /// <summary>
    ///  Gets a drive.
    /// </summary>
    /// <param name="drive">The drive, 1 or 2.</param>
    /// <returns>The drive.</returns>
    public SonyDrive this[int drive] => _drives[drive - 1];

    /// <inheritdoc/>
    public void SetLines(int phases, int drive)
    {
        _phases = phases;
        _selected = drive;
        SetLines();
    }

    /// <inheritdoc/>
    public int Read(int clocks, out bool pulse)
    {
        pulse = false;
        if (Selected is not { } drive)
        {
            Wait((ulong)clocks);
            return clocks;
        }

        int divider = ClockDivider;
        int wanted = (int)Math.Min((long)clocks * divider, int.MaxValue / 2) + _owed;
        int turned = drive.Read(wanted, out pulse);
        WaitOthers(drive, (ulong)turned);
        int passed = Math.Max(1, (turned - _owed + divider - 1) / divider);
        _owed = (passed * divider) + _owed - turned;
        return passed;
    }

    /// <inheritdoc/>
    public void Write(int clocks, bool transition)
    {
        if (Selected is not { } drive)
        {
            Wait((ulong)clocks);
            return;
        }

        int turned = (clocks * ClockDivider) + _owed;
        _owed = 0;
        drive.Write(turned, transition);
        WaitOthers(drive, (ulong)turned);
    }

    /// <inheritdoc/>
    public void Wait(ulong clocks)
    {
        clocks = (clocks * (ulong)ClockDivider) + (ulong)_owed;
        _owed = 0;
        if (On is not null)
        {
            ulong held = Math.Min(clocks, _hold);
            WaitOthers(selected: null, held);
            clocks -= held;
            _hold -= held;
            if (_hold > 0) { return; }
            On = null;
            SetLines();
        }

        WaitOthers(selected: null, clocks);
    }

    private SonyDrive? On
    {
        get => _onDrive == 0 ? null : _drives[_onDrive - 1];
        set => _onDrive = value is null ? 0 : Array.IndexOf(_drives, value) + 1;
    }

    private SonyDrive? Selected =>
        _selected == 0 || (_swim.Setup & IsmSetups.Select35) == 0 ? null : _drives[_selected - 1];

    private void WaitOthers(SonyDrive? selected, ulong clocks)
    {
        foreach (SonyDrive drive in _drives)
        {
            if (drive != selected) { drive.Wait(clocks); }
        }
    }

    private void SetLines()
    {
        SonyDrive? selected = Selected;
        if (selected is not null)
        {
            On = selected;
            _hold = HoldClocks;
        }

        foreach (SonyDrive drive in _drives)
        {
            drive.SetLines(drive == selected ? _phases : _phases & ~Strobe, Select, enabled: drive == On);
        }
    }
}
