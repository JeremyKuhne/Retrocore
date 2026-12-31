// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Desktop;

/// <summary>
///  Two images compared: the files of both beside each other, and the sectors that differ and are of no file.
/// </summary>
/// <param name="Rows">The rows, in the order of the image compared against.</param>
/// <param name="Same">How many files are the same.</param>
/// <param name="Note">What was not compared, or null.</param>
internal sealed record ImageComparison(IReadOnlyList<CompareRow> Rows, int Same, string? Note)
{
    // Of more sectors, only the first are shown.
    private const int MostSectors = 4096;

    /// <summary>
    ///  Gets how many files differ.
    /// </summary>
    internal int Files => Rows.Count(row => row.Differs && row.Name is null);

    /// <summary>
    ///  Gets how many sectors differ that are of no file that does.
    /// </summary>
    internal int Sectors { get; init; }

    /// <summary>
    ///  Gets whether the volumes have different names.
    /// </summary>
    internal bool IsRenamed { get; init; }

    /// <summary>
    ///  Gets whether <see cref="Note"/> says that something can differ which was not compared.
    /// </summary>
    internal bool IsPartial { get; init; }

    /// <summary>
    ///  Gets how far apart the images are, to find the one closest to another. One of which nothing could be compared is
    ///  farther than any.
    /// </summary>
    internal (bool Nothing, int Files, bool Partial, int Sectors, bool Renamed) Distance =>
        (IsPartial && Files + Same + Sectors == 0, Files, IsPartial, Sectors, IsRenamed);

    /// <summary>
    ///  Gets how much differs in a few words, for a tab.
    /// </summary>
    internal string Badge => (Files, Sectors) switch
    {
        (0, 0) => IsRenamed ? "name differs" : IsPartial ? "partly compared" : "same",
        (0, 1) => "1 sector",
        (0, var sectors) => $"{sectors:N0} sectors",
        (1, _) => "1 differs",
        (var files, _) => $"{files:N0} differ"
    };

    /// <summary>
    ///  Gets how much differs, for a person to read.
    /// </summary>
    internal string Summary
    {
        get
        {
            List<string> parts = [];
            if (Files != 0 || Same != 0)
            {
                parts.Add(Files == 0 ? "No files differ" : $"{Files:N0} {(Files == 1 ? "file differs" : "files differ")}");
                parts.Add(Same == 0 ? "none are the same" : $"{Same:N0} {(Same == 1 ? "is" : "are")} the same");
            }

            if (Sectors != 0)
            {
                string outside = parts.Count == 0 ? "files" : "them";
                parts.Add($"{Sectors:N0} {(Sectors == 1 ? "sector" : "sectors")} outside {outside} {(Sectors == 1 ? "differs" : "differ")}");
            }

            if (IsRenamed) { parts.Add($"{(parts.Count == 0 ? "The" : "the")} volumes' names differ"); }
            if (parts.Count == 0) { return IsPartial ? "Nothing that was compared differs" : "Nothing differs"; }
            if (IsPartial) { parts.Add("not all was compared"); }
            return string.Join(", ", parts);
        }
    }

    /// <summary>
    ///  Compares two images.
    /// </summary>
    /// <param name="first">The one compared against.</param>
    /// <param name="second">The other.</param>
    /// <returns>What differs.</returns>
    /// <exception cref="InvalidDataException">Neither their files nor their sectors can be compared.</exception>
    internal static ImageComparison Of(ImageLocation first, ImageLocation second)
    {
        if (first.Volume is not { } ours || second.Volume is not { } theirs) { return OfSectors(first, second); }
        VolumeComparison compared = VolumeComparison.Compare(ours, theirs);
        List<CompareRow> rows = [.. compared.Every.Select(pair => Row(ours, theirs, pair))];
        bool isRenamed = ours.Name != theirs.Name;
        if (isRenamed)
        {
            rows.Add(new("The volume's name", First: null, Second: null, "differs", Differs: true, () => [])
            {
                Tip = compared.Rest.FirstOrDefault()
            });
        }

        if (ours is ISectorVolume map && theirs is ISectorVolume other)
        {
            rows.AddRange(compared.OtherSectors.Select(each => OfSectors(map, other, each.Indexes, each.Whose)));
        }

        // The names, which come first, and the sectors, which come last, have rows. What is between them says that a
        // directory doesn't read on one of the images.
        List<string> notes = [.. compared.Rest.SkipLast(compared.OtherSectors.Count).Skip(isRenamed ? 1 : 0), .. compared.NotCompared];
        if (first.Image.Volumes.Count > 1 || second.Image.Volumes.Count > 1)
        {
            notes.Add(first.Number == second.Number
                ? $"Only volume {first.Number} of each is compared."
                : $"Only volume {first.Number} of the first and volume {second.Number} of the second are compared.");
        }

        // A sector that did not read is zeros in the volume.
        notes.AddRange(NotesOf(first, "first"));
        notes.AddRange(NotesOf(second, "second"));
        return new(rows, compared.Same, notes.Count == 0 ? null : string.Join(" ", notes))
        {
            IsRenamed = isRenamed,
            IsPartial = notes.Count != 0,
            Sectors = compared.OtherSectors.Sum(each => each.Indexes.Count)
        };
    }

