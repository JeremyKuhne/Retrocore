// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Floppy;

/// <summary>
///  Reads the container of an HFE image: its header, its list of tracks, and each side's cells.
/// </summary>
/// <remarks>
///  <para>
///   The format is as "HFE HxC Floppy Emulator file format" gives it (HxC2001, revision 3.1, 2019). A 512-byte header
///   names the bit rate, which is half the cells' rate, and a list gives each cylinder's place and length. A track is
///   blocks of 512 bytes, the first half of each side 0's and the other side 1's, and each byte's bits are cells from
///   the lowest up.
///  </para>
///  <para>
///   Versions 2 and 3 have codes among the cells. A version 3 code's bits are in the cells' order, so <c>$F0</c> is
///   <c>$0F</c> in the file, which the document leaves out. Neither the codes that change the rate nor those for a
///   drive's timing matter here, where a track is its cells one after another.
///  </para>
/// </remarks>
internal sealed class HfeImage
{
    private const int BlockSize = 512;
    private const int HalfBlock = BlockSize / 2;
    private const int TrackEntry = 4;
    private const int ProtectAt = 0x14;

    // The cells of a random code.
    private const int RandomCells = 8;

    private readonly byte[] _image;

    private HfeImage(byte[] image, int version)
    {
        _image = image;
        Version = version;
    }

    /// <summary>
    ///  Gets the version of the format, 1 to 3.
    /// </summary>
    internal int Version { get; }

    /// <summary>
    ///  Gets the number of cylinders.
    /// </summary>
    internal int Cylinders => _image[9];

    /// <summary>
    ///  Gets the number of sides.
    /// </summary>
    internal int Sides => _image[10] == 1 ? 1 : 2;

    /// <summary>
    ///  Gets whether the disk is write-protected.
    /// </summary>
    internal bool IsWriteProtected => _image[ProtectAt] == 0;

    /// <summary>
    ///  Gets the length to take a cell as, in nanoseconds: the nearest that a floppy disk's MFM has at 300 rpm. A disk
    ///  of 300 kilobits a second is a double-density one in a faster drive, and has the same cells.
    /// </summary>
    internal double CellNanoseconds
    {
        get
        {
            int rate = BinaryPrimitives.ReadUInt16LittleEndian(_image.AsSpan(12));
            double doublings = rate == 0 ? 0 : Math.Clamp(Math.Round(Math.Log2(rate / 250.0)), -1, 1);
            return 2000 / Math.Pow(2, doublings);
        }
    }

    /// <summary>
    ///  Gets whether a file is an HFE image.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsHfe(ReadOnlySpan<byte> image) =>
        image.Length >= BlockSize && (image.StartsWith("HXCPICFE"u8) || image.StartsWith("HXCHFEV3"u8));

    /// <summary>
    ///  Reads an image's header.
    /// </summary>
    /// <param name="image">The file's bytes, which it keeps.</param>
    /// <returns>The image.</returns>
    /// <exception cref="InvalidDataException">
    ///  It is not HFE, or a version that isn't known, or its list of tracks or a track is not in it.
    /// </exception>
    internal static HfeImage Read(byte[] image)
    {
        if (!IsHfe(image)) { throw new InvalidDataException("The image is not HFE."); }
        int version = image.AsSpan().StartsWith("HXCHFEV3"u8) ? 3 : image[8] + 1;
        if (version > 3 || (version == 3 && image[8] != 0))
        {
            throw new InvalidDataException("The HFE image is of a version that is not known.");
        }

        HfeImage read = new(image, version);
        if (read.ListAt + (read.Cylinders * TrackEntry) > image.Length)
        {
            throw new InvalidDataException("The HFE image is cut short: its list of tracks is not in it.");
        }

        for (int cylinder = 0; cylinder < read.Cylinders; cylinder++)
        {
            (int start, int length) = read.Entry(cylinder);
            if (length != 0 && Place(start, read.Sides - 1, length - 1) >= image.Length)
            {
                throw new InvalidDataException($"The HFE image is cut short: track {cylinder} is not all in it.");
            }
        }

        return read;
    }

    /// <summary>
    ///  Gets whether a track shares its part of the file with another, or with the header or the list of tracks, so that
    ///  writing one changes the other.
    /// </summary>
    /// <returns>Whether one does.</returns>
    internal bool HasSharedTracks()
    {
        List<(int Start, int End)> parts =
        [
            (0, BlockSize),
            (ListAt, ListAt + (Cylinders * TrackEntry)),
            .. Enumerable.Range(0, Cylinders)
                .Select(Entry)
                .Where(entry => entry.Length != 0)
                .Select(entry => (entry.Start, Place(entry.Start, Sides - 1, entry.Length - 1) + 1))
        ];

        parts.Sort();
        return parts.Zip(parts.Skip(1)).Any(pair => pair.Second.Start < pair.First.End);
    }

