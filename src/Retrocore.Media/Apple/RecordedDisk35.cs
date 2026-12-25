// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media;

/// <summary>
///  A 3.5-inch disk as the bits on its tracks, which a WOZ image has for an Apple II's disk and a MOOF image for a
///  Macintosh's. It holds what a disk of sectors cannot, such as a copy-protected disk's own marks and gaps.
/// </summary>
/// <remarks>
///  <para>
///   Both files are chunks after a 12-byte header: INFO, which says what disk it is, TMAP, which track each side of each
///   of the 80 tracks has, TRKS with the tracks, and an optional FLUX, another TMAP for the tracks kept as the times
///   between transitions. The two differ in their signatures and in INFO's fields. Every chunk not used here is kept,
///   and what INFO says of the disk, except for its lock and the places of the tracks, which are written anew.
///  </para>
///  <para>
///   Only WOZ 2 is read: a WOZ 1 track has room for 53,168 bits, less than an outer track of these disks. A MOOF of a
///   Lisa's Twiggy disk is not one of these.
///  </para>
///  <para>
///   Two sides of tracks that share one in the file, which no real disk has, part when one of them is written.
///  </para>
///  <para>
///   References: <em>WOZ Disk Image Reference 2.1</em> (<see href="https://applesaucefdc.com/woz/reference2/"/>) and
///   <em>MOOF Disk Image Reference 1.0</em> (<see href="https://applesaucefdc.com/moof-reference/"/>), John K. Morris.
///  </para>
/// </remarks>
public sealed class RecordedDisk35 : IImageLock
{
    /// <summary>
    ///  The <see cref="MediumSnapshot.Kind"/> of the snapshot of a disk from a WOZ image, another one.
    /// </summary>
    public const string WozSnapshotKind = "woz35";

    /// <summary>
    ///  The <see cref="MediumSnapshot.Kind"/> of the snapshot of a disk from a MOOF image, another one.
    /// </summary>
    public const string MoofSnapshotKind = "moof";

    /// <summary>
    ///  How long a bit is on an Apple disk (GCR), in units of 125 nanoseconds: 2 microseconds.
    /// </summary>
    public const int GcrCellTicks = 16;

    /// <summary>
    ///  How long a clock or data bit is on an MFM disk, in units of 125 nanoseconds: 1 microsecond.
    /// </summary>
    public const int MfmCellTicks = 8;

    private const int Places = DiskCopyImage.Tracks * 2;
    private const int HeaderSize = 12;
    private const int InfoSize = 60;
    private const int TrackEntrySize = 8;
    private const int TracksStart = 1536;
    private const int BlockSize = 512;

    // Blocks are counted in 16 bits. A track of flux that is written becomes bits: at most 196 blocks for the longest
    // turn in the shortest bits that are read, and a bit for each byte that has less time than one, an eighth of what
    // the flux took. So 160 tracks that were written fit with this many others.
    private const int MaximumBlocks = 32_000;
    private const int ShortestCellTicks = 4;
    private const byte NoTrack = 0xFF;
    private const uint InfoId = 0x4F464E49;
    private const uint MapId = 0x50414D54;
    private const uint TracksId = 0x534B5254;
    private const uint FluxId = 0x58554C46;

    // Where a WOZ's and a MOOF's INFO have their own fields.
    private const int WozSides = 37;
    private const int WozCellTicks = 39;
    private const int WozLargest = 44;
    private const int WozFlux = 46;
    private const int MoofCellTicks = 4;
    private const int MoofLargest = 38;
    private const int MoofFlux = 40;

    // INFO's fields that both have.
    private const int Synchronized = 3;

    private readonly byte[] _info;
    private readonly RecordedTrack35?[] _tracks = new RecordedTrack35?[Places];
    private readonly List<(uint Id, byte[] Data)> _extraChunks = [];
    private bool _writeProtected;

    private RecordedDisk35(bool isMoof, byte[] info, Disk35Format format, bool writeProtected)
    {
        IsMoof = isMoof;
        _info = info;
        Format = format;
        CellTicks = info[isMoof ? MoofCellTicks : WozCellTicks];
        _writeProtected = writeProtected;
    }

