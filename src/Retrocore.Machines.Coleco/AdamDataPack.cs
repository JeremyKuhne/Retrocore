// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  A Digital Data Pack: 256K on two tracks of tape, 128 blocks of 1K on each, made from a <c>.ddp</c> image and read
///  back into one.
/// </summary>
/// <remarks>
///  <para>
///   The tracks are laid out as MAME 0.289's <c>adam_cas.cpp</c> (BSD-3-Clause, copyright holder Curt Coder) writes
///   them, in the type HE format (Technical Reference Manual, chapter 3, section 5): 2,753 zero bytes, then 131
///   blocks, the last three copies of places 125-127. Each block is a sync byte ($16), the header (<c>HE</c>, the
///   block's place on the track, its complement, the count $80 and the complement of their sum, $F4), 21 zero bytes,
///   a sync byte, the 1K of data, 21 zero bytes, a sync byte, the data's 16-bit sum (high byte first), 922 bytes of
///   $AA and two zero bytes. The track A (MAME's first channel) holds the image's blocks 128-255; the track B blocks
///   64-127, then 0-63.
///  </para>
///  <para>
///   Reading the pack back decodes the tracks' flux, so what a program wrote is in the image; a block that doesn't
///   decode keeps the image's bytes.
///  </para>
/// </remarks>
public sealed class AdamDataPack : IMedium
{
    /// <summary>
    ///  The size of a <c>.ddp</c> image: 256 blocks of 1K.
    /// </summary>
    public const int ImageSize = 0x40000;

    /// <summary>
    ///  The size of a block.
    /// </summary>
    public const int BlockSize = 0x400;

    /// <summary>
    ///  The kind of the pack's snapshots, whose image is a <c>.ddp</c> image.
    /// </summary>
    public const string SnapshotKind = "ddp";

    private const int BlocksPerTrack = 128;
    private const int LeaderBytes = 2753;
    private const byte Sync = 0x16;

    private readonly byte[] _image;
    private readonly AdamTapeTrack[] _tracks;
    private bool _writeProtected;
    private bool _dirty;

    /// <summary>
    ///  Creates a pack from a <c>.ddp</c> image.
    /// </summary>
    /// <param name="image">The image, 256K.</param>
    /// <exception cref="ArgumentException">The image isn't 256K.</exception>
    public AdamDataPack(ReadOnlySpan<byte> image)
    {
        if (image.Length != ImageSize)
        {
            throw new ArgumentException(
                $"A data pack image is {ImageSize} bytes; this one is {image.Length}.",
                nameof(image));
        }

        _image = image.ToArray();
        bool negative = false;
        _tracks = [Encode(0, ref negative), Encode(1, ref negative)];
    }

    /// <inheritdoc/>
    public long Version { get; private set; }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A pack has no write-protect tab; the lock is the host's, and the drive records nothing on a locked pack. A
    ///   <c>.ddp</c> image doesn't hold the lock, so changing it doesn't make the pack <see cref="IsDirty"/>.
    ///  </para>
    /// </remarks>
    public bool IsWriteProtected
    {
        get => _writeProtected;
        set
        {
            if (value == _writeProtected) { return; }
            _writeProtected = value;
            Version++;
        }
    }

    /// <inheritdoc/>
    public bool IsDirty => _dirty;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The snapshot's image is the pack read back into a <c>.ddp</c> image (<see cref="ToImage"/>).
    ///  </para>
    /// </remarks>
    public MediumSnapshot Snapshot() => new(SnapshotKind, Version, _writeProtected, ToImage());

    /// <inheritdoc/>
    public void MarkSaved() => _dirty = false;

    /// <inheritdoc/>
    public void MarkChanged() => _dirty = true;

    /// <summary>
    ///  Gets a track: 0 is track A, 1 track B.
    /// </summary>
    /// <param name="track">The track.</param>
    /// <returns>The track.</returns>
    internal AdamTapeTrack Track(int track) => _tracks[track];

    /// <summary>
    ///  Records over part of a track: see <see cref="AdamTapeTrack.Write"/>.
    /// </summary>
    /// <param name="track">The track: 0 is track A, 1 track B.</param>
    /// <param name="start">The first place written.</param>
    /// <param name="end">The place after the last written.</param>
    /// <param name="startNegative">Whether the written flux is negative at <paramref name="start"/>.</param>
    /// <param name="changes">The places the written flux changes.</param>
    internal void Write(int track, int start, int end, bool startNegative, IReadOnlyList<int> changes)
    {
        _tracks[track].Write(start, end, startNegative, changes);
        Version++;
        _dirty = true;
    }

    /// <summary>
    ///  Reads the pack into a <c>.ddp</c> image, decoding each block from its track.
    /// </summary>
    /// <returns>The image.</returns>
    public byte[] ToImage()
    {
        byte[] image = (byte[])_image.Clone();
        for (int track = 0; track < 2; track++)
        {
            foreach ((int place, byte[] data) in Decode(_tracks[track]))
            {
                if (place < BlocksPerTrack) { data.CopyTo(image, ImageBlock(track, place) * BlockSize); }
            }
        }

        return image;
    }

