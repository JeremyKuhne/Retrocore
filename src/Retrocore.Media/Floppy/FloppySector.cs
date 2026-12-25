// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  One sector as a floppy controller sees it: its ID field, recording density, data address mark and data.
/// </summary>
/// <remarks>
///  <para>
///   A sector changes only through its disk's <see cref="FloppyDisk.Write"/>, which counts the change, so a disk
///   knows when it differs from its image.
///  </para>
/// </remarks>
public sealed class FloppySector
{
    /// <summary>
    ///  The bytes that each of <see cref="BlockTimes"/> is for.
    /// </summary>
    public const int BlockLength = 16;

    private readonly byte[] _data;
    private readonly byte? _sizeCode;
    private bool _crcError;
    private bool _hasData = true;
    private int? _weakOffset;
    private ReadOnlyMemory<byte> _randomBits;
    private ReadOnlyMemory<byte> _longData;
    private bool _longCrcError;
    private ReadOnlyMemory<ushort> _blockTimes;
    private int? _readTime;

    /// <summary>
    ///  Creates a sector.
    /// </summary>
    /// <param name="track">The track number in its ID field.</param>
    /// <param name="side">The side number in its ID field.</param>
    /// <param name="sector">The sector number in its ID field.</param>
    /// <param name="data">
    ///  The data, which the sector copies; its length, a power of two from 128 to 16384, is the sector size.
    /// </param>
    /// <param name="doubleDensity">Whether the sector is recorded in double density (MFM).</param>
    /// <param name="dataAddressMark">The data address mark: <c>$FB</c> normal, <c>$F8</c>-<c>$FA</c> deleted.</param>
    /// <exception cref="ArgumentException">The data is not a sector size, or the mark is not a data mark.</exception>
    public FloppySector(byte track, byte side, byte sector, ReadOnlySpan<byte> data, bool doubleDensity, byte dataAddressMark = 0xFB)
    {
        if (data.Length is < 128 or > 16384 || !System.Numerics.BitOperations.IsPow2(data.Length))
        {
            throw new ArgumentException("A sector holds 128, 256, 512 and so on up to 16384 bytes.", nameof(data));
        }

        CheckMark(dataAddressMark);
        Track = track;
        Side = side;
        Sector = sector;
        _data = data.ToArray();
        DoubleDensity = doubleDensity;
        DataAddressMark = dataAddressMark;
    }

    /// <summary>
    ///  Gets the track number in the ID field.
    /// </summary>
    public byte Track { get; }

    /// <summary>
    ///  Gets the side number in the ID field.
    /// </summary>
    public byte Side { get; }

    /// <summary>
    ///  Gets the sector number in the ID field.
    /// </summary>
    public byte Sector { get; }

    /// <summary>
    ///  Gets the sector data.
    /// </summary>
    public ReadOnlySpan<byte> Data => _data;

    /// <summary>
    ///  Gets the ID field's size code: 0 for 128 bytes, 1 for 256, 2 for 512, 3 for 1024, and on to 7 for 16384, as
    ///  the 8271 writes them. Set it for an ID field that says another, whose high bits a controller passes over.
    /// </summary>
    public byte SizeCode
    {
        get => _sizeCode ?? (byte)(System.Numerics.BitOperations.Log2((uint)_data.Length) - 7);
        init => _sizeCode = value;
    }

    /// <summary>
    ///  Gets whether the sector is recorded in double density.
    /// </summary>
    public bool DoubleDensity { get; }

    /// <summary>
    ///  Gets the data address mark.
    /// </summary>
    public byte DataAddressMark { get; private set; }

    /// <summary>
    ///  Gets whether reading the data reports a CRC error.
    /// </summary>
    public bool CrcError
    {
        get => _crcError;
        init => _crcError = value;
    }

    /// <summary>
    ///  Gets where the ID field passes the head, as a fraction of a turn from the index, or null when the image
    ///  doesn't say, as most don't: the track's sectors are then spread evenly.
    /// </summary>
    public double? Angle { get; init; }

    /// <summary>
    ///  Gets whether the ID field reads with a CRC error, so no read or write finds the sector.
    /// </summary>
    public bool IdCrcError { get; init; }

