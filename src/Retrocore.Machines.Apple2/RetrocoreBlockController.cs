// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.States;
using Retrocore.Media;

namespace Retrocore.Machines.Apple2;

/// <summary>
///  The Retrocore Block Controller: Retrocore's own ProDOS block device card, for slot 7. An Apple II has it only
///  when it is made with it, holding a disk or empty; it goes in an Apple IIgs whenever slot 7 is free.
/// </summary>
/// <remarks>
///  <para>
///   A disk goes in or comes out while the machine runs, as a ProFile's does: the next block command finds it, or
///   finds the slot empty and answers $2F, device off-line. Its lock refuses writes at once, as ProDOS's
///   write-protected error ($2B), and the slot ROM's capability byte follows it at once; ProDOS reads that byte only
///   as it starts, and does not use its write bit.
///  </para>
/// </remarks>
[Stateful]
public sealed partial class RetrocoreBlockController : IBlockStorage, IMediumSlot, IApple2SlotCard
{
    // A block command shows as reading or writing for a thirtieth of a second, so a view can see it.
    private const ulong ActivityCycles = 1_020_484 / 30;

    // The capability byte's offset in the ROM page.
    private const int CapabilityByte = BlockControllerRom.DeviceInfo - BlockControllerRom.Origin;

    [NotState("Set as the machine is built")]
    private readonly IApple2SlotHost _host;
    [NotState("ROM")]
    private readonly byte[] _rom = new byte[256];
    [NotState("The disk, which the state keeps itself")]
    private IBlockDevice? _disk;
    private byte _error;
    private uint? _lastBlock;
    private bool _lastBlockWrite;
    private bool _written;
    private ulong _lastBlockCycle;

