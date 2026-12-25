// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.IO.Compression;

namespace Retrocore.Media.Floppy;

/// <summary>
///  A disk that a KryoFlux read, whose tracks are a stream file each (<see cref="KryoFluxStream"/>).
/// </summary>
/// <remarks>
///  <para>
///   The files are named for their cylinder and side: <c>track00.0.raw</c>, <c>track00.1.raw</c>, <c>track01.0.raw</c>,
///   with any words before the number. An image here is one file, so <see cref="ReadFile(string)"/> puts a disk's files together
///   as a ZIP file, which is also how disks of them are kept and exchanged.
///  </para>
/// </remarks>
public sealed class KryoFluxImage
{
    /// <summary>
    ///  The format's name.
    /// </summary>
    public const string Name = "KryoFlux";

    private const string Extension = ".raw";

    // More than any disk's streams take: 5 revolutions of a track are up to 330 KB. With the limit on a stream's time, a
    // damaged or hostile file can't fill the memory.
    private const long Longest = 256 * 1024 * 1024;
    private const long LongestTrack = 8 * 1024 * 1024;

    private readonly List<(int Cylinder, int Side, KryoFluxStream Stream)> _tracks = [];

    private KryoFluxImage()
    {
    }

    /// <summary>
    ///  Gets the tracks that the KryoFlux says it did not read well, as cylinder and side.
    /// </summary>
    public IReadOnlyList<(int Cylinder, int Side)> Failed =>
        [.. _tracks.Where(track => track.Stream.HasFailed).Select(track => (track.Cylinder, track.Side))];

    /// <summary>
    ///  Gets whether a file is, by its name, a track of a disk.
    /// </summary>
    /// <param name="name">The file's name or path.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsTrack(string name) => Track(name) is not null;

    /// <summary>
    ///  Leaves one file for each disk in a list of files: the first that is listed of a disk's tracks.
    /// </summary>
    /// <param name="files">The files' names or paths, whatever they are.</param>
    /// <returns>The others, and one track of each disk.</returns>
    public static IEnumerable<string> OnePerDisk(IEnumerable<string> files)
    {
        ArgumentNullException.ThrowIfNull(files);
        HashSet<string> disks = [with(StringComparer.OrdinalIgnoreCase)];
        return files.Where(file => Track(file) is not { } track || disks.Add(track.Disk));
    }

    /// <summary>
    ///  Gets the files that opening one reads: itself, or for a disk's track all of its tracks.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>The files, in order of their names.</returns>
    /// <exception cref="IOException">The folder cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    public static IReadOnlyList<FileInfo> Files(string path)
    {
        ArgumentNullException.ThrowIfNull(path);
        FileInfo file = new(path);
        if (Track(file.Name) is not { } track || file.Directory is not { } folder) { return [file]; }
        return
        [
            .. folder.EnumerateFiles()
                .Where(other => Track(other.Name)?.Disk.Equals(track.Disk, StringComparison.OrdinalIgnoreCase) == true)
                .OrderBy(other => other.Name, StringComparer.OrdinalIgnoreCase)
        ];
    }

    /// <summary>
    ///  Reads an image file whole, whatever its format. One that is a track's stream is read with the rest of its disk's,
    ///  the files beside it whose names differ from its own only by the track.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <returns>Its bytes, or for a stream a ZIP file of the disk's.</returns>
    /// <exception cref="IOException">A file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    /// <exception cref="InvalidDataException">The streams are too large to be a disk's.</exception>
    public static byte[] ReadFile(string path) => ReadFile(path, out _);

    /// <summary>
    ///  Reads an image file whole, as <see cref="ReadFile(string)"/> does, and gives the file's own bytes too.
    /// </summary>
    /// <param name="path">The file.</param>
    /// <param name="own">The file's own bytes, which differ from the image's for a stream alone.</param>
    /// <returns>Its bytes, or for a stream a ZIP file of the disk's.</returns>
    /// <exception cref="IOException">A file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    /// <exception cref="InvalidDataException">The streams are too large to be a disk's.</exception>
    public static byte[] ReadFile(string path, out byte[] own)
    {
        ArgumentNullException.ThrowIfNull(path);
        own = File.ReadAllBytes(path);
        if (!IsTrack(path) || !KryoFluxStream.IsNamedStream(own)) { return own; }

        IReadOnlyList<FileInfo> files = Files(path);
        if (files.Sum(file => file.Length) > int.MaxValue / 2) { throw TooLarge(); }
        using MemoryStream image = new();
        using (ZipArchive archive = new(image, ZipArchiveMode.Create, leaveOpen: true))
        {
            foreach (FileInfo file in files)
            {
                ZipArchiveEntry entry = archive.CreateEntry(file.Name, CompressionLevel.NoCompression);

                // The same files make the same image.
                entry.LastWriteTime = new(1980, 1, 1, 0, 0, 0, TimeSpan.Zero);
                using Stream to = entry.Open();
                to.Write(File.ReadAllBytes(file.FullName));
            }
        }

        return image.ToArray();
    }

