// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Acorn;

/// <content>
///  The changes to an ADFS disk, each made on a copy of it, so that one which fails leaves the disk as it was.
/// </content>
internal sealed partial class AdfsVolume
{
    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A file has no type. One replaced keeps its addresses and attributes unless others are given. An execution
    ///   address that is not given is the load address, as <c>*SAVE</c> has it. A new file can be read and written.
    ///  </para>
    /// </remarks>
    public byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        options ??= new();
        if (options.Type is not null)
        {
            throw new ArgumentException("An Acorn ADFS file has no type.", nameof(options));
        }

        AdfsVolume work = Copy();
        (int directory, string name, AdfsEntry? existing) = work.Place(path);
        if (existing is not null) { MediaFileRules.Exists(Info(existing, PathOf(path)), overwrite); }
        uint load = options.Address is { } given ? Address(given) : existing?.LoadAddress ?? 0;
        uint execute = options.ExecutionAddress is { } start
            ? Address(start)
            : options.Address is null && existing is not null ? existing.ExecutionAddress : load;

        bool[] free = work.Free();
        bool[] kept = work.Kept(existing);
        if (existing is not null) { work.Release(existing, free, kept); }
        int place = work.Take(SectorsFor(contents.Length), free, kept);
        Span<byte> room = work._disk.AsSpan(place * SectorSize, SectorsFor(contents.Length) * SectorSize);
        contents.CopyTo(room);
        room[contents.Length..].Clear();
        int offset = existing?.Offset ?? work.Insert(directory, name);
        Span<byte> entry = work.EntryAt(offset);
        if (existing is null)
        {
            entry[ReadBit] |= Attribute;
            entry[WriteBit] |= Attribute;
        }

        if (options.Locked) { entry[LockBit] |= Attribute; }
        BinaryPrimitives.WriteUInt32LittleEndian(entry[LoadAt..], load);
        BinaryPrimitives.WriteUInt32LittleEndian(entry[ExecuteAt..], execute);
        BinaryPrimitives.WriteInt32LittleEndian(entry[LengthAt..], contents.Length);
        AdfsMap.PutThree(entry[StartAt..], place);
        work.Touch(directory, offset);
        return work.Saved(free);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A directory is deleted only when it is empty, as the ADFS does.
    ///  </para>
    /// </remarks>
    public byte[] Delete(string path)
    {
        AdfsVolume work = Copy();
        (int directory, AdfsEntry entry) = work.Unlocked(path);
        if (entry.IsDirectory)
        {
            if (work.Damage(entry) is { } damage)
            {
                throw new InvalidDataException($"The directory '{entry.Name}' does not read. {damage}");
            }

            if (work.Entries(entry.Start).Count != 0)
            {
                throw new IOException($"The directory '{entry.Name}' is not empty.");
            }
        }

        bool[] free = work.Free();
        work.Release(entry, free, work.Kept(entry));
        work.Remove(directory, entry.Offset);
        work.Touch(directory);
        return work.Saved(free);
    }

    /// <inheritdoc/>
    public byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        CheckName(name);
        AdfsVolume work = Copy();
        (int directory, AdfsEntry entry) = work.Unlocked(path);
        if (work.Parts(directory).Any(other => other.Entry.Offset != entry.Offset && MediaFileRules.Same(other.Entry.Name, name)))
        {
            throw new IOException($"The directory already has '{name}'.");
        }

        byte[] kept = work.EntryAt(entry.Offset).ToArray();
        work.Remove(directory, entry.Offset);
        int offset = work.Insert(directory, name);
        Span<byte> renamed = work.EntryAt(offset);
        for (int index = 0; index < NameLength; index++) { renamed[index] |= (byte)(kept[index] & Attribute); }
        kept.AsSpan(NameLength).CopyTo(renamed[NameLength..]);

        // A directory has its own name too.
        if (entry.IsDirectory && work.Damage(entry with { Offset = offset }) is null)
        {
            PutText(work._disk.AsSpan((entry.Start * SectorSize) + OwnNameAt, NameLength), name);
        }

