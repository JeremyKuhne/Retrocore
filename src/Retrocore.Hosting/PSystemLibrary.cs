// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Floppy;
using Retrocore.Pascal;

namespace Retrocore.Hosting;

/// <summary>
///  The code files and compiler listings on the p-System disks in a TI-99/4A's drives.
/// </summary>
/// <param name="disks">Gets the disks in the drives.</param>
internal sealed class PSystemLibrary(Func<IEnumerable<FloppyDisk>> disks)
{
    private readonly List<PSystemCodeFile> _files = [];
    private readonly List<(string File, PascalListing Listing)> _listings = [];
    private List<(FloppyDisk Disk, long Version)>? _read;

    /// <summary>
    ///  Gets a count of the times the disks have been read.
    /// </summary>
    internal int Generation { get; private set; }

    /// <summary>
    ///  Gets the listings, by file name, such as <c>WORK:HELLO.LST.TEXT</c>.
    /// </summary>
    internal IReadOnlyList<(string File, PascalListing Listing)> Listings
    {
        get
        {
            Refresh();
            return _listings;
        }
    }

    /// <summary>
    ///  Reads the disks again if one has gone in, come out or been written since they were read.
    /// </summary>
    /// <returns>Whether they were read again.</returns>
    internal bool Refresh()
    {
        List<(FloppyDisk Disk, long Version)> now = [.. disks().Select(disk => (disk, disk.Version))];
        if (_read is { } read && read.SequenceEqual(now)) { return false; }

        _read = now;
        Generation++;
        _files.Clear();
        _listings.Clear();
        foreach ((FloppyDisk disk, _) in now)
        {
            byte[] image = Ti99DiskFormat.Encode(disk).Bytes;
            if (!PSystemVolume.IsVolume(image)) { continue; }

            PSystemVolume volume;
            try
            {
                volume = PSystemVolume.Read(image);
            }
            catch (InvalidDataException)
            {
                // Its directory is damaged.
                continue;
            }

            foreach (PascalFileEntry file in volume.Files)
            {
                try
                {
                    Read(volume, file);
                }
                catch (InvalidDataException)
                {
                    // A damaged file; the volume's others may still read.
                }
            }
        }

        return true;
    }

    /// <summary>
    ///  Finds where a statement's code starts: its first p-code at or past the listing's offset.
    /// </summary>
    /// <param name="name">The name of the statement's segment.</param>
    /// <param name="statement">The statement's line in the listing.</param>
    /// <returns>The offset from the procedure's entry; the listing's, when no disk has the code.</returns>
    internal int FirstPcode(string name, PascalListingLine statement)
    {
        Refresh();
        foreach (PSystemSegment segment in _files.SelectMany(file => file.Segments))
        {
            if (!segment.Name.Equals(name, StringComparison.OrdinalIgnoreCase)
                || segment.Procedures.FirstOrDefault(entry => entry.Number == statement.Procedure) is not
                {
                    IsNative: false
                } procedure)
            {
                continue;
            }

            int offset = procedure.Entry;
            int wanted = offset + statement.Offset;
            ReadOnlyMemory<byte> code = segment.Code;
            while (offset < wanted
                && PSystemPcode.Decode(at => at < code.Length ? code.Span[at] : (byte)0, offset) is { } instruction)
            {
                offset += instruction.Length;
            }

            return offset < wanted ? statement.Offset : offset - procedure.Entry;
        }

        return statement.Offset;
    }

    private void Read(PSystemVolume volume, PascalFileEntry file)
    {
        if (file.Kind == PascalFileKind.Text)
        {
            if (PascalListing.Find(PascalTextFile.Read(volume.ReadFile(file))) is { } listing)
            {
                _listings.Add(($"{volume.Name}:{file.Name}", listing));
            }
        }
        else if (file.Kind is PascalFileKind.Code or PascalFileKind.Data)
        {
            byte[] data = volume.ReadFile(file);
            if (PSystemCodeFile.IsCodeFile(data)) { _files.Add(PSystemCodeFile.Read(data)); }
        }
    }
}
