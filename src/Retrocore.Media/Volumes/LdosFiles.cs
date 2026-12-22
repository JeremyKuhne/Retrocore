// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;

namespace Retrocore.Media.Volumes;

/// <summary>
///  An LDOS, TRSDOS 6 or LS-DOS disk, whose files can be changed.
/// </summary>
/// <remarks>
///  <para>
///   A name is <c>NAME/EXT</c>, and may be given as <c>NAME.EXT</c>. A locked file is one with a password that someone
///   needs to delete it, so a file can be unlocked but not locked. The system's own files, which it finds by their
///   places on the disk, are not changed.
///  </para>
/// </remarks>
/// <param name="files">The files, which are in the order of <paramref name="entries"/>.</param>
/// <param name="entries">The files as the directory has them.</param>
/// <param name="image">Makes the image of the disk with a change.</param>
internal sealed class LdosFiles(FlatVolume files, IReadOnlyList<LdosFile> entries, Func<Action<FloppyDisk>, byte[]> image) : FlatFiles(files)
{
    private static readonly NameRule s_names = NameRule.EightAndThree('/', char.IsAsciiLetterOrDigit, inPlace: null, fromLetter: true);

    /// <inheritdoc/>
    public override byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false)
    {
        ArgumentNullException.ThrowIfNull(path);
        options ??= new();
        if (options.Type is not null || options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A TRS-80 file has no type but its extension, and no address outside its contents.", nameof(options));
        }

        if (options.Locked) { throw NoPassword(); }
        int index = Files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : Files.List()[index], overwrite);
        byte[] data = contents.ToArray();
        if (index >= 0)
        {
            LdosFile file = Own(index);
            return Changed(layout => LdosChanges.Replace(layout, file, data));
        }

        (string name, string extension) = Parse(path);
        return Changed(layout => LdosChanges.Add(layout, name, extension, data));
    }

    /// <inheritdoc/>
    protected override NameRule Names => s_names;

    /// <inheritdoc/>
    protected override void CheckName(string name) => _ = Parse(name);

    /// <inheritdoc/>
    public override byte[] Delete(string path)
    {
        LdosFile file = Unlocked(path);
        return Changed(layout => LdosChanges.Delete(layout, file));
    }

    /// <inheritdoc/>
    public override byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        LdosFile file = Unlocked(path);
        (string next, string extension) = Parse(name);
        int taken = Files.FindOther(name, Files.Require(path));
        return taken >= 0
            ? throw Taken(taken)
            : Changed(layout => LdosChanges.Rename(layout, file, next, extension));
    }

    /// <inheritdoc/>
    public override byte[] SetLocked(string path, bool locked)
    {
        LdosFile file = Own(Files.Require(path));
        if (locked && !file.Locked) { throw NoPassword(); }
        return Changed(layout =>
        {
            if (!locked) { LdosChanges.Unlock(layout, file); }
        });
    }

    private static NotSupportedException NoPassword() =>
        new("A TRS-80 file is locked by a password, which Retrocore does not set; the systems' ATTRIB does.");

    /// <summary>
    ///  Gets a path as the volume lists it, from one with a dot for the slash, or a mark and no extension.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The path as listed, or as it was given when it is no LDOS file's.</returns>
    internal static string Listing(string path)
    {
        try
        {
            (string name, string extension) = Parse(path);
            return extension.Length == 0 ? name : $"{name}/{extension}";
        }
        catch (ArgumentException)
        {
            return path;
        }
    }

    private LdosFile Own(int index) => LdosChanges.IsSystem(entries[index])
        ? throw new IOException($"'{Files.List()[index].Path}' is one of the system's files, so it is not changed.")
        : entries[index];

    private LdosFile Unlocked(string path)
    {
        int index = Files.Require(path);
        LdosFile file = Own(index);
        return file.Locked ? throw new IOException($"'{Files.List()[index].Path}' is locked.") : file;
    }

    private byte[] Changed(Action<LdosLayout> change)
    {
        CheckWhole();
        try
        {
            return image(disk => change(LdosLayout.Of(disk)));
        }
        catch (InvalidOperationException exception)
        {
            throw new IOException(exception.Message, exception);
        }
    }

    private static (string Name, string Extension) Parse(string path)
    {
        string full = path.ToUpperInvariant();
        int mark = full.AsSpan().IndexOfAny('/', '.');
        (string name, string extension) = mark < 0 ? (full, "") : (full[..mark], full[(mark + 1)..]);
        return LdosDisk.IsName(name, extension)
            ? (name, extension)
            : throw new ArgumentException($"'{path}' is not a TRS-80 file name: 1 to 8 letters and digits from a letter, then / and up to 3 more, also from a letter.", nameof(path));
    }
}
