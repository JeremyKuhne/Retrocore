// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.Chips.Scsi;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Macintosh;

/// <summary>
///  A place for a hard disk on the Macintosh's SCSI port, as a host sees it: its image's blocks, with what the host
///  calls it. Without an image nothing answers there.
/// </summary>
public sealed class MacHardDisk : IBlockStorage, IMediumSlot, IBlankMediumSource
{
    /// <summary>
    ///  The largest blank disk, in megabytes.
    /// </summary>
    public const int MostBlankMegabytes = 256;

    private const int BlocksPerMegabyte = 2048;
    private const ulong ActivityClocks = MacintoshMachine.ClocksPerSecond / 10;

    private static readonly string[] s_formats = ["img", "hda"];

    private static readonly BlankMedium[] s_blanks =
    [
        new()
        {
            Id = "20MB",
            Label = "20 MB",
            Description = "For Apple's HD SC Setup to initialize, as the size of Apple's Hard Disk 20SC",
            Formats = s_formats
        },
        new()
        {
            Id = "MB",
            Label = "Other size...",
            Description = $"Whole megabytes, from 1 to {MostBlankMegabytes}",
            Formats = s_formats,
            Size = new()
            {
                Unit = "MB",
                Minimum = 1,
                Maximum = MostBlankMegabytes,
                Default = 40
            }
        },
    ];

    private readonly Func<ulong> _now;
    private string _label = "";
    private string _format = "";
    private bool _isWrite;
    private ulong _lastTime;

    /// <summary>
    ///  Creates the place, with no disk.
    /// </summary>
    /// <param name="id">The SCSI ID.</param>
    /// <param name="now">Gets the 68000 clock.</param>
    internal MacHardDisk(int id, Func<ulong> now)
    {
        _now = now;
        Drive = new(id) { BlockMoved = Touch };
        Id = IdOf(id);
        Info = new()
        {
            Name = $"SCSI disk {id}",
            Description = $"Hard disk with SCSI ID {id}",
            Controller = "NCR 5380 on the logic board",
            Formats = s_formats,
            SaveFormats = s_formats,
            Operations = MediaOperations.Insert
                | MediaOperations.Eject
                | MediaOperations.WriteProtect
                | MediaOperations.Save,
            Blanks = s_blanks
        };
    }

    /// <summary>
    ///  Gets the device id of the place with a SCSI ID.
    /// </summary>
    /// <param name="id">The SCSI ID.</param>
    /// <returns>The device id, such as <c>scsi0</c>.</returns>
    public static string IdOf(int id) => $"scsi{id}";

    /// <summary>
    ///  Gets the drive on the bus.
    /// </summary>
    public ScsiHardDisk Drive { get; }

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.BlockStorage;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <summary>
    ///  Gets the disk's blocks, or null when there is none.
    /// </summary>
    public MemoryBlockDevice? Disk => Drive.Blocks as MemoryBlockDevice;

    /// <inheritdoc/>
    public MediaState? Media => Disk is { } disk ? new(_label, _format, disk.IsWriteProtected, disk.IsDirty) : null;

    /// <inheritdoc/>
    public IMedium? Medium => Disk;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <inheritdoc/>
    public DeviceActivity Activity => LastBlock is null || _now() - _lastTime > ActivityClocks
        ? DeviceActivity.Idle
        : _isWrite ? DeviceActivity.Writing : DeviceActivity.Reading;

    /// <inheritdoc/>
    public long BlockCount => Disk?.BlockCount ?? 0;

    /// <inheritdoc/>
    public long? LastBlock { get; private set; }

    /// <summary>
    ///  Connects a disk, in place of any there.
    /// </summary>
    /// <param name="disk">Its blocks.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image's format, such as <c>IMG</c>.</param>
    public void Insert(MemoryBlockDevice disk, string label = "", string format = "")
    {
        ArgumentNullException.ThrowIfNull(disk);
        Drive.Blocks = disk;
        MountGeneration = MountGenerations.Next();
        _label = label ?? "";
        _format = format ?? "";
        LastBlock = null;
    }

    /// <summary>
    ///  Disconnects the disk.
    /// </summary>
    /// <returns>The disk, or null when there was none.</returns>
    public MemoryBlockDevice? Eject()
    {
        if (Disk is not { } disk) { return null; }
        Drive.Blocks = null;
        MountGeneration = MountGenerations.Next();
        _label = _format = "";
        LastBlock = null;
        return disk;
    }

    /// <summary>
    ///  Locks or unlocks the disk; a write to a locked one fails with the Data Protect sense key.
    /// </summary>
    /// <param name="writeProtected">Whether it is locked.</param>
    /// <exception cref="InvalidOperationException">There is no disk.</exception>
    public void SetWriteProtected(bool writeProtected) => Loaded.IsWriteProtected = writeProtected;

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        MemoryBlockDevice disk = Loaded;
        if (whole) { disk.MarkSaved(); }
        else { disk.MarkChanged(); }
        _label = label;
        _format = format;
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format) => Insert(
        medium as MemoryBlockDevice
            ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)),
        label,
        format);

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Every block is 0, so the disk has no driver or partitions until a program such as HD SC Setup writes them.
    ///  </para>
    /// </remarks>
    public IMedium CreateBlank(string kind, int? size)
    {
        BlankMedium blank = s_blanks.FirstOrDefault(candidate => candidate.Id == kind)
            ?? throw new ArgumentException($"{Info.Name} makes no {kind} blank.", nameof(kind));

        int megabytes = (blank.Size, size) switch
        {
            (null, null) => int.Parse(kind.AsSpan(0, kind.Length - 2), NumberStyles.None, CultureInfo.InvariantCulture),
            ({ } range, { } chosen) when range.Holds(chosen) => chosen,
            _ => throw new ArgumentException($"A blank {kind} disk is not of size {size}.", nameof(size))
        };

        return new MemoryBlockDevice(new byte[megabytes * BlocksPerMegabyte * 512], isReadOnly: false);
    }

    private MemoryBlockDevice Loaded => Disk ?? throw new InvalidOperationException($"{Info.Name} is empty.");

    private void Touch(uint block, bool isWrite)
    {
        LastBlock = block;
        _isWrite = isWrite;
        _lastTime = _now();
    }
}
