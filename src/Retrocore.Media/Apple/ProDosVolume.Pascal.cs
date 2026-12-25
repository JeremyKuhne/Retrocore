// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Volumes;

namespace Retrocore.Media;

/// <content>
///  The Pascal area of a ProFile that Apple's Pascal ProFile Manager divided: a run of blocks at the end of the volume,
///  which the entry <c>PASCAL.AREA</c> of the volume directory has with a storage type of its own. The first two blocks
///  list up to 31 Pascal volumes in it, 8 bytes for each, and the rest is theirs (Apple's ProDOS 8 Technical Note 25). The
///  note does not say from where a volume's first block is counted; CiderPress II's notes on the format
///  (https://ciderpress2.com/formatdoc/PPM-notes.html) do: it is the ProDOS volume's block.
/// </content>
public sealed partial class ProDosVolume
{
    private const int PascalArea = 4;
    private const int AreaDirectoryBlocks = 2;
    private const int AreaEntrySize = 8;
    private const int MostPascalVolumes = 31;

    // Where a Pascal volume's directory has the volume's length.
    private const int PascalDirectory = 2;
    private const int PascalLength = 14;

    /// <summary>
    ///  Opens the volumes of the Pascal area, when there is one.
    /// </summary>
    /// <param name="notes">Gets why the area or one of its volumes does not open.</param>
    /// <returns>The volumes, in the area's order.</returns>
    internal IReadOnlyList<IMediaVolume> PascalVolumes(List<string> notes)
    {
        ProDosEntry? area = PartsRead(Root).Select(part => part.Entry).FirstOrDefault(entry => entry.Storage == PascalArea);
        if (area is null) { return []; }
        if (AreaProblem(area) is { } problem)
        {
            notes.Add($"The Pascal area does not open: {problem}");
            return [];
        }

        string? shared = SharedProblem(area);
        ReadOnlySpan<byte> directory = _image.AsSpan(area.Key * BlockSize, AreaDirectoryBlocks * BlockSize);
        List<IMediaVolume> volumes = [];
        (int Start, int Blocks)[] places =
        [
            .. Enumerable.Range(1, Word(directory, 2)).Select(number => Place(area, number))
        ];

        for (int number = 1; number <= places.Length; number++)
        {
            (int start, int blocks) = places[number - 1];
            if (start < area.Key + AreaDirectoryBlocks || start + blocks > area.Key + area.Blocks)
            {
                notes.Add($"Pascal volume {number} is not in the Pascal area.");
                continue;
            }

            // Its directory can say that the volume has fewer blocks than the area gives it.
            byte[] own = _image.AsSpan(start * BlockSize, blocks * BlockSize).ToArray();
            int said = blocks > PascalDirectory ? Word(own, (PascalDirectory * BlockSize) + PascalLength) : 0;
            if (said <= blocks) { own = own[..(said * BlockSize)]; }

            // Pascal packs the unit's number, 7 bits of nothing and the write-protection in the word after the length,
            // from its low bit up, so the last is the high bit of the second byte.
            bool isProtected = (directory[(number * AreaEntrySize) + 5] & 0x80) != 0;
            string? damage = isProtected ? "The Pascal ProFile Manager has it write-protected."
                : shared ?? (places.Where((_, other) => other != number - 1).Any(other => Overlap(other, (start, blocks)))
                    ? "It shares blocks with another Pascal volume."
                    : null);

            Func<byte[], byte[]>? image = damage is null ? changed => Replaced(start, changed) : null;
            if (AppleVolumes.PascalBlocks(own, PascalFiles.Apple, image, damage: damage) is not { } volume)
            {
                notes.Add($"Pascal volume {number} has no Pascal directory of its size.");
                continue;
            }

            volumes.Add(volume);
        }

        return volumes;
    }

    // Where the area's directory has a volume.
    private (int Start, int Blocks) Place(ProDosEntry area, int number)
    {
        ReadOnlySpan<byte> entry = _image.AsSpan((area.Key * BlockSize) + (number * AreaEntrySize), AreaEntrySize);
        return (Word(entry, 0), Word(entry, 2));
    }

    private static bool Overlap((int Start, int Blocks) one, (int Start, int Blocks) other) =>
        one.Start < other.Start + other.Blocks && other.Start < one.Start + one.Blocks;

    // Why the area's blocks are not known to be its own, or null when no file or directory has any of them.
    private string? SharedProblem(ProDosEntry area)
    {
        try
        {
            _ = Copy().Take(area);
            return null;
        }
        catch (Exception exception) when (exception is InvalidDataException or NotSupportedException)
        {
            return exception.Message;
        }
    }

    private byte[] Replaced(int start, byte[] blocks)
    {
        byte[] changed = [.. _image];
        blocks.CopyTo(changed, start * BlockSize);
        return _container(changed);
    }

    private static IEnumerable<int> Area(ProDosEntry entry) => Enumerable.Range(entry.Key, entry.Blocks);

    // Why an entry of the area's storage type is not one, or null when it is.
    private string? AreaProblem(ProDosEntry entry)
    {
        if (entry.Key < 3 || entry.Blocks < AreaDirectoryBlocks || entry.Key + entry.Blocks > Blocks)
        {
            return "It is a Pascal area with blocks that the volume does not have.";
        }

        // The area's length, how many volumes it has, and the manager's mark, a string of three characters.
        ReadOnlySpan<byte> header = _image.AsSpan(entry.Key * BlockSize, AreaEntrySize);
        return header[4..].SequenceEqual("\u0003PPM"u8) && Word(header, 2) <= MostPascalVolumes
            ? null
            : "It is a Pascal area without the Pascal ProFile Manager's directory.";
    }

    // Refuses a change to the area's own entry, which the manager finds by its name.
    private static void RequireOther(ProDosEntry entry, string part)
    {
        if (entry.Storage == PascalArea)
        {
            throw new NotSupportedException($"'{part}' is a Pascal area, which only Apple's Pascal ProFile Manager changes.");
        }
    }
}
