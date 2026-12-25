// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Pc;

/// <summary>
///  A fixed disk drive of the IBM Personal Computer AT, as a host sees it: its image's sectors in the order of their
///  cylinders, heads and numbers. Without an image no drive is there.
/// </summary>
/// <remarks>
///  <para>
///   The BIOS knows drives by a type of its table, which gives their cylinders and heads; every one has 17 sectors a
///   track. An image is of the type whose size it has, or the largest type that it has the sectors for, or type 1
///   if it is smaller than all.
///  </para>
///  <para>
///   Connecting a drive writes its type to the battery's memory, as IBM's Setup would, and the BIOS uses it from the
///   next start.
///  </para>
/// </remarks>
public sealed class AtFixedDisk : HardDiskSlot
{
    /// <summary>
    ///  The sectors on a track.
    /// </summary>
    public const int SectorsPerTrack = 17;

    private const int SectorSize = 512;
    private const string BlankSuffix = "MB";

    // The cylinders and heads of types 1 to 14 in the BIOS's table, from the Technical Reference.
    private static readonly (int Cylinders, int Heads)[] s_types =
    [
        (306, 4), (615, 4), (615, 6), (940, 8), (940, 6), (615, 4), (462, 8),
        (733, 5), (900, 15), (820, 3), (855, 5), (855, 7), (306, 8), (733, 7)
    ];

    // The blanks' megabytes, about a million bytes each, and their types.
    private static readonly (int Megabytes, int Type)[] s_blanks = [(10, 1), (20, 2), (30, 8), (44, 14), (117, 9)];

    private readonly Action<AtFixedDisk> _connected;
    private IBlockDevice? _blocks;

    /// <summary>
    ///  Creates the place, with no drive.
    /// </summary>
    /// <param name="number">The drive, 0 or 1.</param>
    /// <param name="now">Gets the clock of <see cref="PcTiming"/>.</param>
    /// <param name="connected">What to do with the drive when its image is another.</param>
    internal AtFixedDisk(int number, Func<ulong> now, Action<AtFixedDisk> connected)
        : base(
            $"hd{number}",
            $"Fixed disk {number}",
            "Fixed disk drive",
            "Fixed Disk and Diskette Drive Adapter",
            Blanks(),
            PcTiming.ClockHertz,
            now) => _connected = connected;

    /// <summary>
    ///  Gets the drive's type in the BIOS's table, or 0 when there is no drive.
    /// </summary>
    public int Type { get; private set; }

    /// <summary>
    ///  Gets the drive's cylinders, or 0.
    /// </summary>
    public int Cylinders => Type == 0 ? 0 : s_types[Type - 1].Cylinders;

    /// <summary>
    ///  Gets the drive's heads, or 0.
    /// </summary>
    public int Heads => Type == 0 ? 0 : s_types[Type - 1].Heads;

    /// <summary>
    ///  Gets the cylinder that the heads are on.
    /// </summary>
    public int Cylinder { get; internal set; }

    /// <inheritdoc/>
    protected override IBlockDevice? Blocks
    {
        get => _blocks;
        set
        {
            _blocks = value;
            Type = value is null ? 0 : TypeOf(value.BlockCount);
            Cylinder = 0;
            _connected(this);
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Every sector is 0, as after the diagnostics' format. FDISK and FORMAT do the rest.
    ///  </para>
    /// </remarks>
    public override IMedium CreateBlank(string kind, int? size)
    {
        foreach ((int megabytes, int type) in s_blanks)
        {
            if (kind != IdOf(megabytes)) { continue; }
            if (size is not null)
            {
                throw new ArgumentException($"A blank {kind} disk is not of size {size}.", nameof(size));
            }

            return new MemoryBlockDevice(new byte[BlocksOf(type) * SectorSize], isReadOnly: false);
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
        if (cylinder >= Cylinders || head >= Heads || sector is < 1 or > SectorsPerTrack) { return null; }
        uint block = (uint)((((cylinder * Heads) + head) * SectorsPerTrack) + sector - 1);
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

    private static int BlocksOf(int type) =>
        s_types[type - 1].Cylinders * s_types[type - 1].Heads * SectorsPerTrack;

    private static string IdOf(int megabytes) =>
        string.Create(CultureInfo.InvariantCulture, $"{megabytes}{BlankSuffix}");

    // The largest type that the image has every sector of. The first of two that are as large is the one.
    private static int TypeOf(uint blocks)
    {
        int best = 1;
        for (int type = 2; type <= s_types.Length; type++)
        {
            int size = BlocksOf(type);
            if (size <= blocks && size > BlocksOf(best)) { best = type; }
        }

        return best;
    }

    private static BlankMedium[] Blanks() =>
    [
        .. s_blanks.Select(blank => new BlankMedium
        {
            Id = IdOf(blank.Megabytes),
            Label = $"{blank.Megabytes} MB",
            Description = $"The BIOS's type {blank.Type}, {s_types[blank.Type - 1].Cylinders} cylinders and "
                + $"{s_types[blank.Type - 1].Heads} heads",
            Formats = BlockFormats
        })
    ];
}
