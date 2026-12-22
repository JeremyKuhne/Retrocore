// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Media.Floppy;

namespace Retrocore.Media.Volumes;

/// <summary>
///  A machine's CP/M disk, whose files can be changed.
/// </summary>
/// <remarks>
///  <para>
///   A file's type is the end of its name, so it is given no other, nor an address. A locked file is a read-only one, as
///   CP/M's <c>STAT NAME.TYP $R/O</c> makes it. A file of a user number over 15, which no <c>USER</c> command reaches,
///   is the system's, as the SoftCard III's CP/M has one, and is not changed.
///  </para>
/// </remarks>
/// <param name="files">The files, which are in the order of <paramref name="names"/>.</param>
/// <param name="names">Each file's user number, name and type, as the directory has them.</param>
/// <param name="records">The disk's records, in CP/M's order.</param>
/// <param name="geometry">The disk's geometry.</param>
/// <param name="image">Makes the image of a disk with changed records.</param>
internal sealed class CpmFiles(
    FlatVolume files,
    IReadOnlyList<(int User, string Name, string Type)> names,
    byte[] records,
    CpmGeometry geometry,
    Func<byte[], byte[]> image) : IEditableVolume
{
    private const int LastUser = 15;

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
        if (options.Type is not null || options.Address is not null || options.ExecutionAddress is not null)
        {
            throw new ArgumentException("A CP/M file has no type but the end of its name, and no address.", nameof(options));
        }

        int index = files.Find(path);
        MediaFileRules.Exists(index < 0 ? null : files.List()[index], overwrite);
        (int user, string name, string type) = index < 0 ? Parse(path, defaultUser: 0) : Own(index);
        byte[] data = contents.ToArray();
        return Changed(changed =>
        {
            if (index < 0)
            {
                CpmDisk.Add(changed, geometry, name, type, data, user);
            }
            else
            {
                CpmDisk.Replace(changed, geometry, name, type, data, user);
            }

            if (options.Locked) { CpmDisk.SetReadOnly(changed, geometry, name, type, user, readOnly: true); }
        });
    }

    /// <inheritdoc/>
    public byte[] Delete(string path)
    {
        (int user, string name, string type) = Own(files.Require(path));
        return Changed(changed => CpmDisk.Delete(changed, geometry, name, type, user));
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A new name with another user number before it, as in <c>3:NAME.TYP</c>, gives the file to that user; without
    ///   one it stays the same user's.
    ///  </para>
    /// </remarks>
    public byte[] Rename(string path, string name)
    {
        ArgumentNullException.ThrowIfNull(name);
        int index = files.Require(path);
        (int user, string name, string type) old = Own(index);
        (int user, string name, string type) next = Parse(name, old.user);
        int taken = names.ToList().FindIndex(file => file.User == next.user
            && MediaFileRules.Same(file.Name, next.name)
            && MediaFileRules.Same(file.Type, next.type));

        return taken >= 0 && taken != index
            ? throw new IOException($"The volume already has '{files.List()[taken].Path}'.")
            : Changed(changed => CpmDisk.Rename(changed, geometry, old, next));
    }

    /// <inheritdoc/>
    public byte[] SetLocked(string path, bool locked)
    {
        (int user, string name, string type) = Own(files.Require(path));
        return Changed(changed => CpmDisk.SetReadOnly(changed, geometry, name, type, user, locked));
    }

    // A file's own names, when it is one that is changed.
    private (int User, string Name, string Type) Own(int index) => names[index].User <= LastUser
        ? names[index]
        : throw new IOException($"'{files.List()[index].Path}' is the system's, a user's over {LastUser}, so it is not changed.");

    private byte[] Changed(Action<byte[]> change)
    {
        byte[] changed = [.. records];
        try
        {
            change(changed);
        }
        catch (InvalidOperationException exception)
        {
            throw new IOException(exception.Message, exception);
        }

        return image(changed);
    }

    // The user, name and type a new name gives, in capitals, as CP/M's command line would make it.
    private static (int User, string Name, string Type) Parse(string path, int defaultUser)
    {
        int user = defaultUser;
        string full = path;
        int colon = path.IndexOf(':', StringComparison.Ordinal);
        if (colon >= 0)
        {
            full = path[(colon + 1)..];
            if (!int.TryParse(path.AsSpan(0, colon), NumberStyles.None, CultureInfo.InvariantCulture, out user) || user > LastUser)
            {
                throw new ArgumentException($"'{path}' is not a CP/M file: before a colon goes a user number, 0-15, as in 3:NAME.TYP.", nameof(path));
            }
        }

        full = full.ToUpperInvariant();
        int dot = full.IndexOf('.', StringComparison.Ordinal);
        (string name, string type) = dot < 0 ? (full, "") : (full[..dot], full[(dot + 1)..]);
        CpmDisk.CheckName(name, type);
        return (user, name, type);
    }
}
