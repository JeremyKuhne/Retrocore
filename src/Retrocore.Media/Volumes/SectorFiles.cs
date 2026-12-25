// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume of <see cref="FlatFiles"/> whose sectors are mapped and changed too.
/// </summary>
/// <param name="files">The files.</param>
internal abstract class SectorFiles(FlatVolume files) : FlatFiles(files), IRepairableVolume
{
    /// <inheritdoc/>
    public abstract SectorMap Map();

    /// <summary>
    ///  Gets how many sectors the <see cref="Map"/> has, and the bytes in each.
    /// </summary>
    protected abstract (int Count, int Size) Shape { get; }

    /// <summary>
    ///  Gets the bytes in one sector, which are fewer than the rest's in some systems' first track.
    /// </summary>
    /// <param name="index">Its place in the map.</param>
    /// <returns>How many it has.</returns>
    protected virtual int SizeOf(int index) => Shape.Size;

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
        CheckSize(contents.Length, SizeOf(index));
        return WithSector(index, contents.ToArray());
    }

    /// <summary>
    ///  Makes the image with one sector changed.
    /// </summary>
    /// <param name="index">Its place in the map.</param>
    /// <param name="contents">Its new bytes, as many as it has.</param>
    /// <returns>The new image.</returns>
    protected abstract byte[] WithSector(int index, byte[] contents);

    /// <inheritdoc/>
    public virtual bool CanMark(bool free) => false;

    /// <inheritdoc/>
    public virtual byte[] Mark(IReadOnlyList<int> sectors, bool free) =>
        throw new NotSupportedException($"A {FileSystem} disk has no table that says this.");

    /// <inheritdoc/>
    public virtual bool KnowsEveryFile(bool exactly) => true;

    /// <inheritdoc/>
    public virtual bool CanSeparate(string path)
    {
        MediaFile file = Files.All[Files.Require(path)];
        return !file.Locked && !file.IsDirectory && file.Problem is null;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The file is written over itself, as a sector that another file has is never freed or taken.
    ///  </para>
    /// </remarks>
    public virtual byte[] Separate(string path) => Write(path, Read(path), overwrite: true);

    /// <summary>
    ///  Gets the first name like a deleted file's that no file has.
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <returns>The name, the file's own when it is free.</returns>
    protected string FreeName(string name) => DeletedFiles.FreeName(this, name, free => Files.Find(free) >= 0);

    /// <summary>
    ///  Refuses a name that a recovered file cannot have.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <exception cref="ArgumentException">The file system takes no such name.</exception>
    /// <exception cref="IOException">Another file has the name.</exception>
    protected void CheckNew(string name)
    {
        CheckName(name);
        if (Files.Find(name) is >= 0 and int taken) { throw Taken(taken); }
    }

    /// <summary>
    ///  Refuses to take a sector for a file while another could have it.
    /// </summary>
    /// <exception cref="InvalidDataException">Not every file can be followed.</exception>
    protected void CheckEveryFile()
    {
        if (!KnowsEveryFile(exactly: false))
        {
            throw new InvalidDataException("Not every file can be followed, so what is free is not known.");
        }
    }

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
    protected IReadOnlyList<IReadOnlyList<string>> Paths() => [.. Files.All.Select(file => (IReadOnlyList<string>)[file.Path])];
}
