// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Media.Volumes;

namespace Retrocore.Media;

/// <summary>
///  The ProDOS filesystem over 512-byte blocks, including subdirectories, seedling, sapling and tree files, and GS/OS's extended files.
///  SOS has the same directories and files, so its volumes read and change here too.
///  The root uses its existing directory chain and is never extended.
/// </summary>
/// <remarks>
///  <para>
///   An entry that cannot be used is listed with its <see cref="MediaFile.Problem"/>, and the others read.
///   <see cref="Write"/> refuses a volume that has an entry of an unknown storage type, two entries of one name, or
///   a block that two files use, and so do <see cref="Delete"/> and <see cref="MakeDirectory"/>: what is free is known
///   only when every file reads.
///  </para>
/// </remarks>
public sealed partial class ProDosVolume : IDirectoryVolume, ISystemVolume, IRecoverableVolume
{
    private const int BlockSize = 512;
    private const int Root = 2;
    private const int EntrySize = 0x27;
    private const int IndexSize = 256;
    private const string Shared = "It leads to a directory that is already another's.";

    // The types BASIC.SYSTEM's CATALOG names.
    private static readonly (int Code, string Name)[] s_types =
    [
        (0x04, "TXT"), (0x06, "BIN"), (0x0F, "DIR"), (0x19, "ADB"), (0x1A, "AWP"), (0x1B, "ASP"), (0xEF, "PAS"),
        (0xF0, "CMD"), (0xFA, "INT"), (0xFB, "IVR"), (0xFC, "BAS"), (0xFD, "VAR"), (0xFE, "REL"), (0xFF, "SYS")
    ];

    // SOS's types, as Business BASIC 1.23's CATALOG names them, but for 13 and 14, which it calls RESERV, and 15, a
    // directory, which it calls CAT. Any other shows as its number.
    private static readonly (int Code, string Name)[] s_sosTypes =
    [
        (0x00, "UNKNWN"), (0x01, "BAD"), (0x02, "PASCOD"), (0x03, "PASTXT"), (0x04, "TEXT"), (0x05, "PASDTA"),
        (0x06, "BINARY"), (0x07, "FONT"), (0x08, "FOTO"), (0x09, "BASIC"), (0x0A, "DATA"), (0x0B, "WPTEXT"), (0x0C, "SYSTEM"),
        (0x10, "RPSDAT"), (0x11, "RPSIDX"), (0x12, "AFDISC"), (0x13, "ASMOD"), (0x14, "AFRPT"), (0x15, "SCNLIB")
    ];

    private static readonly NameRule s_names = NameRule.Whole(15, IsNameCharacter, fromLetter: true);

    // The access bits that LOCK takes away: destroy, rename and write; and the one that says a file has changed since it
    // was last backed up.
    private const int Unlocked = 0xC2;
    private const int Changed = 0x20;

    private readonly byte[] _image;
    private readonly Func<byte[], byte[]> _container;
    private readonly TimeProvider _clock;
    private bool? _isSos;
    private readonly HashSet<int> _directories = [];
    private readonly HashSet<int> _claimed = [];

    // The place of the entry that holds each subdirectory, by its key block; null until something asks.
    private Dictionary<int, (int Block, int Offset)>? _holders;

    private ProDosVolume(byte[] image, Func<byte[], byte[]> container, TimeProvider clock)
    {
        _image = image;
        _container = container;
        _clock = clock;
        byte[] header = Block(Root);
        Name = Text(header, 4);
        Bitmap = Word(header, 0x27);
        Blocks = Word(header, 0x29);
        if (Blocks == 0) { Blocks = Math.Min(image.Length / BlockSize, 65535); }
        if (Blocks > image.Length / BlockSize || Blocks < 3 || Blocks > 65535 || Bitmap < 3 || Bitmap >= Blocks)
        {
            throw new InvalidDataException("The ProDOS volume's bitmap or block count is outside the image.");
        }

        _ = Entries(Root, strict: false).ToArray();
    }

    /// <summary>
    ///  Gets the volume's name.
    /// </summary>
    public string Name { get; }

    /// <summary>
    ///  Gets the volume's blocks.
    /// </summary>
    public int Blocks { get; }

    /// <summary>
    ///  Gets <c>SOS</c> when the volume holds the SOS kernel or has SOS 1.0's 12 entries a directory block, else
    ///  <c>ProDOS</c>: the two share a file system.
    /// </summary>
    public string FileSystem => IsSos ? "SOS" : "ProDOS";

    /// <inheritdoc/>
    public bool HasAppleTypes => true;

    /// <inheritdoc/>
    public bool KeepsCase => false;

    /// <inheritdoc/>
    public VolumeSpace? Space
    {
        get
        {
            if (Bitmap + ((Blocks + (BlockSize * 8) - 1) / (BlockSize * 8)) > Blocks) { return null; }
            int free = 0;
            ReadOnlySpan<byte> bits = _image.AsSpan(Bitmap * BlockSize);
            for (int block = 0; block < Blocks; block++)
            {
                if ((bits[block / 8] & (0x80 >> (block % 8))) != 0) { free++; }
            }

            return new(free, Blocks, BlockSize, "blocks");
        }
    }

    /// <inheritdoc/>
    public IReadOnlyList<string> Problems
    {
        get
        {
            List<string> problems = [];
            if (Space is null) { problems.Add("The volume's bitmap runs past its blocks."); }
            if (Word(Block(Root), 0x25) > RootCapacity())
            {
                problems.Add("The volume directory counts more files than it has room for.");
            }

            return problems;
        }
    }

    private int Bitmap { get; }

    /// <inheritdoc/>
    public SectorMap Map()
    {
        SectorMapBuilder map = new(Blocks);
        if (Space is not null)
        {
            ReadOnlySpan<byte> bits = _image.AsSpan(Bitmap * BlockSize);
            for (int block = 0; block < Blocks; block++)
            {
                map.Mark(block, (bits[block / 8] & (0x80 >> (block % 8))) != 0 ? SectorKind.Free : SectorKind.Used);
            }
        }

        for (int block = 0; block < Blocks; block++)
        {
            if (block < Root) { map.Mark(block, SectorKind.System); }
            if (IsBitmap(block)) { map.Mark(block, SectorKind.Directory); }
        }

        foreach (int block in Followed(Root)) { map.Mark(block, SectorKind.Directory); }
        HashSet<int> seen = [Root];
        Queue<(int Key, string Path)> directories = new([(Root, "")]);
        while (directories.TryDequeue(out (int Key, string Path) directory))
        {
            foreach ((ProDosEntry entry, string part) in PartsRead(directory.Key))
            {
                string path = directory.Path.Length == 0 ? part : $"{directory.Path}/{part}";
                IReadOnlyList<string> file = [path];
                foreach (int block in entry.Storage == 13 ? Followed(entry.Key) : Pointed(entry))
                {
                    map.Claim(block, file);
                }

                if (entry.Storage == 13 && seen.Add(entry.Key))
                {
                    directories.Enqueue((entry.Key, path));
                }
            }
        }

        return new("block", HasTracks: false, PerTrack: 16, First: 0, BlockSize, map.Build())
        {
            DirectoryLink = 4
        };
    }

    /// <inheritdoc/>
    public byte[] ReadSector(int index)
    {
        SectorFiles.CheckSector(index, Blocks);
        return Block(index);
    }

    /// <inheritdoc/>
    public byte[] WriteSector(int index, ReadOnlySpan<byte> contents)
    {
        SectorFiles.CheckSector(index, Blocks);
        SectorFiles.CheckSize(contents.Length, BlockSize);
        byte[] changed = [.. _image];
        contents.CopyTo(changed.AsSpan(index * BlockSize));
        return _container(changed);
    }