    /// <summary>
    ///  Gets whether an image is one: a ZIP file with a stream named for its track.
    /// </summary>
    /// <param name="image">The file's bytes.</param>
    /// <returns>Whether it is.</returns>
    public static bool IsKryoFlux(ReadOnlySpan<byte> image)
    {
        if (!image.StartsWith("PK\x03\x04"u8)) { return false; }
        try
        {
            using ZipArchive archive = new(new MemoryStream(image.ToArray()));
            if (archive.Entries.FirstOrDefault(IsTrack) is not { } entry) { return false; }
            return entry.Length <= LongestTrack && KryoFluxStream.IsNamedStream(Contents(entry));
        }
        catch (InvalidDataException)
        {
            return false;
        }
    }

    /// <summary>
    ///  Reads an image.
    /// </summary>
    /// <param name="image">The file's bytes: a ZIP file of a disk's streams.</param>
    /// <returns>The image.</returns>
    /// <exception cref="InvalidDataException">
    ///  It has no streams, or those of more than one disk, or one that is damaged.
    /// </exception>
    public static KryoFluxImage Read(byte[] image)
    {
        ArgumentNullException.ThrowIfNull(image);
        if (!image.AsSpan().StartsWith("PK"u8) && KryoFluxStream.IsNamedStream(image))
        {
            throw new InvalidDataException("The file is one track that a KryoFlux read, whose name doesn't say which, as track00.0.raw does.");
        }

        using ZipArchive archive = new(new MemoryStream(image));
        ZipArchiveEntry[] entries = [.. archive.Entries.Where(IsTrack)];
        if (entries.Length == 0)
        {
            throw new InvalidDataException("The file has no KryoFlux streams, such as track00.0.raw, in it.");
        }

        string[] disks = [.. entries.Select(entry => Track(entry.FullName)?.Disk ?? "").Distinct(StringComparer.OrdinalIgnoreCase)];
        if (disks.Length > 1)
        {
            throw new InvalidDataException(
                $"The file has the KryoFlux streams of {disks.Length} disks, {string.Join(", ", disks.Select(disk => $"{disk}00.0{Extension}"))}: extract them, and open one.");
        }

        KryoFluxImage read = new();
        long total = 0;
        foreach (ZipArchiveEntry entry in entries)
        {
            if (Track(entry.FullName) is not { } track) { continue; }
            total += entry.Length;
            if (entry.Length > LongestTrack || total > Longest) { throw TooLarge(); }

            try
            {
                read._tracks.Add((track.Cylinder, track.Side, KryoFluxStream.Read(Contents(entry))));
            }
            catch (InvalidDataException exception)
            {
                throw new InvalidDataException($"{entry.Name}: {exception.Message}", exception);
            }
        }

        return read;
    }

    /// <summary>
    ///  Lists the captures of the disk's tracks.
    /// </summary>
    /// <returns>The captures.</returns>
    internal IEnumerable<FluxCapture> Captures()
    {
        foreach ((int cylinder, int side, KryoFluxStream stream) in _tracks)
        {
            yield return new(cylinder, side, stream.TickNanoseconds, stream.Intervals)
            {
                IndexTicks = stream.IndexTicks,
            };
        }
    }

    // An entry never gives more than the length it says.
    private static byte[] Contents(ZipArchiveEntry entry)
    {
        byte[] contents = new byte[entry.Length];
        using Stream from = entry.Open();
        return contents[..from.ReadAtLeast(contents, contents.Length, throwOnEndOfStream: false)];
    }

    private static bool IsTrack(ZipArchiveEntry entry) => Track(entry.FullName) is not null
        && !entry.FullName.StartsWith("__MACOSX/", StringComparison.Ordinal);

    // What a stream's name says: "track" and any other words before the number, then the cylinder, a dot and the side.
    private static (string Disk, int Cylinder, int Side)? Track(string path)
    {
        if (!path.EndsWith(Extension, StringComparison.OrdinalIgnoreCase)) { return null; }

        // A Macintosh leaves a second, hidden file for each on other systems' disks, with only its Finder information.
        if (Path.GetFileName(path).StartsWith("._", StringComparison.Ordinal)) { return null; }
        string name = path[..^Extension.Length];
        if (name is not [.., >= '0' and <= '9', >= '0' and <= '9', '.', '0' or '1']) { return null; }
        return (name[..^4], int.Parse(name.AsSpan(name.Length - 4, 2), CultureInfo.InvariantCulture), name[^1] - '0');
    }

    private static InvalidDataException TooLarge() => new("The KryoFlux streams are too large to be a disk's.");
}
