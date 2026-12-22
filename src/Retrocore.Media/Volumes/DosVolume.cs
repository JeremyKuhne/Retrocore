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
internal sealed class DosVolume(FlatVolume files, byte[] disk, int sectorsPerTrack, Func<byte[], byte[]> image) : IEditableVolume
{
    /// <inheritdoc/>
    public string FileSystem => files.FileSystem;

    /// <inheritdoc/>
    public string Name => files.Name;

    /// <inheritdoc/>
    public VolumeSpace? Space => files.Space;

    /// <inheritdoc/>
    public IReadOnlyList<string> Problems => files.Problems;

    /// <inheritdoc/>
    public IReadOnlyList<MediaFile> List(string directory = "") => files.List(directory);

    /// <inheritdoc/>
    public byte[] Read(string path) => files.Read(path);

    /// <inheritdoc/>
    public HostFile Export(string path) => files.Export(path);

    /// <inheritdoc/>
    public byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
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
        int index = files.Find(path);
        MediaFile? existing = index < 0 ? null : files.List()[index];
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
    public byte[] Delete(string path)
    {
        DosDiskEditor editor = Editor();
        editor.Delete(Unlocked(path));
        return image(editor.Disk);
    }

    /// <inheritdoc/>
    public byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        name = name.TrimEnd(' ');
        DosDiskEditor editor = Editor();
        int index = Unlocked(path);
        int taken = files.Find(name);
        if (taken >= 0 && taken != index)
        {
            throw new IOException($"The volume already has '{files.List()[taken].Path}'.");
        }

        editor.Rename(index, name);
        return image(editor.Disk);
    }

    /// <inheritdoc/>
    public byte[] SetLocked(string path, bool locked)
    {
        DosDiskEditor editor = Editor();
        editor.SetLocked(files.Require(path), locked);
        return image(editor.Disk);
    }

    private DosDiskEditor Editor() => Problems.Count == 0
        ? new(disk, sectorsPerTrack)
        : throw new InvalidDataException($"The disk is damaged, so it is not changed. {Problems[0]}");

    // A file's place in the catalog, unless it is locked.
    private int Unlocked(string path)
    {
        int index = files.Require(path);
        MediaFile file = files.List()[index];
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
