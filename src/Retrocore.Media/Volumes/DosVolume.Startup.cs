// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using System.Security.Cryptography;

namespace Retrocore.Media.Volumes;

// The disk's copy of DOS, on tracks 0 to 2.
internal sealed partial class DosVolume
{
    // DOS keeps two file names, each 30 characters, and then how many file buffers it starts with and the character
    // that starts a command, Control-D. Its first name is the program it runs first, which INIT leaves there
    // (FileManagerEntry.asm's FileName, SecondFileName, DefaultFileBufferCount and CommandCharacter).
    private const int NamesLength = 2 * DosFile.MaximumNameLength;
    private const int MostFileBuffers = 16;
    private const byte CommandCharacter = 0x84;

    // The volume that DOS reads the rest of itself from as it starts, or 0 for any (IoBlock.asm's DosIob::Volume, on track
    // 0, sector 1). DOS 3.1's master has 254 there, and INIT leaves the number it formats with.
    private const int StartVolume = DosDisk.SectorSize + 0xEB;

    // How far before those names the volume that a command is for is, or 0 for any (FileManagerEntry.asm's KeywordVolume).
    // The first program is run with what the disk has there: 254 on DOS 3.1's master, and INIT leaves the number it
    // formats with.
    private const int CommandVolume = 15;

    // Where in the free sector table the volume's number is.
    private const int TableVolume = 6;

    // Where in an entry of the catalog the name is.
    private const int EntryName = 3;

    // Which version each of Apple's masters has, by the SHA-256 of tracks 0 to 2 with those names and the
    // numbers of the volumes to start from as zeros: 3.1, 3.2 and 3.2.1, and 3.3's of 1980 and of its later System Master.
    private static readonly Dictionary<string, string> s_masters = new()
    {
        ["1a6b424d8da6d298196fbcc7a7875f29228e44a2c6697a05c9b325a3e4bb7a90"] = "3.1",
        ["45cd75a83c7026160907adf28c5701b594614a163a5ebfa2ea71bd67dce9e633"] = "3.2",
        ["c2a375f72743d6ca3cea57f5cee2e46a202a7fdd55a66e09a573ed03eaed7b91"] = "3.2.1",
        ["1580d9c0360b7a7779a1f70a99e6910f1f0c00a02c2782027fe26302b2dc1709"] = "3.3",
        ["63a9c26f78917527157c489b4cd13838084b75afa2622c602a5867afd643c4c8"] = "3.3"
    };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The free sector table's fourth byte is the release of DOS that made it: 1 for DOS 3.1, 2 for 3.2 and 3 for 3.3.
    ///  </para>
    /// </remarks>
    public string FileSystemVersion => Master() is { } master
        ? $"DOS {master}"
        : sectorsPerTrack == 13 && DosDisk.Sector(disk, sectorsPerTrack, DosDisk.CatalogTrack, 0)[3] == 1 ? "DOS 3.1" : FileSystem;

    /// <inheritdoc/>
    public StartupArea Startup()
    {
        SectorMap map = Map();
        int names = NamesAt();
        bool hasCode = !IsEmpty(0);
        bool hasSystem = hasCode && names >= 0;
        int[] kept = [.. Enumerable.Range(0, DosDisk.DosTrackCount * sectorsPerTrack).Where(index => map.Sectors[index].Kind == SectorKind.System)];

        // DOS gives no file a sector of track 0, as a track of 0 ends a list.
        int[] spare = [.. kept.Where(index => index >= sectorsPerTrack)];
        bool isSpare = !hasSystem && spare.All(index => IsEmpty(index));

        ReadOnlySpan<byte> table = disk.AsSpan(At(DosDisk.CatalogTrack, 0) * DosDisk.SectorSize, DosDisk.SectorSize);
        List<int> catalog = Chain(table[1], table[2]);
        (string? runs, string? file) = hasSystem ? First(names) : (null, null);
        return new(
            hasSystem,
            hasCode,
            hasSystem && Master() is not null,
            runs,
            file,
            kept.Count(index => !IsEmpty(index)),
            kept.Length,
            catalog.Count(index => !IsEmpty(index, from: DosDiskLayout.FirstEntry)),
            catalog.Count,
            isSpare ? spare.Length : 0);
    }

    /// <inheritdoc/>
    public bool CanStart(string path)
    {
        int index = Files.Find(path);
        if (index < 0 || NamesAt() < 0 || IsEmpty(0)) { return false; }
        MediaFile file = Files.List()[index];
        return file.Problem is null && file.TypeCode is (int)DosFileType.AppleSoft or (int)DosFileType.IntegerBasic;
    }

