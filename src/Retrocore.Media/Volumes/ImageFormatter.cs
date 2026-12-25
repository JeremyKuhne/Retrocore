// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Collections.Concurrent;
using Retrocore.Media.Atari;
using Retrocore.Media.Floppy;
using Retrocore.Media.Lisa;
using Retrocore.Media.Partitions;

namespace Retrocore.Media.Volumes;

/// <summary>
///  Formats the disk in an image again: gives it an empty file system, in the format that the image has.
/// </summary>
/// <remarks>
///  <para>
///   The disk is made as <see cref="NewImage"/> makes a new one, and everything that was on it is gone. A disk keeps its
///   size, as a drive's does. A system that has no disk of the size, or of the image's format, is refused, and so is a
///   locked image.
///  </para>
/// </remarks>
public static class ImageFormatter
{
    // What a match looks at in the empty disks, which take long to make for every kind there is.
    private static readonly ConcurrentDictionary<
        (string Kind, string Extension, int? Kilobytes, string ReadAs, bool HasSectors),
        EmptyDisk> s_emptyDisks = new();

    /// <summary>
    ///  Gets the kinds of disk that an image can be formatted as.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="extension">The image's extension, with or without its dot, or null.</param>
    /// <returns>The kinds that have the image's format and size, the ones for the system it has now first.</returns>
    public static IReadOnlyList<NewImageKind> Kinds(byte[] image, string? extension)
    {
        ArgumentNullException.ThrowIfNull(image);
        FormatTarget target = FormatTarget.Of(image, extension);

        // A Commodore 64's CP/M disk has the drive's own directory too, after CP/M's.
        List<string> systems = [.. target.Systems];
        return [.. from kind in NewImage.Kinds
                   let own = SystemOf(target, kind)
                   where own is not null
                   let place = systems.IndexOf(own)
                   orderby place < 0 ? int.MaxValue : place, IsOther(target, kind)
                   select kind];
    }

    /// <summary>
    ///  Formats an image.
    /// </summary>
    /// <param name="image">The image, which is not changed.</param>
    /// <param name="extension">The image's extension, with or without its dot, or null.</param>
    /// <param name="kind">The kind of disk to make it, or null for the kind that it is.</param>
    /// <param name="name">
    ///  The volume's name, or null for the one it has, when the kind takes it, or else a plain one.
    /// </param>
    /// <param name="system">A volume whose system it takes, to start its machine, or null for none.</param>
    /// <returns>The formatted disk's image.</returns>
    /// <exception cref="ArgumentException">
    ///  The kind does not fit the image, or takes no such name or system, or none was given and the image's is not known.
    /// </exception>
    /// <exception cref="IOException">The image is locked.</exception>
    /// <exception cref="InvalidDataException">The image does not read.</exception>
    public static byte[] Format(
        byte[] image,
        string? extension,
        NewImageKind? kind = null,
        string? name = null,
        IMediaVolume? system = null)
    {
        ArgumentNullException.ThrowIfNull(image);
        FormatTarget target = FormatTarget.Of(image, extension);
        CheckUnlocked(image, target);
        if (kind is null)
        {
            // The first of its systems that has a kind, as Kinds lists them: a Commodore 64's CP/M disk has the drive's own
            // directory too, and stays a CP/M disk.
            kind = target.Systems
                .Select(own => NewImage.Kinds.OrderBy(each => IsOther(target, each))
                    .FirstOrDefault(each => IsOwn(each) && SystemOf(target, each) == own))
                .FirstOrDefault(own => own is not null)
                ?? throw new ArgumentException("The disk has no file system whose empty disk Retrocore makes in this size. Say what kind of disk to make it.");
        }

        name ??= target.Names.FirstOrDefault(own => kind.LongestName != 0 && NewImage.NameProblem(kind, own) is null);
        return Match(target, kind) is { } match
            ? NewImage.Create(kind, match.Extension, name, match.Kilobytes, system)
            : throw new ArgumentException($"A {kind.System} disk does not have this image's format and size. Make a new image instead.", nameof(kind));

        // A SCSI disk with one volume, and not a Hard Disk 20's volume alone, or several partitions that would be one.
        bool IsOwn(NewImageKind each) => each.Id != "mac-hd" || MediaRecognizer.Read(image, extension)
            .Any(reading => reading.Partitions?.Partitions.Count(partition => partition.Role == PartitionRole.Volume) == 1);
    }

