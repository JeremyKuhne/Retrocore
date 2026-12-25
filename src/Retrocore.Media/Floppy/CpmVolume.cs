// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Media.Altair;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Media.Floppy;

/// <summary>
///  The CP/M files on a machine's disk image: finds which machine's the image is, lists and reads its files, and adds,
///  replaces and deletes them in a new image of the same format.
/// </summary>
/// <remarks>
///  <para>
///   An image is known by its size: 143,360 bytes for a SoftCard's (the Apple II's or the Apple III's), in DOS's sector
///   order; 204,800 for a Kaypro II's and 409,600 for a Kaypro 4's, or up to a track more;
///   what <see cref="AltairDiskLayout.Find"/> knows for an Altair's 8-inch disk or Minidisk; and
///   <see cref="Ibm3740Format.Length"/> for a standard 8-inch disk. Any other is read as a TRS-80's, for the Model 4's
///   CP/M, which is changed in a JV3 or DMK image. The directory must then be CP/M's
///   (<see cref="CpmDisk.IsDirectory"/>), as a DOS 3.3 disk's, of the same size, is not.
///  </para>
///  <para>
///   A path is a file's name, or its user number, a colon and its name, as <see cref="CpmDisk.List"/> gives them. It is
///   looked for as it is written, and then in capitals, as CP/M's command line would make it.
///  </para>
/// </remarks>
public sealed class CpmVolume
{
    private readonly byte[] _records;
    private readonly CpmGeometry _geometry;
    private readonly Func<byte[], byte[]> _write;

    private CpmVolume(string machine, byte[] records, CpmGeometry geometry, Func<byte[], byte[]> write)
    {
        Machine = machine;
        _records = records;
        _geometry = geometry;
        _write = write;
    }

    /// <summary>
    ///  Gets the machine whose CP/M disk it is, such as <c>SoftCard</c>.
    /// </summary>
    public string Machine { get; }

    /// <summary>
    ///  Gets the bytes in the blocks no file has.
    /// </summary>
    public int FreeBytes => CpmDisk.FreeBytes(_records, _geometry);

