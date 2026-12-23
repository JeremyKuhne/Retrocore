// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Diagnostics.CodeAnalysis;
using Retrocore.Media;

namespace Retrocore.Machines.Chips;

/// <summary>
///  An ST506 hard disk drive on an <see cref="Hdc9234"/>, with an image of its sectors in the order of their cylinders,
///  heads and numbers from 0.
/// </summary>
/// <remarks>
///  <para>
///   The image has the sectors' data alone, so every track's ID fields are the ones its place calls for, with no bad
///   sectors, and a format can only fill the sectors of a track it gives those same numbers. The sectors pass the head
///   three places apart from one number to the next, the interleave Myarc's manual calls right for most drives; an image
///   holds none.
///  </para>
///  <para>
///   The disk turns at 3600 rpm. The heads take 3 ms to settle and 0.3 ms for each cylinder they cross, which makes the
///   average seek, a third of a common 615-cylinder drive's stroke, about 65 ms, a common drive's in the same manual.
///  </para>
/// </remarks>
public sealed class St506Drive : IHdc9234Drive
{
    private const int BlockSize = 512;
    private const int Interleave = 3;
    private const long SettleTicks = 3 * Hdc9234.ClockHz / 1000;
    private const long CylinderTicks = 3 * Hdc9234.ClockHz / 10_000;

    private MemoryBlockDevice? _blocks;
    private long _settling;

    // The last sector read, whose bytes Read gives.
    private readonly byte[] _block = new byte[BlockSize];

    /// <summary>
    ///  Gets the sectors' size in bytes.
    /// </summary>
    public const int SectorSize = 256;

    /// <summary>
    ///  Gets the disk's image, or null when the drive isn't there.
    /// </summary>
    public MemoryBlockDevice? Blocks => _blocks;

    /// <summary>
    ///  Gets the disk's cylinders, heads and sectors a track.
    /// </summary>
    public (int Cylinders, int Heads, int Sectors) Geometry { get; private set; }

    /// <summary>
    ///  Gets the cylinder the heads are on.
    /// </summary>
    public int Cylinder { get; private set; }

    /// <summary>
    ///  Gets the last sector read or written, counted from the disk's first, or null before one is.
    /// </summary>
    public long? LastSector { get; private set; }

    /// <summary>
    ///  Connects a disk, with its heads on cylinder 0, or takes the drive away.
    /// </summary>
    /// <param name="blocks">The disk's image, or null.</param>
    /// <param name="geometry">Its cylinders, up to 2048, its heads, up to 16, and its sectors a track.</param>
    /// <exception cref="ArgumentOutOfRangeException">The geometry is not one the controller's ID fields hold.</exception>
    public void Connect(MemoryBlockDevice? blocks, (int Cylinders, int Heads, int Sectors) geometry)
    {
        if (blocks is not null
            && geometry is not (Cylinders: > 0 and <= 2048, Heads: > 0 and <= 16, Sectors: > 0 and <= 256))
        {
            throw new ArgumentOutOfRangeException(nameof(geometry), geometry, "The controller has no such disk.");
        }

        _blocks = blocks;
        Geometry = blocks is null ? default : geometry;
        Cylinder = 0;
        LastSector = null;
        _settling = 0;
    }

    /// <summary>
    ///  Runs the drive.
    /// </summary>
    /// <param name="ticks">The controller's clocks.</param>
    public void Advance(long ticks) => _settling = Math.Max(0, _settling - ticks);

    /// <inheritdoc/>
    [MemberNotNullWhen(true, nameof(_blocks))]
    public bool IsReady => _blocks is not null;

    /// <inheritdoc/>
    public bool IsTrackZero => IsReady && Cylinder == 0;

    /// <inheritdoc/>
    public bool IsWriteProtected => _blocks?.IsWriteProtected == true;

    /// <inheritdoc/>
    public bool IsSeekComplete => IsReady && _settling == 0;

