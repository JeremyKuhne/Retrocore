// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Pc;

/// <summary>
///  A fixed disk drive of an IBM PC or a compatible, as a host sees it: its image's sectors in the order of their
///  cylinders, heads and numbers. Without an image no drive is there.
/// </summary>
/// <remarks>
///  <para>
///   A BIOS knows drives by a table of cylinders and heads; every one has 17 sectors a track. An image is of the entry
///   whose size it has, or the largest one that it has the sectors for, or the first if it is smaller than all. A
///   <see cref="AtFixedDisk"/> can have its image's own shape.
///  </para>
/// </remarks>
public abstract class PcFixedDisk : HardDiskSlot
{
    /// <summary>
    ///  The sectors on a track of every drive in the BIOSes' tables.
    /// </summary>
    public const int SectorsPerTrack = 17;

    private const int SectorSize = 512;
    private const string BlankSuffix = "MB";

    private readonly (int Cylinders, int Heads)[] _table;
    private readonly (int Megabytes, int Entry)[] _blanks;
    private IBlockDevice? _blocks;
    private (int Cylinders, int Heads, int Sectors) _shape;

    /// <summary>
    ///  Creates the place, with no drive.
    /// </summary>
    /// <param name="number">The drive, 0 or 1.</param>
    /// <param name="controller">The adapter's name.</param>
    /// <param name="table">The BIOS's table. The first entry is the smallest.</param>
    /// <param name="blanks">The blanks' megabytes, about a million bytes each, and their entries.</param>
    /// <param name="entryName">What the BIOS or its adapter calls an entry's number.</param>
    /// <param name="clocksPerSecond">The rate of the clock.</param>
    /// <param name="now">Gets the clock.</param>
    /// <param name="others">The other blanks that the place makes.</param>
    private protected PcFixedDisk(
        int number,
        string controller,
        (int Cylinders, int Heads)[] table,
        (int Megabytes, int Entry)[] blanks,
        Func<int, string> entryName,
        ulong clocksPerSecond,
        Func<ulong> now,
        params ReadOnlySpan<BlankMedium> others)
        : base(
            $"hd{number}",
            $"Fixed disk {number}",
            "Fixed disk drive",
            controller,
            [.. Blanks(table, blanks, entryName), .. others],
            clocksPerSecond,
            now)
    {
        _table = table;
        _blanks = blanks;
    }

    /// <summary>
    ///  Gets whether a drive is there.
    /// </summary>
    public bool IsConnected => Entry >= 0;

    /// <summary>
    ///  Gets the drive's cylinders, or 0.
    /// </summary>
    public int Cylinders => _shape.Cylinders;

    /// <summary>
    ///  Gets the drive's heads, or 0.
    /// </summary>
    public int Heads => _shape.Heads;

    /// <summary>
    ///  Gets the sectors on each of the drive's tracks, or 0.
    /// </summary>
    public int Sectors => _shape.Sectors;

    /// <summary>
    ///  Gets the cylinder that the heads are on.
    /// </summary>
    public int Cylinder { get; internal set; }

    /// <summary>
    ///  Gets the drive's place in the BIOS's table, from 0, or -1 when there is no drive.
    /// </summary>
    private protected int Entry { get; private set; } = -1;

    /// <inheritdoc/>
    protected override IBlockDevice? Blocks
    {
        get => _blocks;
        set
        {
            _blocks = value;
            Entry = value is null ? -1 : EntryOf(value.BlockCount);
            _shape = value is null ? default : ShapeOf(value);
            Cylinder = 0;
            OnConnected();
        }
    }

    /// <summary>
    ///  Gets the cylinders, heads and sectors of an image: those of its entry in the BIOS's table.
    /// </summary>
    /// <param name="blocks">The image.</param>
    /// <returns>The shape.</returns>
    private protected virtual (int Cylinders, int Heads, int Sectors) ShapeOf(IBlockDevice blocks) =>
        (_table[Entry].Cylinders, _table[Entry].Heads, SectorsPerTrack);

    /// <summary>
    ///  Called when the drive's image is another.
    /// </summary>
    private protected virtual void OnConnected()
    {
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Every sector is 0. FDISK and FORMAT do the rest.
    ///  </para>
    /// </remarks>
    public override IMedium CreateBlank(string kind, int? size)
    {
        foreach ((int megabytes, int entry) in _blanks)
        {
            if (kind != IdOf(megabytes)) { continue; }
            if (size is not null)
            {
                throw new ArgumentException($"A blank {kind} disk is not of size {size}.", nameof(size));
            }

            return new MemoryBlockDevice(new byte[BlocksOf(_table[entry]) * SectorSize], isReadOnly: false);
        }

        throw new ArgumentException($"{Info.Name} makes no {kind} blank.", nameof(kind));
    }

    /// <summary>
    ///  Finds a sector.
    /// </summary>
    /// <param name="cylinder">Its cylinder.</param>
    /// <param name="head">Its head.</param>
    /// <param name="sector">Its number, from 1.</param>
    /// <returns>Its place in the image, or null when the drive has no such sector.</returns>
    internal uint? Find(int cylinder, int head, int sector)
    {
        if (cylinder >= Cylinders || head >= Heads || sector < 1 || sector > Sectors) { return null; }
        uint block = (uint)((((cylinder * Heads) + head) * Sectors) + sector - 1);
        return block < BlockCount ? block : null;
    }

    /// <summary>
    ///  Reads a sector.
    /// </summary>
    /// <param name="block">Its place in the image.</param>
    /// <param name="data">Where its 512 bytes go.</param>
    internal void Read(uint block, Span<byte> data)
    {
        _blocks?.ReadBlock(block, data);
        Touch(block, isWrite: false);
    }

    /// <summary>
    ///  Writes a sector.
    /// </summary>
    /// <param name="block">Its place in the image.</param>
    /// <param name="data">Its 512 bytes.</param>
    internal void Write(uint block, ReadOnlySpan<byte> data)
    {
        _blocks?.WriteBlock(block, data);
        Touch(block, isWrite: true);
    }

    private static int BlocksOf((int Cylinders, int Heads) entry) => entry.Cylinders * entry.Heads * SectorsPerTrack;

    private static string IdOf(int megabytes) =>
        string.Create(CultureInfo.InvariantCulture, $"{megabytes}{BlankSuffix}");

    // The largest entry that the image has every sector of. The first of two that are as large is the one.
    private int EntryOf(uint blocks)
    {
        int best = 0;
        for (int entry = 1; entry < _table.Length; entry++)
        {
            int size = BlocksOf(_table[entry]);
            if (size <= blocks && size > BlocksOf(_table[best])) { best = entry; }
        }

        return best;
    }

    private static BlankMedium[] Blanks(
        (int Cylinders, int Heads)[] table,
        (int Megabytes, int Entry)[] blanks,
        Func<int, string> entryName)
    {
        return [.. blanks.Select(Blank)];

        BlankMedium Blank((int Megabytes, int Entry) blank)
        {
            (int cylinders, int heads) = table[blank.Entry];
            return new()
            {
                Id = IdOf(blank.Megabytes),
                Label = $"{blank.Megabytes} MB",
                Description = $"{entryName(blank.Entry)}, {cylinders} cylinders and {heads} heads",
                Formats = BlockFormats
            };
        }
    }
}