    /// <inheritdoc/>
    public bool CanMark(bool free) => Space is not null;

    /// <inheritdoc/>
    public byte[] Mark(IReadOnlyList<int> sectors, bool free)
    {
        ArgumentNullException.ThrowIfNull(sectors);
        ProDosVolume work = Copy();
        foreach (int block in sectors) { work.Mark(block, free); }
        return _container(work._image);
    }

    /// <inheritdoc/>
    public bool KnowsEveryFile(bool exactly)
    {
        HashSet<int> seen = [Root];
        Queue<int> directories = new([Root]);
        while (directories.TryDequeue(out int directory))
        {
            try
            {
                // A directory that counts more files than it has lost some.
                byte[] header = Block(directory);
                ProDosEntry[] entries = [.. Entries(directory)];
                if ((header[4] >> 4) != (directory == Root ? 15 : 14) || Word(header, 0x25) > entries.Length)
                {
                    return false;
                }

                foreach (ProDosEntry entry in entries)
                {
                    if (entry.Storage == Extended && ForksRead(entry) is null) { return false; }
                    if (entry.Storage == PascalArea && AreaProblem(entry) is not null) { return false; }
                    HashSet<int> blocks = [.. entry.Storage == 13 ? Followed(entry.Key) : Pointed(entry)];
                    if (blocks.Count < entry.Blocks || (exactly && blocks.Count > entry.Blocks) || blocks.Any(block => block >= Blocks))
                    {
                        return false;
                    }

                    if (entry.Storage != 13) { continue; }
                    if (!seen.Add(entry.Key)) { return false; }
                    directories.Enqueue(entry.Key);
                }
            }
            catch (InvalidDataException)
            {
                return false;
            }
        }

        return true;
    }

    /// <inheritdoc/>
    public bool CanSeparate(string path) => KnowsEveryFile(exactly: false) && Locate(PathOf(path)).Entry.Storage is 1 or 2 or 3 or Extended;

