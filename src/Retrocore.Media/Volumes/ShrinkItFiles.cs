// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Media.Macintosh;

namespace Retrocore.Media.Volumes;

/// <summary>
///  The files in a <see cref="ShrinkItArchive"/>, as a volume of ProDOS files, which have its types. The disks among them are
///  files that are images.
/// </summary>
internal static class ShrinkItFiles
{
    // Deeper than ProDOS's paths of 64 characters go. What is after it in a path stays in the file's name.
    private const int MostParts = 32;

    // Many more than any archive has, with their directories, so that a small, hostile one can't take all memory or time.
    private const int MostEntries = 20_000;

    // ProDOS's access bits.
    private const uint Unlocked = 0x82;
    private const uint Hidden = 0x04;

    /// <summary>
    ///  Opens an archive's files.
    /// </summary>
    /// <param name="archive">The archive.</param>
    /// <returns>The volume, which is only read.</returns>
    /// <exception cref="InvalidDataException">It has too many files or disks to be right.</exception>
    internal static FlatVolume Open(ShrinkItArchive archive)
    {
        int entries = 0;
        Dictionary<string, (ShrinkItRecord Record, string Name)> forked = [];
        FlatVolume volume = new("ProDOS", "", space: null)
        {
            HasDirectories = true,
            ListsUnread = true,
            Forked = path => forked.TryGetValue(path, out (ShrinkItRecord Record, string Name) file) ? Extended(file.Record, file.Name) : null
        };

        // A directory has no record of its own, or one after its files. ProDOS takes a name's letters in either case.
        Dictionary<string, string> directories = [with(StringComparer.OrdinalIgnoreCase)];
        Queue<string> images = new(archive.NameDisks().Select(image => image.Name));
        foreach (ShrinkItRecord record in archive.Records)
        {
            Count();
            if (record.Disk is { } disk)
            {
                string image = Part(images.Dequeue());
                volume.AddUnread(new(image, image, "Disk", record.DiskLength, Problem: disk.Problem), record.ReadDisk);
                continue;
            }

            string[] parts = record.Name.Split(record.Separator, MostParts, StringSplitOptions.RemoveEmptyEntries);
            string directory = "";
            foreach (string part in parts.SkipLast(record.IsDirectory ? 0 : 1))
            {
                directory = Inside(directory, Part(part));
            }

            if (record.IsDirectory) { continue; }
            string name = parts.Length == 0 ? "" : parts[^1];
            string path = Add(record, directory, name);
            if (record.Resources is { Length: not 0 }) { forked[path] = (record, name); }
        }

        return volume;

        void Count()
        {
            if (++entries > MostEntries)
            {
                throw new InvalidDataException("The ShrinkIt archive has too many files to be right.");
            }
        }

        // A directory in another, which is added when it is first seen.
        string Inside(string parent, string name)
        {
            string wanted = parent.Length == 0 ? name : $"{parent}/{name}";
            if (!directories.TryGetValue(wanted, out string? path))
            {
                Count();
                path = volume.AddUnread(new(name, wanted, "DIR", IsDirectory: true, TypeCode: 0x0F), contents: null);
                directories[wanted] = path;
            }

            return path;
        }

        string Add(ShrinkItRecord record, string directory, string name)
        {
            string part = Part(name);
            MediaFile file = new(
                part,
                directory.Length == 0 ? part : $"{directory}/{part}",
                ProDosVolume.NameOfType((int)Math.Min(record.FileType, int.MaxValue)),
                record.Data?.Length ?? 0,
                Locked: (record.Access & Unlocked) != Unlocked,
                Address: record.AuxiliaryType,
                TypeCode: (int)Math.Min(record.FileType, int.MaxValue),
                Hidden: (record.Access & Hidden) != 0,
                Modified: record.Modified,
                Problem: name.Length == 0 ? "It has no name." : record.Data?.Problem ?? record.Resources?.Problem,
                ResourceLength: record.Resources?.Length);

            bool isForked = record.Resources is { Length: not 0 };
            string hostName = isForked ? $"{part}.bin" : Types(record) is not null ? $"{part}#{record.FileType:X2}{record.AuxiliaryType:X4}" : part;
            return volume.AddUnread(file, () => record.Data?.Read() ?? [], hostName, isForked ? () => Whole(record, name) : null);
        }
    }

    // A name that a path can have as one of its parts. A Macintosh's can have a slash, which is a colon in a path here.
    private static string Part(string name)
    {
        string part = name.Replace('/', ':');
        return part is "" or "." or ".." ? HostFile.SafeName(part) : part;
    }

    // A file's ProDOS types, or null when it has others, which the archive has room for.
    private static (int Type, int Aux)? Types(ShrinkItRecord record) => record.FileType <= 0xFF && record.AuxiliaryType <= 0xFFFF
        ? ((int)record.FileType, (int)record.AuxiliaryType)
        : null;

    // A file with both forks, as a ProDOS volume's extended file is copied out.
    private static byte[] Whole(ShrinkItRecord record, string name)
    {
        return MacBinaryFile.Write(new(
            name,
            MacText.Write(name) ?? Encoding.ASCII.GetBytes(name),
            Types(record) is { } types ? ProDosFinderInfo.Write(types.Type, types.Aux) : new byte[16],
            (record.Access & Unlocked) != Unlocked,
            record.Created is { } created ? MacText.WriteTime(created) : 0,
            record.Modified is { } modified ? MacText.WriteTime(modified) : 0,
            Fork(record.Data),
            Fork(record.Resources)));

        static MacFork Fork(ShrinkItThread? thread) => new(thread?.Length ?? 0, 0, () => thread?.Read() ?? [], Problem: null);
    }

    // The same for a copy to another volume, with its ProDOS types.
    private static MacBinaryFile? Extended(ShrinkItRecord record, string name) =>
        MacBinaryFile.Read(Whole(record, name)) is { Attributes: { } attributes } file
            ? file with { Attributes = attributes with { ProDosType = Types(record) } }
            : null;
}