    private static ReadOnlySpan<byte> WozSignature => [0x57, 0x4F, 0x5A, 0x32, 0xFF, 0x0A, 0x0D, 0x0A];

    private static ReadOnlySpan<byte> MoofSignature => [0x4D, 0x4F, 0x4F, 0x46, 0xFF, 0x0A, 0x0D, 0x0A];

    /// <summary>
    ///  Gets whether its image is a MOOF, rather than a WOZ.
    /// </summary>
    public bool IsMoof { get; }

    /// <summary>
    ///  Gets the kind of disk: 400K, 800K or, in a MOOF, 1440K.
    /// </summary>
    public Disk35Format Format { get; }

    /// <summary>
    ///  Gets the number of sides the disk is recorded on.
    /// </summary>
    public int Sides => Format == Disk35Format.Gcr400 ? 1 : 2;

    /// <summary>
    ///  Gets whether the disk is recorded in MFM, which only a high-density one is here.
    /// </summary>
    public bool IsMfm => Format == Disk35Format.Mfm1440;

    /// <summary>
    ///  Gets how long a bit is, in units of 125 nanoseconds.
    /// </summary>
    public int CellTicks { get; }

    /// <summary>
    ///  Gets what to say when another image is made of the disk, which leaves out the chunks beside the tracks', such as
    ///  one with the disk's title: nothing without any.
    /// </summary>
    internal IReadOnlyList<string> OtherChunksNotes => _extraChunks.Count == 0
        ? []
        : [$"What the {(IsMoof ? "MOOF" : "WOZ")} says of its disk, such as its title, is not kept."];

    /// <inheritdoc/>
    public bool IsWriteProtected
    {
        get => _writeProtected;
        set
        {
            if (value == _writeProtected) { return; }
            _writeProtected = value;
            Version++;
            if (LockInImage) { IsDirty = true; }
        }
    }

    /// <inheritdoc/>
    public bool LockInImage { get; set; }

    /// <summary>
    ///  Gets whether the disk was written since it was loaded or last saved.
    /// </summary>
    public bool IsDirty { get; private set; }

    /// <inheritdoc/>
    public long Version { get; private set; }

