// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Commodore;

/// <summary>
///  A Commodore drive's mechanism, one of a dual drive's two or a single drive's one: a 5¼-inch drive, single-sided or
///  with a 1571's two heads, with a stepper that moves the head a half track at a step, and its disk turning at 300
///  rpm while its motor runs.
/// </summary>
public sealed class CommodoreFloppyDrive : IDiskDrive, IMediumSlot
{
    /// <summary>
    ///  The 16 MHz ticks of one turn of the disk.
    /// </summary>
    internal const long TicksPerTurn = 3_200_000;

    private CommodoreDisk? _disk;
    private string _label = "";
    private string _format = "";
    private readonly int _track1Phase;

    /// <summary>
    ///  Builds a mechanism.
    /// </summary>
    /// <param name="unit">The unit's device number, 8-15.</param>
    /// <param name="drive">0 or 1.</param>
    /// <param name="model">
    ///  The unit's name, <c>2040</c> or <c>4040</c>; both take D64, D67, G64 and flux captures, but a 2040 saves as D67 sectors
    ///  and a 4040 as D64.
    /// </param>
    internal CommodoreFloppyDrive(int unit, int drive, string model)
        : this(
            $"disk{unit}-{drive}",
            $"Drive {drive} of unit {unit}",
            $"{unit}:{drive}",
            $"Commodore {model} dual drive, 5¼-inch single-sided, 35 tracks",
            $"The {model}'s 6504 and its GCR read/write logic, on the IEEE-488 bus as device {unit}",
            model == "2040" ? ["g64", "d67"] : ["g64", "d64"],
            drive,
            ["d64", "d67", "g64", "a2r", "scp", "raw"])
    {
        _track1Phase = 3;
    }

    /// <summary>
    ///  Gets whether the drive takes images of a format.
    /// </summary>
    /// <param name="format">The format's name, which is its extension in capitals but for a KryoFlux's streams.</param>
    /// <returns>Whether it does.</returns>
    public bool Takes(string format) =>
        Info.Formats.Contains(format == KryoFluxImage.Name ? "raw" : format, StringComparer.OrdinalIgnoreCase);

    /// <summary>
    ///  Builds a mechanism.
    /// </summary>
    /// <param name="id">The device's id, such as <c>disk8</c>.</param>
    /// <param name="name">Its name.</param>
    /// <param name="shortName">Its device number, and its drive's in a dual drive.</param>
    /// <param name="description">What it is.</param>
    /// <param name="controller">What drives it.</param>
    /// <param name="saveFormats">The formats its disks save as, the lossless one first.</param>
    /// <param name="drive">Its number in its unit, 0 for a single drive.</param>
    /// <param name="formats">The formats it takes, those of a 1541 unless given.</param>
    /// <param name="sides">Its heads: 1, or 2 for a 1571's.</param>
    internal CommodoreFloppyDrive(
        string id,
        string name,
        string shortName,
        string description,
        string controller,
        string[] saveFormats,
        int drive,
        string[]? formats = null,
        int sides = 1)
    {
        Drive = drive;
        Id = id;
        Info = new()
        {
            Name = name,
            ShortName = shortName,
            Description = description,
            FloppySize = FloppySize.Inch525,
            Controller = controller,
            Formats = formats ?? ["d64", "g64", "nib", "nbz", "a2r", "scp", "raw"],
            SaveFormats = saveFormats,
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
            Tracks = 35,
            Sides = sides
        };
    }

    /// <summary>
    ///  Gets the mechanism's number in its unit: 0 or 1 in a dual drive, 0 in a single one.
    /// </summary>
    public int Drive { get; }

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.FloppyDrive;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <summary>
    ///  Gets the disk in the drive, or null.
    /// </summary>
    public CommodoreDisk? Disk => _disk;

    /// <summary>
    ///  Gets the head's half-track position, 0 (track 1) to 83. Set, it puts the head where an earlier session left
    ///  it.
    /// </summary>
    public int Position { get; internal set; }

    /// <summary>
    ///  Gets whether the spindle motor runs.
    /// </summary>
    public bool Motor { get; internal set; }

    /// <summary>
    ///  Gets whether the controller has this mechanism selected.
    /// </summary>
    public bool Selected { get; internal set; }