    /// <summary>
    ///  Reads the CP/M files' disk from an image.
    /// </summary>
    /// <param name="image">The image, copied for the volume.</param>
    /// <param name="extension">The image's extension, such as <c>.dsk</c>, or null.</param>
    /// <returns>The volume.</returns>
    /// <exception cref="InvalidDataException">It is not an image of a CP/M disk of one of the machines.</exception>
    public static CpmVolume Read(ReadOnlySpan<byte> image, string? extension = null)
    {
        byte[] bytes = image.ToArray();
        string kind = (extension ?? "").ToLowerInvariant();
        if (kind is ".woz" or ".po" or ".nib" or ".2mg")
        {
            throw new InvalidDataException($"A CP/M disk is not read from a {kind} image; a SoftCard's disk is read from a DOS-order one, .dsk or .do.");
        }

        CpmVolume volume;
        bool raw = kind is not (".jv1" or ".jv3" or ".dmk" or ".imd" or ".td0" or ".a2r" or ".scp" or ".hfe") && !KryoFluxImage.IsKryoFlux(bytes);
        if (raw && bytes.Length == CpmSectorOrder.SoftCardBytes)
        {
            volume = new("SoftCard", CpmSectorOrder.SoftCard(bytes), CpmGeometry.SoftCard, records =>
            {
                byte[] copy = [.. bytes];
                CpmSectorOrder.SoftCard(copy, records);
                return copy;
            });
        }
        else if (raw && AltairDiskLayout.Find(bytes.Length) is { } altair)
        {
            (string machine, CpmGeometry geometry) = CpmVolumes.Altair(altair);
            volume = new(machine, CpmSectorOrder.Altair(bytes), geometry, records =>
            {
                byte[] copy = [.. bytes];
                CpmSectorOrder.Altair(copy, records);
                return copy;
            });
        }
        else if (raw && Ibm3740Format.IsImage(bytes.Length))
        {
            volume = new("8-inch", CpmSectorOrder.Ibm3740(bytes), CpmGeometry.Ibm3740, records =>
            {
                byte[] copy = [.. bytes];
                CpmSectorOrder.Ibm3740(copy, records);
                return copy;
            });
        }
        else if (raw && KayproFormat.IsImage(bytes.Length))
        {
            volume = bytes.Length < KayproFormat.DoubleSidedLength
                ? new("Kaypro II", bytes, CpmGeometry.KayproII, records => records)
                : new("Kaypro 4", bytes, CpmGeometry.Kaypro4, records => records);
        }
        else
        {
            volume = Model4(bytes, kind);
        }

        return CpmDisk.IsDirectory(volume._records, volume._geometry)
            ? volume
            : throw new InvalidDataException($"The image could be {(volume.Machine == "8-inch" ? "an 8-inch" : $"the {volume.Machine}'s")} CP/M disk, but its directory is not CP/M's.");
    }

    /// <summary>
    ///  Lists the files, every user's.
    /// </summary>
    /// <returns>The files, in directory order.</returns>
    public IReadOnlyList<MediaFile> List() => CpmDisk.List(_records, _geometry);

    /// <summary>
    ///  Reads a file.
    /// </summary>
    /// <param name="path">Its path.</param>
    /// <returns>Its records, the last filled out as the disk holds it.</returns>
    /// <exception cref="FileNotFoundException">The disk has no such file.</exception>
    /// <exception cref="InvalidDataException">The directory gives the file a block the disk does not have.</exception>
    public byte[] Read(string path)
    {
        (int user, string name, string type) = Resolve(path, out _);
        return CpmDisk.Read(_records, _geometry, name, type, user);
    }

    /// <summary>
    ///  Adds or replaces a file, without changing this volume.
    /// </summary>
    /// <param name="path">Its path, whose name a new file takes in capitals.</param>
    /// <param name="contents">Its bytes; its last record is filled out with <c>$1A</c>.</param>
    /// <param name="overwrite">Whether a file of the name, if not read-only, may be replaced.</param>
    /// <returns>A new image.</returns>
    /// <exception cref="ArgumentException">The name is not CP/M's, or the user number is over 15.</exception>
    /// <exception cref="InvalidOperationException">The file does not fit.</exception>
    /// <exception cref="IOException">The disk has the file, and it is read-only or not to be replaced.</exception>
    /// <exception cref="NotSupportedException">The image's format is not one that is written.</exception>
    public byte[] Inject(string path, ReadOnlySpan<byte> contents, bool overwrite = false)
    {
        byte[] records = [.. _records];
        (int user, string name, string type) = Resolve(path, out MediaFile? existing);
        if (user > 15)
        {
            throw new ArgumentException($"'{path}' has a user number over 15, the last CP/M's USER command takes.", nameof(path));
        }

        MediaFileRules.Exists(existing, overwrite);
        if (existing is not null) { CpmDisk.Delete(records, _geometry, name, type, user); }
        CpmDisk.Add(records, _geometry, name.ToUpperInvariant(), type.ToUpperInvariant(), contents, user);
        return _write(records);
    }

    /// <summary>
    ///  Deletes a file, without changing this volume.
    /// </summary>
    /// <param name="path">Its path.</param>
    /// <returns>A new image.</returns>
    /// <exception cref="FileNotFoundException">The disk has no such file.</exception>
    /// <exception cref="IOException">The file is read-only.</exception>
    /// <exception cref="NotSupportedException">The image's format is not one that is written.</exception>
    public byte[] Delete(string path)
    {
        byte[] records = [.. _records];
        (int user, string name, string type) = Resolve(path, out _);
        CpmDisk.Delete(records, _geometry, name, type, user);
        return _write(records);
    }

    private static CpmVolume Model4(byte[] image, string extension)
    {
        try
        {
            (FloppyDisk disk, string format) = Trs80DiskImage.Read(image, extension);
            return new("Model 4", CpmSectorOrder.Model4(disk), CpmGeometry.Model4, records =>
            {
                FloppyDisk changed = Trs80DiskImage.Read(image, extension).Disk;
                CpmSectorOrder.Model4(changed, records);
                return format switch
                {
                    "JV3" => Jv3Format.Patch(changed, image),
                    "DMK" => DmkFormat.Patch(changed, image),
                    HfeFormat.Name => HfeFormat.Patch(changed, image),
                    _ => throw new NotSupportedException($"A Model 4 CP/M disk is changed in a JV3, DMK or HFE image, not {format}.")
                };
            });
        }
        catch (Exception exception) when (exception is InvalidDataException or ArgumentException)
        {
            throw new InvalidDataException(
                $"The image is not a SoftCard, Altair, 8-inch or Kaypro CP/M disk, by its size of {image.Length:N0} bytes, nor a Model 4's: {exception.Message}",
                exception);
        }
    }

    // The user, name and type a path gives, as the file that is there has them, or in capitals.
    private (int User, string Name, string Type) Resolve(string path, out MediaFile? file)
    {
        ArgumentNullException.ThrowIfNull(path);
        int user = 0;
        string full = path;
        int colon = path.IndexOf(':', StringComparison.Ordinal);
        if (colon >= 0)
        {
            full = path[(colon + 1)..];
            if (!int.TryParse(path[..colon], NumberStyles.None, CultureInfo.InvariantCulture, out user) || user > 31)
            {
                throw new ArgumentException($"'{path}' is not a CP/M file: before a colon goes a user number, as in 3:NAME.TYP.", nameof(path));
            }
        }

        // A name with no type may have its dot, as NAME., though the list gives it without.
        if (full.EndsWith('.')) { full = full[..^1]; }
        string sought = user == 0 ? full : $"{user}:{full}";
        IReadOnlyList<MediaFile> files = List();
        file = files.FirstOrDefault(entry => entry.Path == sought)
            ?? files.FirstOrDefault(entry => entry.Path == sought.ToUpperInvariant());

        string found = file?.Name ?? full.ToUpperInvariant();
        int dot = found.IndexOf('.', StringComparison.Ordinal);
        return dot < 0 ? (user, found, "") : (user, found[..dot], found[(dot + 1)..]);
    }
}