    /// <summary>
    ///  Gets whether bytes are an image of such a disk: a MOOF, or a WOZ whose INFO says 3.5 inches.
    /// </summary>
    /// <param name="image">The bytes.</param>
    /// <returns>Whether they are; <see cref="Load"/> can still refuse them.</returns>
    public static bool IsImage(ReadOnlySpan<byte> image) => image.StartsWith(MoofSignature)
        || (image.Length > 21 && image[..3].SequenceEqual("WOZ"u8) && image[12..16].SequenceEqual("INFO"u8) && image[21] == 2);

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The WOZ or MOOF file.</param>
    /// <param name="writable">Whether the disk takes the image's lock, rather than being write-protected.</param>
    /// <returns>The disk, a copy independent of <paramref name="image"/>.</returns>
    /// <exception cref="InvalidDataException">The image is not one of a 3.5-inch disk, or is damaged.</exception>
    public static RecordedDisk35 Load(ReadOnlySpan<byte> image, bool writable = false)
    {
        bool isMoof = image.StartsWith(MoofSignature);
        if (!isMoof && !image.StartsWith(WozSignature))
        {
            throw new InvalidDataException(image.StartsWith("WOZ1"u8)
                ? "A WOZ 1 image has no room for a 3.5-inch disk's tracks, so it is not read."
                : "This is not a WOZ or MOOF image of a 3.5-inch disk.");
        }

        string name = isMoof ? "MOOF" : "WOZ";
        if (image.Length < HeaderSize) { throw new InvalidDataException($"The {name} image is cut short."); }
        uint crc = BinaryPrimitives.ReadUInt32LittleEndian(image[8..]);
        if (crc != 0 && crc != WozCrc.Compute(image[HeaderSize..]))
        {
            throw new InvalidDataException($"The {name} image's checksum does not match its contents.");
        }

        Dictionary<uint, Range> chunks = Chunks(image, name);
        ReadOnlySpan<byte> info = Chunk(image, InfoId);
        ReadOnlySpan<byte> map = Chunk(image, MapId);
        ReadOnlySpan<byte> entries = Chunk(image, TracksId);
        if (info.Length != InfoSize || map.Length != Places || entries.Length < Places * TrackEntrySize)
        {
            throw new InvalidDataException($"The {name} image lacks an INFO, TMAP or TRKS chunk of the right size.");
        }

        RecordedDisk35 disk = new(isMoof, info.ToArray(), FormatOf(info, isMoof), !writable || info[2] != 0);
        if (disk.CellTicks < ShortestCellTicks)
        {
            throw new InvalidDataException($"The {name} image says that its bits are shorter than any disk's.");
        }

        ReadOnlySpan<byte> flux = Chunk(image, FluxId);
        if (flux.Length != 0 && flux.Length != Places)
        {
            throw new InvalidDataException($"The {name} image's FLUX chunk is not of the right size.");
        }

        // INFO has the chunk's place and the size of the largest flux track, a WOZ's from its version 3. The chunk counts
        // only when INFO has both, and is left out of what is saved otherwise.
        ReadOnlySpan<byte> places = info.Slice(isMoof ? MoofFlux : WozFlux, 4);
        bool hasPlaces = places[..2].ContainsAnyExcept((byte)0) && places[2..].ContainsAnyExcept((byte)0);
        if (!hasPlaces || (!isMoof && info[0] < 3)) { flux = []; }

        // Entries of the file by number, and those of flux by another set of numbers.
        Dictionary<int, RecordedTrack35> read = [];
        for (int place = 0; place < Places; place++)
        {
            // Flux is the one to use when a track has both.
            bool isFlux = flux.Length != 0 && flux[place] != NoTrack;
            int entry = isFlux ? flux[place] : map[place];
            if (entry == NoTrack) { continue; }
            if (entry >= Places) { throw new InvalidDataException($"The {name} image names a track past its last."); }
            int key = isFlux ? entry + Places : entry;
            if (!read.TryGetValue(key, out RecordedTrack35? track))
            {
                read[key] = track = ReadTrack(image, entries[(entry * TrackEntrySize)..], isFlux, name);
            }

            disk._tracks[place] = track;
        }

        // Tracks that share one in the file can part, so each counts.
        if (disk._tracks.Sum(track => track is null ? 0 : Blocks(Stored(track))) > MaximumBlocks)
        {
            throw new InvalidDataException($"The {name} image's tracks are longer than any disk's.");
        }

        foreach ((uint id, Range range) in chunks)
        {
            if (id is InfoId or MapId or TracksId or FluxId) { continue; }
            disk._extraChunks.Add((id, image[range].ToArray()));
        }

        return disk;

        ReadOnlySpan<byte> Chunk(ReadOnlySpan<byte> image, uint id) => chunks.TryGetValue(id, out Range range) ? image[range] : [];
    }

    // Each chunk's contents by its name, in the file's order.
    private static Dictionary<uint, Range> Chunks(ReadOnlySpan<byte> image, string name)
    {
        Dictionary<uint, Range> chunks = [];
        for (int offset = HeaderSize; offset + TrackEntrySize <= image.Length;)
        {
            uint length = BinaryPrimitives.ReadUInt32LittleEndian(image[(offset + 4)..]);
            int start = offset + 8;
            if (length > image.Length - start) { throw new InvalidDataException($"The {name} image is cut short."); }
            if (!chunks.TryAdd(BinaryPrimitives.ReadUInt32LittleEndian(image[offset..]), start..(start + (int)length)))
            {
                throw new InvalidDataException($"The {name} image has a chunk twice.");
            }

            offset = start + (int)length;
        }

        return chunks;
    }

