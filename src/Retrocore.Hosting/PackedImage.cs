// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;
using Retrocore.Hosting.Catalog;
using Retrocore.Media.Floppy;

namespace Retrocore.Hosting;

/// <summary>
///  An image that is compressed: alone in a gzip file, such as <c>dos33.dsk.gz</c>, or the only one in a .zip file.
/// </summary>
/// <remarks>
///  <para>
///   It reads as the image does. What a drive saves goes to the copy that <see cref="ArchivedImages"/> makes, and what is
///   changed in the image explorer or by a command to the file itself (<see cref="ImageEdit.WhyPacked"/> says which can't be).
///   A gzip file (RFC 1952) is one file compressed, which is named as the file with <c>.gz</c> added. It can have the
///   file's own name in its header too, which says the kind of image where the outer name doesn't, as in <c>dos33.gz</c>.
///  </para>
/// </remarks>
internal static class PackedImage
{
    /// <summary>
    ///  The most bytes that an image unpacks to: as much as the image explorer opens, so that a small file that unpacks to a
    ///  great one can't fill the memory.
    /// </summary>
    internal const long Longest = 288 * 1024 * 1024;

    // Images that the image explorers open and no machine starts with.
    private static readonly string[] s_unstarted = ["d80", "d82", "adf", "adl", "os9", "dsk80", "dsk300"];

    // More than any system's file names have.
    private const int LongestName = 1024;

    /// <summary>
    ///  Gets whether a file is compressed, by its name.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>Whether it is a gzip or .zip file.</returns>
    internal static bool IsPacked(string path) => IsGzip(path) || StartFile.Extension(path) == "zip";

    /// <summary>
    ///  Gets whether a file is a gzip file, by its name.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>Whether it is: not for a <c>.tar.gz</c>, which is many files.</returns>
    internal static bool IsGzip(string path) =>
        StartFile.Extension(path) == "gz" && !path.EndsWith(".tar.gz", StringComparison.OrdinalIgnoreCase);

    /// <summary>
    ///  Gets a gzip file's path as its image would have it if it weren't compressed, for what goes by the name of a file
    ///  that isn't there.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The path without <c>.gz</c>, or as it is when that isn't an image's name.</returns>
    internal static string PlainPath(string path) => IsGzip(path) && IsImage(path[..^3]) ? path[..^3] : path;

    /// <summary>
    ///  Gets whether a file is an image compressed with gzip, by a name that says which kind of image, such as
    ///  <c>dos33.dsk.gz</c>. A library's image is one, and its hashes are of the image.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>Whether it is.</returns>
    internal static bool IsCompressed(string path) => PlainPath(path).Length != path.Length;

    /// <summary>
    ///  Gets where an image would be if it were compressed beside where it is now, or unpacked there when it is compressed.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <returns>The path, or null for a file that is no image.</returns>
    internal static string? OtherForm(string path)
    {
        if (IsCompressed(path)) { return PlainPath(path); }
        string compressed = $"{path}.gz";
        return IsCompressed(compressed) ? compressed : null;
    }

    /// <summary>
    ///  Gets whether a path was given to an image before it was compressed, or unpacked, where it is.
    /// </summary>
    /// <param name="was">The path given then: in full, or inside the image's library.</param>
    /// <param name="now">Its path now, in full or inside the library as the other is.</param>
    /// <param name="full">Its full path now.</param>
    /// <returns>Whether it was. An image that is still at that path is another.</returns>
    internal static bool WasAt(string was, string now, string full) =>
        string.Equals(OtherForm(now), was, LaunchMedia.PathComparison) && !File.Exists(OtherForm(full));

    /// <summary>
    ///  Gets the extension of an image, by its name: of a compressed one that of the image in it.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The extension, with the dot.</returns>
    internal static string KindOf(string path) => Path.GetExtension(PlainPath(path));

    /// <summary>
    ///  Gets the name that an image has compressed.
    /// </summary>
    /// <param name="path">The image's file.</param>
    /// <returns>
    ///  Its path with <c>.gz</c>, or null for one that stays as it is: what is no image, a track of a KryoFlux capture, whose
    ///  tracks are read together, a program, which can need a file beside it, an image that its format compresses, or one
    ///  larger than a library's index reads.
    /// </returns>
    internal static string? CompressedPath(string path)
    {
        string compressed = $"{path}.gz";
        return CompressedFormat(path) is null
            && IsCompressed(compressed)
            && !KryoFluxImage.IsTrack(path)
            && !IsProgram(path)
            && new FileInfo(path).Length is > 0 and <= LibraryIndex.MostRead ? compressed : null;
    }

    /// <summary>
    ///  Gets the format that a file is compressed in already, by its name.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The format as its extension names it, such as <c>CHD</c>, or null when it is not compressed.</returns>
    internal static string? CompressedFormat(string path)
    {
        string extension = StartFile.Extension(path);
        return extension is "chd" or "nbz" or "td0" || IsPacked(path) || ArchivedImages.IsShrinkIt(path)
            ? extension.ToUpperInvariant()
            : null;
    }

