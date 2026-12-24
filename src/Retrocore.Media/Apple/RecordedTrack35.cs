// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  One side of a <see cref="RecordedDisk35"/>'s track: a revolution of cells, each with a flux transition or without.
/// </summary>
/// <remarks>
///  <para>
///   Most tracks are the disk's own bits. A flux track is the times between its transitions instead, a byte for each in
///   units of 125 nanoseconds, where 255 adds to the next [WOZ 2.1, "TRKS Chunk"]. It is given here as cells of that
///   unit, so a drive turns both alike.
///  </para>
/// </remarks>
public sealed class RecordedTrack35
{
    private const byte Longer = 255;

    // The longest a turn of a flux track may take, 400 milliseconds, over twice the 152 of the slowest, at 394 rpm.
    private const int MaximumTicks = 3_200_000;

    private readonly DiskTrack? _bits;
    private readonly byte[] _flux = [];
    private DiskTrack? _ticks;

    /// <summary>
    ///  Makes a track of the disk's bits.
    /// </summary>
    /// <param name="bits">The bits, most significant bit of each byte first.</param>
    /// <param name="bitCount">How many there are.</param>
    public RecordedTrack35(ReadOnlySpan<byte> bits, int bitCount) => _bits = new(bits, bitCount);

    /// <summary>
    ///  Makes a flux track.
    /// </summary>
    /// <param name="flux">The times between the transitions, as the file has them.</param>
    /// <exception cref="InvalidDataException">The times add up to nothing, or to more than a turn.</exception>
    public RecordedTrack35(ReadOnlySpan<byte> flux)
    {
        _flux = flux.ToArray();
        if (!flux.ContainsAnyExcept((byte)0)) { throw new InvalidDataException("A flux track has no time in it."); }
        long length = 0;
        foreach (byte value in flux) { length += value; }
        if (length > MaximumTicks) { throw new InvalidDataException("A flux track is longer than a turn of a disk."); }
    }

    /// <summary>
    ///  Gets whether it is the times between transitions, rather than bits.
    /// </summary>
    public bool IsFlux => _bits is null;

    /// <summary>
    ///  Gets the times of a flux track, as the file has them, or nothing for a track of bits.
    /// </summary>
    public ReadOnlySpan<byte> Flux => _flux;

    /// <summary>
    ///  Gets the cells of a revolution: the disk's bits, or for a flux track 125 nanoseconds each.
    /// </summary>
    public DiskTrack Cells => _bits ?? (_ticks ??= Ticks(_flux));

    /// <summary>
    ///  Gets the track as bits. The transitions of a flux track go in the nearest cell to each, counted from the one before,
    ///  as a controller reads them.
    /// </summary>
    /// <param name="cellTicks">How long a bit is, in units of 125 nanoseconds.</param>
    /// <returns>The bits.</returns>
    public DiskTrack Bits(int cellTicks)
    {
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(cellTicks);
        if (_bits is { } bits) { return bits; }
        List<int> cells = [];
        int count = 0;
        int time = 0;
        foreach (byte value in _flux)
        {
            time += value;
            if (value == Longer) { continue; }
            count += Math.Max(1, (time + (cellTicks / 2)) / cellTicks);
            cells.Add(count - 1);
            time = 0;
        }

        // What is after the last transition goes on to the first.
        count = Math.Max(1, count + ((time + (cellTicks / 2)) / cellTicks));
        byte[] packed = new byte[(count + 7) / 8];
        foreach (int cell in cells) { packed[cell >> 3] |= (byte)(0x80 >> (cell & 7)); }
        return new(packed, count);
    }

    /// <summary>
    ///  Gets whether another track is the same, transition for transition.
    /// </summary>
    /// <param name="other">The other track, or null for one with nothing recorded.</param>
    /// <returns>Whether it is.</returns>
    public bool Matches(RecordedTrack35? other) => other is not null
        && IsFlux == other.IsFlux
        && _flux.AsSpan().SequenceEqual(other._flux)
        && (_bits?.BitCount == other._bits?.BitCount)
        && (_bits is null ? [] : _bits.Bits).SequenceEqual(other._bits is null ? [] : other._bits.Bits);

    /// <summary>
    ///  Copies the track, so that writing either leaves the other.
    /// </summary>
    /// <returns>The copy.</returns>
    public RecordedTrack35 Copy() => _bits is { } bits ? new(bits.Bits, bits.BitCount) : new(_flux);

    private static DiskTrack Ticks(ReadOnlySpan<byte> flux)
    {
        int length = 0;
        foreach (byte value in flux) { length += value; }
        byte[] packed = new byte[(length + 7) / 8];
        int at = 0;
        foreach (byte value in flux)
        {
            at += value;
            if (value == Longer || at == 0) { continue; }
            packed[(at - 1) >> 3] |= (byte)(0x80 >> ((at - 1) & 7));
        }

        return new(packed, length);
    }
}
