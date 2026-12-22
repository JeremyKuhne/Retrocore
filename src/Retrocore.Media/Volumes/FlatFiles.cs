// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume with no directories whose files can be changed: what it reads comes from a <see cref="FlatVolume"/>.
/// </summary>
/// <param name="files">The files.</param>
internal abstract class FlatFiles(FlatVolume files) : IEditableVolume, ISectorVolume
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
    public virtual bool HasAppleTypes => false;

    /// <inheritdoc/>
    public bool KeepsCase => Names.KeepsCase;

    /// <summary>
    ///  Gets the files.
    /// </summary>
    protected FlatVolume Files => files;

    /// <inheritdoc/>
    public IReadOnlyList<MediaFile> List(string directory = "") => files.List(directory);

    /// <inheritdoc/>
    public string Listed(string path) => files.Listed(path);

    /// <inheritdoc/>
    public virtual string FitName(string name, int number = 1)
    {
        ArgumentNullException.ThrowIfNull(name);
        return number == 1 && Takes(name) ? name : Names.Fit(name, number);
    }

    /// <inheritdoc/>
    public abstract SectorMap Map();

    /// <summary>
    ///  Gets how many sectors the <see cref="Map"/> has, and the bytes in each.
    /// </summary>
    protected abstract (int Count, int Size) Shape { get; }

    /// <inheritdoc/>
    public byte[] ReadSector(int index)
    {
        CheckSector(index, Shape.Count);
        return Sector(index);
    }

    /// <summary>
    ///  Reads a sector that the volume has.
    /// </summary>
    /// <param name="index">Its place in the map.</param>
    /// <returns>Its bytes.</returns>
    protected abstract byte[] Sector(int index);

    /// <inheritdoc/>
    public byte[] WriteSector(int index, ReadOnlySpan<byte> contents)
    {
        CheckSector(index, Shape.Count);
        CheckSize(contents.Length, Shape.Size);
        return WithSector(index, contents.ToArray());
    }

    /// <summary>
    ///  Makes the image with one sector changed.
    /// </summary>
    /// <param name="index">Its place in the map.</param>
    /// <param name="contents">Its new bytes, as many as it has.</param>
    /// <returns>The new image.</returns>
    protected abstract byte[] WithSector(int index, byte[] contents);

    /// <summary>
    ///  Checks that a volume has a sector.
    /// </summary>
    /// <param name="index">The sector.</param>
    /// <param name="count">How many it has.</param>
    /// <exception cref="ArgumentOutOfRangeException">It does not.</exception>
    internal static void CheckSector(int index, int count)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(index);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(index, count);
    }

    /// <summary>
    ///  Checks that contents fill a sector.
    /// </summary>
    /// <param name="length">How many bytes there are.</param>
    /// <param name="size">How many the sector has.</param>
    /// <exception cref="ArgumentException">They do not, or are too many.</exception>
    internal static void CheckSize(int length, int size)
    {
        if (length != size)
        {
            throw new ArgumentException($"A sector here is {size} bytes, not {length}.", nameof(length));
        }
    }

    /// <summary>
    ///  Copies a disk with some of its bytes changed.
    /// </summary>
    /// <param name="disk">The disk.</param>
    /// <param name="offset">Where the bytes go.</param>
    /// <param name="contents">The bytes.</param>
    /// <returns>The copy.</returns>
    protected static byte[] With(byte[] disk, int offset, byte[] contents)
    {
        byte[] changed = [.. disk];
        contents.CopyTo(changed, offset);
        return changed;
    }

    /// <summary>
    ///  Gets each file's path, as a map's builder takes it.
    /// </summary>
    /// <returns>The paths, in the files' order.</returns>
    protected IReadOnlyList<IReadOnlyList<string>> Paths() => [.. files.List().Select(file => (IReadOnlyList<string>)[file.Path])];

    /// <summary>
    ///  Gets what the file system takes as a name.
    /// </summary>
    protected abstract NameRule Names { get; }

    /// <summary>
    ///  Gets whether a new file can have a name as it is.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>Whether it can.</returns>
    private bool Takes(string name)
    {
        try
        {
            CheckName(name);
            return true;
        }
        catch (ArgumentException)
        {
            return false;
        }
    }

    /// <summary>
    ///  Refuses a name that a new file cannot have.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <exception cref="ArgumentException">It cannot.</exception>
    protected abstract void CheckName(string name);

    /// <inheritdoc/>
    public byte[] Read(string path) => files.Read(path);

    /// <inheritdoc/>
    public HostFile Export(string path) => files.Export(path);

    /// <inheritdoc/>
    public abstract byte[] Write(string path, ReadOnlySpan<byte> contents, MediaFileOptions? options = null, bool overwrite = false);

    /// <inheritdoc/>
    public abstract byte[] Delete(string path);

    /// <inheritdoc/>
    public abstract byte[] Rename(string path, string name);

    /// <inheritdoc/>
    public abstract byte[] SetLocked(string path, bool locked);

    /// <summary>
    ///  Refuses to change a volume with a problem.
    /// </summary>
    /// <exception cref="InvalidDataException">The volume has a problem.</exception>
    protected void CheckWhole()
    {
        if (Problems.Count != 0)
        {
            throw new InvalidDataException($"The disk is damaged, so it is not changed. {Problems[0]}");
        }
    }

    /// <summary>
    ///  Makes a refusal of a name another file has.
    /// </summary>
    /// <param name="index">The other file's place in the list.</param>
    /// <returns>The exception.</returns>
    protected IOException Taken(int index) => new($"The volume already has '{files.List()[index].Path}'.");
}