        work.Touch(directory, offset);
        return work.Saved();
    }

    /// <inheritdoc/>
    public byte[] SetLocked(string path, bool locked)
    {
        AdfsVolume work = Copy();
        (int directory, AdfsEntry entry) = work.Held(path);
        ref byte attribute = ref work._disk[entry.Offset + LockBit];
        attribute = (byte)(locked ? attribute | Attribute : attribute & ~Attribute);
        work.Touch(directory, entry.Offset);
        return work.Saved();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   It is locked, as <c>*CDIR</c> makes one, so it is unlocked before it is deleted.
    ///  </para>
    /// </remarks>
    public byte[] MakeDirectory(string path)
    {
        AdfsVolume work = Copy();
        (int directory, string name, AdfsEntry? existing) = work.Place(path);
        if (existing is not null) { throw new IOException($"The volume already has '{PathOf(path)}'."); }
        bool[] free = work.Free();
        int place = work.Take(DirectorySectors, free, work.Kept(except: null));
        PutDirectory(work._disk.AsSpan(place * SectorSize, DirectorySize), name, name.Replace(Slash, '/'), directory);
        int offset = work.Insert(directory, name);
        Span<byte> entry = work.EntryAt(offset);
        entry[ReadBit] |= Attribute;
        entry[LockBit] |= Attribute;
        entry[DirectoryBit] |= Attribute;
        BinaryPrimitives.WriteInt32LittleEndian(entry[LengthAt..], DirectorySize);
        AdfsMap.PutThree(entry[StartAt..], place);
        work.Touch(directory, offset);
        return work.Saved(free);
    }

    /// <inheritdoc/>
    public byte[] WriteSector(int index, ReadOnlySpan<byte> contents)
    {
        SectorFiles.CheckSector(index, _sectors);
        SectorFiles.CheckSize(contents.Length, SectorSize);
        if (CutFile is { } cut)
        {
            throw new InvalidDataException($"The image ends before {cut} does, and would seem whole once it is written.");
        }

        byte[] changed = [.. _disk];
        contents.CopyTo(changed.AsSpan(index * SectorSize));
        return Image(changed);
    }

    /// <inheritdoc/>
    public bool CanMark(bool free) => true;

    /// <inheritdoc/>
    public byte[] Mark(IReadOnlyList<int> sectors, bool free)
    {
        ArgumentNullException.ThrowIfNull(sectors);
        AdfsVolume work = Copy();
        bool[] map = work.Free();
        foreach (int sector in sectors) { map[sector] = free; }
        return work.Saved(map);
    }

    /// <inheritdoc/>
    public bool KnowsEveryFile(bool exactly) => Problems.Count == 0 && Tree().All(item => Damage(item.Entry) is null);

    /// <inheritdoc/>
    public bool CanSeparate(string path)
    {
        AdfsEntry entry = Require(PathOf(path));
        return !entry.IsDirectory && !entry.Locked && Damage(entry) is null && Doubt(entry) is null;
    }

    /// <inheritdoc/>
    public byte[] Separate(string path) => Write(path, Read(path), overwrite: true);

    private static int SectorsFor(int length) => (length + SectorSize - 1) / SectorSize;

    // An address in the form that the DFS shows, whose first two digits are $FF in the I/O processor's memory, is that one.
    private static uint Address(long given) => given switch
    {
        >= 0xFF0000 and <= 0xFFFFFF => (uint)given | 0xFF000000,
        >= 0 and <= uint.MaxValue => (uint)given,
        _ => throw new ArgumentException($"An address is $0 to $FFFFFFFF, not ${given:X}.", nameof(given))
    };

    // The volume to make a change in, unless this one is damaged.
    private AdfsVolume Copy() => Problems is [string problem, ..]
        ? throw new InvalidDataException($"The volume is damaged, so it is not changed. {problem}")
        : new([.. _disk], _isFloppy, _save, _isLost, _isCut, _doubt);

    private byte[] Image(byte[] disk) => _save is null
        ? throw new InvalidDataException("The image's format is only read. Convert it to another to change it.")
        : _save(disk);

    private byte[] Saved(bool[]? free = null)
    {
        if (free is not null) { AdfsMap.Write(_disk, free); }
        return Image(_disk);
    }

    private Span<byte> EntryAt(int offset) => _disk.AsSpan(offset, EntrySize);

    // Where a new file or directory goes, and what has its name there.
    private (int Directory, string Name, AdfsEntry? Existing) Place(string path)
    {
        string clean = PathOf(path);
        if (clean.Length == 0) { throw new ArgumentException("A file name is required.", nameof(path)); }
        (string parent, string name) = ParentOf(clean);
        int directory = DirectoryAt(parent);
        AdfsEntry? existing = Find(directory, name);
        if (existing is null) { CheckName(name); }
        return (directory, name, existing);
    }

    private (int Directory, AdfsEntry Entry) Held(string path)
    {
        string clean = PathOf(path);
        if (clean.Length == 0) { throw new FileNotFoundException("The volume's root is not a file.", path); }
        return (DirectoryAt(ParentOf(clean).Parent), Require(clean));
    }

    private (int Directory, AdfsEntry Entry) Unlocked(string path)
    {
        (int directory, AdfsEntry entry) = Held(path);
        return entry.Locked ? throw new IOException($"'{entry.Name}' is locked.") : (directory, entry);
    }

    // Whether the map says that each sector is free.
    private bool[] Free()
    {
        bool[] free = new bool[_sectors];
        foreach ((int start, int length) in AdfsMap.Runs(_disk)) { free.AsSpan(start, length).Fill(value: true); }
        return free;
    }

    // The sectors that no file is given and that are never freed: the map's, the root's, and those of every file but one.
    private bool[] Kept(AdfsEntry? except)
    {
        bool[] kept = new bool[_sectors];
        kept.AsSpan(0, FirstFree).Fill(value: true);
        foreach ((AdfsEntry entry, _) in Tree())
        {
            if (entry.Offset == except?.Offset) { continue; }
            foreach (int sector in Extent(entry)) { kept[sector] = true; }
        }

        return kept;
    }

    private void Release(AdfsEntry entry, bool[] free, bool[] kept)
    {
        foreach (int sector in Extent(entry).Where(sector => !kept[sector])) { free[sector] = true; }
    }

    // Takes the first free space that holds a file. One with no sectors has the first free one's place, as the ADFS has it.
    private int Take(int count, bool[] free, bool[] kept)
    {
        int length = 0;
        int most = 0;
        for (int sector = 0; sector < free.Length; sector++)
        {
            length = free[sector] && !kept[sector] && !_isLost(sector) ? length + 1 : 0;
            most = Math.Max(most, length);
            if (length == 0 || length < count) { continue; }
            int start = sector + 1 - Math.Max(count, 1);
            free.AsSpan(start, count).Clear();
            return start;
        }

        return count == 0
            ? FirstFree
            : throw new IOException($"There is no room: it needs {count:N0} sectors in one piece, and the largest free one has {most:N0}. The machine's own *COMPACT joins them.");
    }

    // Makes room for a name in a directory, which is in the order of names in capitals, and puts it there.
    private int Insert(int directory, string name)
    {
        List<AdfsEntry> entries = Entries(directory);
        if (entries.Count == MaximumEntries)
        {
            throw new IOException($"The directory is full ({MaximumEntries} files).");
        }

        int index = entries.FindIndex(entry => string.CompareOrdinal(Order(entry.Name), Order(name)) > 0);
        if (index < 0) { index = entries.Count; }
        int offset = EntryOffset(directory, index);
        int end = EntryOffset(directory, MaximumEntries);
        _disk.AsSpan(offset, end - offset - EntrySize).CopyTo(_disk.AsSpan(offset + EntrySize));
        _holders = null;
        Span<byte> entry = EntryAt(offset);
        entry.Clear();
        PutText(entry[..NameLength], name);
        Terminate(directory, entries.Count + 1);
        return offset;

        static string Order(string name) => NameRule.Capitals(name.Replace(Slash, '/'));
    }

    private void Remove(int directory, int offset)
    {
        int count = Entries(directory).Count;
        int end = EntryOffset(directory, MaximumEntries);
        _disk.AsSpan(offset + EntrySize, end - offset - EntrySize).CopyTo(_disk.AsSpan(offset));
        _holders = null;
        Terminate(directory, count - 1);
    }

    // A zero follows the last entry.
    private void Terminate(int directory, int count) => _disk[EntryOffset(directory, count)] = 0;

    // Gives a directory that changed, and the entry that did, the next sequence number, which has two decimal digits.
    private void Touch(int directory, int offset = 0)
    {
        Span<byte> bytes = _disk.AsSpan(directory * SectorSize, DirectorySize);
        int number = (((bytes[0] >> 4) * 10) + (bytes[0] & 0x0F) + 1) % 100;
        byte sequence = (byte)(((number / 10) << 4) | (number % 10));
        bytes[0] = sequence;
        bytes[SequenceAgainAt] = sequence;
        if (offset != 0) { _disk[offset + EntrySequenceAt] = sequence; }
    }
}
