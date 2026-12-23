// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Adam;

/// <summary>
///  The directory and files of a disk or data pack of the Adam's EOS, its operating system.
/// </summary>
/// <remarks>
///  <para>
///   As chapter 3 of Coleco's <em>ADAM Technical Reference Manual</em> has them, and EOS-5's own code, which is in
///   <c>Eos.asm</c>: 1K blocks, of which block 0 starts the Adam and the directory is from block 1. Its first entry is
///   the volume's, with its name, how many blocks the directory has, and four bytes that say that there is one. The
///   others are files', each in a run of blocks, up to <c>BLOCKS LEFT</c>, which has what no file ever had. A deleted
///   file keeps its entry and its blocks, until a new file that fits in them takes both.
///  </para>
/// </remarks>
internal sealed partial class EosDirectory
{
    /// <summary>
    ///  The bytes in a block.
    /// </summary>
    internal const int BlockSize = 1024;

    /// <summary>
    ///  The entries in each block of the directory, the volume's among them.
    /// </summary>
    internal const int EntriesPerBlock = 39;

    private const int DirectoryStart = 1;
    private const int CheckAt = 13;

    private static ReadOnlySpan<byte> Check => [0x55, 0xAA, 0x00, 0xFF];

    private readonly byte[] _blocks;
    private readonly List<EosEntry> _entries = [];

    private EosDirectory(byte[] blocks)
    {
        _blocks = blocks;
        Size = blocks[BlockSize + EosEntry.AttributesAt] & 0x7F;
        for (int place = 1; place < Capacity; place++)
        {
            EosEntry entry = new(place, blocks.AsMemory(OffsetOf(place), EosEntry.Size));
            if (entry.IsEnd)
            {
                End = entry;
                break;
            }

            _entries.Add(entry);
        }

        // Some disks' first entry says more blocks than the directory has, with files in the rest. Its own entry then says
        // how many, when all of the entries are in those.
        EosEntry? own = _entries.Find(entry => entry.Start == DirectoryStart && entry.WholeName.SequenceEqual("DIRECTORY"u8));
        if (own is { Maximum: > 0 } && End is not null && End.Place < own.Maximum * EntriesPerBlock)
        {
            Size = Math.Min(Size, own.Maximum);
        }
    }

    /// <summary>
    ///  Reads a volume.
    /// </summary>
    /// <param name="blocks">Its blocks, in order, which are copied.</param>
    /// <returns>The volume, or null when they have no directory of EOS's.</returns>
    internal static EosDirectory? Read(ReadOnlySpan<byte> blocks)
    {
        if (blocks.Length < 3 * BlockSize || blocks.Length % BlockSize != 0) { return null; }
        ReadOnlySpan<byte> volume = blocks.Slice(BlockSize, EosEntry.Size);
        int size = volume[EosEntry.AttributesAt] & 0x7F;
        return volume[CheckAt..].StartsWith(Check) && size != 0 && size < blocks.Length / BlockSize
            ? new(blocks.ToArray())
            : null;
    }

    /// <summary>
    ///  Gets the volume's name.
    /// </summary>
    internal string Name
    {
        get
        {
            ReadOnlySpan<byte> name = _blocks.AsSpan(BlockSize, EosEntry.NameLength);
            int end = name.IndexOf(EosEntry.NameEnd);
            return Text(end < 0 ? name : name[..end]);
        }
    }

    /// <summary>
    ///  Gets how many blocks the disk or pack has.
    /// </summary>
    internal int Count => _blocks.Length / BlockSize;

    /// <summary>
    ///  Gets how many blocks the directory has.
    /// </summary>
    internal int Size { get; }

    /// <summary>
    ///  Gets how many entries the directory has room for, the volume's among them.
    /// </summary>
    internal int Capacity => Size * EntriesPerBlock;

    /// <summary>
    ///  Gets the files, without those that are the first block and the directory itself.
    /// </summary>
    internal IReadOnlyList<EosEntry> Files => [.. _entries.Where(entry => !IsDeleted(entry) && !IsOwn(entry))];

    /// <summary>
    ///  Gets the deleted files.
    /// </summary>
    internal IReadOnlyList<EosEntry> DeletedFiles => [.. _entries.Where(entry => IsDeleted(entry) && !IsOwn(entry))];

    /// <summary>
    ///  Gets the entry that ends the directory, which has the blocks that no file ever had, or null when files fill it.
    /// </summary>
    internal EosEntry? End { get; private set; }

    /// <summary>
    ///  Gets how many blocks are free, as <c>CATALOG</c> counts them: those that no file ever had, and the deleted files'.
    ///  Ones that the disk or pack does not have are left out.
    /// </summary>
    internal int FreeBlocks => (End is { } end ? BlocksOf(end) : 0) + DeletedFiles.Sum(BlocksOf);

    /// <summary>
    ///  Gets a volume's blocks.
    /// </summary>
    /// <returns>A copy of them.</returns>
    internal byte[] ToBlocks() => [.. _blocks];

    /// <summary>
    ///  Gets how many of the blocks that an entry has are ones that the disk or pack has too.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <returns>The count.</returns>
    internal int BlocksOf(EosEntry entry) => (int)Math.Min(entry.Maximum, Math.Max(0, Count - (long)entry.Start));

    /// <summary>
    ///  Says what is wrong with a file's entry.
    /// </summary>
    /// <param name="entry">The entry.</param>
    /// <returns>What is wrong, or null for nothing.</returns>
    internal string? ProblemOf(EosEntry entry)
    {
        if (entry.Used > entry.Maximum || entry.Last > BlockSize)
        {
            return "Its entry is damaged: it says that the file has more than its blocks hold.";
        }

        if (entry.Start <= Size) { return "Its entry is damaged: it says that the file is where the directory is."; }

        return entry.Start + (long)entry.Used > Count ? "It has blocks past the end of the image." : null;
    }

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <param name="entry">Its entry, with nothing wrong.</param>
    /// <returns>Its bytes.</returns>
    internal byte[] ReadFile(EosEntry entry) => _blocks.AsSpan((int)entry.Start * BlockSize, (int)entry.Length).ToArray();

    /// <summary>
    ///  Gives characters as text, with a question mark for each that is not one.
    /// </summary>
    /// <param name="characters">The characters.</param>
    /// <returns>The text.</returns>
    internal static string Text(ReadOnlySpan<byte> characters)
    {
        Span<char> text = stackalloc char[characters.Length];
        for (int index = 0; index < characters.Length; index++)
        {
            byte character = characters[index];
            text[index] = character is >= (byte)' ' and < 0x7F ? (char)character : '?';
        }

        return text.ToString();
    }

    private static bool IsDeleted(EosEntry entry) => (entry.Attributes & EosEntry.Deleted) != 0;

    // Whether an entry is the volume's own, of the first block or of the directory.
    private bool IsOwn(EosEntry entry) => entry.Start <= Size
        && (entry.WholeName.SequenceEqual("BOOT"u8) || entry.WholeName.SequenceEqual("DIRECTORY"u8));

    private static int OffsetOf(int place) =>
        ((DirectoryStart + (place / EntriesPerBlock)) * BlockSize) + (place % EntriesPerBlock * EosEntry.Size);
}
