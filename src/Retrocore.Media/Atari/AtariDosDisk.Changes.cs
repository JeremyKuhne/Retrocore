// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Atari;

// Changes to a disk's files, as DOS makes them.
internal sealed partial class AtariDosDisk
{
    // The boot record: how many sectors it is, where they load, the jump that goes on, and what says where DOS.SYS is.
    private const int BootLoadField = 2;
    private const int BootJumpField = 6;
    private const int SystemField = 14;
    private const int SystemStartField = 15;
    private const int SystemLinkField = 17;
    private const int BootAddress = 0x0700;

    /// <summary>
    ///  Formats a disk with no files, which does not start the machine.
    /// </summary>
    /// <param name="disk">The disk, all zeros: of 720 sectors, or of 1,040 for DOS 2.5.</param>
    /// <returns>The disk.</returns>
    internal static AtariDosDisk Format(AtariDisk disk)
    {
        // One sector at $0700 that says to the machine that it does not start: SEC and RTS.
        ReadOnlySpan<byte> boot = [0, 1, 0x00, 0x07, 0x07, 0x07, 0x38, 0x60];
        byte[] sector = new byte[SmallSector];
        boot.CopyTo(sector);
        disk.WriteSector(1, sector);

        bool enhanced = disk.SectorCount >= SecondTableSector;
        byte[] table = new byte[disk.SectorSize];
        table[0] = 2;
        BinaryPrimitives.WriteUInt16LittleEndian(table.AsSpan(TotalField), (ushort)(enhanced ? EnhancedTotal : Dos2Total));
        disk.WriteSector(TableSector, table);
        AtariDosDisk dos = new(disk);
        for (int index = 1; index <= disk.SectorCount; index++)
        {
            if (dos.IsForFiles(index)) { dos.Set(index, free: true); }
        }

        dos.Save();
        return dos;
    }

    /// <summary>
    ///  Encodes a file's name.
    /// </summary>
    /// <param name="name">
    ///  The name: a letter, then letters and digits, eight in all, and up to three after a period.
    /// </param>
    /// <returns>Its 11 bytes.</returns>
    /// <exception cref="ArgumentException">DOS takes no such name.</exception>
    internal static byte[] EncodeName(string name)
    {
        string capitals = NameRule.Capitals(name);
        int mark = capitals.IndexOf('.');
        string main = mark < 0 ? capitals : capitals[..mark];
        string extension = mark < 0 ? "" : capitals[(mark + 1)..];
        bool fits = main.Length is > 0 and <= MainLength
            && extension.Length <= NameLength - MainLength
            && char.IsAsciiLetter(main[0])
            && main.All(IsNameCharacter)
            && extension.All(IsNameCharacter);

        return fits
            ? System.Text.Encoding.ASCII.GetBytes($"{main,-MainLength}{extension,-(NameLength - MainLength)}")
            : throw new ArgumentException(
                $"'{name}' is not an Atari DOS name: a letter, up to 7 more letters and digits, and up to 3 after a period.",
                nameof(name));
    }

    /// <summary>
    ///  Gets whether a character can be in a file's name.
    /// </summary>
    /// <param name="character">The character, a letter in capitals.</param>
    /// <returns>Whether it can.</returns>
    internal static bool IsNameCharacter(char character) => char.IsAsciiLetterUpper(character) || char.IsAsciiDigit(character);