    /// <summary>
    ///  Marks an image's disk as write-protected or not.
    /// </summary>
    /// <param name="image">The image, which is changed.</param>
    /// <param name="isProtected">Whether it is.</param>
    internal static void Protect(Span<byte> image, bool isProtected)
    {
        // Any value but 0 says that it isn't.
        if ((image[ProtectAt] == 0) != isProtected) { image[ProtectAt] = isProtected ? (byte)0 : (byte)0xFF; }
    }

    /// <summary>
    ///  Reads the cells of a track.
    /// </summary>
    /// <param name="cylinder">The cylinder, in the image.</param>
    /// <param name="side">The side, 0 or 1.</param>
    /// <param name="forWriting">Whether to keep where in the file each cell is.</param>
    /// <returns>The track.</returns>
    internal HfeTrack Track(int cylinder, int side, bool forWriting = false)
    {
        (int start, int length) = Entry(cylinder);

        // Where each of the side's bytes is.
        int[] places = new int[length];
        for (int at = 0; at < length; at++)
        {
            places[at] = Place(start, side, at);
        }

        List<byte> cells = [with(capacity: length * 8)];
        List<int>? bits = forWriting ? [with(capacity: length * 8)] : null;
        bool isRandom = false;
        int index = Version switch
        {
            2 => Second(places, cells, bits, out isRandom),
            3 => Third(places, cells, bits, out isRandom),
            _ => First(places, cells, bits)
        };

        return new(cylinder, side, [.. cells], bits?.ToArray(), index, isRandom);
    }

    private int ListAt => BinaryPrimitives.ReadUInt16LittleEndian(_image.AsSpan(0x12)) * BlockSize;

    // Where a side's byte is in the file.
    private static int Place(int start, int side, int at) => start + (at / HalfBlock * BlockSize) + (side * HalfBlock) + (at % HalfBlock);

    // Where a cylinder starts in the file, and the bytes of each side.
    private (int Start, int Length) Entry(int cylinder)
    {
        ReadOnlySpan<byte> entry = _image.AsSpan(ListAt + (cylinder * TrackEntry), TrackEntry);
        return (BinaryPrimitives.ReadUInt16LittleEndian(entry) * BlockSize, BinaryPrimitives.ReadUInt16LittleEndian(entry[2..]) / 2);
    }

    // Cells alone.
    private int First(int[] places, List<byte> cells, List<int>? bits)
    {
        foreach (int place in places) { Data(place, 0, cells, bits); }
        return 0;
    }

    // "HFE v2": codes of four bytes, the first 0. Gives the cell at the index.
    private int Second(int[] places, List<byte> cells, List<int>? bits, out bool isRandom)
    {
        isRandom = false;
        int index = 0;
        for (int at = 0; at < places.Length;)
        {
            if (_image[places[at]] != 0 || at + 3 >= places.Length)
            {
                Data(places[at++], 0, cells, bits);
                continue;
            }

            int value = places[at + 2];
            switch (_image[places[at + 1]])
            {
                case 2:
                    Random(cells, bits);
                    isRandom = true;
                    break;
                case 3:
                    Data(value, 0, cells, bits);
                    break;
                case 4 when (_image[value] & 1) != 0:
                    index = cells.Count;
                    break;
                case 6:
                    // On to the next block.
                    at = ((at / HalfBlock) + 1) * HalfBlock;
                    continue;
            }

            at += 4;
        }

        return index;
    }

    // "HFEv3": codes that start with four ones, which no cells of MFM do.
    private int Third(int[] places, List<byte> cells, List<int>? bits, out bool isRandom)
    {
        isRandom = false;
        int index = 0;
        int skip = 0;
        for (int at = 0; at < places.Length; at++)
        {
            byte code = Reverse(_image[places[at]]);
            switch (code)
            {
                case < 0xF0:
                    Data(places[at], skip, cells, bits);
                    skip = 0;
                    break;
                case 0xF1:
                    index = cells.Count;
                    break;
                case 0xF2:
                    at++;
                    break;
                case 0xF3 when at + 1 < places.Length:
                    skip = Reverse(_image[places[++at]]) & 7;
                    break;
                case 0xF4:
                    Random(cells, bits);
                    isRandom = true;
                    break;
            }
        }

        return index;
    }

    private static byte Reverse(byte value)
    {
        int reversed = 0;
        for (int bit = 0; bit < 8; bit++) { reversed = (reversed << 1) | ((value >> bit) & 1); }
        return (byte)reversed;
    }

    // Random cells read as zeros, with no transition, so what they are in has a bad checksum, as it has on a disk nearly always.
    private static void Random(List<byte> cells, List<int>? bits)
    {
        cells.AddRange(new byte[RandomCells]);
        bits?.AddRange(Enumerable.Repeat(-1, RandomCells));
    }

    private void Data(int place, int skip, List<byte> cells, List<int>? bits)
    {
        for (int bit = skip; bit < 8; bit++)
        {
            cells.Add((byte)((_image[place] >> bit) & 1));
            bits?.Add((place * 8) + bit);
        }
    }
}