    /// <inheritdoc/>
    public byte[] Separate(string path)
    {
        string clean = PathOf(path);
        (ProDosEntry entry, string part) = Locate(clean);
        if (entry.Storage is not (1 or 2 or 3 or Extended))
        {
            throw new NotSupportedException($"Retrocore makes no copy of what '{part}' is.");
        }

        if (!KnowsEveryFile(exactly: false))
        {
            throw new InvalidDataException("Not every file can be followed, so what is free is not known.");
        }

        ProDosVolume work = Copy();
        HashSet<int> own = [];
        IReadOnlyList<SectorUse> uses = Map().Sectors;
        for (int block = 0; block < Blocks; block++)
        {
            // Nothing that is in use for anything is taken, whatever the bitmap says.
            if (uses[block].Files.Count != 0 || uses[block].Kind != SectorKind.Free)
            {
                work._claimed.Add(block);
            }
        }

        int key;
        if (entry.Storage == Extended)
        {
            (ProDosEntry data, ProDosEntry resources) = Forks(entry);
            key = Own(entry.Key, level: 0, first: 0, entry.Length);
            OwnFork(data, 0);
            OwnFork(resources, ResourceEntry);
        }
        else
        {
            key = Own(entry.Key, entry.Storage - 1, first: 0, entry.Length);
        }

        Span<byte> changed = work.WriteBlock(entry.Block).Slice(entry.Offset, EntrySize);
        Put(changed, 0x11, key);

        // A count that did not agree with the file's blocks still shows that something is wrong.
        if (Pointed(entry).Distinct().Count() == entry.Blocks) { Put(changed, 0x13, own.Count); }
        return _container(work._image);

        void OwnFork(ProDosEntry fork, int at)
        {
            int before = own.Count;
            int forkKey = Own(fork.Key, fork.Storage - 1, first: 0, fork.Length);
            Put(work.WriteBlock(key), at + 1, forkKey);
            if (Pointed(fork).Distinct().Count() != fork.Blocks) { return; }
            Put(work.WriteBlock(key), at + 3, own.Count - before);
        }

        // The file's own block for one of its blocks, whose data is the file's from a place, in blocks, and for those that it
        // names when it is an index. One shared past the file's end holds nothing of its, so it goes.
        int Own(int block, int level, int first, int length)
        {
            if (block == 0) { return 0; }
            if (block >= Blocks)
            {
                throw new InvalidDataException($"'{part}' names block {block}, which the volume does not have.");
            }

            int copy = block;
            if (uses[block].Files.Count > 1)
            {
                if (first > 0 && first * BlockSize >= length) { return 0; }
                copy = work.Allocate();
                Block(block).CopyTo(work.WriteBlock(copy));
            }

            for (int at = 0; level > 0 && at < IndexSize; at++)
            {
                int next = first + (level == 2 ? at * IndexSize : at);
                Point(work.WriteBlock(copy), at, Own(Point(Block(block), at), level - 1, next, length));
            }

            _ = own.Add(copy);
            return copy;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Deleting a file clears the first byte of its entry, which had the kind of storage and the length of its name; its
    ///   blocks and its length say the first, and the zeros after a name the second, unless ProDOS renamed the file: that
    ///   leaves the end of a longer name after the new one. A deleted directory was empty, so none is found.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<DeletedFile> Deleted() => Problems.Count != 0
        ? []
        : DeletedFiles.Whole(Map(), Erased().Select(found => (found.File, (IReadOnlyCollection<int>)found.Blocks)));

    /// <inheritdoc/>
    public byte[] Recover(DeletedFile file, string? name = null)
    {
        ProDosVolume work = Copy();
        DeletedFiles.Require(this, file);
        ProDosDeletedFile erased = Erased().First(erased => erased.File?.Place == file.Place);
        string own = file.Path[(file.Path.LastIndexOf('/') + 1)..];
        string next = name ?? file.Name;
        ValidateName(next);
        if (IsTaken(erased.Directory, next))
        {
            throw new IOException($"The directory already has '{next.ToUpperInvariant()}'.");
        }

        RequireRoom(erased.Directory);
        (int block, int offset) = Math.DivRem(file.Place, BlockSize);
        Span<byte> entry = work.WriteBlock(block).Slice(offset, EntrySize);
        entry[0] = (byte)((erased.Storage << 4) | own.Length);
        if (next != own) { PutName(entry, next); }
        foreach (int used in erased.Blocks) { work.Mark(used, free: false); }
        foreach (int index in erased.Swapped) { Swap(work.WriteBlock(index)); }
        Put(work.WriteBlock(erased.Directory), 0x25, Word(Block(erased.Directory), 0x25) + 1);
        return _container(work._image);
    }

    private bool IsTaken(int directory, string name) => Entries(directory, strict: false).Any(entry => MediaFileRules.Same(entry.Name, name));

    // The deleted files of the directories that read and have a directory's header, whoever has their blocks now.
    private IEnumerable<ProDosDeletedFile> Erased()
    {
        HashSet<int> seen = [Root];
        Queue<(int Key, string Path)> directories = new([(Root, "")]);
        while (directories.TryDequeue(out (int Key, string Path) directory))
        {
            string parent = directory.Path.Length == 0 ? "" : $"{directory.Path}/";
            List<(ProDosEntry Entry, string Part)> parts;
            try
            {
                parts = [.. Parts(directory.Key)];
            }
            catch (InvalidDataException)
            {
                continue;
            }

            foreach ((ProDosEntry entry, string part) in parts)
            {
                if (entry.Storage == 13 && seen.Add(entry.Key))
                {
                    directories.Enqueue((entry.Key, parent + part));
                }
            }

            byte[] header = Block(directory.Key);
            if ((header[4] >> 4) != (directory.Key == Root ? 15 : 14)) { continue; }
            foreach (int block in DirectoryChain(directory.Key))
            {
                byte[] data = Block(block);
                for (int index = block == directory.Key ? 1 : 0; index < PerBlock(header); index++)
                {
                    int offset = 4 + (index * EntrySize);
                    if (data[offset] == 0 && ErasedAt(data.AsSpan(offset, EntrySize), directory.Key, parent, (block * BlockSize) + offset) is { } file)
                    {
                        yield return file;
                    }
                }
            }
        }
    }

    private ProDosDeletedFile? ErasedAt(ReadOnlySpan<byte> entry, int directory, string parent, int place)
    {
        ReadOnlySpan<byte> text = entry.Slice(1, 15);
        int length = text.IndexOf((byte)0);
        string name = Encoding.ASCII.GetString(length < 0 ? text : text[..length]);
        byte[] whole = entry.ToArray();
        (int type, int key, int count) = (whole[0x10], Word(whole, 0x11), Word(whole, 0x13));
        int bytes = whole[0x15] | (whole[0x16] << 8) | (whole[0x17] << 16);
        if (!IsName(name) || type == 15 || key < 3 || key >= Blocks || count == 0) { return null; }

        List<int> blocks = [key];
        List<int> swapped = [];
        bool isWhole = true;
        bool isSure = true;
        int storage = count == 1 ? 1 : bytes <= IndexSize * BlockSize ? 2 : 3;
        if (ErasedForks(key, bytes, count) is { } forks)
        {
            storage = Extended;
            bytes = forks.Data.Length;
            foreach (ProDosEntry fork in (ProDosEntry[])[forks.Data, forks.Resources])
            {
                blocks.Add(fork.Key);
                Follow(fork.Storage, blocks.Count - 1);
            }
        }
        else
        {
            isWhole = storage != 1 || bytes <= BlockSize;
            Follow(storage, from: 0);
        }

        int[] own = [.. blocks.Distinct()];
        isWhole &= blocks.Count == count && own.Length == count;
        const string Unsure = "Its list of blocks can be read in two ways, so its contents may be another file's.";
        DeletedFile? file = isWhole
            ? new(parent + name, DeletedFiles.FreeName(this, name, free => IsTaken(directory, free)), TypeName(type), bytes, count, place, isSure ? null : Unsure)
            : null;

        return new(file, directory, storage, own, swapped);

        void Follow(int level, int from)
        {
            for (; level > 1; level--)
            {
                int to = blocks.Count;
                for (; from < to; from++)
                {
                    if (Named(blocks[from], out bool isSwapped, ref isSure) is not { } named)
                    {
                        isWhole = false;
                        continue;
                    }

                    blocks.AddRange(named);
                    if (isSwapped) { swapped.Add(blocks[from]); }
                }
            }
        }
    }

    // The blocks an index block names, or null when it is none. ProDOS exchanges the halves of a deleted file's, and SOS and
    // Retrocore leave them. Where both ways name blocks of the volume, those that are free are taken for the file's, and
    // where both or neither are, those that follow each other more closely. Either is sure only when they nearly touch, as
    // another file may have the file's own by now.
    private List<int>? Named(int block, out bool isSwapped, ref bool isSure)
    {
        const int Near = 16;
        byte[] index = Block(block);
        List<int>? asIs = OnVolume();
        Swap(index);
        List<int>? exchanged = OnVolume();
        isSwapped = asIs is null;
        if (asIs is null || exchanged is null || asIs.SequenceEqual(exchanged))
        {
            return asIs ?? exchanged;
        }

        (bool isFree, bool isExchangedFree) = (asIs.All(Available), exchanged.All(Available));
        isSwapped = isFree == isExchangedFree ? Steps(exchanged).Sum() < Steps(asIs).Sum() : isExchangedFree;
        List<int> chosen = isSwapped ? exchanged : asIs;
        isSure &= Steps(chosen).All(step => step <= Near);
        return chosen;

        List<int>? OnVolume()
        {
            int[] named = [.. Enumerable.Range(0, IndexSize).Select(at => Point(index, at)).Where(point => point != 0)];
            return named.All(point => point >= 3 && point < Blocks && !IsBitmap(point)) ? [.. named] : null;
        }

        IEnumerable<long> Steps(List<int> named) => named.Prepend(block).Zip(named, (before, after) => Math.Abs((long)after - before));
    }

    private static void Swap(Span<byte> index)
    {
        byte[] low = index[..IndexSize].ToArray();
        index[IndexSize..].CopyTo(index);
        low.CopyTo(index[IndexSize..]);
    }

    // A directory's entries, or none when it does not read.
    private IReadOnlyList<(ProDosEntry Entry, string Part)> PartsRead(int key)
    {
        try
        {
            return [.. Parts(key)];
        }
        catch (InvalidDataException)
        {
            return [];
        }
    }

    // A directory's blocks, as far as they can be followed.
    private List<int> Followed(int key)
    {
        List<int> chain = [];
        for (int block = key; block != 0 && block < Blocks && !chain.Contains(block); block = Word(Block(block), 2))
        {
            chain.Add(block);
        }

        return chain;
    }

    // A file's blocks: its key block, and those that it and its index blocks name, past the file's end or not, and
    // an extended file's key block and forks.
    private List<int> Pointed(ProDosEntry entry)
    {
        if (entry.Storage == PascalArea) { return AreaProblem(entry) is null ? [.. Area(entry)] : []; }
        if (ForksRead(entry) is { } forks) { return [entry.Key, .. Pointed(forks.Data), .. Pointed(forks.Resources)]; }
        List<int> blocks = entry.Key == 0 ? [] : [entry.Key];
        for (int level = entry.Storage, from = 0; level is 2 or 3; level--)
        {
            int to = blocks.Count;
            for (; from < to; from++)
            {
                if (blocks[from] >= Blocks) { continue; }
                byte[] index = Block(blocks[from]);
                for (int at = 0; at < IndexSize; at++)
                {
                    if (Point(index, at) is > 0 and int block) { blocks.Add(block); }
                }
            }
        }

        return blocks;
    }

    /// <summary>
    ///  Gets the files that start SOS, and those that start ProDOS with its first system program, or with
    ///  <c>BASIC.SYSTEM</c> when it has it: each only when all of them are there.
    /// </summary>
    IReadOnlyList<string> ISystemVolume.SystemFiles
    {
        get
        {
            // Block 0 starts ProDOS and block 1 SOS, so a disk can have both.
            MediaFile[] files = [.. List().Where(file => !file.IsDirectory)];
            string[] names = [.. files.Select(file => file.Name)];
            string[] programs =
            [
                .. files.Where(file => file.TypeCode == 0xFF).Select(file => file.Name).Where(name => name.EndsWith(".SYSTEM", StringComparison.Ordinal))
            ];

            string? program = programs.Contains("BASIC.SYSTEM") ? "BASIC.SYSTEM" : programs.FirstOrDefault();
            string[] sos = ["SOS.KERNEL", "SOS.INTERP", "SOS.DRIVER"];
            return
            [
                .. names.Contains("PRODOS") && program is not null ? (string[])["PRODOS", program] : [],
                .. sos.All(names.Contains) ? sos : []
            ];
        }
    }

    /// <inheritdoc/>
    byte[] ISystemVolume.CopyBoot(IMediaVolume system)
    {
        // The boot is blocks 0 and 1.
        if (system is not ProDosVolume other) { throw NewImage.OtherSystem(system, FileSystem); }
        if (((ISystemVolume)other).SystemFiles.Count == 0) { throw NewImage.NoSystem(system); }
        NewImage.CheckBoot(system, other._image);
        byte[] changed = [.. _image];
        other._image.AsSpan(0, 2 * BlockSize).CopyTo(changed);
        return _container(changed);
    }

    private bool IsSos => _isSos ??= PerBlock(Block(Root)) == 12
        || Entries(Root, strict: false).Any(entry => MediaFileRules.Same(entry.Name, "SOS.KERNEL"));

    /// <summary>
    ///  Checks for the ProDOS volume directory at block 2.
    /// </summary>
    /// <param name="image">Blocks in ProDOS order.</param>
    /// <returns>Whether it has a ProDOS/SOS-compatible directory header.</returns>
    public static bool IsVolume(ReadOnlySpan<byte> image)
    {
        if (image.Length < 3 * BlockSize || image.Length % BlockSize != 0) { return false; }
        ReadOnlySpan<byte> root = image.Slice(Root * BlockSize, BlockSize);
        int length = root[4] & 15;
        return (root[4] >> 4) == 15 && length is >= 1 and <= 15 && HasEntries(root);
    }

    /// <summary>
    ///  Reads a volume from blocks in ProDOS order.
    /// </summary>
    /// <param name="image">The blocks, copied for the volume.</param>
    /// <param name="container">
    ///  Makes the image that a change gives of the changed blocks, or null when the blocks are the image.
    /// </param>
    /// <param name="clock">The clock that dates a change, or null for the computer's.</param>
    /// <returns>The volume.</returns>
    public static ProDosVolume Read(ReadOnlySpan<byte> image, Func<byte[], byte[]>? container = null, TimeProvider? clock = null)
    {
        if (!IsVolume(image) || image.Length / BlockSize > 65536)
        {
            throw new InvalidDataException("A ProDOS volume is 3-65535 addressable blocks with a directory at block 2.");
        }

        return new(image.ToArray(), container ?? (blocks => blocks), clock ?? TimeProvider.System);
    }

    /// <summary>
    ///  Lists a directory's immediate entries.
    /// </summary>
    /// <param name="path">The directory path, relative to the root.</param>
    /// <returns>The files, in directory order.</returns>
    public IReadOnlyList<MediaFile> List(string path = "")
    {
        string clean = PathOf(path);
        (int key, _) = Directory(clean);
        List<MediaFile> files = [];
        foreach ((ProDosEntry entry, string part) in Parts(key))
        {
            string whole = clean.Length == 0 ? part : $"{clean}/{part}";
            MediaFile file = Info(entry, clean);
            files.Add(file with { Path = whole, Problem = file.Problem ?? ProblemOf(entry.Name, part) });
        }

        return files;
    }

    /// <summary>
    ///  Reads a file's bytes, including zeros for sparse blocks.
    /// </summary>
    /// <param name="path">The file's path.</param>
    /// <returns>Its contents.</returns>
    public byte[] Read(string path)
    {
        string clean = PathOf(path);
        (ProDosEntry entry, _) = Locate(clean);
        if (entry.Storage == 13) { throw new InvalidDataException($"'{path}' is a directory."); }
        if (entry.Storage == PascalArea)
        {
            return AreaProblem(entry) is { } problem
                ? throw new InvalidDataException(problem)
                : _image.AsSpan(entry.Key * BlockSize, entry.Blocks * BlockSize).ToArray();
        }


        if (entry.Storage == Extended) { return Data(Forks(entry).Data); }

        if (entry.Storage is not (1 or 2 or 3))
        {
            throw new InvalidDataException($"'{path}' has the unknown storage type ${entry.Storage:X}.");
        }

        return Data(entry);
    }

    /// <inheritdoc/>
    public HostFile Export(string path)
    {
        byte[] contents = Read(path);
        (ProDosEntry entry, string part) = Locate(PathOf(path));
        string? problem = ProblemOf(entry) ?? ProblemOf(entry.Name, part);
        if (entry.Storage == Extended && Forks(entry).Resources.Length != 0)
        {
            return new($"{HostFile.SafeName(entry.Name)}.bin", Whole(entry), Problem: problem);
        }

        string name = HostFile.SafeName($"{entry.Name}#{entry.Type:X2}{entry.Aux:X4}");
        return new(name, contents, Problem: problem);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A new file is binary unless it is given a type. This volume is not changed, here or by the other changes.
    ///  </para>
    ///  <para>
    ///   One given a Macintosh's attributes with a resource fork is an extended file with that fork, and has the ProDOS
    ///   type that they say, if they say one. What else the Finder knows of it is kept beside the forks, as GS/OS keeps
    ///   it. An extended file that is replaced without them keeps its own resource fork and Finder's information, but for a
    ///   Macintosh's type and creator when its ProDOS type changes.
    ///  </para>
    /// </remarks>
    public byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        options ??= new();
        (string parent, string name, int directory, int parentKey, ProDosEntry? existing) = Place(path);
        if (existing is null)
        {
            RequireRoom(directory);
        }
        else
        {
            RequireOther(existing, name);
            MediaFileRules.Exists(Info(existing, parent), overwrite);
        }

        (int Type, int? Aux)? known = options.Macintosh is not { } attributes
            ? null
            : attributes.ProDosType ?? ProDosFinderInfo.Read(attributes.FinderInfo.Span);

        int type = options.Type is null ? known?.Type ?? existing?.Type ?? 6 : Type(options.Type);
        if (type == 15) { throw new ArgumentException("A file cannot have a directory's type.", nameof(options)); }
        long aux = options.Address ?? known?.Aux ?? existing?.Aux ?? 0;
        if (aux is < 0 or > 65535)
        {
            throw new ArgumentOutOfRangeException(nameof(options), "A ProDOS auxiliary type is 0-65535.");
        }

        if (options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A ProDOS file has no execution address.", nameof(options));
        }

        ReadOnlyMemory<byte>? resources = options.Macintosh?.Resources;
        if (contents.Length > 0xFFFFFF || resources?.Length > 0xFFFFFF)
        {
            throw new IOException("A ProDOS file, or a fork of one, is at most 16,777,215 bytes.");
        }

        ProDosVolume work = Copy();
        (int storage, int key, int blocks, int length) = work.Store(existing, contents, options.Macintosh);
        ProDosEntry slot = existing ?? work.Slot(directory, parentKey);
        Span<byte> entry = work.WriteBlock(slot.Block).Slice(slot.Offset, EntrySize);
        if (existing is null)
        {
            entry.Clear();
            PutName(entry, name);
            entry[0x1E] = 0xE3;
            Put(entry, 0x25, directory);
            Stamp(entry[0x18..]);
        }

        entry[0] = (byte)((storage << 4) | (entry[0] & 15));
        if (options.Locked) { entry[0x1E] &= unchecked((byte)~Unlocked); }
        entry[0x1E] |= Changed;
        Stamp(entry[0x21..]);
        entry[0x10] = (byte)type;
        Put(entry, 0x11, key);
        Put(entry, 0x13, blocks);
        PutThree(entry, 0x15, length);
        Put(entry, 0x1F, (int)aux);

        // What a Macintosh called a file of another type is no longer so.
        if (storage == Extended && options.Macintosh is null && type != existing?.Type) { work.ClearFinderType(key); }
        if (existing is null) { Put(work.WriteBlock(directory), 0x25, Word(work.Block(directory), 0x25) + 1); }
        return _container(work._image);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A directory is deleted only when it is empty, as ProDOS and SOS do.
    ///  </para>
    /// </remarks>
    public byte[] Delete(string path)
    {
        string clean = PathOf(path);
        (ProDosEntry entry, string part) = Locate(clean);
        RequireOther(entry, part);
        RequireUnlocked(entry, part, 0x80);
        ProDosVolume work = Copy();
        if (entry.Storage == 13)
        {
            (int key, _) = Directory(clean);
            if (Entries(key).Any()) { throw new IOException($"The directory '{part}' is not empty."); }
            work.Claim(except: null);
            foreach (int block in DirectoryChain(key))
            {
                RequireOwn(block, entry.Name, work._claimed, "another file");
                work.Mark(block, free: true);
            }
        }
        else
        {
            foreach (int block in work.Take(entry)) { work.Mark(block, free: true); }
        }

        int directory = Directory(ParentOf(clean).Parent).Key;
        int files = Word(Block(directory), 0x25);
        if (files == 0) { throw new InvalidDataException("The ProDOS directory counts no files, but has some."); }
        work.WriteBlock(entry.Block)[entry.Offset] = 0;
        Put(work.WriteBlock(directory), 0x25, files - 1);
        return _container(work._image);
    }

    /// <inheritdoc/>
    public byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        ValidateName(name);
        string clean = PathOf(path);
        (ProDosEntry entry, string part) = Locate(clean);
        RequireOther(entry, part);
        RequireUnlocked(entry, part, 0x40);
        if (Entries(Directory(ParentOf(clean).Parent).Key, strict: false).Any(
            other => MediaFileRules.Same(other.Name, name) && (other.Block, other.Offset) != (entry.Block, entry.Offset)))
        {
            throw new IOException($"The directory already has '{name.ToUpperInvariant()}'.");
        }

        ProDosVolume work = Copy();
        Span<byte> renamed = work.WriteBlock(entry.Block).Slice(entry.Offset, EntrySize);
        PutName(renamed, name);
        renamed[0x1E] |= Changed;

        // A directory's own header has its name too.
        if (entry.Storage == 13) { PutName(work.WriteBlock(Directory(clean).Key)[4..], name); }
        return _container(work._image);
    }

    /// <inheritdoc/>
    public byte[] SetLocked(string path, bool locked)
    {
        (ProDosEntry entry, string part) = Locate(PathOf(path));
        RequireOther(entry, part);
        ProDosVolume work = Copy();
        int access = locked ? entry.Access & ~Unlocked : entry.Access | Unlocked;
        if (access != entry.Access) { work.WriteBlock(entry.Block)[entry.Offset + 0x1E] = (byte)(access | Changed); }
        return _container(work._image);
    }

    /// <inheritdoc/>
    public byte[] MakeDirectory(string path)
    {
        (string parent, string name, int directory, int parentKey, ProDosEntry? existing) = Place(path);
        if (existing is not null) { throw new IOException($"The volume already has '{Info(existing, parent).Path}'."); }
        RequireRoom(directory);
        ProDosVolume work = Copy();
        work.Claim(except: null);
        ProDosEntry slot = work.Slot(directory, parentKey);
        int key = work.Allocate();
        Span<byte> entry = work.WriteBlock(slot.Block).Slice(slot.Offset, EntrySize);
        entry.Clear();
        entry[0] = 0xD0;
        PutName(entry, name);
        entry[0x10] = 0x0F;
        Put(entry, 0x11, key);
        Put(entry, 0x13, 1);
        PutThree(entry, 0x15, BlockSize);
        Stamp(entry[0x18..]);
        entry[0x1E] = 0xE3;
        Stamp(entry[0x21..]);
        Put(entry, 0x25, directory);

        Span<byte> block = work.WriteBlock(key);
        block.Clear();
        Span<byte> header = block[4..];
        header[0] = 0xE0;
        PutName(header, name);

        // ProDOS wants this byte in a subdirectory's header; SOS reserves it.
        header[0x10] = 0x75;
        Stamp(header[0x18..]);
        header[0x1E] = 0xE3;
        header[0x1F] = EntrySize;
        header[0x20] = (byte)PerBlock(Block(directory));

        // The entry's place, counting a block's entries from 1; a first block's header is one of them.
        Put(header, 0x23, slot.Block);
        header[0x25] = (byte)(((slot.Offset - 4) / EntrySize) + 1);
        header[0x26] = EntrySize;
        Put(work.WriteBlock(directory), 0x25, Word(work.Block(directory), 0x25) + 1);
        return _container(work._image);
    }

    // The volume to make a change in, unless this one is damaged.
    private ProDosVolume Copy() => Problems is [string problem, ..]
        ? throw new InvalidDataException($"The volume is damaged, so it is not changed. {problem}")
        : new((byte[])_image.Clone(), _container, _clock);

    private static (string Parent, string Name) ParentOf(string path)
    {
        int slash = path.LastIndexOf('/');
        return slash < 0 ? ("", path) : (path[..slash], path[(slash + 1)..]);
    }

    // Where a new file or directory goes, and what has its name there.
    private (string Parent, string Name, int Directory, int ParentKey, ProDosEntry? Existing) Place(string path)
    {
        string clean = PathOf(path);
        if (clean.Length == 0) { throw new ArgumentException("A file name is required.", nameof(path)); }
        (string parent, string name) = ParentOf(clean);
        ValidateName(name);
        (int directory, int parentKey) = Directory(parent);
        return (parent, name, directory, parentKey, Entries(directory).FirstOrDefault(entry => MediaFileRules.Same(entry.Name, name)));
    }

    private void RequireRoom(int directory)
    {
        int files = Word(Block(directory), 0x25);
        if (directory == Root && files >= RootCapacity())
        {
            throw new IOException($"The ProDOS volume directory is full ({RootCapacity()} files).");
        }

        if (files == 65535) { throw new IOException("The ProDOS directory is full."); }
    }

    // Finds what every other file and directory uses, and gives the blocks of the file to be changed, which must be its
    // own; none when it is new.
    private List<int> Take(ProDosEntry? file)
    {
        List<int> blocks = file is null ? [] : Owned(file);
        Claim(file);
        foreach (int block in blocks)
        {
            RequireOwn(block, file?.Name, _directories, "a directory");
            RequireOwn(block, file?.Name, _claimed, "another file");
        }

        return blocks;
    }

    // Refuses a file that lists as locked, or whose access has not the bit that a change needs.
    private static void RequireUnlocked(ProDosEntry entry, string part, int bit)
    {
        if (IsLocked(entry) || (entry.Access & bit) == 0) { throw new IOException($"'{part}' is locked."); }
    }

    private static bool IsLocked(ProDosEntry entry) => (entry.Access & 0x82) != 0x82;

    private static void RequireOwn(int block, string? name, HashSet<int> others, string other)
    {
        if (others.Contains(block))
        {
            throw new InvalidDataException($"ProDOS block {block} is shared by '{name}' and {other}.");
        }
    }

    // Names an entry or a directory's header, which keeps its storage type. GS/OS keeps which letters of a name are in
    // lower case in the two version bytes, when the second's high bit is set; that is of the old name, so it goes.
    private static void PutName(Span<byte> entry, string name)
    {
        entry[0] = (byte)((entry[0] & 0xF0) | name.Length);
        entry.Slice(1, 15).Clear();
        Encoding.ASCII.GetBytes(name.ToUpperInvariant(), entry[1..]);
        if ((entry[0x1D] & 0x80) != 0) { entry.Slice(0x1C, 2).Clear(); }
    }

    // Puts the time, as Date reads it.
    private void Stamp(Span<byte> at)
    {
        DateTime now = _clock.GetLocalNow().DateTime;
        Put(at, 0, ((now.Year % 100) << 9) | (now.Month << 5) | now.Day);
        Put(at, 2, (now.Hour << 8) | now.Minute);
    }

    private (int Key, int Parent) Directory(string path)
    {
        int key = Root;
        int parent = Root;
        if (path.Length == 0) { return (key, parent); }
        foreach (string name in path.Split('/'))
        {
            (ProDosEntry entry, _) = Find(key, name)
                ?? throw new FileNotFoundException($"The volume has no directory '{path}'.", path);

            if (entry.Storage != 13) { throw new InvalidDataException($"'{entry.Name}' is not a ProDOS directory."); }
            parent = key;
            key = entry.Key;
            if (!Holds(entry)) { throw new InvalidDataException($"'{entry.Name}': {Shared}"); }
            RejectReservedDirectoryBlock(key);
            byte[] header = Block(key);
            if ((header[4] >> 4) != 14 || !HasEntries(header))
            {
                throw new InvalidDataException($"'{entry.Name}' has no ProDOS subdirectory header.");
            }
        }

        return (key, parent);
    }

    private (ProDosEntry Entry, string Part) Locate(string path)
    {
        if (path.Length == 0) { throw new FileNotFoundException("The volume root is not a file.", path); }
        int slash = path.LastIndexOf('/');
        string parent = slash < 0 ? "" : path[..slash];
        string name = path[(slash + 1)..];
        (int key, _) = Directory(parent);
        return Find(key, name) ?? throw new FileNotFoundException($"The volume has no file '{path}'.", path);
    }

    private (ProDosEntry Entry, string Part)? Find(int key, string part)
    {
        foreach ((ProDosEntry entry, string own) in Parts(key))
        {
            if (MediaFileRules.Same(own, part)) { return (entry, own); }
        }

        return null;
    }

    // Whether an entry is the one that holds its directory: the first to name it, from the volume directory down. A
    // damaged entry can name the directory it is in, or another's, and following it could go on for ever.
    private bool Holds(ProDosEntry entry)
    {
        _holders ??= Holders();
        return !_holders.TryGetValue(entry.Key, out (int Block, int Offset) holder) || holder == (entry.Block, entry.Offset);
    }

    private Dictionary<int, (int Block, int Offset)> Holders()
    {
        Dictionary<int, (int Block, int Offset)> holders = new() { [Root] = (0, 0) };
        Queue<int> directories = new([Root]);
        while (directories.TryDequeue(out int key))
        {
            try
            {
                foreach (ProDosEntry entry in Entries(key, strict: false))
                {
                    if (entry.Storage == 13 && holders.TryAdd(entry.Key, (entry.Block, entry.Offset)))
                    {
                        directories.Enqueue(entry.Key);
                    }
                }
            }
            catch (InvalidDataException)
            {
                // A directory that does not read holds none.
            }
        }

        return holders;
    }

    // A directory's entries, each with its own part of a path: its name, unless an earlier entry has it or no path can
    // hold it. No name of ProDOS's has the characters that tell these apart.
    private IEnumerable<(ProDosEntry Entry, string Part)> Parts(int key)
    {
        HashSet<string> parts = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (ProDosEntry entry in Entries(key, strict: false))
        {
            string name = entry.Name is "" or "." or ".." || entry.Name.Contains('/') ? HostFile.SafeName(entry.Name) : entry.Name;
            string part = name;
            for (int copy = 2; !parts.Add(part); copy++) { part = $"{name}#{copy}"; }
            yield return (entry, part);
        }
    }

    // A directory's entries. One with a storage type ProDOS does not have, or a name an earlier one has, is an error
    // when strict, and else is given as it is.
    private IEnumerable<ProDosEntry> Entries(int key, bool strict = true)
    {
        byte[] header = Block(key);
        if (!HasEntries(header))
        {
            throw new InvalidDataException("The ProDOS directory has an unsupported entry size.");
        }

        List<int> chain = DirectoryChain(key);
        int perBlock = PerBlock(header);
        if (strict && key == Root && Word(header, 0x25) > Capacity(chain.Count, perBlock))
        {
            throw new InvalidDataException($"The ProDOS volume directory has more than its {Capacity(chain.Count, perBlock)} slots.");
        }

        HashSet<string> names = [with(StringComparer.OrdinalIgnoreCase)];
        foreach (int block in chain)
        {
            byte[] data = Block(block);
            for (int index = block == key ? 1 : 0; index < perBlock; index++)
            {
                int offset = 4 + (index * EntrySize);
                int storage = data[offset] >> 4;
                int length = data[offset] & 15;
                if (storage == 0) { continue; }
                if (strict && (storage is not (1 or 2 or 3 or 4 or 5 or 13) || length is < 1 or > 15))
                {
                    throw new InvalidDataException($"Unsupported ProDOS storage type ${storage:X} at block {block}, entry {index}.");
                }

                string name = Text(data, offset);
                if (!names.Add(name) && strict)
                {
                    throw new InvalidDataException($"The ProDOS directory has two entries named '{name}'.");
                }

                yield return new(name, storage, data[offset + 0x10], Word(data, offset + 0x11),
                    Word(data, offset + 0x13), data[offset + 0x15] | (data[offset + 0x16] << 8) | (data[offset + 0x17] << 16),
                    Word(data, offset + 0x1F), data[offset + 0x1E], block, offset, Date(Word(data, offset + 0x21), Word(data, offset + 0x23)));
            }
        }
    }

    private List<int> DirectoryChain(int key)
    {
        RejectReservedDirectoryBlock(key);
        List<int> chain = [];
        HashSet<int> seen = [];
        int previous = 0;
        for (int block = key; block != 0;)
        {
            RejectReservedDirectoryBlock(block);
            if (!seen.Add(block)) { throw new InvalidDataException($"The ProDOS directory loops at block {block}."); }
            byte[] data = Block(block);
            if (Word(data, 0) != previous)
            {
                throw new InvalidDataException($"The ProDOS directory's back link at block {block} is invalid.");
            }

            chain.Add(block);
            previous = block;
            block = Word(data, 2);
        }

        return chain;
    }

    private ProDosEntry Slot(int directory, int parent)
    {
        int block = directory;
        int perBlock = PerBlock(Block(directory));
        HashSet<int> seen = [];
        while (true)
        {
            if (!seen.Add(block)) { throw new InvalidDataException("The ProDOS directory loops."); }
            byte[] data = Block(block);
            for (int index = block == directory ? 1 : 0; index < perBlock; index++)
            {
                int offset = 4 + (index * EntrySize);
                if ((data[offset] >> 4) == 0) { return new("", 0, 0, 0, 0, 0, 0, 0, block, offset); }
            }

            int next = Word(data, 2);
            if (next != 0) { block = next; continue; }
            if (directory == Root)
            {
                throw new IOException($"The ProDOS volume directory is full ({Capacity(seen.Count, perBlock)} files).");
            }

            next = Allocate();
            Put(WriteBlock(block), 2, next);
            Span<byte> added = WriteBlock(next);
            added.Clear();
            Put(added, 0, block);
            _directories.Add(next);
            if (directory != Root)
            {
                ProDosEntry owner = Entries(parent).First(entry => entry.Storage == 13 && entry.Key == directory);
                Span<byte> parentEntry = WriteBlock(owner.Block).Slice(owner.Offset, EntrySize);
                int blocks = seen.Count + 1;
                Put(parentEntry, 0x13, blocks);
                PutThree(parentEntry, 0x15, blocks * BlockSize);
            }

            return new("", 0, 0, 0, 0, 0, 0, 0, next, 4);
        }
    }

    private void Claim(ProDosEntry? except)
    {
        _directories.Clear();
        HashSet<int> directories = [];
        void Visit(int key)
        {
            if (!directories.Add(key)) { return; }
            foreach (int block in DirectoryChain(key))
            {
                if (!_directories.Add(block))
                {
                    throw new InvalidDataException($"ProDOS directory block {block} is shared.");
                }
            }

            foreach (ProDosEntry entry in Entries(key))
            {
                if (entry.Storage == 13)
                {
                    if (entry.Key < 3 || entry.Key >= Blocks || entry.Key == key || _directories.Contains(entry.Key) || directories.Contains(entry.Key))
                    {
                        throw new InvalidDataException($"'{entry.Name}' names an invalid or shared ProDOS directory block.");
                    }

                    Visit(entry.Key);
                }
            }
        }

        Visit(Root);
        foreach (int directory in directories)
        {
            foreach (ProDosEntry entry in Entries(directory))
            {
                if (entry.Storage == 13 || except is not null && entry.Block == except.Block && entry.Offset == except.Offset)
                {
                    continue;
                }

                foreach (int block in Owned(entry))
                {
                    if (!_claimed.Add(block))
                    {
                        throw new InvalidDataException($"ProDOS block {block} is shared by files.");
                    }
                }
            }
        }
    }

    private byte[] Data(ProDosEntry entry)
    {
        if (entry.Length == 0) { return []; }
        if (entry.Storage == 1)
        {
            if (entry.Length > BlockSize)
            {
                throw new InvalidDataException($"'{entry.Name}' is a seedling larger than one block.");
            }

            return Block(entry.Key)[..entry.Length];
        }

        int blocks = (entry.Length + BlockSize - 1) / BlockSize;
        byte[] data = new byte[entry.Length];
        foreach ((int index, int block) in References(entry))
        {
            if (index >= blocks || block == 0) { continue; }
            int start = index * BlockSize;
            Block(block).AsSpan(0, Math.Min(BlockSize, data.Length - start)).CopyTo(data.AsSpan(start));
        }

        return data;
    }

    private List<int> Owned(ProDosEntry entry)
    {
        List<int> blocks = [];
        HashSet<int> seen = [];
        if (entry.Storage == PascalArea)
        {
            if (AreaProblem(entry) is { } problem) { throw new InvalidDataException(problem); }
            foreach (int block in Area(entry)) { Add(block); }
            return blocks;
        }

        if (entry.Storage != Extended)
        {
            Follow(entry);
            return blocks;
        }

        Add(entry.Key);
        (ProDosEntry data, ProDosEntry resources) = Forks(entry);
        Follow(data);
        Follow(resources);
        return blocks;

        void Add(int block)
        {
            if (block == 0) { return; }
            if (_directories.Contains(block))
            {
                throw new InvalidDataException($"'{entry.Name}' names directory block {block}.");
            }

            if (block < 3 || block == Bitmap || block >= Blocks || IsBitmap(block) || !seen.Add(block))
            {
                throw new InvalidDataException($"'{entry.Name}' repeats or names a reserved block {block}.");
            }

            blocks.Add(block);
        }

        void Follow(ProDosEntry file)
        {
            if (file.Storage is not (1 or 2 or 3))
            {
                throw new NotSupportedException($"'{file.Name}' has unsupported ProDOS storage type {file.Storage}.");
            }

            Add(file.Key);
            if (file.Storage == 1) { return; }
            byte[] first = Block(file.Key);
            for (int index = 0; index < IndexSize; index++)
            {
                int block = Point(first, index);
                Add(block);
                if (file.Storage == 2 || block == 0) { continue; }
                byte[] part = Block(block);
                for (int at = 0; at < IndexSize; at++) { Add(Point(part, at)); }
            }
        }
    }

    private IEnumerable<(int Index, int Block)> References(ProDosEntry entry)
    {
        if (entry.Storage is not (2 or 3))
        {
            throw new InvalidDataException($"'{entry.Name}' is not an indexed ProDOS file.");
        }

        int blocks = (entry.Length + BlockSize - 1) / BlockSize;
        if (entry.Storage == 2)
        {
            if (blocks > IndexSize) { throw new InvalidDataException($"'{entry.Name}' is too large for a sapling."); }
            byte[] index = Block(entry.Key);
            for (int at = 0; at < blocks; at++) { yield return (at, Point(index, at)); }
            yield break;
        }

        if (blocks > IndexSize * IndexSize)
        {
            throw new InvalidDataException($"'{entry.Name}' exceeds ProDOS's tree index.");
        }

        byte[] master = Block(entry.Key);
        HashSet<int> seen = [];
        for (int group = 0; group * IndexSize < blocks; group++)
        {
            int index = Point(master, group);
            if (index == 0) { continue; }
            if (index == entry.Key || !seen.Add(index))
            {
                throw new InvalidDataException($"'{entry.Name}' repeats a ProDOS index block.");
            }

            byte[] part = Block(index);
            for (int at = 0; at < IndexSize && (group * IndexSize) + at < blocks; at++)
            {
                yield return ((group * IndexSize) + at, Point(part, at));
            }
        }
    }

    private int Allocate()
    {
        for (int block = 3; block < Blocks; block++)
        {
            if (IsBitmap(block) || _directories.Contains(block) || _claimed.Contains(block) || !Available(block))
            {
                continue;
            }

            Mark(block, free: false);
            return block;
        }

        throw new IOException($"The volume '{Name}' has no free blocks.");
    }

    private bool Available(int block)
    {
        if (block < 3 || block >= Blocks || IsBitmap(block))
        {
            throw new InvalidDataException($"ProDOS block {block} is reserved.");
        }

        int offset = block / 8;
        int mask = 0x80 >> (block % 8);
        if (Bitmap + (offset / BlockSize) >= Blocks)
        {
            throw new InvalidDataException("The ProDOS bitmap runs past the volume.");
        }

        byte[] data = Block(Bitmap + (offset / BlockSize));
        return (data[offset % BlockSize] & mask) != 0;
    }

    private void Mark(int block, bool free)
    {
        if (Available(block) == free)
        {
            throw new InvalidDataException($"ProDOS block {block} is already {(free ? "free" : "allocated")}.");
        }

        int offset = block / 8;
        int mask = 0x80 >> (block % 8);
        WriteBlock(Bitmap + (offset / BlockSize))[offset % BlockSize] ^= (byte)mask;
    }

    private bool IsBitmap(int block) => block >= Bitmap && block < Bitmap + ((Blocks + (BlockSize * 8) - 1) / (BlockSize * 8));

    private void RejectReservedDirectoryBlock(int block)
    {
        if (block < 2 || IsBitmap(block))
        {
            throw new InvalidDataException($"ProDOS directory block {block} is reserved.");
        }
    }

    private int RootCapacity() => Capacity(DirectoryChain(Root).Count, PerBlock(Block(Root)));

    private static int Capacity(int blocks, int perBlock) => (blocks * perBlock) - 1;

    // Whether a directory's first block gives entries of the one size there is, and as many a block as ProDOS and later
    // SOS put there, 13, or 12, as Apple III Business BASIC 1.0's, Pascal 1.0's and SOS 1.0's utilities disks have.
    private static bool HasEntries(ReadOnlySpan<byte> header) => header[0x23] == EntrySize && header[0x24] is (12 or 13);

    private static int PerBlock(ReadOnlySpan<byte> header) => header[0x24];

    private byte[] Block(int block)
    {
        if (block < 0 || block >= _image.Length / BlockSize || (Blocks != 0 && block >= Blocks))
        {
            throw new InvalidDataException($"ProDOS block {block} is outside the image.");
        }

        return WriteBlock(block).ToArray();
    }

    private Span<byte> WriteBlock(int block) => _image.AsSpan(block * BlockSize, BlockSize);

    private static ReadOnlySpan<byte> Part(ReadOnlySpan<byte> contents, int index)
    {
        int start = index * BlockSize;
        return start >= contents.Length ? [] : contents.Slice(start, Math.Min(BlockSize, contents.Length - start));
    }

    private string PathOf(string path)
    {
        string clean = MediaFileRules.Clean(path);
        int slash = clean.IndexOf('/');
        if (!path.StartsWith('/')) { return clean; }
        if (clean.Equals(Name, StringComparison.OrdinalIgnoreCase)) { return ""; }
        return slash >= 0 && clean[..slash].Equals(Name, StringComparison.OrdinalIgnoreCase) ? clean[(slash + 1)..] : clean;
    }

    private MediaFile Info(ProDosEntry entry, string parent) => Info(entry, ForksRead(entry), parent);

    private MediaFile Info(ProDosEntry entry, (ProDosEntry Data, ProDosEntry Resources)? forks, string parent) => new(
        entry.Name,
        parent.Length == 0 ? entry.Name : $"{parent}/{entry.Name}",
        entry.Storage == 13 ? "DIR" : TypeName(entry.Type),
        LengthOf(entry, forks),
        entry.Storage == 13,
        IsLocked(entry),
        entry.Aux,
        Sectors: entry.Blocks,
        TypeCode: entry.Type,
        Hidden: (entry.Access & 0x04) != 0,
        Modified: entry.Modified,
        Problem: ProblemOf(entry),
        ResourceLength: forks?.Resources.Length);

    private int? LengthOf(ProDosEntry entry, (ProDosEntry Data, ProDosEntry Resources)? forks) => entry.Storage switch
    {
        13 => null,
        Extended => forks?.Data.Length,
        PascalArea => AreaProblem(entry) is null ? entry.Blocks * BlockSize : null,
        _ => entry.Length
    };

    // What is wrong with a file's name, by the part of a path it was given.
    private static string? ProblemOf(string name, string part) => part == name
        ? null
        : part.StartsWith($"{name}#", StringComparison.Ordinal)
            ? "An earlier file in the directory has its name."
            : "Its name is not one ProDOS takes.";

    // Why a file does not read whole: its storage type, or a block outside the volume. The contents are not read, so a
    // large hard disk still lists at once.
    private string? ProblemOf(ProDosEntry entry)
    {
        if (entry.Storage == 13) { return Holds(entry) ? null : Shared; }
        if (entry.Storage == PascalArea) { return AreaProblem(entry); }
        if (entry.Storage is not (1 or 2 or 3 or Extended))
        {
            return $"It has the unknown storage type ${entry.Storage:X}.";
        }

        if (entry.Name.Length == 0) { return "It has no name."; }
        try
        {
            if (entry.Storage == Extended)
            {
                (ProDosEntry data, ProDosEntry resources) = Forks(entry);
                return ProblemOf(data) is { } wrong
                    ? $"Its data fork: {wrong}"
                    : ProblemOf(resources) is { } other ? $"Its resource fork: {other}" : null;
            }

            _ = entry.Length == 0 ? [] : Block(entry.Key);
            if (entry.Storage == 1)
            {
                return entry.Length > BlockSize ? $"It is {entry.Length} bytes in one block." : null;
            }

            foreach ((_, int block) in entry.Length == 0 ? [] : References(entry))
            {
                if (block >= Blocks) { return $"It names block {block}, past the end of the volume."; }
            }

            return null;
        }
        catch (InvalidDataException exception)
        {
            return exception.Message;
        }
    }

    // A date and time: the day in bits 0-4, month in 5-8 and year in 9-15, then the minute in 0-5 and hour in 8-12.
    // Years 0 to 39 are 2000 to 2039, as ProDOS's Technical Note 28 has them. Null for none, or for one that is no date.
    private static DateTime? Date(int date, int time)
    {
        int year = date >> 9;
        int month = (date >> 5) & 15;
        int day = date & 31;
        year += year < 40 ? 2000 : 1900;
        if (month is < 1 or > 12 || day < 1 || day > DateTime.DaysInMonth(year, month)) { return null; }
        int hour = (time >> 8) & 31;
        int minute = time & 63;
        return hour < 24 && minute < 60 ? new(year, month, day, hour, minute, 0) : new(year, month, day);
    }

    private string TypeName(int type) => TypeName(type, IsSos ? s_sosTypes : s_types);

    /// <summary>
    ///  Gets what ProDOS calls a file type.
    /// </summary>
    /// <param name="type">The type.</param>
    /// <returns>Its name, or its number in hex when it has none.</returns>
    internal static string NameOfType(int type) => TypeName(type, s_types);

    private static string TypeName(int type, (int Code, string Name)[] types)
    {
        foreach ((int code, string name) in types)
        {
            if (code == type) { return name; }
        }

        return $"${type:X2}";
    }

    private int Type(string type)
    {
        string upper = type.ToUpperInvariant();
        foreach ((int code, string name) in IsSos ? s_sosTypes : [])
        {
            if (name == upper) { return code; }
        }

        if (IsSos && upper is ("BAS" or "SYS")) { return upper == "BAS" ? 9 : 12; }
        if (upper is "TXT" or "TEXT") { return 4; }
        if (upper is "BIN" or "BINARY" or "DATA") { return 6; }
        if (upper is "BAS" or "BASIC") { return 0xFC; }
        if (upper is "SYS" or "SYSTEM") { return 0xFF; }
        foreach ((int code, string name) in s_types)
        {
            if (name == upper) { return code; }
        }

        if (int.TryParse(upper, out int decimalValue) && decimalValue is >= 0 and <= 255) { return decimalValue; }
        string hex = upper.StartsWith("0X", StringComparison.Ordinal) ? upper[2..] : upper.TrimStart('$');
        return int.TryParse(hex, System.Globalization.NumberStyles.HexNumber, provider: null, out int value) && value is >= 0 and <= 255
            ? value : throw new ArgumentException($"'{type}' is not a ProDOS file type.", nameof(type));
    }

    /// <inheritdoc/>
    public string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        return number == 1 && IsName(name) ? name : s_names.Fit(name, number);
    }

    private static bool IsName(string name) =>
        name.Length is >= 1 and <= 15 && char.IsAsciiLetter(name[0]) && name.All(IsNameCharacter);

    private static bool IsNameCharacter(char character) => char.IsAsciiLetterOrDigit(character) || character == '.';

    private static void ValidateName(string name)
    {
        if (!IsName(name))
        {
            throw new ArgumentException($"'{name}' is not a ProDOS name: 1-15 letters, digits and periods, from a letter.", nameof(name));
        }
    }

    private static string Text(byte[] data, int offset) => Encoding.ASCII.GetString(data, offset + 1, data[offset] & 15);
    private static int Word(ReadOnlySpan<byte> data, int offset) => data[offset] | (data[offset + 1] << 8);
    private static void Put(Span<byte> data, int offset, int value)
    {
        data[offset] = (byte)value; data[offset + 1] = (byte)(value >> 8);
    }

    private static void PutThree(Span<byte> data, int offset, int value)
    {
        data[offset] = (byte)value;
        data[offset + 1] = (byte)(value >> 8);
        data[offset + 2] = (byte)(value >> 16);
    }

    private static int Point(ReadOnlySpan<byte> index, int at) => index[at] | (index[IndexSize + at] << 8);
    private static void Point(Span<byte> index, int at, int block)
    {
        index[at] = (byte)block; index[IndexSize + at] = (byte)(block >> 8);
    }
}