    /// <summary>
    ///  Writes a file, over another or as a new one, in the lowest sectors that are free.
    /// </summary>
    /// <param name="name">
    ///  Its name, as <see cref="EncodeName"/> gives it. A file that is replaced keeps its own.
    /// </param>
    /// <param name="locked">Whether to lock it.</param>
    /// <param name="contents">Its bytes.</param>
    /// <param name="there">The file it replaces, or null.</param>
    /// <exception cref="IOException">The disk or its directory is full. The disk is then not one to keep.</exception>
    internal void Write(byte[] name, bool locked, ReadOnlySpan<byte> contents, AtariDosFile? there)
    {
        if (there is not null) { Free(there); }
        int place = there?.Place ?? FreePlace();

        // DOS gives an empty file a sector with nothing in it.
        int count = Math.Max(1, (contents.Length + DataSize - 1) / DataSize);
        HashSet<int> others = Others(there);
        List<int> chain =
        [
            .. Enumerable.Range(1, _disk.SectorCount)
                .Where(sector => SaysFree(sector) && !others.Contains(sector))
                .Take(count)
        ];

        if (chain.Count < count)
        {
            throw new IOException($"The disk is full: the file needs {count} sectors, and {chain.Count} are free.");
        }

        byte[] data = new byte[_disk.SectorSize];
        for (int index = 0; index < count; index++)
        {
            Array.Clear(data);
            ReadOnlySpan<byte> part = contents[(index * DataSize)..];
            if (part.Length > DataSize) { part = part[..DataSize]; }
            part.CopyTo(data);
            int next = index + 1 < count ? chain[index + 1] : 0;
            data[^LinkField] = (byte)((place << 2) | (next >> 8));
            data[^(LinkField - 1)] = (byte)next;
            data[^CountField] = (byte)part.Length;
            _disk.WriteSector(chain[index], data);
            Set(chain[index], free: false);
        }

        ChangeEntry(place, entry =>
        {
            entry[0] = (byte)(FlagsFor(chain) | (locked ? AtariDosFile.Locked : 0));
            BinaryPrimitives.WriteUInt16LittleEndian(entry.AsSpan(1), (ushort)count);
            BinaryPrimitives.WriteUInt16LittleEndian(entry.AsSpan(3), (ushort)chain[0]);
            if (there is null) { name.CopyTo(entry, EntrySize - NameLength); }
        });

        Save();
        PointToSystem(there?.Name, Files.First(file => file.Place == place).Name);
    }

    /// <summary>
    ///  Deletes a file as DOS does: its entry keeps all but its flags, and its sectors are free.
    /// </summary>
    /// <param name="file">The file.</param>
    internal void Delete(AtariDosFile file)
    {
        Free(file);
        ChangeEntry(file.Place, entry => entry[0] = AtariDosFile.Deleted);
        Save();
        PointToSystem(file.Name);
    }

    /// <summary>
    ///  Renames a file.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="name">Its new name, as <see cref="EncodeName"/> gives it.</param>
    internal void Rename(AtariDosFile file, byte[] name)
    {
        ChangeEntry(file.Place, entry => name.CopyTo(entry, EntrySize - NameLength));
        PointToSystem(file.Name, Entries().First(entry => entry.Place == file.Place).Name);
    }

    /// <summary>
    ///  Locks or unlocks a file.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="locked">Whether to lock it.</param>
    internal void SetLocked(AtariDosFile file, bool locked) => ChangeEntry(
        file.Place,
        entry => entry[0] = (byte)(locked ? entry[0] | AtariDosFile.Locked : entry[0] & ~AtariDosFile.Locked));

    /// <summary>
    ///  Recovers a deleted file.
    /// </summary>
    /// <param name="file">The file, one of <see cref="DeletedEntries"/>.</param>
    /// <param name="name">Another name for it, as <see cref="EncodeName"/> gives it, or null.</param>
    internal void Recover(AtariDosFile file, byte[]? name)
    {
        IReadOnlyList<int> sectors = SectorsOf(file).Sectors;
        foreach (int sector in sectors) { Set(sector, free: false); }
        ChangeEntry(file.Place, entry =>
        {
            entry[0] = FlagsFor(sectors);
            name?.CopyTo(entry, EntrySize - NameLength);
        });

        Save();
        PointToSystem(Files.First(each => each.Place == file.Place).Name);
    }

    /// <summary>
    ///  Says in the disk's table that sectors are free, or are not.
    /// </summary>
    /// <param name="sectors">The sectors, from 1.</param>
    /// <param name="free">Whether they are.</param>
    internal void Mark(IEnumerable<int> sectors, bool free)
    {
        foreach (int sector in sectors) { Set(sector, free); }
        Save();
    }

    /// <summary>
    ///  Takes the sectors that start the machine from another disk.
    /// </summary>
    /// <param name="system">The disk.</param>
    internal void CopyBoot(AtariDosDisk system)
    {
        byte[] sector = new byte[SmallSector];
        for (int index = 1; index <= BootSectors; index++)
        {
            system._disk.ReadSector(index, sector);
            _disk.WriteSector(index, sector);
        }

        PointToSystem(SystemName);
    }

