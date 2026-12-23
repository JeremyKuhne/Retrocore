// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Media.Adam;

// The changes to a volume's files.
internal sealed partial class EosDirectory
{
    // What SmartBASIC's INIT puts in the first block: a jump to EOS's entry that starts SmartWriter.
    private static ReadOnlySpan<byte> StartSmartWriter => [0xC3, 0xE7, 0xFC];

    /// <summary>
    ///  Makes a volume with no files, whose directory has one block, as SmartBASIC's <c>INIT</c> does.
    /// </summary>
    /// <param name="blocks">How many blocks the disk or pack has.</param>
    /// <param name="name">The volume's name, up to 11 characters.</param>
    /// <returns>The volume.</returns>
    internal static EosDirectory Format(int blocks, string name)
    {
        const byte DirectorySize = 1;
        const byte Kept = EosEntry.KeptFromDeletion;
        byte[] volume = new byte[blocks * BlockSize];
        StartSmartWriter.CopyTo(volume);
        Span<byte> own = volume.AsSpan(OffsetOf(0), EosEntry.Size);
        EncodeText(name, own[..EosEntry.NameLength]);
        own[EosEntry.AttributesAt] = Kept | DirectorySize;
        Check.CopyTo(own[CheckAt..]);
        BinaryPrimitives.WriteUInt32LittleEndian(own[EosEntry.MaximumAt..], (uint)blocks);
        Put(volume, 1, "BOOT", Kept | EosEntry.SystemFile, 0, 1, 1, StartSmartWriter.Length);
        Put(volume, 2, "DIRECTORY", EosEntry.Locked | EosEntry.SystemFile, DirectoryStart, DirectorySize, DirectorySize, BlockSize);
        const int First = DirectoryStart + DirectorySize;
        PutEnd(volume, 3, First, blocks - First);
        return new(volume);
    }

    /// <summary>
    ///  Gets whether a new file's name can have a character, as SmartBASIC takes one.
    /// </summary>
    /// <param name="character">The character.</param>
    /// <returns>Whether it can.</returns>
    internal static bool IsNameCharacter(char character) =>
        char.IsAsciiLetterOrDigit(character) || "!#$%&'+-.@\\^`{|}~_".Contains(character);

    /// <summary>
    ///  Refuses a name that a new file cannot have.
    /// </summary>
    /// <param name="name">The name, without its type.</param>
    /// <exception cref="ArgumentException">It cannot.</exception>
    internal static void CheckName(string name)
    {
        if (name.Length is 0 or > EosEntry.MaximumNameLength || !name.All(IsNameCharacter))
        {
            throw new ArgumentException(
                $"'{name}' is not a name for an Adam: one is 1 to {EosEntry.MaximumNameLength} letters, digits and ! # $ % & ' + - . @ \\ ^ ` {{ | }} ~ _",
                nameof(name));
        }
    }

    /// <summary>
    ///  Writes a file. One that is replaced keeps its place when what it had holds the new contents.
    /// </summary>
    /// <param name="name">Its name, for a new file.</param>
    /// <param name="type">Its type, or null for the one that the file that is replaced has.</param>
    /// <param name="locked">Whether to lock it.</param>
    /// <param name="contents">Its contents.</param>
    /// <param name="there">The file that it replaces, or null for a new file.</param>
    /// <exception cref="IOException">There is no room for it, or for its entry.</exception>
    /// <remarks>
    ///  <para>
    ///   It is moved too when another file has some of the same blocks. A new file goes after all others, and in a deleted one's blocks only when there is no room there, so that
    ///   deleted files can be recovered as long as possible. It then has all of those blocks, as EOS does it.
    ///  </para>
    /// </remarks>
    internal void Write(string name, byte? type, bool locked, ReadOnlySpan<byte> contents, EosEntry? there)
    {
        int blocks = Math.Max(1, (contents.Length + BlockSize - 1) / BlockSize);
        byte[] entry = there?.Bytes.ToArray() ?? new byte[EosEntry.Size];
        if (there is null)
        {
            CheckName(name);
            EncodeText($"{name}A", entry.AsSpan(0, EosEntry.NameLength));
            entry[EosEntry.AttributesAt] = EosEntry.UserFile;
        }

        int length = entry.AsSpan(0, EosEntry.NameLength).IndexOf(EosEntry.NameEnd);
        if (type is { } given && length > 0) { entry[length - 1] = given; }
        if (locked) { entry[EosEntry.AttributesAt] |= EosEntry.Locked; }
        int place;
        if (there is not null && blocks <= BlocksOf(there) && IsClear(there.Start, there.Maximum, there))
        {
            place = there.Place;
        }
        else
        {
            if (there is not null) { Delete(there); }

            place = Take(blocks, entry);
        }

        BinaryPrimitives.WriteUInt16LittleEndian(entry.AsSpan(EosEntry.UsedAt), (ushort)blocks);
        BinaryPrimitives.WriteUInt16LittleEndian(entry.AsSpan(EosEntry.LastAt), (ushort)(contents.Length - ((blocks - 1) * BlockSize)));
        Change(place, bytes => entry.CopyTo(bytes, 0));
        contents.CopyTo(_blocks.AsSpan((int)_entries[place - 1].Start * BlockSize));
    }