    /// <summary>
    ///  Gets the image's block at a place on a track.
    /// </summary>
    /// <param name="track">The track: 0 is track A, 1 track B.</param>
    /// <param name="place">The block's place on the track, from 0; 128-130 are copies of 125-127.</param>
    /// <returns>The block's number in the image.</returns>
    internal static int ImageBlock(int track, int place)
    {
        if (place >= BlocksPerTrack) { place -= 3; }
        return track == 0 ? BlocksPerTrack + place : place < 64 ? 64 + place : place - 64;
    }

    // A track's flux from the image. MAME's first track starts positive, and its second carries on from where the
    // first left off.
    private AdamTapeTrack Encode(int track, ref bool negative)
    {
        AdamTapeEncoder encoder = new(negative);
        for (int index = 0; index < LeaderBytes; index++) { encoder.Byte(0); }
        for (int place = 0; place < BlocksPerTrack + 3; place++)
        {
            ReadOnlySpan<byte> data = _image.AsSpan(ImageBlock(track, place) * BlockSize, BlockSize);
            ReadOnlySpan<byte> header =
                [Sync, 0x48, 0x45, 0x00, (byte)place, 0xFF, (byte)(0xFF - place), 0x00, 0x80, 0xF4];

            foreach (byte value in header) { encoder.Byte(value); }
            for (int index = 0; index < 21; index++) { encoder.Byte(0); }
            encoder.Byte(Sync);
            int sum = 0;
            foreach (byte value in data)
            {
                encoder.Byte(value);
                sum += value;
            }

            for (int index = 0; index < 21; index++) { encoder.Byte(0); }
            encoder.Byte(Sync);
            encoder.Byte((sum >> 8) & 0xFF);
            encoder.Byte(sum & 0xFF);
            for (int index = 0; index < 922; index++) { encoder.Byte(0xAA); }
            encoder.Byte(0);
            encoder.Byte(0);
        }

        AdamTapeTrack result = new(negative, encoder.Changes);
        negative = encoder.Negative;
        return result;
    }

    /// <summary>
    ///  Decodes a track's blocks.
    /// </summary>
    /// <param name="track">The track.</param>
    /// <returns>The blocks that decode, in order: their places and data.</returns>
    internal static List<(int Place, byte[] Data)> Decode(AdamTapeTrack track)
    {
        List<bool> bits = Bits(track.Changes);
        List<(int, byte[])> blocks = [];
        int index = 0;
        while ((index = FindSync(bits, index)) >= 0)
        {
            int at = index + 8;
            if (ReadBytes(bits, at, 9) is not { } header
                || header[0] != 0x48
                || header[1] != 0x45
                || header[3] != (byte)~header[5])
            {
                index++;
                continue;
            }

            int place = header[3];
            at += 9 * 8;
            int data = FindSync(bits, at, 30 * 8);
            if (data < 0) { index = at; continue; }
            at = data + 8;
            if (ReadBytes(bits, at, BlockSize) is not { } bytes) { break; }
            at += BlockSize * 8;
            int sumAt = FindSync(bits, at, 30 * 8);
            if (sumAt < 0 || ReadBytes(bits, sumAt + 8, 2) is not { } sum)
            {
                index = at;
                continue;
            }

            int total = 0;
            foreach (byte value in bytes) { total += value; }
            if (((sum[0] << 8) | sum[1]) == (total & 0xFFFF)) { blocks.Add((place, bytes)); }
            index = sumAt + 24;
        }

        return blocks;
    }

    // The bits a track's flux changes make: a change a cell after the last is a 0, two within one a 1.
    private static List<bool> Bits(IReadOnlyList<int> changes)
    {
        List<bool> bits = [];
        bits.EnsureCapacity(changes.Count);
        int last = 0;
        for (int index = 0; index < changes.Count; index++)
        {
            int length = changes[index] - last;
            if (length > AdamTapeTrack.CellLength * 5 / 2)
            {
                // A gap with no flux changes, where nothing was recorded: the cell before it held a 0, and the cells
                // start again after it.
                bits.Add(item: false);
                last = changes[index];
                continue;
            }

            if (length >= AdamTapeTrack.CellLength * 5 / 7 || index + 1 >= changes.Count)
            {
                bits.Add(item: false);
                last = changes[index];
            }
            else
            {
                bits.Add(item: true);
                last = changes[++index];
            }
        }

        return bits;
    }

    // The first place from a start, within a reach, where the bits read the sync byte.
    private static int FindSync(List<bool> bits, int start, int reach = int.MaxValue)
    {
        int value = 0;
        int end = (int)Math.Min(bits.Count, (long)start + reach + 8);
        for (int index = start; index < end; index++)
        {
            value = ((value << 1) | (bits[index] ? 1 : 0)) & 0xFF;
            if (index - start >= 7 && value == Sync) { return index - 7; }
        }

        return -1;
    }

    // Bytes from a place in the bits, or null past their end.
    private static byte[]? ReadBytes(List<bool> bits, int start, int count)
    {
        if (start + (count * 8) > bits.Count) { return null; }
        byte[] bytes = new byte[count];
        for (int index = 0; index < count * 8; index++)
        {
            if (bits[start + index]) { bytes[index >> 3] |= (byte)(0x80 >> (index & 7)); }
        }

        return bytes;
    }
}