    // The file system of a kind's empty disk of the image's size and format, or null when it has none. In place of HFE, whose
    // cells take long to lay out and read, it is a DMK, which has the same sectors.
    private static string? SystemOf(FormatTarget target, NewImageKind kind) => Match(
        target.Container == HfeFormat.Name && kind.Extensions.Contains(".hfe") && kind.Extensions.Contains(".dmk")
            ? target with { Container = "DMK", Extension = ".dmk" }
            : target,
        kind)?.System;

    // Whether a kind is an Atari ST's and the disk an IBM PC's, or the other way around: they have the same file system.
    private static bool IsOther(FormatTarget target, NewImageKind kind) =>
        kind.Id.StartsWith(target.IsPc ? "atarist" : "msdos", StringComparison.Ordinal);

    // How a kind's empty disk is made in the image's own format and size, or null when it has none.
    private static (string Extension, int? Kilobytes, string System)? Match(FormatTarget target, NewImageKind kind)
    {
        // Sectors alone are the system's that has their extension, as .st is the Atari ST's: one of the same size with another
        // would not be found where the image is used.
        if (target.Container.Length == 0
            && !kind.Extensions.Contains(target.Extension)
            && NewImage.Kinds.Any(other => other.Extensions.Contains(target.Extension)))
        {
            return null;
        }

        int? kilobytes = null;
        long? capacity = target.Disk?.FullCapacity;
        if (kind.Kilobytes is { } sizes)
        {
            // Without sectors there is no size to keep, so the disk is the usual one. An Atari's first three sectors can be
            // half as long as the rest, so a size that is no whole number of K goes up to one, and the disk that is made
            // says whether it was right. A ProFile's size is without its tags.
            long? held = target.Container is MediaRecognizer.ProFile or MediaRecognizer.ProFileDiskCopy
                ? capacity / (ProFileImage.TagSize + LisaDisk.PageSize) * LisaDisk.PageSize
                : capacity;

            kilobytes = held is { } bytes ? (int)((bytes + 1023) / 1024) : sizes.Usual;
            if (kilobytes < sizes.Least || kilobytes > sizes.Most) { return null; }
        }

        // The image's own extension first: it says the order of a disk's sectors, which nothing in one of an empty disk does.
        foreach (string extension in kind.Extensions.OrderBy(extension => extension != target.Extension))
        {
            if (FormatTarget.ContainerOf(kind, extension) != target.Container) { continue; }
            if (extension is ".dsk" or ".do" && kilobytes > DiskBlocks.DiskSize / 1024) { continue; }
            if (extension == ".woz" && kilobytes is { } size && !NewImage.IsWozSize(size)) { continue; }
            EmptyDisk made = s_emptyDisks.GetOrAdd(
                (kind.Id, extension, kilobytes, target.Extension, target.Disk is not null),
                static (key, kind) => EmptyDisk.Of(kind, key.Extension, key.Kilobytes, key.ReadAs, key.HasSectors),
                kind);

            if (target.Disk is { } old)
            {
                // Bytes alone don't tell an Atari's sectors of 256 bytes, the first three of 128, from more of 128.
                bool isOdd = capacity % 1024 > 0;

                // Two sides of 40 tracks hold what one of 80 does. In sectors alone nothing else says which it is.
                // A WOZ or MOOF says its size itself, and shows only the sides that read.
                bool hasTracks = target.Container is not ("" or "WOZ" or "MOOF");
                if (hasTracks && old.Sectors.Count != 0 && made.Sides != EmptyDisk.SidesOf(old)) { continue; }
                if (made.Capacity != capacity) { continue; }
                if (isOdd && made.LargestSector != EmptyDisk.LargestSectorOf(old)) { continue; }
            }

            // Under the image's own name it has to read as that system too, which other names can keep it from.
            if (made.IsReadAlike) { return (extension, kilobytes, made.System); }
        }

        return null;
    }

    private static void CheckUnlocked(byte[] image, FormatTarget target)
    {
        bool isLocked = target.Container switch
        {
            "2MG" => TwoImgContainer.IsLocked(image),
            "WOZ" or "MOOF" when RecordedDisk35.IsImage(image) => RecordedDisk35.Load(image, writable: true).IsWriteProtected,
            "WOZ" => WozDisk.Load(image, writable: true).IsWriteProtected,
            "ATR" => AtariDisk.Load(image).IsWriteProtected,
            "DMK" or "JV3" or "IMD" or HfeFormat.Name => FloppyChanges.Read(image, target.Container).IsWriteProtected,
            _ => false
        };

        if (isLocked) { throw new IOException($"The {target.Container} image is locked, so it is not formatted."); }
    }
}