    private static Disk35Format FormatOf(ReadOnlySpan<byte> info, bool isMoof) => (isMoof, info[1]) switch
    {
        (true, 1) => Disk35Format.Gcr400,
        (true, 2) => Disk35Format.Gcr800,
        (true, 3) => Disk35Format.Mfm1440,
        (true, 4) => throw new InvalidDataException("The MOOF image is of a Lisa's 5.25-inch Twiggy disk, which is not read."),
        (false, 2) when info[0] >= 2 && info[WozSides] == 1 => Disk35Format.Gcr400,
        (false, 2) when info[0] >= 2 && info[WozSides] == 2 => Disk35Format.Gcr800,
        _ => throw new InvalidDataException($"The {(isMoof ? "MOOF" : "WOZ")} image does not say that it is of a 3.5-inch disk.")
    };

    private static RecordedTrack35 ReadTrack(ReadOnlySpan<byte> image, ReadOnlySpan<byte> entry, bool isFlux, string name)
    {
        long start = (long)BinaryPrimitives.ReadUInt16LittleEndian(entry) * BlockSize;
        long size = (long)BinaryPrimitives.ReadUInt16LittleEndian(entry[2..]) * BlockSize;
        uint count = BinaryPrimitives.ReadUInt32LittleEndian(entry[4..]);

        // The count is of bits, but of bytes for flux. The last chunk of a file can end before its last block does.
        long bytes = isFlux ? count : ((long)count + 7) / 8;
        if (count == 0 || bytes > size || start < TracksStart || start + bytes > image.Length)
        {
            throw new InvalidDataException($"A track of the {name} image is not in the file.");
        }

        ReadOnlySpan<byte> data = image.Slice((int)start, (int)bytes);
        return isFlux ? new(data) : new(data, (int)count);
    }

    /// <summary>
    ///  Makes a disk with nothing recorded on it, for a machine to format.
    /// </summary>
    /// <param name="format">The kind of disk: 400K, 800K, or for a MOOF 1440K.</param>
    /// <param name="isMoof">Whether its image is a MOOF, rather than a WOZ.</param>
    /// <returns>The disk, unlocked.</returns>
    /// <exception cref="ArgumentException">The image has no such kind of disk.</exception>
    public static RecordedDisk35 Blank(Disk35Format format, bool isMoof)
    {
        if (format == Disk35Format.Mfm720 || (format == Disk35Format.Mfm1440 && !isMoof))
        {
            throw new ArgumentException(
                isMoof ? "A MOOF image has no kind for a 720K disk." : "A WOZ image is of an Apple disk of 400K or 800K.",
                nameof(format));
        }

        byte[] info = new byte[InfoSize];
        info.AsSpan(5, 32).Fill((byte)' ');
        "Retrocore"u8.CopyTo(info.AsSpan(5));
        if (isMoof)
        {
            info[0] = 1;
            info[1] = format switch
            {
                Disk35Format.Gcr400 => 1,
                Disk35Format.Gcr800 => 2,
                _ => 3
            };

            info[MoofCellTicks] = format == Disk35Format.Mfm1440 ? (byte)MfmCellTicks : (byte)GcrCellTicks;
        }
        else
        {
            info[0] = 2;
            info[1] = 2;
            info[WozSides] = format == Disk35Format.Gcr400 ? (byte)1 : (byte)2;
            info[WozCellTicks] = GcrCellTicks;
        }

        return new(isMoof, info, format, writeProtected: false);
    }

    /// <summary>
    ///  Copies the disk to one of the other image: the tracks, whether they are synchronized, and the lock. What the
    ///  image says of the disk, such as its title, and its other chunks are left out.
    /// </summary>
    /// <param name="isMoof">Whether the copy's image is a MOOF, rather than a WOZ.</param>
    /// <returns>The copy.</returns>
    /// <exception cref="ArgumentException">The image has no such kind of disk.</exception>
    public RecordedDisk35 As(bool isMoof)
    {
        RecordedDisk35 copy = Blank(Format, isMoof);
        copy._info[isMoof ? MoofCellTicks : WozCellTicks] = (byte)CellTicks;
        copy._info[Synchronized] = _info[Synchronized];
        copy = new(isMoof, copy._info, Format, _writeProtected);
        for (int place = 0; place < Places; place++) { copy._tracks[place] = _tracks[place]?.Copy(); }
        return copy;
    }

