// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A disk of Apple Pascal or another UCSD p-System, whose files can be changed.
/// </summary>
/// <remarks>
///  <para>
///   A file goes in the first run of free blocks that holds it, as the Filer puts one, so a disk can have more free
///   blocks than any file it takes. Names are as the <i>Apple Pascal Operating System Reference Manual</i> has them, less
///   the characters that it says the Filer does not take in one. TI's <i>UCSD p-System Filer</i> manual (1981,
///   section 2.1; TIFILER81) allows fewer: letters, digits, and the marks - / \ _ and the period.
///  </para>
/// </remarks>
/// <param name="files">The files.</param>
/// <param name="disk">The disk, in either sector order.</param>
/// <param name="proDosOrder">Whether it is in ProDOS's order.</param>
/// <param name="image">Makes the image of a changed disk, in the same order.</param>
internal sealed class PascalFiles(FlatVolume files, byte[] disk, bool proDosOrder, Func<byte[], byte[]> image) : SectorFiles(files), ISystemVolume
{
    /// <summary>
    ///  The name of Apple Pascal's file system.
    /// </summary>
    internal const string Apple = "Apple Pascal";

    /// <summary>
    ///  The name of the file system of any other p-System.
    /// </summary>
    internal const string PSystem = "UCSD p-System";

    // The boot is before the directory.
    private const int DirectoryBlock = 2;

    private static readonly NameRule s_appleNames = NameRule.Whole(15, IsAppleCharacter, fromLetter: false);
    private static readonly NameRule s_names = NameRule.Whole(15, IsNameCharacter, fromLetter: false);

    /// <inheritdoc/>
    public override bool HasAppleTypes => true;

    /// <inheritdoc/>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        options ??= new();
        if (options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A Pascal file has no execution address.", nameof(options));
        }

        if (options.Locked) { throw NoLocks(); }
        int index = Files.Find(path);
        MediaFile? existing = index < 0 ? null : Files.List()[index];
        MediaFileRules.Exists(existing, overwrite);
        if (existing is null) { ValidateName(path); }
        PascalFileKind kind = options.Type is { } type
            ? Kind(type)
            : (PascalFileKind?)existing?.TypeCode ?? KindOf(path);

        byte[] data = contents.ToArray();
        return Changed(volume => volume.WriteFile(index, existing?.Name ?? path, kind, data, DateOnly.FromDateTime(DateTime.Now)));
    }

    /// <inheritdoc/>
    protected override NameRule Names => IsApple ? s_appleNames : s_names;

    private bool IsApple => FileSystem == Apple;

    /// <inheritdoc/>
    protected override void CheckName(string name) => ValidateName(name);

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        int index = Files.Require(path);
        return Changed(volume => volume.DeleteFile(index));
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        int index = Files.Require(path);
        ValidateName(name);
        int taken = Files.FindOther(name, index);
        return taken >= 0
            ? throw Taken(taken)
            : Changed(volume => volume.RenameFile(index, name));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        _ = Files.Require(path);
        throw NoLocks();
    }

    private static NotSupportedException NoLocks() => new("Pascal has no locked files.");

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Only an Apple starts from a disk. A TI-99/4A's p-System is in the P-Code card.
    ///  </para>
    /// </remarks>
    public IReadOnlyList<string> SystemFiles => IsApple
        ? [.. List().Select(file => file.Name).Where(name => name.StartsWith("SYSTEM.", StringComparison.Ordinal))]
        : [];

    /// <inheritdoc/>
    public byte[] CopyBoot(IMediaVolume system)
    {
        // The boot is blocks 0 and 1, which reads SYSTEM.APPLE.
        // A disk of another size starts from another drive.
        if (!IsApple || system is not PascalFiles other || !other.IsApple || other.Shape != Shape)
        {
            throw NewImage.OtherSystem(system, FileSystem);
        }

        if (!other.SystemFiles.Contains("SYSTEM.APPLE")) { throw NewImage.NoSystem(system); }
        NewImage.CheckBoot(system, other.Block(0));
        byte[] changed = [.. disk];
        for (int block = 0; block < 2; block++) { DiskBlocks.Write(changed, proDosOrder, block, other.Block(block)); }
        return image(changed);
    }

    /// <inheritdoc/>
    protected override (int Count, int Size) Shape => (disk.Length / DiskBlocks.BlockSize, DiskBlocks.BlockSize);

    /// <inheritdoc/>
    protected override byte[] Sector(int index) => Block(index);

    /// <inheritdoc/>
    protected override byte[] WithSector(int index, byte[] contents)
    {
        byte[] changed = [.. disk];
        DiskBlocks.Write(changed, proDosOrder, index, contents);
        return image(changed);
    }

    /// <inheritdoc/>
    public override SectorMap Map()
    {
        SectorMapBuilder map = new(Shape.Count);
        PascalVolume volume = Volume(disk);
        IReadOnlyList<IReadOnlyList<string>> paths = Paths();
        for (int file = 0; file < volume.Files.Count; file++)
        {
            int end = Math.Min(volume.Files[file].NextBlock, Shape.Count);
            for (int block = volume.Files[file].FirstBlock; block < end; block++)
            {
                map.Claim(block, paths[file]);
            }
        }

        for (int block = 0; block < volume.FirstFileBlock; block++)
        {
            map.Mark(block, block < DirectoryBlock ? SectorKind.System : SectorKind.Directory);
        }

        for (int block = volume.Blocks; block < Shape.Count; block++)
        {
            map.Mark(block, SectorKind.Outside);
        }

        return new("block", HasTracks: false, PerTrack: 8, First: 0, DiskBlocks.BlockSize, map.Build());
    }

    private byte[] Block(int block) => DiskBlocks.Read(disk, proDosOrder, block).ToArray();

    private byte[] Changed(Action<PascalVolume> change)
    {
        CheckWhole();
        byte[] changed = [.. disk];
        change(Volume(changed));
        return image(changed);
    }

    private PascalVolume Volume(byte[] sectors) => proDosOrder ? PascalVolume.Read(sectors) : PascalVolume.Read(sectors, proDosOrder: false);

    private void ValidateName(string name)
    {
        if (name.Length is 0 or > 15 || !name.All(IsApple ? IsAppleCharacter : IsNameCharacter))
        {
            string allowed = IsApple
                ? "1-15 ASCII characters, with no spaces or control characters and none of $ = ? , : ["
                : "1-15 letters, digits and the marks - / \\ _ and .";

            throw new ArgumentException($"'{name}' is not a Pascal name: {allowed}", nameof(name));
        }
    }

    // The Filer reads $, = and ? as standing for names, a comma as between two names, a colon as after a volume's name
    // and [ as before a size, and drops spaces and control characters.
    private static bool IsAppleCharacter(char character) =>
        character is > ' ' and <= '~' and not ('$' or '=' or '?' or ',' or ':' or '[');

    private static bool IsNameCharacter(char character) =>
        char.IsAsciiLetterOrDigit(character) || character is '-' or '/' or '\\' or '_' or '.';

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
