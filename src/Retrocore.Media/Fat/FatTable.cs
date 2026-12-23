// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Fat;

/// <summary>
///  A volume's file allocation table: for each cluster, the next one of its file.
/// </summary>
/// <remarks>
///  <para>
///   A volume has two copies, and the last one is read. It is the one that TOS goes by: a disk's BIOS parameter block has
///   its place (Atari's GEMDOS Reference Manual, "Volume Structure"), and TOS 1.04 in Retrocore's machine writes it seconds
///   before the other.
///  </para>
/// </remarks>
/// <param name="image">The volume's bytes, which a change is made in.</param>
/// <param name="shape">Its shape.</param>
internal sealed class FatTable(byte[] image, FatShape shape)
{
    private const int Free = 0;
    private const int NarrowBad = 0xFF0;
    private const int WideBad = 0xFFF0;

    private int Last => shape.IsWide ? 0xFFFF : 0xFFF;

    private int Bad => shape.IsWide ? WideBad : NarrowBad;

    private int Start => shape.Reserved * shape.SectorSize;

    private int Current => Start + ((shape.Tables - 1) * shape.TableSectors * shape.SectorSize);

    /// <summary>
    ///  Gets whether both copies are the same, or there is only one.
    /// </summary>
    internal bool IsWhole
    {
        get
        {
            // What is past the last cluster's entry is nobody's.
            int entries = shape.Clusters + FatShape.FirstCluster;
            int bytes = shape.IsWide ? entries * 2 : ((entries * 3) + 1) / 2;
            int size = shape.TableSectors * shape.SectorSize;
            return shape.Tables == 1
                || image.AsSpan(Start, bytes).SequenceEqual(image.AsSpan(Start + size, bytes));
        }
    }

    /// <summary>
    ///  Gets the number of free clusters.
    /// </summary>
    internal int FreeClusters => All().Count(IsFree);

    /// <summary>
    ///  Gets every cluster's number.
    /// </summary>
    /// <returns>The numbers.</returns>
    internal IEnumerable<int> All() => Enumerable.Range(FatShape.FirstCluster, shape.Clusters);

    /// <summary>
    ///  Gets whether the volume has a cluster.
    /// </summary>
    /// <param name="cluster">The cluster's number.</param>
    /// <returns>Whether it does.</returns>
    internal bool Has(int cluster) =>
        cluster >= FatShape.FirstCluster && cluster < shape.Clusters + FatShape.FirstCluster;

    /// <summary>
    ///  Gets whether a cluster is free.
    /// </summary>
    /// <param name="cluster">The cluster.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsFree(int cluster) => Entry(cluster) == Free;

    /// <summary>
    ///  Gets whether a cluster is marked bad.
    /// </summary>
    /// <param name="cluster">The cluster.</param>
    /// <returns>Whether it is.</returns>
    internal bool IsBad(int cluster) => Entry(cluster) is int entry && entry >= Bad && entry < Bad + 8;

    /// <summary>
    ///  Follows a file's clusters.
    /// </summary>
    /// <param name="first">The first cluster, or 0 for a file with none.</param>
    /// <param name="problem">What stopped it before the last, or null.</param>
    /// <returns>The clusters, as far as they can be followed.</returns>
    internal List<int> Follow(int first, out string? problem)
    {
        problem = null;
        List<int> chain = [];
        if (first == 0) { return chain; }
        HashSet<int> seen = [];
        int cluster = first;
        while (true)
        {
            if (!Has(cluster))
            {
                problem = $"Its clusters lead to {cluster}, which the volume doesn't have.";
                return chain;
            }

            if (!seen.Add(cluster))
            {
                problem = $"Its clusters lead back to cluster {cluster}.";
                return chain;
            }

            if (IsFree(cluster) || IsBad(cluster))
            {
                problem = $"Its cluster {cluster} is marked {(IsFree(cluster) ? "free" : "bad")}.";
                return chain;
            }

            chain.Add(cluster);
            int next = Entry(cluster);
            if (next >= Bad + 8) { return chain; }
            cluster = next;
        }
    }

    /// <summary>
    ///  Gets the clusters that a file leads to: its own, and the one that following them stops at, such as one marked
    ///  free.
    /// </summary>
    /// <param name="first">The first cluster, or 0 for a file with none.</param>
    /// <returns>The clusters.</returns>
    internal List<int> Reached(int first)
    {
        List<int> chain = Follow(first, out string? problem);
        if (problem is null) { return chain; }
        int stop = chain.Count == 0 ? first : Entry(chain[^1]);
        if (Has(stop)) { chain.Add(stop); }
        return chain;
    }

    /// <summary>
    ///  Finds free clusters.
    /// </summary>
    /// <param name="count">How many.</param>
    /// <param name="kept">Those that are not to be given, though they are marked free.</param>
    /// <returns>The first ones.</returns>
    /// <exception cref="IOException">There are fewer.</exception>
    internal List<int> Find(int count, IReadOnlySet<int> kept)
    {
        List<int> found = [.. All().Where(cluster => IsFree(cluster) && !kept.Contains(cluster)).Take(count)];
        return found.Count == count
            ? found
            : throw new IOException(
                $"The volume has {(long)found.Count * shape.ClusterSize:N0} bytes free, "
                    + $"and this takes {(long)count * shape.ClusterSize:N0}.");
    }

    /// <summary>
    ///  Makes clusters a file's, in order.
    /// </summary>
    /// <param name="chain">The clusters.</param>
    internal void Link(IReadOnlyList<int> chain)
    {
        for (int i = 0; i < chain.Count; i++) { Set(chain[i], i + 1 < chain.Count ? chain[i + 1] : Last); }
    }

    /// <summary>
    ///  Frees clusters.
    /// </summary>
    /// <param name="chain">The clusters.</param>
    internal void Release(IReadOnlyList<int> chain)
    {
        foreach (int cluster in chain) { Set(cluster, Free); }
    }

    // A 12-bit entry is three nibbles, two of them in a byte and a half, the first entry's low ones first.
    private int Entry(int cluster)
    {
        if (shape.IsWide) { return Word(Current + (cluster * 2)); }
        int word = Word(Current + (cluster * 3 / 2));
        return (cluster & 1) != 0 ? word >> 4 : word & 0xFFF;
    }

    private void Set(int cluster, int value)
    {
        for (int copy = 0; copy < shape.Tables; copy++)
        {
            int table = Start + (copy * shape.TableSectors * shape.SectorSize);
            if (shape.IsWide)
            {
                Put(table + (cluster * 2), value);
                continue;
            }

            int place = table + (cluster * 3 / 2);
            int word = Word(place);
            Put(place, (cluster & 1) != 0 ? (word & 0x000F) | (value << 4) : (word & 0xF000) | value);
        }
    }

    private int Word(int offset) => BinaryPrimitives.ReadUInt16LittleEndian(image.AsSpan(offset));

    private void Put(int offset, int value) =>
        BinaryPrimitives.WriteUInt16LittleEndian(image.AsSpan(offset), (ushort)value);
}