    /// <summary>
    ///  Gets a side of a track.
    /// </summary>
    /// <param name="track">The track, 0-79.</param>
    /// <param name="side">The side, 0 or 1.</param>
    /// <returns>What is recorded there, or null when nothing is.</returns>
    public RecordedTrack35? Track(int track, int side) => _tracks[Place(track, side)];

    /// <summary>
    ///  Records a side of a track, in place of what is there.
    /// </summary>
    /// <param name="track">The track, 0-79.</param>
    /// <param name="side">The side, 0 or 1.</param>
    /// <param name="bits">Its bits, <see cref="CellTicks"/> each, most significant bit of each byte first.</param>
    /// <param name="bitCount">How many there are.</param>
    /// <exception cref="InvalidOperationException">The disk is write-protected.</exception>
    public void SetTrack(int track, int side, ReadOnlySpan<byte> bits, int bitCount)
    {
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(side, Sides);
        RequireUnlocked();
        _tracks[Place(track, side)] = new(bits, bitCount);
        IsDirty = true;
        Version++;
    }

    /// <summary>
    ///  Records one bit, on a track that has bits.
    /// </summary>
    /// <param name="track">The track, 0-79.</param>
    /// <param name="side">The side, 0 or 1.</param>
    /// <param name="position">Which of the track's bits.</param>
    /// <param name="transition">Whether it has a flux transition.</param>
    /// <exception cref="InvalidOperationException">
    ///  The disk is write-protected, or the side of the track has no bits; <see cref="SetTrack"/> gives it some.
    /// </exception>
    public void WriteBit(int track, int side, int position, bool transition)
    {
        RequireUnlocked();
        if (Track(track, side) is not { IsFlux: false } recorded)
        {
            throw new InvalidOperationException("The track has no bits to write over.");
        }

        recorded.Cells.WriteBit(position, transition);
        IsDirty = true;
        Version++;
    }

    /// <summary>
    ///  Makes a side of a track one of bits that no other has too, so that it can be written.
    /// </summary>
    /// <param name="track">The track, 0-79.</param>
    /// <param name="side">The side, 0 or 1.</param>
    /// <param name="bitCount">How many bits a track with nothing recorded gets.</param>
    /// <returns>The track.</returns>
    /// <exception cref="InvalidOperationException">The disk is write-protected.</exception>
    public DiskTrack PrepareToWrite(int track, int side, int bitCount)
    {
        RecordedTrack35? recorded = Track(track, side);
        if (recorded is null) { SetTrack(track, side, new byte[(bitCount + 7) / 8], bitCount); }
        else if (recorded.IsFlux || _tracks.Count(other => other == recorded) > 1)
        {
            DiskTrack bits = recorded.Bits(CellTicks);
            SetTrack(track, side, bits.Bits, bits.BitCount);
        }

        return Track(track, side)?.Cells ?? throw new InvalidOperationException("The track was not made.");
    }

