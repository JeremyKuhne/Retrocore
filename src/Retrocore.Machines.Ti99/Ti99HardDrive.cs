// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  A place for a hard disk drive on Myarc's Hard and Floppy Disk Controller, as a host sees it: its image, with what
///  the host calls it. Without an image no drive answers there.
/// </summary>
public sealed class Ti99HardDrive : IBlockStorage, IHardDiskSlot, IBlankMediumSource
{
    private static readonly string[] s_formats = ["img", "chd"];
    private static readonly string[] s_saveFormats = ["img"];

    // The manual's common drives: 5, 10 and 20 megabytes, of 4 heads and 32 sectors a track.
    private static readonly (string Id, string Label, int Cylinders)[] s_blanks =
    [
        ("5MB", "5 MB", 153),
        ("10MB", "10 MB", 306),
        ("20MB", "20 MB", 615)
    ];

    private readonly Hdc9234 _controller;
    private readonly int _select;
    private string _label = "";
    private string _format = "";

    /// <summary>
    ///  Creates the place, with no disk.
    /// </summary>
    /// <param name="controller">The controller.</param>
    /// <param name="select">The controller's drive select the drive is on, 1-3, which is also its number.</param>
    internal Ti99HardDrive(Hdc9234 controller, int select)
    {
        _controller = controller;
        _select = select;
        Id = $"wds{select}";
        Info = new()
        {
            Name = $"WDS{select}",
            ShortName = $"WDS{select}",
            Description = "ST506 hard disk drive",
            Controller = $"HDC9234 on Myarc's Hard and Floppy Disk Controller, connector J{select + 2}",
            Formats = s_formats,
            SaveFormats = s_saveFormats,
            Operations = MediaOperations.Insert
                | MediaOperations.Eject
                | MediaOperations.WriteProtect
                | MediaOperations.Save,
            Blanks =
            [
                .. s_blanks.Select(blank => new BlankMedium
                {
                    Id = blank.Id,
                    Label = blank.Label,
                    Description = $"Formatted, {blank.Cylinders} cylinders and 4 heads",
                    Formats = s_saveFormats
                })
            ]
        };
    }

    /// <summary>
    ///  Gets the drive.
    /// </summary>
    public St506Drive Drive { get; } = new();

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.BlockStorage;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <inheritdoc/>
    public MemoryBlockDevice? Disk => Drive.Blocks;

    /// <inheritdoc/>
    public MediaState? Media => Disk is { } disk ? new(_label, _format, disk.IsWriteProtected, disk.IsDirty) : null;

    /// <inheritdoc/>
    public IMedium? Medium => Disk;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <inheritdoc/>
    public DeviceActivity Activity =>
        _controller.SelectedDrive == _select ? _controller.Activity : DeviceActivity.Idle;

    /// <summary>
    ///  Gets the 256-byte sectors the disk holds, or 0 when there is none.
    /// </summary>
    public long BlockCount => (Disk?.BlockCount ?? 0) * 2L;

    /// <summary>
    ///  Gets the sector last read or written, or null before the first.
    /// </summary>
    public long? LastBlock => Drive.LastSector;

    /// <summary>
    ///  Connects a disk, in place of any there, with the geometry its volume information block gives.
    /// </summary>
    /// <param name="disk">Its blocks.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image's format, such as <c>IMG</c>.</param>
    /// <exception cref="InvalidDataException">The disk is larger than the controller takes.</exception>
    public void Insert(MemoryBlockDevice disk, string label = "", string format = "")
    {
        ArgumentNullException.ThrowIfNull(disk);
        byte[] image = new byte[(int)disk.BlockCount * 512];
        for (uint block = 0; block < disk.BlockCount; block++)
        {
            disk.ReadBlock(block, image.AsSpan((int)block * 512, 512));
        }

        Drive.Connect(disk, Ti99HardDisk.Geometry(image));
        MountGeneration = MountGenerations.Next();
        _label = label ?? "";
        _format = format ?? "";
    }

    /// <inheritdoc/>
    public MemoryBlockDevice? Eject()
    {
        if (Disk is not { } disk)
        {
            return null;
        }

        Drive.Connect(blocks: null, geometry: default);
        MountGeneration = MountGenerations.Next();
        _label = _format = "";
        return disk;
    }

    /// <inheritdoc/>
    public void SetWriteProtected(bool writeProtected) => Loaded.IsWriteProtected = writeProtected;

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        MemoryBlockDevice disk = Loaded;
        if (whole)
        {
            disk.MarkSaved();
        }
        else
        {
            disk.MarkChanged();
        }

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
    ///   The disk is formatted, with no files: the card's DSR ROM has no hard disk format, which Myarc's disk manager
    ///   brought.
    ///  </para>
    /// </remarks>
    public IMedium CreateBlank(string kind, int? size)
    {
        (string? id, _, int cylinders) = s_blanks.FirstOrDefault(blank => blank.Id == kind);
        if (id is null)
        {
            throw new ArgumentException($"{Info.Name} makes no {kind} blank.", nameof(kind));
        }

        if (size is { } chosen)
        {
            throw new ArgumentException(
                string.Create(CultureInfo.InvariantCulture, $"A blank {kind} disk is not of size {chosen}."),
                nameof(size));
        }

        return new MemoryBlockDevice(Ti99HardDisk.CreateBlank(cylinders, Info.Name), isReadOnly: false);
    }

    private MemoryBlockDevice Loaded => Disk ?? throw new InvalidOperationException($"{Info.Name} is empty.");
}