    /// <summary>
    ///  Gets whether the disk starts with DOS's own sectors, so with ones that say where <c>DOS.SYS</c> is.
    /// </summary>
    internal bool HasSystemBoot
    {
        get
        {
            byte[] boot = new byte[SmallSector];
            _disk.ReadSector(1, boot);
            const byte Jump = 0x4C;
            return boot[1] == BootSectors
                && BinaryPrimitives.ReadUInt16LittleEndian(boot.AsSpan(BootLoadField)) == BootAddress
                && boot[BootJumpField] == Jump
                && BinaryPrimitives.ReadUInt16LittleEndian(boot.AsSpan(BootJumpField + 1)) == BootAddress + 0x14;
        }
    }

    // Makes DOS's boot sectors say where DOS.SYS is, or that it is not there, when a file with its name has changed.
    private void PointToSystem(params ReadOnlySpan<string?> changed)
    {
        if (!changed.Contains(SystemName) || !HasSystemBoot) { return; }
        byte[] boot = new byte[SmallSector];
        _disk.ReadSector(1, boot);
        AtariDosFile? system = Files.FirstOrDefault(file => file.Name == SystemName);
        boot[SystemField] = (byte)(system is null ? 0 : _disk.SectorSize == SmallSector ? 1 : 2);
        if (system is not null)
        {
            BinaryPrimitives.WriteUInt16LittleEndian(boot.AsSpan(SystemStartField), (ushort)system.Start);
            boot[SystemLinkField] = (byte)DataSize;
        }

        _disk.WriteSector(1, boot);
    }

    // The flags of a file by its sectors: DOS 2.5 hides one from DOS 2.0 that has any that DOS 2.0 does not use.
    private byte FlagsFor(IReadOnlyList<int> sectors) => IsEnhanced && sectors.Any(sector => sector >= FirstHidden)
        ? (byte)(AtariDosFile.Dos2 | AtariDosFile.Open)
        : (byte)(AtariDosFile.InUse | AtariDosFile.Dos2);

    // The first entry that is a deleted file's, or was never used.
    private int FreePlace()
    {
        int next = 0;
        foreach (AtariDosFile file in Entries())
        {
            if ((file.Flags & AtariDosFile.Deleted) != 0) { return file.Place; }
            next = file.Place + 1;
        }

        return next < MaximumFiles ? next : throw new IOException($"The disk's directory is full: it has {MaximumFiles} files.");
    }

    // Frees a file's sectors, but for any that another file has.
    private void Free(AtariDosFile file)
    {
        HashSet<int> others = Others(file);
        foreach (int sector in SectorsOf(file).Sectors)
        {
            if (!others.Contains(sector)) { Set(sector, free: true); }
        }
    }

    // The sectors that the files but one have.
    private HashSet<int> Others(AtariDosFile? but) =>
        [.. Files.Where(file => file.Place != but?.Place).SelectMany(file => SectorsOf(file).Sectors)];

    private void Set(int sector, bool free)
    {
        if (!IsForFiles(sector)) { return; }
        (byte[] table, int index) = Bit(sector);
        int bit = 0x80 >> (sector % 8);
        table[index] = (byte)(free ? table[index] | bit : table[index] & ~bit);
    }

    // Writes the tables, with their counts of what is free.
    private void Save()
    {
        Count(_table, FreeField, 1, IsEnhanced ? FirstHidden : _disk.SectorCount + 1);
        Store(TableSector, _table);
        if (!IsEnhanced) { return; }
        byte[] second = SecondTable();
        _table.AsSpan(MapField + (FirstCopied / 8), CopiedLength).CopyTo(second);
        Count(second, HiddenFreeField, FirstHidden, _disk.SectorCount + 1);
        Store(SecondTableSector, second);

        void Count(byte[] table, int field, int first, int end) => BinaryPrimitives.WriteUInt16LittleEndian(
            table.AsSpan(field),
            (ushort)Enumerable.Range(first, end - first).Count(SaysFree));
    }

    // Writes the first 128 bytes of a sector, and leaves any after them.
    private void Store(int sector, ReadOnlySpan<byte> table)
    {
        byte[] data = new byte[_disk.SectorSize];
        _disk.ReadSector(sector, data);
        table.CopyTo(data);
        _disk.WriteSector(sector, data);
    }

    private void ChangeEntry(int place, Action<byte[]> change)
    {
        int sector = FirstDirectorySector + (place / EntriesPerSector);
        byte[] data = new byte[_disk.SectorSize];
        _disk.ReadSector(sector, data);
        int offset = place % EntriesPerSector * EntrySize;
        byte[] entry = data[offset..(offset + EntrySize)];
        change(entry);
        entry.CopyTo(data, offset);
        _disk.WriteSector(sector, data);
    }
}
