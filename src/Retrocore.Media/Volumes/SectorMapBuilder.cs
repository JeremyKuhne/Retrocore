// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  Collects what has each of a volume's sectors.
/// </summary>
/// <remarks>
///  <para>
///   One that nothing is said of is used when a file has it and free when none does, as on a file system that keeps no
///   table of what is free.
///  </para>
/// </remarks>
/// <param name="count">How many sectors there are.</param>
internal sealed class SectorMapBuilder(int count)
{
    private readonly SectorKind?[] _kinds = new SectorKind?[count];
    private readonly IReadOnlyList<string>?[] _files = new IReadOnlyList<string>?[count];
    private readonly int[] _orders = [.. Enumerable.Repeat(-1, count)];
    private int _claimed;

    /// <summary>
    ///  Says what the volume says of a sector.
    /// </summary>
    /// <param name="index">The sector. One past the disk is ignored.</param>
    /// <param name="kind">What it is.</param>
    internal void Mark(int index, SectorKind kind)
    {
        if (index >= 0 && index < count) { _kinds[index] = kind; }
    }

    /// <summary>
    ///  Gets what was said last of what the volume says of a sector.
    /// </summary>
    /// <param name="index">The sector.</param>
    /// <returns>What it is, or null when nothing was said.</returns>
    internal SectorKind? KindOf(int index) => _kinds[index];

    /// <summary>
    ///  Says what a sector is when no file has it, once the files' are claimed.
    /// </summary>
    /// <param name="index">The sector. One past the disk is ignored.</param>
    /// <param name="kind">What it is.</param>
    internal void MarkUnclaimed(int index, SectorKind kind)
    {
        if (index >= 0 && index < count && _files[index] is null) { _kinds[index] = kind; }
    }

    /// <summary>
    ///  Gives a file a sector, in the order of its contents.
    /// </summary>
    /// <param name="index">The sector. One past the disk is ignored.</param>
    /// <param name="file">The file's path alone, the same list for each of its sectors.</param>
    /// <param name="isContents">Whether it has some of the file's contents, and is not a list of its sectors.</param>
    internal void Claim(int index, IReadOnlyList<string> file, bool isContents = true)
    {
        if (index < 0 || index >= count) { return; }
        if (isContents && _orders[index] < 0) { _orders[index] = _claimed++; }
        IReadOnlyList<string>? others = _files[index];
        _files[index] = others is null ? file : others.Contains(file[0]) ? others : [.. others, .. file];
    }

    /// <summary>
    ///  Gets what has each sector.
    /// </summary>
    /// <returns>Each one's use.</returns>
    internal IReadOnlyList<SectorUse> Build() =>
    [
        .. Enumerable.Range(0, count).Select(index => new SectorUse(
            _kinds[index] ?? (_files[index] is null ? SectorKind.Free : SectorKind.Used),
            _files[index] ?? [])
        {
            Order = _orders[index]
        })
    ];
}
