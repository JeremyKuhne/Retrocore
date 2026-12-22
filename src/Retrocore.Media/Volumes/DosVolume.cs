// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A DOS 3.3 or 3.2 volume whose files can be changed.
/// </summary>
/// <param name="files">The volume's files, in catalog order.</param>
/// <param name="disk">The disk's sectors, in DOS's order.</param>
/// <param name="sectorsPerTrack">16 or 13.</param>
/// <param name="image">Makes the image of changed sectors, in DOS's order.</param>
internal sealed class DosVolume(FlatVolume files, byte[] disk, int sectorsPerTrack, Func<byte[], byte[]> image) : FlatFiles(files), ISystemVolume
{
    private static readonly NameRule s_names = NameRule.Whole(DosFile.MaximumNameLength, character => character is >= ' ' and < '\x7F' and not ',', fromLetter: true);

    /// <inheritdoc/>
    public override bool HasAppleTypes => true;

    /// <inheritdoc/>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);

        // DOS pads a name with spaces, so it cannot end in one.
        path = path.TrimEnd(' ');
        options ??= new();
        if (options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A DOS file has no execution address.", nameof(options));
        }

        DosDiskEditor editor = Editor();
        int index = Files.Find(path);
        MediaFile? existing = index < 0 ? null : Files.List()[index];
        MediaFileRules.Exists(existing, overwrite);
        DosFileType type = options.Type is { } named
            ? AppleVolumes.DosType(named)
            : (DosFileType)(existing?.TypeCode ?? (int)DosFileType.Binary);

        // A binary file too damaged to give its address would lose it without a word.
        bool wasBinary = existing?.TypeCode == (int)DosFileType.Binary;
        if (type == DosFileType.Binary && wasBinary && (options.Address ?? existing?.Address) is null)
        {
            throw new ArgumentException($"The address of '{existing?.Path}' does not read, so give the new file one.", nameof(options));
        }

        byte[] stored = Stored(type, options.Address ?? existing?.Address ?? 0, contents);
        editor.Write(index < 0 ? null : index, new(path, type, stored, options.Locked));
        return image(editor.Disk);
    }

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <inheritdoc/>
    protected override void CheckName(string name)
    {
        // DOS pads a name with spaces, so none ends in one.
        _ = name.EndsWith(' ')
            ? throw new ArgumentException($"'{name}' ends in a space, which DOS does not keep.", nameof(name))
            : DosDiskLayout.EncodeName(name);
    }

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        DosDiskEditor editor = Editor();
        editor.Delete(Unlocked(path));
        return image(editor.Disk);
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        name = name.TrimEnd(' ');
        DosDiskEditor editor = Editor();
        int index = Unlocked(path);
        int taken = Files.FindOther(name, index);
        if (taken >= 0) { throw Taken(taken); }
        editor.Rename(index, name);
        return image(editor.Disk);
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        DosDiskEditor editor = Editor();
        editor.SetLocked(Files.Require(path), locked);
        return image(editor.Disk);
    }

    private ReadOnlySpan<byte> System => disk.AsSpan(0, DosDisk.DosTrackCount * sectorsPerTrack * DosDisk.SectorSize);

    /// <inheritdoc/>
    public IReadOnlyList<string> SystemFiles => [];

    /// <inheritdoc/>
    public byte[] CopyBoot(IMediaVolume system)
    {
        // DOS is on tracks 0 to 2, which no file takes.
        ReadOnlySpan<byte> from = system is DosVolume other ? other.System : [];
        if (from.Length != System.Length) { throw NewImage.OtherSystem(system, FileSystem); }
        NewImage.CheckBoot(system, from);
        byte[] changed = [.. disk];
        from.CopyTo(changed);
        return image(changed);
    }

    private DosDiskEditor Editor() => Problems.Count == 0
        ? new(disk, sectorsPerTrack)
        : throw new InvalidDataException($"The disk is damaged, so it is not changed. {Problems[0]}");

    // A file's place in the catalog, unless it is locked.
    private int Unlocked(string path)
    {
        int index = Files.Require(path);
        MediaFile file = Files.List()[index];
        return file.Locked ? throw new IOException($"'{file.Path}' is locked.") : index;
    }

    // Contents as DOS stores them: a binary file's after its address and length, a program's after its length.
    private static byte[] Stored(DosFileType type, long address, ReadOnlySpan<byte> contents)
    {
        bool binary = type == DosFileType.Binary;
        if (!binary && type is not (DosFileType.AppleSoft or DosFileType.IntegerBasic)) { return contents.ToArray(); }
        if (contents.Length > 0xFFFF)
        {
            throw new ArgumentException("A DOS program or binary file holds at most 65,535 bytes.", nameof(contents));
        }

        byte[] length = [(byte)contents.Length, (byte)(contents.Length >> 8)];
        if (!binary) { return [.. length, .. contents]; }
        return address is >= 0 and <= 0xFFFF
            ? [(byte)address, (byte)(address >> 8), .. length, .. contents]
            : throw new ArgumentException("A DOS file's address is 0 to 65,535.", nameof(address));
    }
}
