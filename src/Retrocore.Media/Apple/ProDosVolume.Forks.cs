// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Media.Macintosh;

namespace Retrocore.Media;

/// <content>
///  GS/OS's extended files, which have a data fork and a resource fork. The key block of one has an entry for each fork,
///  the resource fork's in its second half: its storage type, key block, blocks and length, as a directory's entry has
///  them. The directory's entry gives the key block's own 512 bytes, and the blocks of all three.
/// </content>
public sealed partial class ProDosVolume
{
    private const int Extended = 5;
    private const int ResourceEntry = 256;

    /// <summary>
    ///  Copies a file with both its forks.
    /// </summary>
    /// <param name="path">Its path.</param>
    /// <returns>The copy, a MacBinary file, or null when the file is not an extended one.</returns>
    internal byte[]? Whole(string path)
    {
        (ProDosEntry entry, _) = Locate(PathOf(path));
        return entry.Storage == Extended ? Whole(entry) : null;
    }

    private byte[] Whole(ProDosEntry entry)
    {
        (ProDosEntry data, ProDosEntry resources) = Forks(entry);
        byte[] raw = Block(entry.Block);
        DateTime? created = Date(Word(raw, entry.Offset + 0x18), Word(raw, entry.Offset + 0x1A));
        return MacBinaryFile.Write(new(
            entry.Name,
            Encoding.ASCII.GetBytes(entry.Name),
            ProDosFinderInfo.Write(entry.Type, entry.Aux),
            IsLocked(entry),
            created is { } made ? MacText.WriteTime(made) : 0,
            entry.Modified is { } changed ? MacText.WriteTime(changed) : 0,
            new(data.Length, 0, () => Data(data), Problem: null),
            new(resources.Length, 0, () => Data(resources), Problem: null)));
    }

    // An extended file's forks, as entries of the file's name whose storage, blocks and length are the fork's.
    private (ProDosEntry Data, ProDosEntry Resources) Forks(ProDosEntry entry)
    {
        byte[] block = Block(entry.Key);
        return (Fork(0, "data"), Fork(ResourceEntry, "resource"));

        ProDosEntry Fork(int at, string name)
        {
            int storage = block[at];
            if (storage is not (1 or 2 or 3))
            {
                throw new InvalidDataException($"The {name} fork of '{entry.Name}' has the unknown storage type ${storage:X}.");
            }

            return entry with
            {
                Storage = storage,
                Key = Word(block, at + 1),
                Blocks = Word(block, at + 3),
                Length = block[at + 5] | (block[at + 6] << 8) | (block[at + 7] << 16)
            };
        }
    }

    // The forks, or null when the file is not an extended one or its key block does not read.
    private (ProDosEntry Data, ProDosEntry Resources)? ForksRead(ProDosEntry entry)
    {
        if (entry.Storage != Extended) { return null; }
        try
        {
            return Forks(entry);
        }
        catch (InvalidDataException)
        {
            return null;
        }
    }

    // The forks of a deleted file whose key block still says them, and as many blocks as its entry counts. Its length alone
    // could be that of a file of one block, which counts one.
    private (ProDosEntry Data, ProDosEntry Resources)? ErasedForks(int key, int length, int count)
    {
        ProDosEntry entry = new("", Extended, 0, key, count, length, 0, 0, 0, 0);
        return length == BlockSize
            && ForksRead(entry) is { } forks
            && forks.Data.Blocks + forks.Resources.Blocks + 1 == count
            && IsKey(forks.Data.Key)
            && IsKey(forks.Resources.Key)
                ? forks
                : null;

        bool IsKey(int block) => block >= 3 && block < Blocks && !IsBitmap(block);
    }

    // The storage type that a file or a fork of a length has, and its blocks with those of its index.
    private static (int Storage, int Blocks) Shape(int length)
    {
        int data = Math.Max(1, (length + BlockSize - 1) / BlockSize);
        return data == 1 ? (1, 1) : data <= IndexSize ? (2, data + 1) : (3, data + ((data + IndexSize - 1) / IndexSize) + 1);
    }

    // Puts a file or a fork in blocks that it has, as many as its shape says, the first its key block.
    private void Fill(ReadOnlySpan<byte> contents, ReadOnlySpan<int> blocks)
    {
        foreach (int block in blocks) { WriteBlock(block).Clear(); }
        (int storage, _) = Shape(contents.Length);
        if (storage == 1)
        {
            contents.CopyTo(WriteBlock(blocks[0]));
            return;
        }

        int count = (contents.Length + BlockSize - 1) / BlockSize;
        int at = 1;
        int index = blocks[0];
        for (int part = 0; part < count; part++)
        {
            if (storage == 3 && part % IndexSize == 0)
            {
                index = blocks[at++];
                Point(WriteBlock(blocks[0]), part / IndexSize, index);
            }

            int block = blocks[at++];
            Point(WriteBlock(index), part % IndexSize, block);
            Part(contents, part).CopyTo(WriteBlock(block));
        }
    }

    private static void PutFork(Span<byte> at, int key, int length)
    {
        (int storage, int blocks) = Shape(length);
        at[0] = (byte)storage;
        Put(at, 1, key);
        Put(at, 3, blocks);
        PutThree(at, 5, length);
    }

    // Puts a file's contents in blocks, those it had when they are as many, and gives its storage type, key block, blocks
    // and length. A file is an extended one when it has a resource fork, or was one before; its own stays as it is when
    // there is no other for it.
    private (int Storage, int Key, int Blocks, int Length) Store(
        ProDosEntry? existing,
        ReadOnlySpan<byte> contents,
        ReadOnlyMemory<byte>? resources)
    {
        List<int> old = Take(existing);
        ProDosEntry? kept = null;
        byte[] key = new byte[BlockSize];
        if (existing is { Storage: Extended } && resources is null)
        {
            // What else GS/OS keeps in the key block stays too.
            key = Block(existing.Key);
            kept = Forks(existing).Resources;
            HashSet<int> own = [.. Owned(kept)];
            old.RemoveAll(own.Contains);

            // Not to be given out, even where the bitmap has them as free.
            _claimed.UnionWith(own);
        }

        // An empty fork makes no extended file, which ProDOS 8 could not open.
        bool isExtended = existing?.Storage == Extended || resources is { IsEmpty: false };
        if (!isExtended) { resources = null; }
        (int storage, int count) = Shape(contents.Length);
        if (isExtended) { storage = Extended; }
        int needed = (isExtended ? 1 : 0) + count + (resources is { } fork ? Shape(fork.Length).Blocks : 0);
        List<int> blocks = [];
        if (existing?.Storage == storage && old.Count == needed)
        {
            blocks.AddRange(old);
        }
        else
        {
            foreach (int block in old) { Mark(block, free: true); }
            for (int index = 0; index < needed; index++) { blocks.Add(Allocate()); }
        }

        int[] all = [.. blocks];
        if (!isExtended)
        {
            Fill(contents, all);
            return (storage, all[0], needed, contents.Length);
        }

        Fill(contents, all.AsSpan(1, count));
        PutFork(key, all[1], contents.Length);
        if (resources is { } given)
        {
            Fill(given.Span, all.AsSpan(1 + count));
            PutFork(key.AsSpan(ResourceEntry), all[1 + count], given.Length);
        }

        key.CopyTo(WriteBlock(all[0]));
        return (storage, all[0], needed + (kept?.Blocks ?? 0), BlockSize);
    }
}
