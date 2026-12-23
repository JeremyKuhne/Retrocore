// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  Chooses which deleted files can be recovered.
/// </summary>
internal static class DeletedFiles
{
    /// <summary>
    ///  Gets the files that nothing has taken a sector of, each with a doubt when another deleted file had one of its too:
    ///  the later of the two wrote over it.
    /// </summary>
    /// <param name="map">The volume's map.</param>
    /// <param name="found">
    ///  All the deleted files, and what each still says it had: a file and all its sectors, or null for one that is not
    ///  whole, and those that can be followed.
    /// </param>
    /// <returns>Those that can be recovered.</returns>
    internal static IReadOnlyList<DeletedFile> Whole(SectorMap map, IEnumerable<(DeletedFile? File, IReadOnlyCollection<int> Sectors)> found)
    {
        List<DeletedFile> whole = [];
        List<IReadOnlyCollection<int>> own = [];
        Dictionary<int, int> owners = [];
        foreach ((DeletedFile? file, IReadOnlyCollection<int> sectors) in found)
        {
            foreach (int sector in sectors)
            {
                owners[sector] = owners.GetValueOrDefault(sector) + 1;
            }

            if (file is not null && sectors.Count != 0 && sectors.All(IsFree))
            {
                whole.Add(file);
                own.Add(sectors);
            }
        }

        return
        [
            .. whole.Zip(own, (file, sectors) => file with
            {
                Sectors = sectors.Count,
                Doubt = Doubt(file.Doubt, sectors)
            })
        ];

        bool IsFree(int sector) => sector >= 0
            && sector < map.Sectors.Count
            && map.Sectors[sector].Kind == SectorKind.Free
            && map.Sectors[sector].Files.Count == 0;

        string? Doubt(string? other, IReadOnlyCollection<int> sectors)
        {
            const string Shared = "Another deleted file had some of the same sectors, so its contents may be the other's.";
            if (sectors.All(sector => owners[sector] == 1))
            {
                return other;
            }

            return other is null ? Shared : $"{other} {Shared}";
        }
    }

    /// <summary>
    ///  Refuses a file that can no longer be recovered as it was found.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <param name="file">The file, as the volume gave it before.</param>
    /// <exception cref="IOException">It cannot, or its name has been taken since.</exception>
    internal static void Require(IRecoverableVolume volume, DeletedFile file)
    {
        ArgumentNullException.ThrowIfNull(file);
        if (!volume.Deleted().Contains(file))
        {
            throw new IOException($"'{file.Path}' can no longer be recovered as it was found.");
        }
    }

    /// <summary>
    ///  Gets the first name like a file's that is free.
    /// </summary>
    /// <param name="volume">The volume.</param>
    /// <param name="name">The file's name.</param>
    /// <param name="isTaken">Whether another file has a name.</param>
    /// <returns>The name, the file's own when it is free.</returns>
    internal static string FreeName(IEditableVolume volume, string name, Func<string, bool> isTaken)
    {
        string free = name;
        for (int number = 2; isTaken(free); number++) { free = volume.FitName(name, number); }
        return free;
    }
}
