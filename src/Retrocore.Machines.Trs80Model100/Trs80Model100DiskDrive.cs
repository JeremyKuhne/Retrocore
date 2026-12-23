// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips.Tpdd;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Tpdd;

namespace Retrocore.Machines.Trs80Model100;

/// <summary>
///  A Tandy Portable Disk Drive on the Model 100's RS-232 port: a TPDD with a <c>.pdd1</c> disk, a TPDD-2 with a
///  <c>.pdd2</c> disk, or a TPDD with a folder on the host as its disk.
/// </summary>
/// <remarks>
///  <para>
///   The drive (<see cref="TpddDrive"/>) is on the line while it holds a disk or a folder, as a drive is cabled to the
///   port; empty, it is unplugged, and the port is the host's again. A disk is the host's medium, saved, kept and
///   journalled as a disk is; a folder takes the drive's writes as they come, and has nothing to save.
///  </para>
/// </remarks>
public sealed class Trs80Model100DiskDrive : IDiskDrive, IMediumSlot
{
    // How long the drive shows activity after a request: a quarter of a second of the CPU's cycles.
    private const int BusyCycles = 614_400;

    private const MediaOperations Operations =
        MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save | MediaOperations.Folder;

    private string _label = "";
    private int _busy;
    private bool _writing;

    /// <summary>
    ///  Creates the drive, empty.
    /// </summary>
    internal Trs80Model100DiskDrive()
    {
        Drive.Accessed = write =>
        {
            _busy = BusyCycles;
            _writing = write;
        };

        Info = new()
        {
            Name = "TPDD",
            ShortName = "TPDD",
            Description = "Tandy Portable Disk Drive",
            FloppySize = FloppySize.Inch35,
            Controller = "On the RS-232 port at 19,200 baud",
            Formats = ["pdd1", "pdd2"],
            SaveFormats = ["pdd1", "pdd2"],
            Operations = Operations
        };
    }

    /// <inheritdoc/>
    public string Id => "tpdd";

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.FloppyDrive;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <summary>
    ///  Gets the drive.
    /// </summary>
    public TpddDrive Drive { get; } = new();

    /// <summary>
    ///  Gets whether the drive is on the line: it holds a disk or a folder.
    /// </summary>
    public bool Connected => Drive.Volume is not null;

    /// <summary>
    ///  Gets the disk in the drive, or null for none or a folder.
    /// </summary>
    public TpddDisk? Disk => (Drive.Volume as TpddDirectory)?.Disk;

    /// <summary>
    ///  Gets the folder in the drive, or null for none or a disk.
    /// </summary>
    public TpddFolder? Folder => Drive.Volume as TpddFolder;

    /// <inheritdoc/>
    public MediaState? Media => Drive.Volume switch
    {
        TpddDirectory { Disk: { } disk } => new(_label, Format(disk), disk.IsWriteProtected, disk.IsDirty),
        TpddFolder folder => new(_label, "Folder", folder.IsWriteProtected, Changed: false),
        _ => null
    };

    /// <summary>
    ///  Gets a disk's image format: <c>PDD1</c> for a TPDD's, <c>PDD2</c> for a TPDD-2's.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>The format.</returns>
    public static string Format(TpddDisk disk) => disk.Model == TpddModel.Tpdd2 ? "PDD2" : "PDD1";

    /// <inheritdoc/>
    public DeviceActivity Activity => _busy == 0 || !Connected
        ? DeviceActivity.Idle
        : _writing ? DeviceActivity.Writing : DeviceActivity.Reading;

    /// <inheritdoc/>
    public DiskHead Head => new(_busy > 0, _busy > 0, 0, 0, Sector: null);

    /// <inheritdoc/>
    IMedium? IMediumSlot.Medium => Disk;

    /// <summary>
    ///  Gets or sets what is called when a disk or folder goes in or comes out, which the serial port uses to forget
    ///  the drive's answers it has not yet delivered.
    /// </summary>
    internal Action? MediaChanged { get; set; }

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <summary>
    ///  Puts a disk in the drive, which becomes its model's drive.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="label">What the host calls it, such as its file's path.</param>
    public void Insert(TpddDisk disk, string label)
    {
        ArgumentNullException.ThrowIfNull(disk);
        Drive.Insert(new TpddDirectory(disk));
        Mounted(label);
    }

    /// <summary>
    ///  Puts a folder on the host in the drive as a TPDD's disk.
    /// </summary>
    /// <param name="folder">The folder.</param>
    public void Insert(TpddFolder folder)
    {
        ArgumentNullException.ThrowIfNull(folder);
        Drive.Insert(folder);
        Mounted(folder.Path);
    }

    /// <summary>
    ///  Takes the disk or folder out, which unplugs the drive.
    /// </summary>
    /// <returns>The disk, or null for none or a folder.</returns>
    public TpddDisk? Eject()
    {
        if (!Connected) { return null; }
        TpddDisk? disk = Disk;
        Drive.Eject();
        _label = "";
        _busy = 0;
        MountGeneration = MountGenerations.Next();
        MediaChanged?.Invoke();
        return disk;
    }

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        if (Disk is not { } disk) { throw new InvalidOperationException("There is no disk in the drive."); }
        _label = label;
        if (whole) { disk.MarkSaved(); } else { disk.MarkChanged(); }
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format) =>
        Insert(medium as TpddDisk ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)), label);

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <summary>
    ///  Counts down the drive's activity, one CPU cycle.
    /// </summary>
    internal void Tick()
    {
        if (_busy > 0) { _busy--; }
    }

    private void Mounted(string label)
    {
        _label = label;
        _busy = 0;
        MountGeneration = MountGenerations.Next();
        MediaChanged?.Invoke();
    }
}
