// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Floppy;

namespace Retrocore.Machines.Imsai;

/// <summary>
///  One of the FIF's 8-inch drives, a CalComp 140: 77 tracks on one side, turning at 360 RPM whenever it has power.
/// </summary>
/// <remarks>
///  <para>
///   Its head reads and writes the track's bit cells. A track is made of the disk's sectors when the head comes to it,
///   and what the controller wrote becomes sectors again when it stops writing, so gaps and fields without a sector's
///   ID and data are lost once the head leaves the track.
///  </para>
///  <para>
///   A drive with a disk in it is ready. The head moves a track at once: the times to step, settle and load it, which
///   the firmware waits out, are not modelled in the drive.
///  </para>
/// </remarks>
public sealed class ImsaiFloppyDrive : IDiskDrive, IMediumSlot
{
    private readonly ImsaiFloppyInterface _controller;
    private FloppyDisk? _disk;
    private string _label = "";
    private string _format = "";

    // The cells of the track under the head, and the disk's version they were made from or read back to.
    private byte[]? _cells;
    private long _version;
    private bool _written;

    /// <summary>
    ///  Creates a drive.
    /// </summary>
    /// <param name="controller">The board it is on.</param>
    /// <param name="number">Its number, 0-3.</param>
    internal ImsaiFloppyDrive(ImsaiFloppyInterface controller, int number)
    {
        _controller = controller;
        Number = number;
        Id = $"disk{number}";
    }

    /// <summary>
    ///  Gets the drive's number, 0-3.
    /// </summary>
    public int Number { get; }

    /// <summary>
    ///  Gets the track the head is on, 0-76.
    /// </summary>
    public int Track { get; private set; }

    /// <summary>
    ///  Gets the disk in the drive, or null.
    /// </summary>
    public FloppyDisk? Disk => _disk;

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.FloppyDrive;

    /// <summary>
    ///  Gets the format a <c>.dsk</c> file of this drive's is.
    /// </summary>
    public static string DskFormat => Ibm3740Format.Name;

    /// <inheritdoc/>
    public DeviceInfo Info => new()
    {
        Name = $"Drive {Number}",
        Description = "CalComp 140 8-inch drive",
        Controller = "the FIF, port $FD",
        Formats = ["dsk", "img", "imd", "dmk", "td0", "hfe", "a2r", "scp", "raw"],
        SaveFormats = ["dsk", "imd", "dmk", "hfe"],
        FloppySize = FloppySize.Inch8,
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save,
        Tracks = Ibm3740Format.Tracks,
        Sides = 1
    };

    /// <inheritdoc/>
    public MediaState? Media => _disk is null ? null : new(_label, _format, _disk.IsWriteProtected, _disk.IsDirty || _written);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The disk has what the controller has written so far, also in the middle of a sector, so that a host that looks
    ///   at it before taking it out sees that it changed.
    ///  </para>
    /// </remarks>
    public IMedium? Medium
    {
        get
        {
            Flush();
            return _disk;
        }
    }

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <inheritdoc/>
    public DeviceActivity Activity => _controller.Selected != this || _disk is null || !_controller.HeadLoaded
        ? DeviceActivity.Idle
        : _controller.Writing ? DeviceActivity.Writing : DeviceActivity.Reading;

    /// <inheritdoc/>
    public DiskHead Head => new(_disk is not null, _controller.Selected == this, Track, Side: 0, Sector: null);

    /// <summary>
    ///  Puts a disk in the drive.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image format, such as <c>3740</c>.</param>
    public void Insert(FloppyDisk disk, string label, string format)
    {
        ArgumentNullException.ThrowIfNull(disk);
        Eject();
        _disk = disk;
        _label = label;
        _format = format;
        MountGeneration = MountGenerations.Next();
    }

    /// <summary>
    ///  Takes the disk out, leaving any unsaved changes to the caller.
    /// </summary>
    /// <returns>The disk, or null when the drive was empty.</returns>
    public FloppyDisk? Eject()
    {
        Flush();
        FloppyDisk? disk = _disk;
        if (disk is not null) { MountGeneration = MountGenerations.Next(); }
        _disk = null;
        _cells = null;
        _label = "";
        _format = "";
        return disk;
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format) => Insert(
        medium as FloppyDisk ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)),
        label,
        format);

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <summary>
    ///  Protects the disk from writing, or lets it be written.
    /// </summary>
    /// <param name="writeProtected">Whether the drive may not write it.</param>
    /// <exception cref="InvalidOperationException">The drive is empty.</exception>
    public void SetWriteProtected(bool writeProtected) =>
        (_disk ?? throw new InvalidOperationException($"{Info.Name} is empty.")).IsWriteProtected = writeProtected;

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        FloppyDisk disk = _disk ?? throw new InvalidOperationException($"{Info.Name} is empty.");
        _label = label;
        _format = format;
        if (whole) { disk.MarkSaved(); } else { disk.MarkChanged(); }
    }

    /// <summary>
    ///  Steps the head a track, as far as track 0 and track 76.
    /// </summary>
    /// <param name="outward">Whether to step out, toward track 0.</param>
    internal void Step(bool outward)
    {
        int track = Math.Clamp(Track + (outward ? -1 : 1), 0, Ibm3740Format.Tracks - 1);
        if (track == Track) { return; }
        Flush();
        Track = track;
        _cells = null;
    }

    /// <summary>
    ///  Reads the cell under the head.
    /// </summary>
    /// <param name="cell">Its place in the turn.</param>
    /// <returns>The cell.</returns>
    internal byte Read(int cell) => _disk is null ? (byte)0 : Cells(_disk)[cell];

    /// <summary>
    ///  Writes the cell under the head. A write-protected disk stays as it is.
    /// </summary>
    /// <param name="cell">Its place in the turn.</param>
    /// <param name="value">The cell.</param>
    internal void Write(int cell, byte value)
    {
        if (_disk is null || _disk.IsWriteProtected) { return; }
        Cells(_disk)[cell] = value;
        _written = true;
    }

    /// <summary>
    ///  Puts what the controller wrote on the track into the disk's sectors, as the controller stops writing or a
    ///  host looks at the disk. A write that goes on after it goes on in the same cells.
    /// </summary>
    internal void Flush()
    {
        if (!_written || _disk is null || _cells is null) { return; }
        _written = false;
        List<FloppySector> sectors = ImsaiFloppyTrack.Decode(_cells);
        IReadOnlyList<FloppySector> old = [.. _disk.Track(Track, side: 0)];
        if (sectors.Select(Identity).SequenceEqual(old.Select(Identity)))
        {
            for (int index = 0; index < sectors.Count; index++)
            {
                FloppySector sector = sectors[index];
                bool same = sector.DataAddressMark == old[index].DataAddressMark
                    && sector.CrcError == old[index].CrcError
                    && sector.Data.SequenceEqual(old[index].Data);

                if (!same) { _disk.Write(old[index], sector.Data, sector.DataAddressMark, sector.CrcError); }
            }
        }
        else
        {
            _disk.Format(Track, side: 0, sectors);
        }

        _version = _disk.Version;
    }

    private static (byte Track, byte Side, byte Sector, int Size, bool Double) Identity(FloppySector sector) =>
        (sector.Track, sector.Side, sector.Sector, sector.Data.Length, sector.DoubleDensity);

    // The track's cells, made again when the host has changed the disk.
    private byte[] Cells(FloppyDisk disk)
    {
        if (_cells is null || (!_written && _version != disk.Version))
        {
            _cells = ImsaiFloppyTrack.Encode(disk.Track(Track, side: 0));
            _version = disk.Version;
        }

        return _cells;
    }
}