    // What of an image did not read.
    private static IEnumerable<string> NotesOf(ImageLocation place, string which) =>
        place.Number is { } number ? place.Image.ReadingOf(number).Notes.Select(note => $"On the {which}: {note}") : [];

    // Images whose files don't read are compared by their sectors alone.
    private static ImageComparison OfSectors(ImageLocation first, ImageLocation second)
    {
        RawDisk ours = first.Image.Sectors(volume: null);
        RawDisk theirs = second.Image.Sectors(volume: null);
        if (ours.Sectors.Count != theirs.Sectors.Count)
        {
            throw new InvalidDataException($"The images have {ours.Sectors.Count:N0} and {theirs.Sectors.Count:N0} sectors, and the files of one don't read, so they can't be compared.");
        }

        if (ours.Sectors.Count == 0)
        {
            throw new InvalidDataException("No sectors read on either image, as on a disk that is not formatted or is copy-protected, so they can't be compared.");
        }

        if (!ours.Sectors.Select(sector => sector.Address).SequenceEqual(theirs.Sectors.Select(sector => sector.Address)))
        {
            throw new InvalidDataException("The images have different sectors, and the files of one don't read, so they can't be compared.");
        }

        List<string> notes = ["Only the sectors are compared, as the files of one or both don't read."];
        bool isPartial = ours.LeavesOut || theirs.LeavesOut || ours.Sectors.Concat(theirs.Sectors).Any(sector => !sector.HasData);
        if (isPartial) { notes.Add("Some of a disk is in no sector that reads, as on a copy-protected one."); }

        int[] differing =
        [
            .. Enumerable.Range(0, ours.Sectors.Count).Where(index => !(Read(ours, index) ?? []).AsSpan().SequenceEqual(Read(theirs, index)))
        ];

        return new(differing.Length == 0 ? [] : [OfSectors(ours, theirs, differing, "of the disk")], Same: 0, string.Join(" ", notes))
        {
            IsPartial = isPartial,
            Sectors = differing.Length
        };
    }

    private static CompareRow OfSectors(ISectorVolume first, ISectorVolume second, IReadOnlyList<int> indexes, string whose)
    {
        string count = $"{indexes.Count:N0} {(indexes.Count == 1 ? "sector" : "sectors")}";
        return new($"{count} {whose.TrimEnd(',')}", First: null, Second: null, indexes.Count == 1 ? "differs" : "differ", Differs: true, () =>
        {
            SectorMap map = first.Map();
            return [.. indexes.Take(MostSectors).Select(index => new CompareBlock(map.NameOf(index), Read(first, index), Read(second, index)))];
        });
    }

    private static byte[]? Read(ISectorVolume volume, int index)
    {
        try
        {
            return volume.ReadSector(index);
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            return null;
        }
    }

    private static CompareRow Row(IMediaVolume first, IMediaVolume second, FilePair pair)
    {
        string says = pair.Difference is { } difference
            ? InShort(difference)
            : !pair.Reads ? "can't be read" : "same";

        return new(Name: null, pair.First, pair.Second, says, pair.Difference is not null, Bytes)
        {
            Tip = pair.Difference?.Text, Volumes = (first, second)
        };

        CompareBlock[] Bytes() => (pair.First ?? pair.Second)?.IsDirectory == true
            ? []
            : [new(Heading: null, Read(first, pair.First), Read(second, pair.Second))];

        string InShort(FileDifference difference)
        {
            if (difference.Kind == FileDifferenceKind.OnlyFirst) { return "only on the left"; }
            if (difference.Kind == FileDifferenceKind.OnlySecond) { return "only here"; }
            if (difference.Kind == FileDifferenceKind.Renamed) { return "another name"; }
            CompareBlock[] blocks = Bytes();
            if (blocks.Length == 0) { return "details differ"; }
            CompareBlock block = blocks[0];
            if (block.Second is null) { return "can't be read"; }
            if (block.First is null) { return "only this one reads"; }
            int longer = block.Second.Length - block.First.Length;
            if (longer != 0) { return $"{Count(Math.Abs(longer))} {(longer > 0 ? "longer" : "shorter")}"; }
            int count = block.Differing().Count;
            return count == 0 ? "details differ" : $"{Count(count)} {(count == 1 ? "differs" : "differ")}";
        }

        static string Count(int bytes) => $"{bytes:N0} {(bytes == 1 ? "byte" : "bytes")}";
    }

    // Nothing for a file that is not there, and null for one that does not read.
    private static byte[]? Read(IMediaVolume volume, MediaFile? file)
    {
        if (file is null) { return []; }
        try
        {
            return volume.Read(file.Path);
        }
        catch (Exception exception) when (MediaLocation.IsReadFailure(exception))
        {
            return null;
        }
    }
}