    /// <inheritdoc/>
    public int RotationsPerMinute => 3600;

    /// <inheritdoc/>
    public void Step(bool inward)
    {
        if (!IsReady)
        {
            return;
        }

        int cylinder = Math.Clamp(Cylinder + (inward ? 1 : -1), 0, Geometry.Cylinders - 1);
        if (cylinder != Cylinder)
        {
            Cylinder = cylinder;
            _settling = Math.Max(_settling, SettleTicks) + CylinderTicks;
        }
    }

    /// <inheritdoc/>
    public IReadOnlyList<Hdc9234Sector> Sectors(int head, bool singleDensity)
    {
        if (!IsReady || singleDensity || head >= Geometry.Heads)
        {
            return [];
        }

        // Each number goes three places on from the last, or in the next free one.
        int count = Geometry.Sectors;
        int[] numbers = new int[count];
        Array.Fill(numbers, -1);
        int place = 0;
        for (int number = 0; number < count; number++)
        {
            while (numbers[place] >= 0)
            {
                place = (place + 1) % count;
            }

            numbers[place] = number;
            place = (place + Interleave) % count;
        }

        byte headByte = (byte)(((Cylinder >> 4) & 0x70) | head);
        Hdc9234Sector[] sectors = new Hdc9234Sector[count];
        for (int index = 0; index < count; index++)
        {
            int number = numbers[index];
            bool exists = Offset(head, number) + SectorSize <= (long)_blocks.BlockCount * BlockSize;
            sectors[index] = new((byte)Cylinder, headByte, (byte)number, SizeCode: 1, exists ? SectorSize : 0)
            {
                Ident = IdentOf(Cylinder),
                Index = number
            };
        }

        return sectors;
    }

    /// <inheritdoc/>
    public ReadOnlySpan<byte> Read(int head, Hdc9234Sector sector)
    {
        if (!Find(head, sector, out uint block, out int start))
        {
            return [];
        }

        return _block.AsSpan(start, SectorSize);
    }

    /// <inheritdoc/>
    public void Write(int head, Hdc9234Sector sector, ReadOnlySpan<byte> data, bool deleted)
    {
        if (Find(head, sector, out uint block, out int start))
        {
            data[..Math.Min(data.Length, SectorSize)].CopyTo(_block.AsSpan(start));
            _blocks?.WriteBlock(block, _block);
        }
    }

    /// <inheritdoc/>
    public void Format(int head, bool singleDensity, IReadOnlyList<Hdc9234Sector> sectors, byte fill)
    {
        if (!IsReady || singleDensity || head >= Geometry.Heads)
        {
            return;
        }

        byte[] data = new byte[SectorSize];
        data.AsSpan().Fill(fill);
        foreach (Hdc9234Sector sector in sectors)
        {
            if (sector.Sector < Geometry.Sectors && sector.Length == SectorSize)
            {
                Write(head, sector with { Index = sector.Sector }, data, deleted: false);
            }
        }
    }

    // The ident byte tells a cylinder's bits 8 and 9.
    private static byte IdentOf(int cylinder) => ((cylinder >> 8) & 3) switch
    {
        0 => 0xFE,
        1 => 0xFF,
        2 => 0xFC,
        _ => 0xFD
    };

    private long Offset(int head, int sector) =>
        ((((long)Cylinder * Geometry.Heads) + head) * Geometry.Sectors + sector) * SectorSize;

    // Reads the 512-byte block a sector is half of.
    private bool Find(int head, Hdc9234Sector sector, out uint block, out int start)
    {
        long offset = Offset(head, sector.Index);
        block = (uint)(offset / BlockSize);
        start = (int)(offset % BlockSize);
        if (!IsReady || block >= _blocks.BlockCount)
        {
            return false;
        }

        _blocks.ReadBlock(block, _block);
        LastSector = offset / SectorSize;
        return true;
    }
}