    /// <summary>
    ///  Gets whether a file is a program, which can go by its name: an Atari ST's looks for files beside it.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>Whether it is, by its extension.</returns>
    internal static bool IsProgram(string path) => StartFile.Extension(path) is "prg" or "app" or "tos" or "ttp";

    /// <summary>
    ///  Copies an image, compressing or unpacking it when the copy's name says that it is otherwise than the file.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="copy">The copy's path, where there is no file.</param>
    /// <param name="name">The name that the copy is to have, or null for its path's.</param>
    /// <exception cref="InvalidDataException">The file is damaged.</exception>
    /// <exception cref="IOException">It cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static void CopyAs(string path, string copy, string? name = null)
    {
        bool compress = IsCompressed(name ?? copy);
        if (IsCompressed(path) == compress)
        {
            File.Copy(path, copy);
            return;
        }

        using FileStream to = new(copy, FileMode.CreateNew);
        if (compress)
        {
            using FileStream from = Open(path);
            Compress(from, to);
        }
        else
        {
            Unpack(path, to, Longest);
        }
    }

    /// <summary>
    ///  Compresses an image with gzip.
    /// </summary>
    /// <param name="from">The image.</param>
    /// <param name="to">Where to.</param>
    internal static void Compress(Stream from, Stream to)
    {
        using GZipStream packed = new(to, CompressionLevel.SmallestSize, leaveOpen: true);
        from.CopyTo(packed);
    }

    /// <summary>
    ///  Gets an image's length by what its file says, without unpacking it.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The length, or null for a .zip file, or one that isn't there or can't be read.</returns>
    internal static long? LengthOf(string path)
    {
        if (StartFile.Extension(path) == "zip" || !File.Exists(path)) { return null; }
        try
        {
            if (!IsGzip(path)) { return new FileInfo(path).Length; }
            using FileStream file = Open(path);
            return UnpackedLength(file);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return null;
        }
    }

    /// <summary>
    ///  Reads an image whole, unpacked when it is compressed, with a KryoFlux disk's other tracks as
    ///  <see cref="KryoFluxImage.ReadFile(string)"/> does.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>
    ///  The image's bytes and its extension, with the dot: the file's own for one that isn't compressed, and for a
    ///  .zip file that is a KryoFlux disk's tracks or has no image in it.
    /// </returns>
    /// <exception cref="InvalidDataException">
    ///  It is damaged or too large, or is a .zip file of several images.
    /// </exception>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static (byte[] Bytes, string Extension) ReadFile(string path)
    {
        if (IsGzip(path))
        {
            using MemoryStream image = new();
            Unpack(path, image, Longest);
            return (image.ToArray(), Path.GetExtension(NameIn(path)));
        }

        if (IsPacked(path))
        {
            using ZipArchive archive = OpenZip(path);
            if (OnlyImage(archive, path) is { } entry)
            {
                using MemoryStream image = new();
                using Stream from = entry.Open();
                Copy(from, image, Longest, entry.FullName);
                return (image.ToArray(), Path.GetExtension(entry.FullName));
            }
        }

        return (KryoFluxImage.ReadFile(path), Path.GetExtension(path));
    }

    /// <summary>
    ///  Gets an image's extension, as <see cref="ReadFile"/> gives it.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The extension, with the dot. A compressed file that doesn't read gives its own.</returns>
    internal static string ExtensionOf(string path)
    {
        if (IsPacked(path))
        {
            try
            {
                if (IsGzip(path)) { return Path.GetExtension(NameIn(path)); }
                using ZipArchive archive = OpenZip(path);
                if (OnlyImage(archive, path) is { } entry) { return Path.GetExtension(entry.FullName); }
            }
            catch (Exception exception) when (exception is IOException or InvalidDataException or UnauthorizedAccessException)
            {
                // Reading it says so.
            }
        }

        return Path.GetExtension(path);
    }

    /// <summary>
    ///  Gets the name of the image in a gzip file: the file's own without <c>.gz</c>, with the extension that its header gives
    ///  when it has none of an image.
    /// </summary>
    /// <param name="path">The gzip file.</param>
    /// <returns>The name, without folders.</returns>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static string NameIn(string path)
    {
        string name = Path.GetFileNameWithoutExtension(path);
        if (IsImage(name)) { return name; }
        using FileStream file = Open(path);
        return NameIn(name, file);
    }

    /// <summary>
    ///  Unpacks a gzip file.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="to">Where to.</param>
    /// <param name="longest">The most bytes to unpack.</param>
    /// <exception cref="InvalidDataException">It is damaged, or longer.</exception>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static void Unpack(string path, Stream to, long longest)
    {
        using FileStream file = Open(path);
        Unpack(file, to, longest, Path.GetFileName(path));
    }

    /// <summary>
    ///  Compresses an image with gzip.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>The gzip file's bytes.</returns>
    internal static byte[] Compress(byte[] image)
    {
        using MemoryStream from = new(image, writable: false);
        using MemoryStream to = new();
        Compress(from, to);
        return to.ToArray();
    }

