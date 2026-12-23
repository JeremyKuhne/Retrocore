// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Globalization;
using Retrocore.Media.Adam;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files of an Adam's disk or data pack, which can be changed.
/// </summary>
/// <param name="files">The files, as they are listed and read.</param>
/// <param name="directory">The directory that they are in, which no change is made to.</param>
/// <param name="save">Makes the image from changed blocks.</param>
internal sealed class EosFiles(FlatVolume files, EosDirectory directory, Func<byte[], byte[]> save)
    : SectorFiles(files), IRecoverableVolume
{
    private static readonly NameRule s_names = NameRule.Whole(EosEntry.MaximumNameLength, EosDirectory.IsNameCharacter, fromLetter: false) with
    {
        KeepsCase = true
    };

    private readonly IReadOnlyList<EosEntry> _entries = directory.Files;

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <inheritdoc/>
    protected override void CheckName(string name) => EosDirectory.CheckName(name);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A new file with no type given is <c>A</c> when all of it is text, and else <c>H</c>.
    ///  </para>
    /// </remarks>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        options ??= new();
        if (options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("The address of an Adam's file is in its contents.", nameof(options));
        }

        byte? type = string.IsNullOrEmpty(options.Type) ? null : TypeOf(options.Type);
        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.List()[index], overwrite);
        EosEntry? there = index < 0 ? null : _entries[index];
        if (there is null) { type ??= IsText(contents) ? EosEntry.TextType : EosEntry.HeaderType; }
        byte[] data = contents.ToArray();
        return Changed(changed => changed.Write(path, type, options.Locked, data, there));
    }

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        EosEntry file = Unlocked(path);
        return Changed(changed => changed.Delete(file));
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        EosEntry file = Unlocked(path);
        CheckName(name);
        int taken = Files.FindOther(name, Files.Require(path));
        return taken >= 0 ? throw Taken(taken) : Changed(changed => changed.Rename(file, name));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        EosEntry file = _entries[Files.Require(path)];
        return Changed(changed => changed.SetLocked(file, locked));
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (directory.Count, EosDirectory.BlockSize);

    /// <inheritdoc/>
    protected override byte[] Sector(int index) =>
        directory.ToBlocks().AsSpan(index * EosDirectory.BlockSize, EosDirectory.BlockSize).ToArray();

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents) =>
        save(With(directory.ToBlocks(), index * EosDirectory.BlockSize, contents));

    /// <inheritdoc/>
    public override SectorMap Map()
    {
        SectorMapBuilder map = new(directory.Count);

        // EOS loses what a file did not need of its blocks, unless it is just before the free ones. So blocks that no entry
        // has are no fault, and are not ones that it can use again. Nor are those after a disk's directory on a pack.
        for (int block = 0; block < directory.Count; block++)
        {
            SectorKind kind = block == 0 ? SectorKind.System : SectorKind.Directory;
            map.Mark(block, block <= directory.Size ? kind : SectorKind.Outside);
        }

        // One that a file has too stays marked as free, as EOS would give it to another.
        HashSet<int> free = [];
        if (directory.End is { } left) { Free(left); }
        foreach (EosEntry deleted in directory.DeletedFiles) { Free(deleted); }
        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int file = 0; file < _entries.Count; file++)
        {
            int start = (int)Math.Min(_entries[file].Start, (uint)directory.Count);
            for (int block = start; block < start + directory.BlocksOf(_entries[file]); block++)
            {
                if (block > directory.Size && !free.Contains(block)) { map.Mark(block, SectorKind.Used); }
                map.Claim(block, paths[file]);
            }
        }

        const int PerRow = 16;
        return new("block", HasTracks: false, PerRow, First: 0, EosDirectory.BlockSize, map.Build());

        void Free(EosEntry entry)
        {
            int start = (int)Math.Min(entry.Start, (uint)directory.Count);
            for (int block = Math.Max(start, directory.Size + 1); block < start + directory.BlocksOf(entry); block++)
            {
                map.Mark(block, SectorKind.Free);
                free.Add(block);
            }
        }
    }

    /// <inheritdoc/>
    public override bool KnowsEveryFile(bool exactly) => _entries.All(file => directory.ProblemOf(file) is null);

    /// <inheritdoc/>
    public IReadOnlyList<DeletedFile> Deleted() => Problems.Count != 0
        ? []
        : DeletedFiles.Whole(Map(), directory.DeletedFiles.Select(file => (File(file), Blocks(file))));

    /// <inheritdoc/>
    public byte[] Recover(DeletedFile file, string? name = null)
    {
        CheckWhole();
        CheckEveryFile();
        DeletedFiles.Require(this, file);
        if (name is not null) { CheckNew(name); }
        string next = name ?? file.Name;
        return Changed(changed => changed.Recover(
            changed.DeletedFiles.First(entry => entry.Place == file.Place),
            next == file.Path ? null : next));
    }

    /// <summary>
    ///  Gets where a program that SmartBASIC's <c>BSAVE</c> wrote loads.
    /// </summary>
    /// <param name="type">The file's type.</param>
    /// <param name="contents">Its contents.</param>
    /// <returns>The address that is in its header, or null when it has no such header.</returns>
    internal static int? AddressOf(string type, ReadOnlySpan<byte> contents) =>
        type is "H" or "h" && contents.Length >= HeaderLength && contents.StartsWith(s_binary)
            ? BinaryPrimitives.ReadUInt16LittleEndian(contents[s_binary.Length..])
            : null;

    /// <summary>
    ///  The length of the header that <c>BSAVE</c> writes.
    /// </summary>
    internal const int HeaderLength = 5;

    private static readonly byte[] s_binary = [0x01, 0x00, 0x02];

    // All the blocks that a deleted file had, as EOS gives them all to the next.
    private IReadOnlyCollection<int> Blocks(EosEntry file) =>
        [.. Enumerable.Range((int)Math.Min(file.Start, (uint)directory.Count), directory.BlocksOf(file))];

    private DeletedFile? File(EosEntry file) => directory.ProblemOf(file) is not null || file.Length == 0
        ? null
        : new(file.Name, FreeName(file.Name), file.Type, file.Length, directory.BlocksOf(file), file.Place);

    private EosEntry Unlocked(string path)
    {
        int index = Files.Require(path);
        MediaFile file = Files.List()[index];
        return file.Locked ? throw new IOException($"'{file.Path}' is locked.") : _entries[index];
    }

    private byte[] Changed(Action<EosDirectory> change)
    {
        CheckWhole();
        EosDirectory changed = EosDirectory.Read(directory.ToBlocks())
            ?? throw new InvalidOperationException("The directory does not read again.");

        change(changed);
        return save(changed.ToBlocks());
    }

    private static bool IsText(ReadOnlySpan<byte> contents)
    {
        foreach (byte value in contents)
        {
            if (value is not ((>= 0x20 and < 0x7F) or (byte)'\r' or (byte)'\n' or (byte)'\t'))
            {
                return false;
            }
        }

        return true;
    }

    private static byte TypeOf(string type) => type switch
    {
        [var letter] when char.IsAsciiLetter(letter) => (byte)letter,
        ['$', _, _] when byte.TryParse(type.AsSpan(1), NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture, out byte code)
            && code != EosEntry.NameEnd => code,
        _ => throw new ArgumentException(
            $"'{type}' is not a type of an Adam's file: one is a letter, such as A for text or H for a binary file, or $ and a code in hex.",
            nameof(type))
    };
}
