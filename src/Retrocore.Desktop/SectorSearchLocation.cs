// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  The sectors of an image that have some text or bytes, in the image explorer.
/// </summary>
/// <param name="text">What is sought, as it was typed.</param>
/// <param name="place">The image's path or name.</param>
/// <param name="isHex">Whether it is bytes in hex rather than text.</param>
/// <param name="within">The place on the image that was shown.</param>
internal sealed class SectorSearchLocation(string text, string place, bool isHex, ImageLocation within)
    : SearchLocation(text, place, contents: true, within)
{
    // More than anyone reads; a search that finds so many needs more text.
    private const int MostSectors = 5000;

    /// <inheritdoc/>
    internal override string Path => $"Sectors with {(isHex ? "bytes" : "text")} \"{Text}\" in {Place}";

    /// <inheritdoc/>
    internal override string NameHeading => "Sector";

    /// <inheritdoc/>
    internal override string TypeHeading => "Belongs To";

    /// <inheritdoc/>
    internal override string SizeHeading => "";

    /// <inheritdoc/>
    internal override string DetailHeading => "Found";

    /// <inheritdoc/>
    internal override bool IsDetailText => true;

    /// <inheritdoc/>
    internal override string? ColumnsFor(double width) => width switch
    {
        >= 700 => "190,220,0,*",
        >= 450 => "150,120,0,*",
        _ => "130,0,0,*"
    };

    /// <inheritdoc/>
    internal override MediaListing List(CancellationToken cancellation)
    {
        SectorSearch search = isHex
            ? ByteDocument.Parse(Text) is { Mask: 0xFF } typed
                ? SectorSearch.ForBytes(typed.Bytes)
                : throw new InvalidDataException("Type bytes as pairs of hex digits, such as A9 00 8D.")
            : SectorSearch.ForText(Text)
                ?? throw new InvalidDataException("Only plain letters, digits and signs can be found in sectors.");

        // On all of its volumes, as a search for files is.
        MediaImage image = Within?.Image.Again() ?? throw new InvalidOperationException("There is no image to search.");
        List<MediaItem> items = [];
        List<string> problems = [];
        int?[] volumes = image.Volumes.Count == 0 ? [null] : [.. Enumerable.Range(1, image.Volumes.Count).Select(number => (int?)number)];
        foreach (int? number in volumes)
        {
            if (number is { } tape && image.Volumes[tape - 1] is ITapeVolume)
            {
                throw new InvalidDataException("A tape has no sectors to look in.");
            }

            ISectorVolume volume = (number is { } on ? image.Volumes[on - 1] as ISectorVolume : null) ?? image.Sectors(number);
            SectorMap map = volume.Map();
            ImageLocation shown = new(image, number);
            bool hasScreenCodes = volume is RawDisk || FilePreview.IsApple(volume.FileSystem);
            for (int index = 0; index < map.Sectors.Count; index++)
            {
                cancellation.ThrowIfCancellationRequested();
                byte[] sector;
                try
                {
                    sector = volume.ReadSector(index);
                }
                catch (InvalidDataException)
                {
                    // The map says that it doesn't read.
                    continue;
                }

                if (search.Find(sector, hasScreenCodes) is not { } match) { continue; }
                if (items.Count == MostSectors)
                {
                    problems.Add($"These are the first {MostSectors:N0}. Look for something longer to find fewer.");
                    return Listing();
                }

                string name = map.NameOf(index);
                string where = volumes.Length > 1 ? $"Volume {number}, {name}" : $"{char.ToUpperInvariant(name[0])}{name[1..]}";
                items.Add(new(MediaItemKind.File, where, DiskMapPanel.OwnerOf(map, index, isLost: false))
                {
                    Detail = $"{match.Before}{match.Found}{match.After}",
                    DetailOrder = items.Count,
                    Image = image.Path,
                    Sector = new(shown, index, match),
                    Describe = () => FilePreview.Bytes("", new MediaFile("", "", ""), sector).Text
                });
            }
        }

        return Listing();

        MediaListing Listing() => new(items, $"{items.Count:N0} {(items.Count == 1 ? "sector" : "sectors")} found", problems);
    }
}