    /// <summary>
    ///  Gets whether the sector has a data field. A read passes over an ID field without one; a write gives it one.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <see cref="Data"/> is zeros when there is none, and gives the size in the ID field.
    ///  </para>
    /// </remarks>
    public bool HasData
    {
        get => _hasData;
        init => _hasData = value;
    }

    /// <summary>
    ///  Gets the first byte of the data that is weakly recorded, and reads differently each time from there to the
    ///  field's end, or null.
    /// </summary>
    public int? WeakOffset
    {
        get => _weakOffset;
        init => _weakOffset = value;
    }

    /// <summary>
    ///  Gets the bits of the data that read as 0 or 1 at random, set in a mask as long as the data, or an empty one when
    ///  all of it reads the same each time.
    /// </summary>
    /// <exception cref="ArgumentException">The mask is not the data's length.</exception>
    public ReadOnlyMemory<byte> RandomBits
    {
        get => _randomBits;
        init => _randomBits = value.IsEmpty || value.Length == _data.Length
            ? value
            : throw new ArgumentException("The mask has a byte for each of the data's.", nameof(value));
    }

    /// <summary>
    ///  Gets the time the data takes to read, in microseconds, or null when it is the density's: a drive that ran slower
    ///  as the sector was recorded leaves one that takes less.
    /// </summary>
    public int? ReadTime
    {
        get => _readTime;
        init => _readTime = value;
    }

    /// <summary>
    ///  Gets the time each 16 bytes of the data take to read, for a sector recorded at a speed that varies, or an empty
    ///  list: one less than its units of 4 microseconds, so that 127 is the usual 512. It goes before
    ///  <see cref="ReadTime"/>.
    /// </summary>
    /// <exception cref="ArgumentException">There isn't a time for each 16 bytes.</exception>
    public ReadOnlyMemory<ushort> BlockTimes
    {
        get => _blockTimes;
        init => _blockTimes = value.IsEmpty || value.Length == _data.Length / BlockLength
            ? value
            : throw new ArgumentException($"There is a time for each {BlockLength} bytes.", nameof(value));
    }

    /// <summary>
    ///  Gets the data as a µPD765 reads it, which goes by all three low bits of <see cref="SizeCode"/>, or an empty list
    ///  when that is <see cref="Data"/>. A WD1772 goes by two, so <see cref="Data"/> has up to 1024 bytes. A field said to be
    ///  longer than the track goes on over the track's start.
    /// </summary>
    public ReadOnlyMemory<byte> LongData
    {
        get => _longData;
        init => _longData = value;
    }

    /// <summary>
    ///  Gets whether reading <see cref="LongData"/> reports a CRC error.
    /// </summary>
    public bool LongCrcError
    {
        get => _longCrcError;
        init => _longCrcError = value;
    }

    /// <summary>
    ///  Puts back what a snapshot kept of the sector's <see cref="LongData"/>.
    /// </summary>
    /// <param name="data">The data.</param>
    /// <param name="crcError">Whether reading it reports a CRC error.</param>
    internal void RestoreLongData(ReadOnlyMemory<byte> data, bool crcError)
    {
        _longData = data;
        _longCrcError = crcError;
    }

    /// <summary>
    ///  Writes the data field: new data and mark, recorded with a good CRC unless the write was cut short.
    /// </summary>
    /// <param name="data">The data, the sector's size.</param>
    /// <param name="dataAddressMark">The data address mark.</param>
    /// <param name="crcError">Whether the field was left without its CRC.</param>
    internal void Overwrite(ReadOnlySpan<byte> data, byte dataAddressMark, bool crcError = false)
    {
        if (data.Length != _data.Length)
        {
            throw new ArgumentException($"The sector holds {_data.Length} bytes.", nameof(data));
        }

        CheckMark(dataAddressMark);
        data.CopyTo(_data);
        DataAddressMark = dataAddressMark;
        _crcError = crcError;
        _hasData = true;
        _weakOffset = null;
        _randomBits = default;
        _longData = default;
        _longCrcError = false;
        _blockTimes = default;
        _readTime = null;
    }

    private static void CheckMark(byte dataAddressMark)
    {
        if (dataAddressMark is < 0xF8 or > 0xFB)
        {
            throw new ArgumentException("A data address mark is $F8 to $FB.", nameof(dataAddressMark));
        }
    }
}
