// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A Color Computer's RS-DOS disk, whose files can be changed.
/// </summary>
/// <param name="files">The files, which are in the order of <paramref name="entries"/>.</param>
/// <param name="entries">The files as the directory has them.</param>
/// <param name="sectors">The disk's first 35 tracks.</param>
/// <param name="image">Makes the image of the disk with a change.</param>
internal sealed class RsDosFiles(
    FlatVolume files,
    IReadOnlyList<RsDosEntry> entries,
    byte[] sectors,
    Func<Action<FloppyDisk>, byte[]> image) : SectorFiles(files)
{
    private const byte Text = 3;
    private const string AsciiSuffix = " ASCII";

    private static readonly NameRule s_names = NameRule.EightAndThree('.', IsNameCharacter, '-', fromLetter: false);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A type is one that the volume lists, such as <c>BASIC</c> or <c>data ASCII</c>. A new file without one has the
    ///   type of its extension, and unless that is <c>BIN</c>, the ASCII flag when its contents are text.
    ///  </para>
    /// </remarks>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        options ??= new();
        if (options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("An RS-DOS file has no address outside its contents.", nameof(options));
        }

        if (options.Locked) { throw NoLocks(); }
        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.List()[index], overwrite);
        RsDosEntry? there = index < 0 ? null : entries[index];
        (string name, string extension) = there is null ? Parse(path) : (there.Name, there.Extension);
        (byte type, bool ascii) = options.Type is { } given
            ? Kind(given)
            : there is not null ? (there.Type, there.Ascii) : KindOf(extension, contents);

        byte[] data = contents.ToArray();
        return Changed((disk, bad) => RsDosDisk.Write(disk, (name, extension, type, ascii), data, there, bad));
    }

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <inheritdoc/>
    protected override void CheckName(string name) => _ = Parse(name);

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        RsDosEntry file = entries[Files.Require(path)];
        return Changed((disk, _) => RsDosDisk.Delete(disk, file));
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        int index = Files.Require(path);
        (string next, string extension) = Parse(name);
        int taken = Files.FindOther(name, index);
        return taken >= 0
            ? throw Taken(taken)
            : Changed((disk, _) => RsDosDisk.Rename(disk, entries[index], next, extension));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        _ = Files.Require(path);
        throw NoLocks();
    }

    /// <summary>
    ///  Gets a path as the volume lists it, from one with a slash for the dot, or a mark and no extension.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The path as listed, or as it was given when it is no RS-DOS file's.</returns>
    internal static string Listing(string path)
    {
        try
        {
            (string name, string extension) = Parse(path);
            return RsDosDisk.Shown(name, extension);
        }
        catch (ArgumentException)
        {
            return path;
        }
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (sectors.Length / RsDosDisk.SectorSize, RsDosDisk.SectorSize);

    /// <inheritdoc/>
    protected override byte[] Sector(int index) => sectors.AsSpan(index * RsDosDisk.SectorSize, RsDosDisk.SectorSize).ToArray();

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents) => image(disk =>
    {
        FloppySector sector = Sector(disk, index);
        disk.Write(sector, contents, sector.DataAddressMark);
    });

    /// <inheritdoc/>
    public override SectorMap Map()
    {
        SectorMapBuilder map = new(Shape.Count);
        ReadOnlySpan<byte> table = RsDosDisk.Table(sectors);
        for (int granule = 0; granule < table.Length; granule++)
        {
            foreach (int sector in RsDosDisk.SectorsOf(granule))
            {
                map.Mark(sector, table[granule] == 0xFF ? SectorKind.Free : SectorKind.Used);
            }
        }

        for (int sector = 0; sector < RsDosDisk.SectorsPerTrack; sector++)
        {
            map.Mark((RsDosDisk.DirectoryTrack * RsDosDisk.SectorsPerTrack) + sector, SectorKind.Directory);
        }

        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int file = 0; file < entries.Count; file++)
        {
            foreach (int granule in RsDosDisk.GranulesOf(sectors, entries[file]))
            {
                foreach (int sector in RsDosDisk.SectorsOf(granule))
                {
                    map.Claim(sector, paths[file]);
                }
            }
        }

        return new("sector", HasTracks: true, RsDosDisk.SectorsPerTrack, First: 1, RsDosDisk.SectorSize, map.Build());
    }

    /// <inheritdoc/>
    public override bool KnowsEveryFile(bool exactly) => RsDosDisk.HasEveryEntry(sectors);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The table has each file's next granule too, so one cannot be said to be in use without its place in a file.
    ///  </para>
    /// </remarks>
    public override bool CanMark(bool free) => free;

    /// <inheritdoc/>
    public override byte[] Mark(IReadOnlyList<int> sectors, bool free) => free
        ? Changed((disk, _) => RsDosDisk.MarkFree(disk, sectors))
        : base.Mark(sectors, free);

    private static NotSupportedException NoLocks() => new("RS-DOS has no locked files.");

    // Changes the 35 tracks' sectors, and writes those that differ.
    private byte[] Changed(Action<byte[], Func<int, bool>> change)
    {
        CheckWhole();
        try
        {
            return image(disk =>
            {
                FloppySector[] all = [.. Enumerable.Range(0, sectors.Length / RsDosDisk.SectorSize).Select(index => Sector(disk, index))];
                byte[] changed = [.. sectors];
                change(changed, index => all[index].CrcError);
                for (int index = 0; index < all.Length; index++)
                {
                    ReadOnlySpan<byte> data = changed.AsSpan(index * RsDosDisk.SectorSize, RsDosDisk.SectorSize);
                    if (!all[index].Data.SequenceEqual(data))
                    {
                        disk.Write(all[index], data, all[index].DataAddressMark);
                    }
                }
            });
        }
        catch (InvalidOperationException exception)
        {
            throw new IOException(exception.Message, exception);
        }
    }

    private static FloppySector Sector(FloppyDisk disk, int index)
    {
        int track = index / RsDosDisk.SectorsPerTrack;
        int number = (index % RsDosDisk.SectorsPerTrack) + 1;
        return disk.Track(track, 0).FirstOrDefault(found => found.Sector == number && found.Data.Length == RsDosDisk.SectorSize)
            ?? throw new InvalidDataException($"The disk has no sector {number} on track {track}.");
    }

    // A new name in capitals, as Disk BASIC's commands are typed. GETFNAM takes a slash for the dot, and a colon before a
    // drive's number.
    private static (string Name, string Extension) Parse(string path)
    {
        string full = path.ToUpperInvariant();
        int dot = full.AsSpan().IndexOfAny('.', '/');
        (string name, string extension) = dot < 0 ? (full, "") : (full[..dot], full[(dot + 1)..]);
        return name.Length is > 0 and <= 8 && extension.Length <= 3 && $"{name}{extension}".All(IsNameCharacter)
            ? (name, extension)
            : throw new ArgumentException($"'{path}' is not an RS-DOS file name: 1 to 8 ASCII characters, then a dot and up to 3 more, with no spaces and none of . / : or a quote.", nameof(path));
    }

    private static bool IsNameCharacter(char character) => character is > ' ' and <= '~' and not ('.' or '/' or ':' or '"');

    // A type and flag by the volume's name for them, or a type by ProDOS's.
    private static (byte Type, bool Ascii) Kind(string type)
    {
        bool ascii = type.EndsWith(AsciiSuffix, StringComparison.OrdinalIgnoreCase);
        string name = ascii ? type[..^AsciiSuffix.Length] : type;
        return name.ToUpperInvariant() switch
        {
            "BASIC" or "BAS" => (RsDosDisk.Basic, ascii),
            "DATA" => (RsDosDisk.Data, ascii),
            "MACHINE" or "BIN" or "$06" => (RsDosDisk.MachineLanguage, ascii),
            "TEXT" => (Text, ascii),
            "TXT" or "$04" => (Text, true),
            _ => throw new ArgumentException($"RS-DOS has no file type '{type}'; its types are BASIC, data, machine and text, with ASCII after one for a file of text.", nameof(type))
        };
    }

    private static (byte Type, bool Ascii) KindOf(string extension, ReadOnlySpan<byte> contents)
    {
        bool ascii = contents.Length != 0;
        foreach (byte value in contents)
        {
            ascii &= value is (>= (byte)' ' and <= (byte)'~') or 0x09 or 0x0A or 0x0C or 0x0D;
        }

        return extension switch
        {
            "BAS" => (RsDosDisk.Basic, ascii),
            "BIN" => (RsDosDisk.MachineLanguage, false),
            "TXT" or "ASM" => (Text, ascii),
            _ => (RsDosDisk.Data, ascii)
        };
    }
}