    /// <summary>
    ///  Deletes a file.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <remarks>
    ///  <para>
    ///   Its entry keeps only the blocks before the first that is another file's too, as a new file gets what it has.
    ///   When those are not all of the file, there is nothing left to recover.
    ///  </para>
    /// </remarks>
    internal void Delete(EosEntry file)
    {
        long blocks = file.Start <= Size ? 0 : file.Maximum;
        foreach (EosEntry other in Files)
        {
            if (other.Place != file.Place && other.Start + (long)other.Maximum > file.Start)
            {
                blocks = Math.Clamp((long)other.Start - file.Start, 0, blocks);
            }
        }

        Change(
            file.Place,
            bytes =>
            {
                bytes[EosEntry.AttributesAt] |= EosEntry.Deleted;
                BinaryPrimitives.WriteUInt16LittleEndian(bytes.AsSpan(EosEntry.MaximumAt), (ushort)blocks);
                if (blocks < file.Used)
                {
                    // Not all of it is there to recover.
                    bytes.AsSpan(EosEntry.UsedAt, EosEntry.DateAt - EosEntry.UsedAt).Clear();
                }
            });
    }

    /// <summary>
    ///  Renames a file, which keeps its type.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="name">The new name.</param>
    /// <exception cref="ArgumentException">It is not a name for an Adam's file.</exception>
    internal void Rename(EosEntry file, string name)
    {
        CheckName(name);
        byte type = file.WholeName.IsEmpty ? EosEntry.TextType : file.WholeName[^1];
        Change(file.Place, bytes => Encode(name, type, bytes));
    }

    /// <summary>
    ///  Locks or unlocks a file, as SmartBASIC does.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="locked">Whether to lock it.</param>
    internal void SetLocked(EosEntry file, bool locked) => Change(
        file.Place,
        bytes =>
        {
            int others = bytes[EosEntry.AttributesAt] & ~EosEntry.Locked;
            bytes[EosEntry.AttributesAt] = (byte)(locked ? others | EosEntry.Locked : others);
        });

    /// <summary>
    ///  Recovers a deleted file.
    /// </summary>
    /// <param name="file">The file.</param>
    /// <param name="name">Another name for it, or null for its own.</param>
    /// <exception cref="ArgumentException">It is not a name for an Adam's file.</exception>
    internal void Recover(EosEntry file, string? name)
    {
        if (name is not null) { Rename(file, name); }
        Change(file.Place, bytes => bytes[EosEntry.AttributesAt] &= unchecked((byte)~EosEntry.Deleted));
    }

    // Whether no file but one has any of a run of blocks, nor the directory, as those of a damaged one can.
    private bool IsClear(long start, int blocks, EosEntry? but)
    {
        long end = start + blocks;
        return start > Size && Files.All(
            file => file.Place == but?.Place || file.Start >= end || file.Start + (long)file.Maximum <= start);
    }

