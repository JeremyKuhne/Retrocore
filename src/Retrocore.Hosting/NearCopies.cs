// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Media.Volumes;

namespace Retrocore.Hosting;

/// <summary>
///  Finds disk images that are the same but for a few sectors.
/// </summary>
/// <remarks>
///  <para>
///   Images are compared by which sectors they have and not by where, so that one in DOS's sector order and one in ProDOS's are
///   the same, and so are a WOZ or a flux image and a plain one, by the sectors that <see cref="RawDisk"/> has of each. Sectors of
///   one byte's value, as empty ones are, say nothing, and neither do images too small or too large to be a floppy disk's.
///  </para>
/// </remarks>
internal sealed class NearCopies
{
    private const int LeastLength = 64 * 1024;
    private const int MostLength = 3 * 1024 * 1024;

    // One of up to this length can have sectors of 256 bytes.
    private const int MostSmallSectors = 200 * 1024;

    // Of fewer, a disk's operating system alone could be nearly all of it.
    private const int LeastSectors = 64;

    private readonly List<(string Name, int Sectors)> _images = [];
    private readonly Dictionary<ulong, List<int>> _having = [];

    /// <summary>
    ///  Adds an image to find near-copies of.
    /// </summary>
    /// <param name="name">What to call it.</param>
    /// <param name="sectors">Its sectors, as <see cref="Read"/> gives them, or null for one that is near none.</param>
    internal void Add(string name, IReadOnlySet<ulong>? sectors)
    {
        if (sectors is null)
        {
            _images.Add((name, int.MaxValue));
            return;
        }

        foreach (ulong sector in sectors)
        {
            ref List<int>? having = ref CollectionsMarshal.GetValueRefOrAddDefault(_having, sector, out _);
            having ??= [];
            having.Add(_images.Count);
        }

        _images.Add((name, sectors.Count));
    }

    /// <summary>
    ///  Finds the image that has most of another's sectors.
    /// </summary>
    /// <param name="sectors">The other's sectors.</param>
    /// <param name="except">Which image added, from 0, is the other itself and not to be found; or null.</param>
    /// <returns>
    ///  The first added of those with the fewest differences, or null when none has nine in ten of the sectors.
    /// </returns>
    internal NearCopy? Find(IReadOnlySet<ulong> sectors, int? except = null)
    {
        int[] shared = new int[_images.Count];
        foreach (ulong sector in sectors)
        {
            if (!_having.TryGetValue(sector, out List<int>? having)) { continue; }
            foreach (int image in having) { shared[image]++; }
        }

        NearCopy? nearest = null;
        foreach ((int at, (string name, int count)) in _images.Index())
        {
            int most = Math.Max(count, sectors.Count);
            int differ = most - shared[at];
            if (at == except || differ > most / 10) { continue; }
            if (nearest is null || differ < nearest.Sectors) { nearest = new(name, differ); }
        }

        return nearest;
    }

    /// <summary>
    ///  Reads what tells an image's sectors apart.
    /// </summary>
    /// <param name="path">The image.</param>
    /// <returns>
    ///  A hash of each sector that says something, or null when there are too few or it isn't a floppy disk's.
    /// </returns>
    /// <exception cref="InvalidDataException">It is a compressed file that is damaged.</exception>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static IReadOnlySet<ulong>? Read(string path)
    {
        if ((PackedImage.LengthOf(path) ?? new FileInfo(path).Length) is < LeastLength or > MostLength) { return null; }
        (byte[] file, string extension) = PackedImage.ReadFile(path);
        ReadOnlySpan<byte> image = SectorsOf(file, extension);

        // What comes before the sectors in a file read as it is, such as a header, is less than one.
        int size = image.Length <= MostSmallSectors ? 256 : 512;
        image = image[(image.Length % size)..];
        HashSet<ulong> sectors = [];
        for (; image.Length != 0; image = image[size..])
        {
            ReadOnlySpan<byte> sector = image[..size];
            if (sector.ContainsAnyExcept(sector[0])) { sectors.Add(HashOf(sector)); }
        }

        return sectors.Count < LeastSectors ? null : sectors;
    }

    // The sectors that read, one after another, or the file as it is where it can't be read as a disk.
    private static byte[] SectorsOf(byte[] image, string extension)
    {
        try
        {
            RawDisk disk = RawDisk.Open(image, extension);
            using MemoryStream sectors = new(image.Length);
            foreach ((int index, RawSector sector) in disk.Sectors.Index())
            {
                if (sector.HasData && sector.Copy == 1) { sectors.Write(disk.ReadSector(index)); }
            }

            return sectors.ToArray();
        }
        catch (Exception exception) when (exception is InvalidDataException or NotSupportedException or ArgumentException or IndexOutOfRangeException)
        {
            return image;
        }
    }

    private static ulong HashOf(ReadOnlySpan<byte> sector)
    {
        ulong hash = 14695981039346656037;
        foreach (ulong word in MemoryMarshal.Cast<byte, ulong>(sector))
        {
            hash = (hash ^ word) * 1099511628211;
            hash ^= hash >> 32;
        }

        return hash;
    }
}