    /// <inheritdoc/>
    public byte[] SetStartup(string path)
    {
        DosCatalogEntry entry = DosDisk.Catalog(disk, sectorsPerTrack, out _)[Files.Require(path)];
        if (!CanStart(path))
        {
            throw new ArgumentException($"DOS on this disk can't run '{entry.Name}' at startup.", nameof(path));
        }

        // As the catalog has it, as a name can have characters that are not text, as the one on DOS 3.1's master does.
        byte[] changed = [.. disk];
        NameOf(entry).CopyTo(changed.AsSpan(NamesAt()));
        return image(changed);
    }

    /// <inheritdoc/>
    public string VolumeNames => renumber is null
        ? "A number from 1 to 254. CATALOG shows 254 all the same, as this kind of image doesn't keep the number for each sector."
        : "A number from 1 to 254.";

    /// <inheritdoc/>
    public bool TakesVolumeName(string name) => NumberOf(name) is not null;

    /// <inheritdoc/>
    public byte[] RenameVolume(string name)
    {
        byte number = NumberOf(name) ?? throw new ArgumentException("A DOS disk's volume is a number from 1 to 254.", nameof(name));
        byte[] changed = [.. disk];
        changed[(At(DosDisk.CatalogTrack, 0) * DosDisk.SectorSize) + TableVolume] = number;
        if (renumber is null) { return image(changed); }

        // DOS wouldn't start from a disk whose sectors have another number than the one it asks for, or not run its first
        // program.
        if (NamesAt() is >= 0 and int names)
        {
            foreach (int at in new[] { StartVolume, names - CommandVolume })
            {
                if (changed[at] != 0) { changed[at] = number; }
            }
        }

        return renumber(image(changed), number);
    }

    private static byte? NumberOf(string name) =>
        byte.TryParse(name, NumberStyles.None, CultureInfo.InvariantCulture, out byte number) && number is >= 1 and <= 254 ? number : null;

    // The program that DOS runs first, and its path when it is on the disk.
    private (string? Runs, string? File) First(int names)
    {
        ReadOnlySpan<byte> name = disk.AsSpan(names, DosFile.MaximumNameLength);
        IReadOnlyList<DosCatalogEntry> catalog = DosDisk.Catalog(disk, sectorsPerTrack, out _);
        for (int index = 0; index < catalog.Count; index++)
        {
            if (NameOf(catalog[index]).SequenceEqual(name)) { return (catalog[index].Name, Files.List()[index].Path); }
        }

        byte[] entry = new byte[DosDiskLayout.EntrySize];
        name.CopyTo(entry.AsSpan(EntryName));
        string shown = DosDisk.Entry(entry, place: 0).Name;
        return (shown.Length == 0 || shown.Any(char.IsControl) ? null : shown, null);
    }

    private ReadOnlySpan<byte> NameOf(DosCatalogEntry entry) => disk.AsSpan(entry.Place + EntryName, DosFile.MaximumNameLength);

    // Where DOS's two file names are, or -1 when they are in none of the places that Apple's versions have them.
    private int NamesAt()
    {
        (int Sector, int Offset)[] places = sectorsPerTrack == 16 ? [(9, 0x75)] : [(12, 0x75), (11, 0xB8)];
        foreach ((int sector, int offset) in places)
        {
            int at = (At(1, sector) * DosDisk.SectorSize) + offset;
            bool isDos = disk[at + NamesLength] is >= 1 and <= MostFileBuffers && disk[at + NamesLength + 1] == CommandCharacter;
            if (isDos) { return at; }
        }

        return -1;
    }

    // The version of Apple's whose master has the same DOS, or null.
    private string? Master()
    {
        int names = NamesAt();
        if (names < 0) { return null; }
        byte[] system = System.ToArray();
        system.AsSpan(names, NamesLength).Clear();
        system[StartVolume] = system[names - CommandVolume] = 0;
        return s_masters.GetValueOrDefault(Convert.ToHexStringLower(SHA256.HashData(system)));
    }

    private bool IsEmpty(int index, int from = 0)
    {
        ReadOnlySpan<byte> bytes = disk.AsSpan(index * DosDisk.SectorSize, DosDisk.SectorSize)[from..];
        return !bytes.ContainsAnyExcept(bytes[0]);
    }

    // What the sectors that DOS keeps for itself are.
    private Dictionary<int, string> Parts(SectorMapBuilder map, IEnumerable<int> catalog)
    {
        Dictionary<int, string> parts = [];
        if (NamesAt() >= 0)
        {
            foreach (int index in Enumerable.Range(0, DosDisk.DosTrackCount * sectorsPerTrack))
            {
                if (map.KindOf(index) == SectorKind.System) { parts[index] = "DOS"; }
            }
        }

        if (!IsEmpty(0) && map.KindOf(0) == SectorKind.System) { parts[0] = "Startup code"; }
        foreach (int index in catalog) { parts[index] = "Catalog"; }
        parts[At(DosDisk.CatalogTrack, 0)] = "Free sector table";
        return parts;
    }
}