    /// <summary>
    ///  Unpacks a gzip file's bytes.
    /// </summary>
    /// <param name="file">The bytes.</param>
    /// <param name="name">What the file is called.</param>
    /// <returns>The image.</returns>
    /// <exception cref="InvalidDataException">It is damaged, or too large.</exception>
    internal static byte[] Unpack(byte[] file, string name)
    {
        using MemoryStream from = new(file, writable: false);
        using MemoryStream to = new();
        Unpack(from, to, Longest, name);
        return to.ToArray();
    }

    /// <summary>
    ///  Unpacks a gzip file that is open.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="to">Where to.</param>
    /// <param name="longest">The most bytes to unpack.</param>
    /// <param name="name">What it is called.</param>
    /// <exception cref="InvalidDataException">It is damaged, or longer.</exception>
    /// <exception cref="IOException">It cannot be read.</exception>
    internal static void Unpack(Stream file, Stream to, long longest, string name)
    {
        using GZipStream from = new(file, CompressionMode.Decompress, leaveOpen: true);
        long length = Copy(from, to, longest, name);

        // .NET does not say when a gzip file is cut short.
        if (length == 0 || UnpackedLength(file) != (uint)length)
        {
            throw new InvalidDataException($"{name} is cut short, or is not one image compressed with gzip.");
        }
    }

    /// <summary>
    ///  Copies an image that is unpacked as it is read.
    /// </summary>
    /// <param name="from">The image.</param>
    /// <param name="to">Where to.</param>
    /// <param name="longest">The most bytes to copy.</param>
    /// <param name="name">What it is called.</param>
    /// <returns>How many bytes it has.</returns>
    /// <exception cref="InvalidDataException">It is damaged, or longer.</exception>
    internal static long Copy(Stream from, Stream to, long longest, string name)
    {
        byte[] buffer = new byte[81920];
        long total = 0;
        while (true)
        {
            int read;
            try
            {
                read = from.Read(buffer);
            }
            catch (InvalidDataException exception)
            {
                throw new InvalidDataException($"{name} is damaged.", exception);
            }

            if (read == 0) { return total; }
            total += read;

            // What an archive says of its size need not be so.
            if (total > longest)
            {
                throw new InvalidDataException($"{name} is too large to be a disk, tape or cartridge image.");
            }

            to.Write(buffer, 0, read);
        }
    }

    // The last four bytes of a gzip file are the length of what is in it.
    private static uint UnpackedLength(Stream file)
    {
        byte[] end = new byte[4];
        if (file.Length <= end.Length) { return 0; }
        file.Seek(-end.Length, SeekOrigin.End);
        file.ReadExactly(end);
        return BinaryPrimitives.ReadUInt32LittleEndian(end);
    }

    private static bool IsImage(string name) => ArchivedImages.IsImage(name)
        || ArchivedImages.IsShrinkIt(name)
        || (s_unstarted.Contains(StartFile.Extension(name)) && !ArchivedImages.IsHidden(name));

    // The image in a .zip file, the only one or the only one that a machine starts with; or null when it has none, or is a KryoFlux disk, which is read as a .zip file.
    private static ZipArchiveEntry? OnlyImage(ZipArchive archive, string path)
    {
        ZipArchiveEntry[] images = [.. archive.Entries.Where(entry => entry.Length != 0 && IsImage(entry.FullName))];

        // One that a machine starts with is the image that a drive takes, whatever others there are.
        ZipArchiveEntry[] started = [.. images.Where(entry => !s_unstarted.Contains(StartFile.Extension(entry.FullName)))];
        if (started.Length != 0) { images = started; }

        if (images.Length == 0 || images.Any(entry => KryoFluxImage.IsTrack(entry.FullName))) { return null; }
        return images.Length == 1
            ? images[0]
            : throw new InvalidDataException($"{Path.GetFileName(path)} has {images.Length} images in it: extract them, and open one.");
    }

    private static string NameIn(string name, Stream file)
    {
        // The header is ten bytes, whose fourth says which of the parts after it there are.
        const int HasExtra = 4;
        const int HasName = 8;
        byte[] header = new byte[10];
        if (file.ReadAtLeast(header, header.Length, throwOnEndOfStream: false) < header.Length
            || header is not [0x1F, 0x8B, ..]
            || (header[3] & HasName) == 0)
        {
            return name;
        }

        if ((header[3] & HasExtra) != 0) { file.Seek(file.ReadByte() + (file.ReadByte() << 8), SeekOrigin.Current); }
        List<byte> bytes = [];
        int next = file.ReadByte();
        while (next > 0 && bytes.Count < LongestName)
        {
            bytes.Add((byte)next);
            next = file.ReadByte();
        }

        string own = Encoding.Latin1.GetString([.. bytes]);
        return IsImage(own) ? name + Path.GetExtension(own) : name;
    }

    private static ZipArchive OpenZip(string path)
    {
        FileStream file = Open(path);
        try
        {
            return new(file);
        }
        catch
        {
            file.Dispose();
            throw;
        }
    }

    private static FileStream Open(string path) => new(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
}
