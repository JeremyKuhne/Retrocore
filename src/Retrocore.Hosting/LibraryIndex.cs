// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using Retrocore.Media.Volumes;

namespace Retrocore.Hosting;

/// <summary>
///  A library's index, in local data: each image's length, time, hashes and metadata, by its path inside the library,
///  so browsing a library reads the index rather than its images.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="Refresh"/> lists the library's files and reads one only when it is new, or its length or time changed
///   since it was indexed. A file whose bytes are in the cloud only, as OneDrive's files-on-demand keeps them, is
///   listed by its length and time and not read, so indexing does not download it; it is read once it is on the PC.
///   A file over <see cref="MostRead"/> bytes, larger than any floppy disk's image, is listed and not read either; a tape
///   recorded long enough as a WAV to be that large is listed without its hash and metadata. A compressed image,
///   such as <c>dos33.dsk.gz</c>, has the hashes and metadata of the image in it.
///  </para>
///  <para>
///   The index is kept in local data, <c>Libraries\</c>, in a file named by a hash of the library's folder's path, as
///   nothing of the hosts' own is written into a library. It is written atomically, and only when something in it changed.
///  </para>
/// </remarks>
internal sealed class LibraryIndex
{
    /// <summary>
    ///  The largest file the index reads, 64 MiB.
    /// </summary>
    internal const long MostRead = 64L * 1024 * 1024;

    private const int CurrentFormat = 3;

    private static readonly JsonSerializerOptions s_compact = new() { WriteIndented = false };

    // Refuses an object that names a key twice, as JsonObject would throw for it later.
    private static readonly JsonDocumentOptions s_strict = new() { AllowDuplicateProperties = false };

    // One for each index file, so that one library's files are not read twice at once.
    private static readonly ConcurrentDictionary<string, Lock> s_refreshing = new();

    private static volatile LibraryReading? s_reading;

    private LibraryIndex(string root, Dictionary<string, IndexedImage> images)
    {
        Root = root;
        Images = images;
    }

    /// <summary>
    ///  Gets how far reading a library's files is, for what waits for it to show, or null when none are being read.
    /// </summary>
    internal static LibraryReading? Reading => s_reading;

    /// <summary>
    ///  Gets the library's folder.
    /// </summary>
    internal string Root { get; }

    /// <summary>
    ///  Gets the library's files, by their paths inside it with <c>/</c> between folders.
    /// </summary>
    internal IReadOnlyDictionary<string, IndexedImage> Images { get; }

    /// <summary>
    ///  Gets how many files the last <see cref="Refresh"/> read.
    /// </summary>
    internal int Read { get; private init; }