    /// <summary>
    ///  Creates the card, for slot 7.
    /// </summary>
    /// <param name="host">The machine, whose memory the block commands use.</param>
    /// <param name="disk">The disk in it, or null for none.</param>
    internal RetrocoreBlockController(IApple2SlotHost host, IBlockDevice? disk)
    {
        _host = host;
        _disk = disk;
        BuildRom();

        // A device that is not an image, as a test's, stays as it was given; an image's disk goes in and out, as
        // one goes into an empty slot.
        bool media = disk is null or MemoryBlockDevice;
        Info = new()
        {
            Name = "Retrocore Block Controller",
            Description = "ProDOS block device",
            Controller = "Retrocore Block Controller",
            Formats = ["po", "hdv", "2mg", "chd"],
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
    [NotState("The disk, which the state keeps itself")]
    public string Label { get; set; } = "";

    /// <summary>
    ///  Gets or sets the image's format, such as <c>PO</c>.
    /// </summary>
    [NotState("The disk, which the state keeps itself")]
    public string Format { get; set; } = "PO";

    /// <inheritdoc/>
    public string Id => "blockController";

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.BlockStorage;

    /// <inheritdoc/>
    [NotState("Set as the machine is built")]
    public DeviceInfo Info { get; }

    /// <inheritdoc/>
    public MediaState? Media => _disk is { } device
        ? new(Label, Format, device.IsReadOnly, device is MemoryBlockDevice memory ? memory.IsDirty : _written)
        : null;

    /// <inheritdoc/>
    public IMedium? Medium => _disk as IMedium;

    /// <inheritdoc/>
    [NotState("The disk, which the state keeps itself")]
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <summary>
    ///  Gets whether the slot's ROM says the device writes: its capability byte follows the disk's lock at once.
    /// </summary>
    public bool WritesAnnounced => (_rom[CapabilityByte] & BlockControllerRom.CAPABILITY_WRITE) != 0;

    /// <inheritdoc/>
    public DeviceActivity Activity
    {
        get
        {
            if (_lastBlock is null || _host.CycleCount - _lastBlockCycle > ActivityCycles)
            {
                return DeviceActivity.Idle;
            }

            return _lastBlockWrite ? DeviceActivity.Writing : DeviceActivity.Reading;
        }
    }

    /// <inheritdoc/>
    public long BlockCount => _disk?.BlockCount ?? 0;

    /// <inheritdoc/>
    public long? LastBlock => _lastBlock;

    /// <summary>
    ///  Locks or unlocks the image: writes are refused or allowed at once, and the ROM's capability byte says so.
    /// </summary>
    /// <param name="writeProtected">Whether the image is locked.</param>
    /// <exception cref="InvalidOperationException">The slot is empty, or its image cannot be unlocked.</exception>
    public void SetWriteProtected(bool writeProtected)
    {
        if (Medium is not { } medium)
        {
            throw new InvalidOperationException(_disk is null ? $"{Info.Name} is empty." : $"{Info.Name}'s image cannot be unlocked.");
        }

        medium.IsWriteProtected = writeProtected;
        BuildRom();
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

        SetDisk(image);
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
        if (_disk is not null) { MountGeneration = MountGenerations.Next(); }
        SetDisk(disk: null);
        Label = Format = "";
    }

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole = true)
    {
        MemoryBlockDevice image = _disk as MemoryBlockDevice ?? throw new InvalidOperationException($"{Info.Name} cannot be saved.");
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

    /// <summary>
    ///  Gets the disk in the card, or null when there is none.
    /// </summary>
    internal IBlockDevice? Disk => _disk;

    /// <summary>
    ///  Puts a disk in the card, or takes it out, while the machine runs: the next command finds it, or finds the slot
    ///  empty.
    /// </summary>
    /// <param name="disk">The disk, or null to empty the slot.</param>
    internal void SetDisk(IBlockDevice? disk)
    {
        _disk = disk;
        _lastBlock = null;
        _lastBlockWrite = false;
        _written = false;
        BuildRom();
    }

    /// <inheritdoc/>
    byte IApple2SlotCard.ReadPort(int port, byte floatingBus)
    {
        if (port == 0) { Command(); }
        return ((IApple2SlotCard)this).PeekPort(port, floatingBus);
    }

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekPort(int port, byte floatingBus) => port switch
    {
        0 => _error,
        1 => (byte)ReportedBlockCount,
        2 => (byte)(ReportedBlockCount >> 8),
        _ => floatingBus
    };

    /// <inheritdoc/>
    byte IApple2SlotCard.PeekPage(byte offset) => _rom[offset];

    /// <inheritdoc/>
    void IApple2SlotCard.Reset() => BuildRom();

    // The block count the card reports: ProDOS counts blocks in 16 bits, so a 32 MiB image's 65536 is 65535, its last
    // block unused, as on real 32 MiB hard disks.
    private uint ReportedBlockCount => Math.Min(_disk?.BlockCount ?? 0, 0xFFFF);

    // Builds the ROM page, with the capability byte for the disk's lock as it is now. ProDOS reads the byte only as it
    // starts, to install the driver, and does not use its write bit; a write to a locked disk answers $2B, write
    // protected, at once. The byte follows the lock at once for any program that reads it later.
    private void BuildRom()
    {
        BlockControllerRom.Bytes.CopyTo(_rom);
        if (_disk is { IsReadOnly: false }) { _rom[CapabilityByte] |= (byte)BlockControllerRom.CAPABILITY_WRITE; }
    }

    private void Command()
    {
        uint block = (uint)(_host.Peek(0x46) | (_host.Peek(0x47) << 8));
        ushort buffer = (ushort)(_host.Peek(0x44) | (_host.Peek(0x45) << 8));
        byte command = _host.Peek(0x42);
        _error = 0;

        // The device is one volume, drive one; drive two is not there.
        if ((_host.Peek(0x43) & 0x80) != 0)
        {
            _error = 0x28;
            return;
        }

        // An empty slot is a drive with no disk in it: device off-line, as ProDOS Technical Note #21 gives it, which
        // a status, a read and a write all answer.
        if (_disk is null)
        {
            _error = 0x2F;
            return;
        }

        if (command == 0) { return; }
        if (command is not (1 or 2))
        {
            _error = 1;
            return;
        }

        if (block >= _disk.BlockCount)
        {
            _error = 0x27;
            return;
        }

        if (command == 2 && _disk.IsReadOnly)
        {
            _error = 0x2B;
            return;
        }

        _lastBlock = block;
        _lastBlockWrite = command == 2;
        _lastBlockCycle = _host.CycleCount;
        _written |= command == 2;
        Span<byte> bytes = stackalloc byte[512];
        if (command == 1)
        {
            _disk.ReadBlock(block, bytes);
            for (int i = 0; i < bytes.Length; i++) { _host.Write((ushort)(buffer + i), bytes[i]); }
        }
        else
        {
            for (int i = 0; i < bytes.Length; i++) { bytes[i] = _host.Peek((ushort)(buffer + i)); }
            _disk.WriteBlock(block, bytes);
        }
    }

    /// <summary>
    ///  Captures the card's status and its ROM page. The disk's blocks are the media's to capture.
    /// </summary>
    /// <returns>The snapshot.</returns>
    internal Snapshot CaptureState() =>
        new([.. _rom], _error, _lastBlock, _lastBlockWrite, _written, _lastBlockCycle);

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    internal void RestoreState(Snapshot snapshot)
    {
        snapshot.Rom.CopyTo(_rom, 0);
        _error = snapshot.Error;
        _lastBlock = snapshot.LastBlock;
        _lastBlockWrite = snapshot.LastBlockWrite;
        _written = snapshot.Written;
        _lastBlockCycle = snapshot.LastBlockCycle;
    }
}
