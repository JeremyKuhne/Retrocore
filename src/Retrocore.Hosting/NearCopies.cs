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
///   the same, and so are a WOZ and a plain one, by the sectors that <see cref="RawDisk"/> has of each. Sectors of one byte's value, as
///   empty ones are, say nothing, and neither do files too small or too large to be a floppy disk's sectors, as most flux
///   images are.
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

    private readonly List<(string Name, string Path, int Sectors)> _images = [];
    private readonly Dictionary<ulong, List<int>> _having = [];

    /// <summary>
    ///  Adds an image to find near-copies of.
    /// </summary>
    /// <param name="name">What to call it.</param>
    /// <param name="path">Where it is.</param>
    /// <param name="sectors">Its sectors, as <see cref="Read"/> gives them, or null for one that is near none.</param>
    internal void Add(string name, string path, IReadOnlySet<ulong>? sectors)
    {
        if (sectors is null)
        {
            _images.Add((name, path, int.MaxValue));
            return;
        }

        foreach (ulong sector in sectors)
        {
            ref List<int>? having = ref CollectionsMarshal.GetValueRefOrAddDefault(_having, sector, out _);
            having ??= [];
            having.Add(_images.Count);
        }

        _images.Add((name, path, sectors.Count));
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
        foreach ((int at, (string name, string path, int count)) in _images.Index())
        {
            int most = Math.Max(count, sectors.Count);
            int differ = most - shared[at];
            if (at == except || differ > most / 10) { continue; }
            if (nearest is null || differ < nearest.Sectors) { nearest = new(name, path, differ); }
        }

        return nearest;
    }

    /// <summary>
    ///  Reads what tells an image's sectors apart.
    /// </summary>
    /// <param name="path">The image.</param>
    /// <returns>
    ///  A hash of each sector that says something, or null when there are too few or it isn't of a floppy disk's size.
    /// </returns>
    /// <exception cref="InvalidDataException">It is a compressed file that is damaged.</exception>
    /// <exception cref="IOException">It cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static IReadOnlySet<ulong>? Read(string path)
    {
        if ((PackedImage.LengthOf(path) ?? new FileInfo(path).Length) is < LeastLength or > MostLength) { return null; }
        (byte[] file, string extension) = PackedImage.ReadFile(path);
        HashSet<ulong> sectors = SectorsOf(file, extension) ?? PiecesOf(file);
        return sectors.Count < LeastSectors ? null : sectors;
    }

    // The pieces of a file that isn't read as a disk. What comes before the sectors, such as a header, is less than one.
    private static HashSet<ulong> PiecesOf(ReadOnlySpan<byte> file)
    {
        int size = file.Length <= MostSmallSectors ? 256 : 512;
        HashSet<ulong> pieces = [];
        for (file = file[(file.Length % size)..]; file.Length != 0; file = file[size..])
        {
            AddTo(pieces, file[..size]);
        }

        return pieces;
    }

    private static void AddTo(HashSet<ulong> sectors, ReadOnlySpan<byte> sector)
    {
        if (sector.Length != 0 && sector.ContainsAnyExcept(sector[0])) { sectors.Add(HashOf(sector)); }
    }

    // The sectors that read, or null where the file can't be read as a disk.
    private static HashSet<ulong>? SectorsOf(byte[] image, string extension)
    {
        try
        {
            RawDisk disk = RawDisk.Open(image, extension);
            HashSet<ulong> sectors = [];
            foreach ((int index, RawSector sector) in disk.Sectors.Index())
            {
                if (sector.HasData && sector.Copy == 1) { AddTo(sectors, disk.ReadSector(index)); }
            }

            return sectors;
        }
        catch (Exception exception) when (exception is InvalidDataException or NotSupportedException or ArgumentException or IndexOutOfRangeException)
        {
            return null;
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
