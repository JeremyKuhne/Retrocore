// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Commodore;

/// <summary>
///  The sectors that a disk's tracks have, such as a G64's, G71's or NIB's.
/// </summary>
/// <param name="Layout">How they are numbered.</param>
/// <param name="Sectors">Their bytes in order, those that did not read as zeros.</param>
/// <param name="Unreadable">Those that did not read, as "track 18, sector 0".</param>
internal sealed record GcrSectors(GcrDiskLayout Layout, byte[] Sectors, IReadOnlyList<string> Unreadable)
{
    /// <summary>
    ///  Reads an image's sectors, as the DOS that formatted the disk numbers them.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <returns>Its sectors.</returns>
    /// <exception cref="InvalidDataException">The image does not read.</exception>
    internal static GcrSectors Read(ReadOnlySpan<byte> image) => Read(G64Format.Read(image));

    /// <summary>
    ///  Reads a disk's sectors, as the DOS that formatted it numbers them.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <returns>Its sectors.</returns>
    internal static GcrSectors Read(CommodoreDisk disk)
    {
        if (disk.Back is { HasWriting: true })
        {
            (byte[] both, IReadOnlyList<string> lost) = D71Format.Write(disk);
            return new(GcrDiskLayout.Drive1571, both, lost);
        }

        // The disk's header says which DOS it has. Without one, DOS 1 has a twentieth sector on tracks 18 to 24.
        (byte[] sectors, IReadOnlyList<string> unreadable) = D64Format.Write(disk);
        CommodoreDos dos = GcrDiskLayout.DosOf(sectors) ?? Guess();
        if (dos == CommodoreDos.Dos1) { (sectors, unreadable) = D67Format.Write(disk); }

        return new(dos == CommodoreDos.Dos1 ? GcrDiskLayout.Dos1 : GcrDiskLayout.Dos2, sectors, unreadable);

        CommodoreDos Guess()
        {
            IEnumerable<string> more = D64Format.Omitted(disk, CommodoreDos.Dos2);
            string[] twentieth = [.. Enumerable.Range(18, 7).Select(track => $"track {track}, sector 19")];
            return more.Intersect(twentieth).Any() ? CommodoreDos.Dos1 : CommodoreDos.Dos2;
        }
    }

    /// <summary>
    ///  Gets whether each sector did not read.
    /// </summary>
    /// <returns>A value for each, in order.</returns>
    internal bool[] Lost()
    {
        HashSet<string> lost = [.. Unreadable];
        GcrDiskLayout layout = Layout;
        return
        [
            .. from track in Enumerable.Range(1, layout.Tracks)
               from sector in Enumerable.Range(0, layout.SectorsOn(track))
               select lost.Contains($"track {track}, sector {sector}")
        ];
    }

    /// <summary>
    ///  Gets whether a disk has what these sectors leave out: a sector with two good copies that differ, one numbered past its
    ///  track's last, or writing at a half-track or past track 35.
    /// </summary>
    /// <param name="disk">The disk that these were read from.</param>
    /// <returns>Whether it does.</returns>
    internal bool Omits(CommodoreDisk disk)
    {
        CommodoreDos dos = ReferenceEquals(Layout, GcrDiskLayout.Dos1) ? CommodoreDos.Dos1 : CommodoreDos.Dos2;
        return Side(disk, 0) || (disk.Back is { } back && Side(back, 1));

        bool Side(CommodoreDisk surface, int side) =>
            D64Format.Omitted(surface, dos, side).Count != 0 || D64Format.Conflicting(surface, dos, side).Count != 0;
    }

    /// <summary>
    ///  Changes sectors of the image where they are on its tracks, as the drive writes them, and nothing else.
    /// </summary>
    /// <param name="image">The image that these were read from.</param>
    /// <param name="before">The sectors as they are.</param>
    /// <param name="after">The sectors as they are to be.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="InvalidDataException">
    ///  A sector that is to change is not on its track, or what is written there does not read, or takes another's place.
    /// </exception>
    internal byte[] Replace(ReadOnlySpan<byte> image, ReadOnlySpan<byte> before, ReadOnlySpan<byte> after) =>
        G64Format.WithSectors(image, before, after, Layout);
}