    /// <summary>
    ///  Writes the disk as its image, a WOZ 2 or a MOOF.
    /// </summary>
    /// <returns>The image.</returns>
    public byte[] ToImage()
    {
        // Each track once, in the order of the places that have it.
        List<RecordedTrack35> tracks = [.. _tracks.OfType<RecordedTrack35>().Distinct()];
        int blocks = tracks.Sum(track => Blocks(Stored(track)));
        bool hasFlux = tracks.Exists(track => track.IsFlux);
        int fluxStart = TracksStart + (blocks * BlockSize);
        int extraStart = fluxStart + (hasFlux ? 8 + Places : 0);
        byte[] image = new byte[extraStart + _extraChunks.Sum(chunk => 8 + chunk.Data.Length)];
        (IsMoof ? MoofSignature : WozSignature).CopyTo(image);
        Header(HeaderSize, InfoId, InfoSize);
        Header(80, MapId, Places);
        Header(248, TracksId, fluxStart - 256);
        if (hasFlux)
        {
            // The FLUX chunk starts a block; any other chunks follow it there.
            Header(fluxStart, FluxId, Places);
        }

        Span<byte> map = image.AsSpan(88, Places);
        Span<byte> flux = hasFlux ? image.AsSpan(fluxStart + 8, Places) : [];
        map.Fill(NoTrack);
        flux.Fill(NoTrack);
        for (int place = 0; place < Places; place++)
        {
            if (_tracks[place] is not { } track) { continue; }
            (track.IsFlux ? flux : map)[place] = (byte)tracks.IndexOf(track);
        }

        int block = TracksStart / BlockSize;
        int largest = 0;
        int largestFlux = 0;
        for (int index = 0; index < tracks.Count; index++)
        {
            ReadOnlySpan<byte> data = Stored(tracks[index]);
            int size = Blocks(data);
            Span<byte> entry = image.AsSpan(256 + (index * TrackEntrySize), TrackEntrySize);
            BinaryPrimitives.WriteUInt16LittleEndian(entry, checked((ushort)block));
            BinaryPrimitives.WriteUInt16LittleEndian(entry[2..], checked((ushort)size));
            BinaryPrimitives.WriteUInt32LittleEndian(entry[4..], tracks[index].IsFlux ? (uint)data.Length : (uint)tracks[index].Cells.BitCount);
            data.CopyTo(image.AsSpan(block * BlockSize));
            block += size;
            if (tracks[index].IsFlux) { largestFlux = Math.Max(largestFlux, size); }
            else { largest = Math.Max(largest, size); }
        }

        Span<byte> info = image.AsSpan(20, InfoSize);
        _info.CopyTo(info);
        if (!IsMoof && hasFlux) { info[0] = Math.Max(info[0], (byte)3); }
        info[2] = _writeProtected ? (byte)1 : (byte)0;

        // The largest track, then where the FLUX chunk is, then its largest.
        Span<byte> places = info[(IsMoof ? MoofLargest : WozLargest)..];
        BinaryPrimitives.WriteUInt16LittleEndian(places, (ushort)largest);
        BinaryPrimitives.WriteUInt16LittleEndian(places[2..], hasFlux ? (ushort)(fluxStart / BlockSize) : (ushort)0);
        BinaryPrimitives.WriteUInt16LittleEndian(places[4..], (ushort)largestFlux);

        int extra = extraStart;
        foreach ((uint id, byte[] data) in _extraChunks)
        {
            Header(extra, id, data.Length);
            data.CopyTo(image, extra + 8);
            extra += 8 + data.Length;
        }

        BinaryPrimitives.WriteUInt32LittleEndian(image.AsSpan(8), WozCrc.Compute(image.AsSpan(HeaderSize)));
        return image;

        void Header(int offset, uint id, int length)
        {
            BinaryPrimitives.WriteUInt32LittleEndian(image.AsSpan(offset), id);
            BinaryPrimitives.WriteUInt32LittleEndian(image.AsSpan(offset + 4), (uint)length);
        }
    }

    private static ReadOnlySpan<byte> Stored(RecordedTrack35 track) => track.IsFlux ? track.Flux : track.Cells.Bits;

    private static int Blocks(ReadOnlySpan<byte> data) => (data.Length + BlockSize - 1) / BlockSize;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The snapshot is the disk's WOZ or MOOF image, which holds all of it.
    ///  </para>
    /// </remarks>
    public MediumSnapshot Snapshot() => new(IsMoof ? MoofSnapshotKind : WozSnapshotKind, Version, _writeProtected, ToImage());

    /// <inheritdoc/>
    public void MarkSaved() => IsDirty = false;

    /// <inheritdoc/>
    public void MarkChanged() => IsDirty = true;

    private static int Place(int track, int side)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(track);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(track, DiskCopyImage.Tracks);
        ArgumentOutOfRangeException.ThrowIfNegative(side);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(side, 1);
        return (track * 2) + side;
    }

    private void RequireUnlocked()
    {
        if (_writeProtected) { throw new InvalidOperationException("The disk is write-protected."); }
    }
}
