// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;

namespace Retrocore.Media;

/// <summary>
///  A volume of the UCSD p-System, read-only, from a disk image whose blocks are in order, as a sector dump of a
///  TI-99/4A disk has them.
/// </summary>
/// <remarks>
///  <para>
///   The directory is that of <see cref="PascalVolume"/>, at blocks 2-5, but the disk can be of any size, and the words
///   are in the order of the processor that wrote it: the TMS 9900's have the most significant byte first.
///  </para>
/// </remarks>
public sealed class PSystemVolume
{
    private const int BlockSize = DiskBlocks.BlockSize;
    private const int Directory = 2 * BlockSize;
    private const int DirectoryEnd = 6 * BlockSize;
    private const int EntrySize = 26;

    private readonly byte[] _image;

    private PSystemVolume(byte[] image, bool mostFirst)
    {
        _image = image;
        ReadOnlySpan<byte> directory = image.AsSpan(Directory, DirectoryEnd - Directory);
        Name = Encoding.ASCII.GetString(directory.Slice(7, directory[6]));
        int count = Math.Min(Word(directory, 16), (directory.Length / EntrySize) - 1);
        List<PascalFileEntry> files = [with(count)];
        for (int index = 1; index <= count; index++)
        {
            ReadOnlySpan<byte> entry = directory.Slice(index * EntrySize, EntrySize);
            files.Add(new(
                Encoding.ASCII.GetString(entry.Slice(7, Math.Min((int)entry[6], 15))),
                Word(entry, 0),
                Word(entry, 2),
                (PascalFileKind)(Word(entry, 4) & 0xF),
                Word(entry, 22),
                PascalVolume.Date(Word(entry, 24))));
        }

        Files = files;

        int Word(ReadOnlySpan<byte> from, int offset) => PSystemSegment.Word(from[offset..], mostFirst);
    }

    /// <summary>
    ///  Gets the volume's name, such as <c>COMPILR</c>.
    /// </summary>
    public string Name { get; }

    /// <summary>
    ///  Gets the files, in directory order.
    /// </summary>
    public IReadOnlyList<PascalFileEntry> Files { get; }

    /// <summary>
    ///  Says whether an image holds a p-System volume, with its blocks in order.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Whether block 2 starts a volume's directory.</returns>
    public static bool IsVolume(ReadOnlySpan<byte> image) => Order(image) is not null;

    /// <summary>
    ///  Reads a volume from a disk image.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The volume.</returns>
    /// <exception cref="InvalidDataException">The image holds no p-System volume.</exception>
    public static PSystemVolume Read(byte[] image)
    {
        ArgumentNullException.ThrowIfNull(image);
        return Order(image) is { } mostFirst
            ? new(image, mostFirst)
            : throw new InvalidDataException("The image has no p-System directory at block 2.");
    }

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <param name="entry">Its directory entry.</param>
    /// <returns>Its contents.</returns>
    /// <exception cref="InvalidDataException">The entry's blocks are outside the volume.</exception>
    public byte[] ReadFile(PascalFileEntry entry)
    {
        ArgumentNullException.ThrowIfNull(entry);
        int start = entry.FirstBlock * BlockSize;
        return entry.FirstBlock > entry.NextBlock
            || entry.BytesInLastBlock > BlockSize
            || entry.NextBlock * BlockSize > _image.Length
                ? throw new InvalidDataException($"{entry.Name}'s blocks are outside the volume.")
                : _image.AsSpan(start, entry.Length).ToArray();
    }

    // Whether the directory's words have their most significant byte first, or null when it isn't a directory: it
    // starts at block 0, ends at block 6, and has a name of 1-7 characters.
    private static bool? Order(ReadOnlySpan<byte> image)
    {
        if (image.Length < DirectoryEnd || image.Length % BlockSize != 0) { return null; }

        ReadOnlySpan<byte> header = image[Directory..];
        return (header[0], header[1], header[2], header[3], header[6]) switch
        {
            (0, 0, 0, 6, >= 1 and <= 7) => true,
            (0, 0, 6, 0, >= 1 and <= 7) => false,
            _ => null
        };
    }
}
