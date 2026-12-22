// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  An Apple Pascal disk, whose files can be changed.
/// </summary>
/// <remarks>
///  <para>
///   A file goes in the first run of free blocks that holds it, as the Filer puts one, so a disk can have more free
///   blocks than any file it takes. Names are as the <i>Apple Pascal Operating System Reference Manual</i> has them, less
///   the characters that it says the Filer does not take in one.
///  </para>
/// </remarks>
/// <param name="files">The files.</param>
/// <param name="disk">The disk, in either sector order.</param>
/// <param name="proDosOrder">Whether it is in ProDOS's order.</param>
/// <param name="image">Makes the image of a changed disk, in the same order.</param>
internal sealed class PascalFiles(FlatVolume files, byte[] disk, bool proDosOrder, Func<byte[], byte[]> image) : IEditableVolume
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
        options ??= new();
        if (options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A Pascal file has no execution address.", nameof(options));
        }

        if (options.Locked) { throw NoLocks(); }
        int index = files.Find(path);
        MediaFile? existing = index < 0 ? null : files.List()[index];
        MediaFileRules.Exists(existing, overwrite);
        if (existing is null) { ValidateName(path); }
        PascalFileKind kind = options.Type is { } type
            ? Kind(type)
            : (PascalFileKind?)existing?.TypeCode ?? KindOf(path);

        byte[] data = contents.ToArray();
        return Changed(volume => volume.WriteFile(index, existing?.Name ?? path, kind, data, DateOnly.FromDateTime(DateTime.Now)));
    }

    /// <inheritdoc/>
    public byte[] Delete(string path)
    {
        int index = files.Require(path);
        return Changed(volume => volume.DeleteFile(index));
    }

    /// <inheritdoc/>
    public byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        int index = files.Require(path);
        ValidateName(name);
        int taken = files.Find(name);
        return taken >= 0 && taken != index
            ? throw new IOException($"The volume already has '{files.List()[taken].Path}'.")
            : Changed(volume => volume.RenameFile(index, name));
    }

    /// <inheritdoc/>
    public byte[] SetLocked(string path, bool locked)
    {
        _ = files.Require(path);
        throw NoLocks();
    }

    private static NotSupportedException NoLocks() => new("Apple Pascal has no locked files.");

    private byte[] Changed(Action<PascalVolume> change)
    {
        if (Problems.Count != 0)
        {
            throw new InvalidDataException($"The disk is damaged, so it is not changed. {Problems[0]}");
        }

        byte[] changed = [.. disk];
        change(PascalVolume.Read(changed, proDosOrder));
        return image(changed);
    }

    // The Filer reads $, = and ? as standing for names, a comma as between two names, a colon as after a volume's name
    // and [ as before a size, and drops spaces and control characters.
    private static void ValidateName(string name)
    {
        if (name.Length is 0 or > 15 || name.Any(character => character is <= ' ' or > '~' or '$' or '=' or '?' or ',' or ':' or '['))
        {
            throw new ArgumentException($"'{name}' is not a Pascal name: 1-15 ASCII characters, with no spaces or control characters and none of $ = ? , : [", nameof(name));
        }
    }

    // The kind the system gives a file it makes, by the end of its name.
    private static PascalFileKind KindOf(string name) => name.EndsWith(".TEXT", StringComparison.OrdinalIgnoreCase)
        ? PascalFileKind.Text
        : name.EndsWith(".CODE", StringComparison.OrdinalIgnoreCase) ? PascalFileKind.Code : PascalFileKind.Data;

    // A kind by its name, as the volume lists it, or by its ProDOS type.
    private static PascalFileKind Kind(string type) => type.ToUpperInvariant() switch
    {
        "CODE" or "PCD" or "$02" => PascalFileKind.Code,
        "TEXT" or "PTX" or "$03" => PascalFileKind.Text,
        "DATA" or "PDA" or "$05" => PascalFileKind.Data,
        "INFO" => PascalFileKind.Info,
        "GRAPHICS" => PascalFileKind.Graphics,
        "PHOTO" => PascalFileKind.Photo,
        _ => throw new ArgumentException($"Pascal has no file type '{type}'; its types are Text, Code, Data, Info, Graphics and Photo.", nameof(type))
    };
}
