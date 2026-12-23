// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume with no directories whose files can be changed: what it reads comes from a <see cref="FlatVolume"/>.
/// </summary>
/// <param name="files">The files.</param>
internal abstract class FlatFiles(FlatVolume files) : IEditableVolume
{
    /// <inheritdoc/>
    public bool IsOwnDirectory(string path) => files.IsOwnDirectory(path);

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

    /// <summary>
    ///  Gets what the file system takes as a name.
    /// </summary>
    protected abstract NameRule Names { get; }

    /// <summary>
    ///  Gets whether a new file can have a name as it is.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>Whether it can.</returns>
    protected bool Takes(string name)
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
