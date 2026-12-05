// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The Retrocore Block Controller: Retrocore's own ProDOS block device card in slot 7, installed when the machine is
///  made with a disk for it, or asked to have it empty.
/// </summary>
/// <remarks>
///  <para>
///   A disk goes in or comes out while the machine runs, as a ProFile's does: the next block command finds it, or
///   finds the slot empty and answers $2F, device off-line. Its lock refuses writes at once, as ProDOS's
///   write-protected error ($2B), and the slot ROM's capability byte follows it at once; ProDOS reads that byte only
///   as it starts, and does not use its write bit.
///  </para>
/// </remarks>
public sealed class RetrocoreBlockController : IBlockStorage, IMediumSlot
{
    // A block command shows as reading or writing for a thirtieth of a second, so a view can see it.
    private const ulong ActivityCycles = 1_020_484 / 30;

    private readonly Apple2Bus _bus;

    /// <summary>
    ///  Creates the device.
    /// </summary>
    /// <param name="bus">The bus, whose slot 7 holds the device.</param>
    internal RetrocoreBlockController(Apple2Bus bus)
    {
        _bus = bus;

        // A device that is not an image, as a test's, stays as it was given; an image's disk goes in and out, as
        // one goes into an empty slot.
        bool media = bus.BlockDevice is null or MemoryBlockDevice;
        Info = new()
        {
            Name = "Retrocore Block Controller",
            Description = "ProDOS block device",
            Controller = "Retrocore Block Controller",
            Formats = ["po", "hdv", "2mg"],
            SaveFormats = media ? ["po", "hdv", "2mg"] : [],
            Operations = media
                ? MediaOperations.Insert | MediaOperations.Eject | MediaOperations.WriteProtect | MediaOperations.Save
                : MediaOperations.None
        };
    }

    /// <summary>
    ///  The most blocks a disk can have: ProDOS counts blocks in 16 bits.
    /// </summary>
    public const int MaximumBlocks = 65535;

    /// <summary>
    ///  Gets or sets what the host calls the device's image, such as its path.
    /// </summary>
    public string Label { get; set; } = "";

    /// <summary>
    ///  Gets or sets the image's format, such as <c>PO</c>.
    /// </summary>
    public string Format { get; set; } = "PO";

    /// <inheritdoc/>
    public string Id => "blockController";

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.BlockStorage;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <inheritdoc/>
    public MediaState? Media => _bus.BlockDevice is { } device
        ? new(Label, Format, device.IsReadOnly, device is MemoryBlockDevice memory ? memory.IsDirty : _bus.BlockWritten)
        : null;

    /// <inheritdoc/>
    public IMedium? Medium => _bus.BlockDevice as IMedium;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <summary>
    ///  Gets whether the slot's ROM says the device writes: its capability byte follows the disk's lock at once.
    /// </summary>
    public bool WritesAnnounced => _bus.BlockWritesAnnounced;

    /// <inheritdoc/>
    public DeviceActivity Activity
    {
        get
        {
            (uint? block, bool write, ulong cycle) = _bus.LastBlockAccess;
            if (block is null || _bus.CycleCount - cycle > ActivityCycles) { return DeviceActivity.Idle; }
            return write ? DeviceActivity.Writing : DeviceActivity.Reading;
        }
    }

    /// <inheritdoc/>
    public long BlockCount => _bus.BlockDevice?.BlockCount ?? 0;

    /// <inheritdoc/>
    public long? LastBlock => _bus.LastBlockAccess.Block;

    /// <summary>
    ///  Locks or unlocks the image: writes are refused or allowed at once, and the ROM's capability byte says so.
    /// </summary>
    /// <param name="writeProtected">Whether the image is locked.</param>
    /// <exception cref="InvalidOperationException">The slot is empty, or its image cannot be unlocked.</exception>
    public void SetWriteProtected(bool writeProtected)
    {
        if (Medium is not { } medium)
        {
            throw new InvalidOperationException(_bus.BlockDevice is null ? $"{Info.Name} is empty." : $"{Info.Name}'s image cannot be unlocked.");
        }

        medium.IsWriteProtected = writeProtected;
        _bus.RefreshBlockControllerRom();
    }

    /// <summary>
    ///  Puts an image in the slot, in place of any there, while the machine runs or before it starts.
    /// </summary>
    /// <param name="image">The blocks, at most <see cref="MaximumBlocks"/>.</param>
    /// <param name="label">What the host calls the image, such as its path.</param>
    /// <param name="format">The image's format, such as <c>PO</c>.</param>
    /// <exception cref="ArgumentException">The image is too large.</exception>
    /// <exception cref="InvalidOperationException">
    ///  The device takes no images: it was given one that is not.
    /// </exception>
    public void Insert(MemoryBlockDevice image, string label, string format)
    {
        ArgumentNullException.ThrowIfNull(image);
        ThrowIfFixed();
        if (image.BlockCount > MaximumBlocks)
        {
            throw new ArgumentException($"{Info.Name} holds at most {MaximumBlocks} blocks.", nameof(image));
        }

        _bus.SetBlockDevice(image);
        MountGeneration = MountGenerations.Next();
        Label = label ?? "";
        Format = format ?? "";
    }

    /// <summary>
    ///  Takes the image out, leaving the slot empty: a block command then answers $2F, device off-line.
    /// </summary>
    /// <exception cref="InvalidOperationException">
    ///  The device takes no images: it was given one that is not.
    /// </exception>
    public void Eject()
    {
        ThrowIfFixed();
        if (_bus.BlockDevice is not null) { MountGeneration = MountGenerations.Next(); }
        _bus.SetBlockDevice(disk: null);
        Label = Format = "";
    }

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole = true)
    {
        MemoryBlockDevice image = _bus.BlockDevice as MemoryBlockDevice ?? throw new InvalidOperationException($"{Info.Name} cannot be saved.");
        if (whole)
        {
            image.MarkSaved();
        }
        else
        {
            image.MarkChanged();
        }

        Label = label;
        Format = format;
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format) =>
        Insert(medium as MemoryBlockDevice ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)), label, format);

    /// <inheritdoc/>
    public IMedium? Unmount()
    {
        IMedium? medium = Medium;
        Eject();
        return medium;
    }

    // A device given that is not an image is the machine's, as built, as before disks could go in and out.
    private void ThrowIfFixed()
    {
        if (!Info.Operations.HasFlag(MediaOperations.Insert))
        {
            throw new InvalidOperationException($"{Info.Name}'s device is fixed when the machine is built.");
        }
    }
}