    /// <summary>
    ///  Gets where the disk is in its turn, in 16 MHz ticks.
    /// </summary>
    internal long Angle { get; private set; }

    /// <inheritdoc/>
    public DiskHead Head => new(Motor, Selected, (Position / 2.0) + 1, Side, Sector: null);

    /// <inheritdoc/>
    public MediaState? Media => _disk is null ? null : new(_label, _format, _disk.IsWriteProtected, _disk.IsDirty);

    /// <inheritdoc/>
    public DeviceActivity Activity => !Motor || _disk is null
        ? DeviceActivity.Idle
        : Writing ? DeviceActivity.Writing : DeviceActivity.Reading;

    /// <summary>
    ///  Gets whether the controller has this mechanism selected with write select active, so its head writes.
    /// </summary>
    internal bool Writing { get; set; }

    /// <inheritdoc/>
    IMedium? IMediumSlot.Medium => _disk;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <summary>
    ///  Puts a disk in.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="label">Its name, for display.</param>
    /// <param name="format">Its image format, such as <c>D64</c>.</param>
    /// <param name="changed">Whether it differs from its image, as a blank disk does.</param>
    public void Insert(CommodoreDisk disk, string label, string format, bool changed = false)
    {
        ArgumentNullException.ThrowIfNull(disk);
        if (changed) { disk.MarkChanged(); } else { disk.MarkSaved(); }
        Load(disk, label, format);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The disk keeps its changes, as a disk put back for Undo has them.
    ///  </para>
    /// </remarks>
    public void Mount(IMedium medium, string label, string format) => Load(
        medium as CommodoreDisk ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)),
        label,
        format);

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <summary>
    ///  Takes the disk out.
    /// </summary>
    /// <returns>The disk, or null.</returns>
    public CommodoreDisk? Eject()
    {
        CommodoreDisk? disk = _disk;
        _disk = null;
        _label = "";
        _format = "";
        MountGeneration = MountGenerations.Next();
        return disk;
    }

    /// <summary>
    ///  Sets the disk's write protection, as covering its notch does.
    /// </summary>
    /// <param name="writeProtected">Whether it is protected.</param>
    public void SetWriteProtected(bool writeProtected)
    {
        _disk?.IsWriteProtected = writeProtected;
    }

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        if (_disk is null) { throw new InvalidOperationException($"{Info.Name} is empty."); }
        _label = label;
        _format = format;
        if (whole) { _disk.MarkSaved(); } else { _disk.MarkChanged(); }
    }

    private void Load(CommodoreDisk disk, string label, string format)
    {
        _disk = disk;
        _label = label;
        _format = format;
        MountGeneration = MountGenerations.Next();
    }

    /// <summary>
    ///  Gets or sets the side the head reads and writes: 0, or 1 on a 1571, whose second head this selects.
    /// </summary>
    internal int Side { get; set; }

    /// <summary>
    ///  Gets the disk's surface under the selected head: the disk on side 0, its <see cref="CommodoreDisk.Back"/> on
    ///  side 1, which any disk has, blank on one read from a single-sided image.
    /// </summary>
    internal CommodoreDisk? Surface => Side == 0 ? _disk : _disk?.TakeBack();

    /// <summary>
    ///  Drives the stepper's two phases, which draw the head to the half track next to it that they hold: track 1 is
    ///  phase 0's, or phase 3's on a 2040 or 4040, as their DOS has it, and each phase up holds the next half track
    ///  inward. The phase opposite to the head's draws it neither way,
    ///  and nor does one past the stops. With the motor stopped the stepper is not powered, and the phases it is given
    ///  count for nothing.
    /// </summary>
    /// <param name="phase">The phases, 0-3.</param>
    internal void Step(int phase)
    {
        if (!Motor) { return; }

        int distance = (phase - _track1Phase - Position) & 3;
        if (distance == 1) { Position = Math.Min(Position + 1, CommodoreDisk.Positions - 1); }
        else if (distance == 3) { Position = Math.Max(Position - 1, 0); }
    }

    /// <summary>
    ///  Turns the disk while the motor runs.
    /// </summary>
    /// <param name="ticks">16 MHz ticks.</param>
    internal void Turn(int ticks)
    {
        if (!Motor) { return; }
        Angle = (Angle + ticks) % TicksPerTurn;
    }
}
