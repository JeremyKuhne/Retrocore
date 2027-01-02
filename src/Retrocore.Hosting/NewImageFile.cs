// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Partitions;
using Retrocore.Media.Volumes;

namespace Retrocore.Hosting;

/// <summary>
///  Writes images to new files, such as <see cref="NewImage"/> makes, for the command line and the image explorer.
/// </summary>
internal static class NewImageFile
{
    /// <summary>
    ///  Makes a formatted disk's image and writes it.
    /// </summary>
    /// <param name="path">The image's path, whose extension says its format.</param>
    /// <param name="kind">The kind of disk.</param>
    /// <param name="name">The volume's name, or null for one that says nothing.</param>
    /// <param name="kilobytes">What it holds, in K, or null for the usual.</param>
    /// <param name="system">The image of a disk whose system it takes, or null for none.</param>
    /// <param name="overwrite">Whether it may replace a file, which is kept as its backup.</param>
    /// <param name="partitions">
    ///  A hard disk's partitions, each with its blocks, or null for the rest of the disk; or null for the usual ones.
    /// </param>
    /// <returns>The image's bytes.</returns>
    /// <exception cref="ArgumentException">
    ///  There is no such disk, or the other has no system for it, or it has no partitions, or none of the size.
    /// </exception>
    /// <exception cref="InvalidDataException">The other disk does not read, or is damaged.</exception>
    /// <exception cref="IOException">It cannot be written, or a file is there already.</exception>
    /// <exception cref="UnauthorizedAccessException">The folder or the other disk may not be used.</exception>
    internal static byte[] Write(
        string path,
        NewImageKind kind,
        string? name,
        int? kilobytes,
        string? system,
        bool overwrite,
        IReadOnlyList<int?>? partitions = null)
    {
        return Save(path, Make, overwrite);

        byte[] Make()
        {
            string extension = Path.GetExtension(path);
            byte[] image = NewImage.Create(kind, extension, name, kilobytes, system is null ? null : System(system));
            return partitions is null
                ? MacScsiDriver.Complete(image, extension)
                : Partitioned(image, extension, kind, name, partitions);
        }
    }

    // A new hard disk with other partitions than the usual.
    private static byte[] Partitioned(byte[] image, string extension, NewImageKind kind, string? name, IReadOnlyList<int?> partitions)
    {
        PartitionScheme scheme = kind.Id switch
        {
            "mac-hd" => PartitionScheme.Apple,
            "atarist-hd" => PartitionScheme.Atari,
            "msdos-hd" => PartitionScheme.Pc,
            _ => throw new ArgumentException($"A new {kind.Title} has no partitions to choose. Those of mac-hd, atarist-hd and msdos-hd can be.", nameof(partitions))
        };

        image = PartitionedDisk.CreateOn(
            image,
            extension,
            scheme,
            replace: true,
            drives: NewImage.PcDrivesFor(image.Length / 1024));

        if (scheme == PartitionScheme.Apple) { image = Open().SetDriver(MacScsiDriver.Assemble()); }
        for (int index = 0; index < partitions.Count; index++)
        {
            image = Open().Add(partitions[index], name: index == 0 && kind.LongestName != 0 ? name ?? NewImage.UsualName : null);
        }

        // An IBM PC's starts from its primary DOS partition once SYS has put DOS there, as one that FDISK made.
        if (scheme == PartitionScheme.Pc && Open() is { Partitions: [{ } first, ..] } disk)
        {
            image = disk.StartFrom(first.Number);
        }

        return image;

        PartitionedDisk Open() => MediaRecognizer.Read(image, extension).Select(reading => reading.Partitions).OfType<PartitionedDisk>().First();
    }

    /// <summary>
    ///  Writes a new image, once it is known that it may be.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <param name="make">Makes its bytes.</param>
    /// <param name="overwrite">Whether it may replace a file, which is kept as its backup.</param>
    /// <returns>The image's bytes.</returns>
    /// <exception cref="IOException">It cannot be written, or a file is there already.</exception>
    /// <exception cref="UnauthorizedAccessException">The folder may not be used.</exception>
    internal static byte[] Save(string path, Func<byte[]> make, bool overwrite)
    {
        path = Path.GetFullPath(path);
        string file = Path.GetFileName(path);
        FileRevision? there = FileRevision.Read(ImageWriter.Resolve(path));
        if (there is not null && !overwrite) { throw new IOException($"{path} already exists."); }
        if (MediaActions.IsReadOnlyImage(path) || MediaActions.IsReadOnlyImage(ImageWriter.Resolve(path)))
        {
            throw new IOException($"{file} is read-only, or would be in a library that is.");
        }

        byte[] image = make();
        string outcome = ImageWriter.Write(path, image, there).Outcome;
        if (outcome != "written")
        {
            string why = outcome == "conflict" ? "changed meanwhile, so it is left as it is" : "or its folder is read-only";
            throw new IOException($"{file} {why}.");
        }

        return image;
    }

    /// <summary>
    ///  Opens the disk whose system a new one takes. Its first volume is the one that starts.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <returns>The volume.</returns>
    /// <exception cref="InvalidDataException">
    ///  It does not read, or is damaged, which could be in the system.
    /// </exception>
    internal static IMediaVolume System(string path)
    {
        string file = Path.GetFileName(path);
        (byte[] bytes, string extension) = PackedImage.ReadFile(path);
        MediaReading reading = MediaRecognizer.Read(bytes, extension).FirstOrDefault(reading => reading.Volumes.Count != 0)
            ?? throw new InvalidDataException($"{file} holds no file system that Retrocore reads.");

        return reading.Notes is [string damage, ..]
            ? throw new InvalidDataException($"{file} is damaged, so its system is not copied. {damage}")
            : reading.Volumes[0];
    }
}
