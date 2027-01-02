// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.Devices;
using Retrocore.Machines.States;
using Retrocore.Media;

namespace Retrocore.Machines.Chips;

/// <summary>
///  A machine's place for a hard disk, as a host sees it: its image's blocks, with what the host calls it. Without an
///  image no disk is there.
/// </summary>
[Stateful]
public abstract partial class HardDiskSlot : IBlockStorage, IHardDiskSlot, IBlankMediumSource
{
    /// <summary>
    ///  The largest blank disk, in megabytes.
    /// </summary>
    public const int MostBlankMegabytes = 256;

    private const int BlocksPerMegabyte = 2048;

    private static readonly string[] s_saveFormats = ["img", "hda"];

    [NotState("Set as the machine is built")]
    private readonly Func<ulong> _now;
    private readonly ulong _activityClocks;
    [NotState("The disk, which the state keeps itself")]
    private string _label = "";
    [NotState("The disk, which the state keeps itself")]
    private string _format = "";
    private bool _isWrite;
    private ulong _lastTime;

    /// <summary>
    ///  Creates the place, with no disk.
    /// </summary>
    /// <param name="id">The device's id, such as <c>scsi0</c>.</param>
    /// <param name="name">Its name, such as <c>SCSI disk 0</c>.</param>
    /// <param name="description">What it is.</param>
    /// <param name="controller">The controller it is on.</param>
    /// <param name="blanks">The blank disks it makes, such as <see cref="Sizes"/>.</param>
    /// <param name="clocksPerSecond">The rate of <paramref name="now"/>'s clock.</param>
    /// <param name="now">Gets the machine's clock.</param>
    /// <param name="alsoNamed">
    ///  The other extensions that the machine's own software gives images of a disk's blocks, such as <c>po</c>.
    /// </param>
    protected HardDiskSlot(
        string id,
        string name,
        string description,
        string controller,
        BlankMedium[] blanks,
        ulong clocksPerSecond,
        Func<ulong> now,
        params IEnumerable<string> alsoNamed)
    {
        _now = now;
        string[] saveFormats = [.. s_saveFormats, .. alsoNamed];
        _activityClocks = clocksPerSecond / 10;
        Id = id;
        Info = new()
        {
            Name = name,
            Description = description,
            Controller = controller,
            Formats = [.. saveFormats, "chd"],
            SaveFormats = saveFormats,
            Operations = MediaOperations.Insert
                | MediaOperations.Eject
                | MediaOperations.WriteProtect
                | MediaOperations.Save,
            Blanks = blanks
        };
    }

    /// <summary>
    ///  Gets the formats that a new image of a disk's blocks can have.
    /// </summary>
    protected static IReadOnlyList<string> BlockFormats => s_saveFormats;

    /// <summary>
    ///  Gets or sets the blocks that the drive reads and writes, or null for none.
    /// </summary>
    protected abstract IBlockDevice? Blocks { get; set; }

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.BlockStorage;

    /// <inheritdoc/>
    [NotState("Set as the machine is built")]
    public DeviceInfo Info { get; }

    /// <summary>
    ///  Gets the disk's blocks, or null when there is none.
    /// </summary>
    public MemoryBlockDevice? Disk => Blocks as MemoryBlockDevice;

    /// <inheritdoc/>
    public MediaState? Media => Disk is { } disk ? new(_label, _format, disk.IsWriteProtected, disk.IsDirty) : null;

    /// <inheritdoc/>
    public IMedium? Medium => Disk;

    /// <inheritdoc/>
    [NotState("The disk, which the state keeps itself")]
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <inheritdoc/>
    public DeviceActivity Activity => LastBlock is null || _now() - _lastTime > _activityClocks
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
        Blocks = disk;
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
        Blocks = null;
        MountGeneration = MountGenerations.Next();
        _label = _format = "";
        LastBlock = null;
        return disk;
    }

    /// <summary>
    ///  Locks or unlocks the disk; a write to a locked one fails.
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
    ///   Every block is 0, so the disk has no volume, driver or partitions until a program of the machine's writes them,
    ///   such as the Macintosh's HD SC Setup.
    ///  </para>
    /// </remarks>
    public virtual IMedium CreateBlank(string kind, int? size)
    {
        BlankMedium blank = Info.Blanks.FirstOrDefault(candidate => candidate.Id == kind)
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

    /// <summary>
    ///  Notes that the drive has read or written a block, for the host's lights.
    /// </summary>
    /// <param name="block">The block.</param>
    /// <param name="isWrite">Whether it was written.</param>
    protected void Touch(uint block, bool isWrite)
    {
        LastBlock = block;
        _isWrite = isWrite;
        _lastTime = _now();
    }

    /// <summary>
    ///  Gets the blanks of a place that takes a disk of any size: 20 MB, and whole megabytes.
    /// </summary>
    /// <param name="commonSize">What a blank 20 MB disk is, for a host's menu.</param>
    /// <returns>The blanks.</returns>
    protected static BlankMedium[] Sizes(string commonSize) =>
    [
        new()
        {
            Id = "20MB",
            Label = "20 MB",
            Description = commonSize,
            Formats = s_saveFormats
        },
        new()
        {
            Id = "MB",
            Label = "Other size...",
            Description = $"Whole megabytes, from 1 to {MostBlankMegabytes}",
            Formats = s_saveFormats,
            Size = new()
            {
                Unit = "MB",
                Minimum = 1,
                Maximum = MostBlankMegabytes,
                Default = 40
            }
        },
    ];
}