    /// <summary>
    ///  Gets the index file of a library.
    /// </summary>
    /// <param name="localData">Local data's folder.</param>
    /// <param name="root">The library's folder, a full path.</param>
    /// <returns>The index file.</returns>
    internal static string FileFor(string localData, string root)
    {
        string normalized = Path.TrimEndingDirectorySeparator(root);
        if (LaunchMedia.PathComparison == StringComparison.OrdinalIgnoreCase)
        {
            normalized = normalized.ToUpperInvariant();
        }

        string key = Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(normalized)))[..32];
        return Path.Join(localData, "Libraries", key + ".json");
    }

    /// <summary>
    ///  Brings a library's index up to date with its files, reading only those new or changed since they were indexed,
    ///  and writes it when it changed.
    /// </summary>
    /// <param name="library">The library.</param>
    /// <param name="localData">Local data's folder, where the index is kept.</param>
    /// <param name="open">Opens a file to read it; by default, the file itself.</param>
    /// <returns>The index.</returns>
    internal static LibraryIndex Refresh(MediaLibrary library, string localData, Func<string, Stream>? open = null)
    {
        string file = FileFor(localData, library.Root);
        lock (s_refreshing.GetOrAdd(file, _ => new()))
        {
            try
            {
                return Update(library, file, open ?? Open);
            }
            finally
            {
                if (s_reading?.Library == library.Name) { s_reading = null; }
            }
        }
    }

    private static LibraryIndex Update(MediaLibrary library, string file, Func<string, Stream> open)
    {
        Dictionary<string, IndexedImage> known = Load(file, library.Root);
        Dictionary<string, IndexedImage> images = [with(LibraryFile.PathComparer)];
        bool changed = false;
        int read = 0;
        List<LibraryEntry> entries = library.Entries();
        foreach (LibraryEntry entry in entries)
        {
            if (known.TryGetValue(entry.Path, out IndexedImage? was)
                && was.Length == entry.Length
                && was.Written == entry.Written
                && (was.Sha256 is not null || entry.InCloud || entry.Length > MostRead))
            {
                // A file OneDrive moved to the cloud, or brought back, keeps its length and time.
                if (was.InCloud != entry.InCloud) { changed = true; }
                images[entry.Path] = was with { InCloud = entry.InCloud };
                continue;
            }

            changed = true;
            s_reading = new(library.Name, images.Count, entries.Count);
            IndexedImage image = new(entry.Length, entry.Written, Sha256: null, Metadata: [], InCloud: entry.InCloud);
            if (!entry.InCloud && entry.Length <= MostRead && library.FullPathOf(entry.Path) is { } full)
            {
                try
                {
                    byte[] bytes;
                    using (Stream stream = open(full))
                    {
                        // Sized for the file as it was listed, so it is copied again only if it has changed since.
                        using MemoryStream copy = new((int)entry.Length);
                        stream.CopyTo(copy);
                        if (PackedImage.IsCompressed(full))
                        {
                            // The library has the image, which the hashes and the metadata are of.
                            using MemoryStream unpacked = new();
                            copy.Position = 0;
                            PackedImage.Unpack(copy, unpacked, MostRead, Path.GetFileName(full));
                            bytes = unpacked.ToArray();
                        }
                        else
                        {
                            bytes = copy.Length == copy.Capacity ? copy.GetBuffer() : copy.ToArray();
                        }
                    }

                    read++;
                    image = image with
                    {
                        Sha256 = Convert.ToHexStringLower(SHA256.HashData(bytes)),
                        SectorsSha256 = SectorHash.Of(bytes, PackedImage.KindOf(full)),
                        Metadata = ImageMetadata.Read(PackedImage.KindOf(full), bytes),
                    };
                }
                catch (Exception exception) when (exception is IOException or InvalidDataException or UnauthorizedAccessException)
                {
                    // A file that cannot be read now, or a compressed one that is damaged, is listed without its hash and metadata, and read at the next
                    // refresh.
                }
            }

            images[entry.Path] = image;
        }

        if (changed || known.Count != images.Count)
        {
            try
            {
                Save(file, library.Root, images);
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                // An index that cannot be written is made again at the next refresh.
            }
        }

        return new LibraryIndex(library.Root, images) { Read = read };
    }

    // Opens a file to read it, as a save may be replacing it meanwhile.
    private static FileStream Open(string path) =>
        new(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete, bufferSize: 65536, FileOptions.SequentialScan);

    // The index as it was written, or none for one missing, of another library, or that cannot be read.
    private static Dictionary<string, IndexedImage> Load(string file, string root)
    {
        Dictionary<string, IndexedImage> images = [with(LibraryFile.PathComparer)];
        try
        {
            if (!File.Exists(file)
                || JsonNode.Parse(File.ReadAllText(file), documentOptions: s_strict) is not JsonObject read
                || read["format"]?.GetValue<int>() != CurrentFormat
                || read["root"]?.GetValue<string>() is not { } indexed
                || !string.Equals(Path.TrimEndingDirectorySeparator(indexed), Path.TrimEndingDirectorySeparator(root), LaunchMedia.PathComparison)
                || read["images"] is not JsonObject entries)
            {
                return images;
            }

            foreach ((string path, JsonNode? node) in entries)
            {
                if (node is not JsonObject entry) { continue; }
                images.TryAdd(path, new IndexedImage(
                    entry["length"]?.GetValue<long>() ?? -1,
                    new DateTime(entry["written"]?.GetValue<long>() ?? 0, DateTimeKind.Utc),
                    entry["sha256"]?.GetValue<string>(),
                    entry["metadata"] as JsonObject is { } metadata ? (JsonObject)metadata.DeepClone() : [],
                    entry["inCloud"]?.GetValue<bool>() == true)
                {
                    SectorsSha256 = entry["sectorsSha256"]?.GetValue<string>()
                });
            }
        }
        catch (Exception exception) when (exception is JsonException
            or InvalidOperationException
            or FormatException
            or ArgumentException
            or IOException
            or UnauthorizedAccessException)
        {
            // An index that cannot be read is made again.
            images.Clear();
        }

        return images;
    }

    // Writes the index.
    private static void Save(string file, string root, Dictionary<string, IndexedImage> images)
    {
        JsonObject entries = [];
        foreach ((string path, IndexedImage image) in images.OrderBy(pair => pair.Key, StringComparer.Ordinal))
        {
            JsonObject entry = new()
            {
                ["length"] = image.Length,
                ["written"] = image.Written.Ticks,
            };

            if (image.Sha256 is not null) { entry["sha256"] = image.Sha256; }
            if (image.SectorsSha256 is not null) { entry["sectorsSha256"] = image.SectorsSha256; }
            if (image.Metadata.Count != 0) { entry["metadata"] = image.Metadata.DeepClone(); }
            if (image.InCloud) { entry["inCloud"] = true; }
            entries[path] = entry;
        }

        JsonObject index = new()
        {
            ["format"] = CurrentFormat,
            ["root"] = root,
            ["images"] = entries,
        };

        AtomicFile.WriteAllText(file, index.ToJsonString(s_compact));
    }
}