    // Finds a place for a file's entry and blocks, puts both in the entry, and gives the place.
    private int Take(int blocks, byte[] entry)
    {
        if (TakeEnd(blocks, entry) is { } place) { return place; }

        // Deleted files just before the free blocks at the end give theirs back, as many as that needs.
        long most = 0;
        if (End is { } end)
        {
            int kept = _entries.Count;
            long start = end.Start;
            long after = Math.Min(start + end.Maximum, Count);
            most = after - start;
            while (kept > 0 && (kept == _entries.Count || most < blocks))
            {
                EosEntry last = _entries[kept - 1];
                if (!IsDeleted(last) || IsOwn(last) || last.Start + (long)last.Maximum != start) { break; }
                kept--;
                start = last.Start;
                most = after - start;
            }

            if (kept != _entries.Count && most >= blocks && IsClear(start, blocks, but: null))
            {
                int maximum = (int)Math.Min(ushort.MaxValue, end.Start + (long)end.Maximum - start);
                _entries.RemoveRange(kept, _entries.Count - kept);
                SetEnd(kept + 1, (uint)start, maximum);
                return TakeEnd(blocks, entry) ?? throw new InvalidOperationException("The free blocks have no room.");
            }
        }

        EosEntry? deleted = DeletedFiles.Where(file => BlocksOf(file) >= blocks && IsClear(file.Start, file.Maximum, but: null)).MinBy(BlocksOf);
        if (deleted is null)
        {
            most = Math.Max(most, DeletedFiles.Select(BlocksOf).DefaultIfEmpty().Max());
            if (End is null || (End.Place == Capacity - 1 && BlocksOf(End) >= blocks))
            {
                throw new IOException(
                    $"The directory has no room for another file: it has {Capacity - 1} entries, the disk's own and deleted files' among them.");
            }

            throw new IOException(
                most >= blocks
                    ? "The directory is damaged: a file, or the directory, has some of the blocks that it says are free. Check the disk for damage."
                    : $"The file needs {blocks:N0} blocks in one piece, and the most that are free together are {most:N0}.");
        }

        deleted.Bytes.Span.Slice(EosEntry.StartAt, EosEntry.UsedAt - EosEntry.StartAt).CopyTo(entry.AsSpan(EosEntry.StartAt));
        return deleted.Place;
    }

    // Takes blocks from those that no file ever had, whose entry then goes one place on, or gives null.
    private int? TakeEnd(int blocks, byte[] entry)
    {
        if (End is not { } end || BlocksOf(end) < blocks || end.Place + 1 >= Capacity)
        {
            return null;
        }

        if (!IsClear(end.Start, blocks, but: null)) { return null; }
        (int place, uint start, int maximum) = (end.Place, end.Start, end.Maximum);
        SetEnd(place + 1, start + (uint)blocks, maximum - blocks);
        BinaryPrimitives.WriteUInt32LittleEndian(entry.AsSpan(EosEntry.StartAt), start);
        BinaryPrimitives.WriteUInt16LittleEndian(entry.AsSpan(EosEntry.MaximumAt), (ushort)blocks);
        _entries.Add(new(place, _blocks.AsMemory(OffsetOf(place), EosEntry.Size)));
        return place;
    }

    private void SetEnd(int place, uint start, int blocks)
    {
        PutEnd(_blocks, place, start, blocks);
        End = new(place, _blocks.AsMemory(OffsetOf(place), EosEntry.Size));
    }

    private void Change(int place, Action<byte[]> change)
    {
        byte[] bytes = _blocks[OffsetOf(place)..(OffsetOf(place) + EosEntry.Size)];
        change(bytes);
        bytes.CopyTo(_blocks, OffsetOf(place));
    }

    // BLOCKS LEFT, with the date that EOS's own has.
    private static void PutEnd(byte[] volume, int place, uint start, int blocks)
    {
        Put(volume, place, "BLOCKS LEFT", EosEntry.NotFile, start, blocks, 0, 0);
        ReadOnlySpan<byte> date = [0x57, 0x07, 0x11];
        date.CopyTo(volume.AsSpan(OffsetOf(place) + EosEntry.DateAt));
    }

    private static void Put(byte[] volume, int place, string name, int attributes, uint start, int blocks, int used, int last)
    {
        Span<byte> entry = volume.AsSpan(OffsetOf(place), EosEntry.Size);
        entry.Clear();
        EncodeText(name, entry[..EosEntry.NameLength]);
        entry[EosEntry.AttributesAt] = (byte)attributes;
        BinaryPrimitives.WriteUInt32LittleEndian(entry[EosEntry.StartAt..], start);
        BinaryPrimitives.WriteUInt16LittleEndian(entry[EosEntry.MaximumAt..], (ushort)blocks);
        BinaryPrimitives.WriteUInt16LittleEndian(entry[EosEntry.UsedAt..], (ushort)used);
        BinaryPrimitives.WriteUInt16LittleEndian(entry[EosEntry.LastAt..], (ushort)last);
    }

    private static void Encode(string name, byte type, byte[] entry)
    {
        EncodeText($"{name}A", entry.AsSpan(0, EosEntry.NameLength));
        entry[name.Length] = type;
    }

    // Text with ETX after it, and spaces after that.
    private static void EncodeText(string text, Span<byte> bytes)
    {
        bytes.Fill((byte)' ');
        int length = Math.Min(text.Length, bytes.Length - 1);
        for (int index = 0; index < length; index++) { bytes[index] = (byte)text[index]; }
        bytes[length] = EosEntry.NameEnd;
    }
}
