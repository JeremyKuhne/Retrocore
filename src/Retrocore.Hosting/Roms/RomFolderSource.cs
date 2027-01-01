// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A folder of ROM files, an SDK folder that builds some, or one file, as a place to look in.
/// </summary>
/// <param name="path">The full path.</param>
/// <param name="scanner">What looks through it.</param>
/// <param name="files">What a look through it just now found, or null to look for each ROM.</param>
internal sealed class RomFolderSource(string path, RomScanner scanner, IReadOnlyDictionary<RomKey, RomFile>? files = null) : IRomSource
{
    /// <inheritdoc/>
    public string Name => path;

    /// <inheritdoc/>
    public RomFound? Find(RomEntry rom)
    {
        if (File(rom.Key) is { } file)
        {
            return new(path, file.Display, () => RomScanner.ReadBytes(file)) { File = file.Path };
        }

        foreach (RomReading reading in rom.Readings)
        {
            if (File(reading.Key) is { } other)
            {
                return new(path, other.Display, () => RomOrders.Restore(reading.Order, RomScanner.ReadBytes(other)))
                {
                    File = other.Path,
                };
            }
        }

        return Build(rom);
    }

    private RomFile? File(RomKey key) => files is null ? scanner.Find(path, key) : files.GetValueOrDefault(key);

    // Builds a ROM the folder's retrocore.json says it makes. One whose source has changed since builds another ROM, so
    // the next place is looked in.
    private RomFound? Build(RomEntry rom)
    {
        RomTarget? target = RomProject.In(RomPackage.Unpacked(path) ?? path)?.Targets.FirstOrDefault(each => each.Key == rom.Key);
        if (target is null) { return null; }
        try
        {
            RomBuild built = target.Build();
            if (RomKey.Of(built.Bytes) != rom.Key) { return null; }
            return new(path, Location: null, () => built.Bytes)
            {
                Sources = built.Sources,
                Address = target.Address,
            };
        }
        catch (Exception exception) when (LaunchRoms.IsUnreadable(exception))
        {
            return null;
        }
    }
}
