// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Macintosh;

internal abstract partial class MacVolume
{
    /// <summary>
    ///  Gets the last four bytes of the tags of a block that is written now.
    /// </summary>
    public abstract uint TagDate { get; }

    /// <summary>
    ///  Gets whether those four bytes are a time.
    /// </summary>
    protected abstract bool AreTagsDated { get; }

    /// <summary>
    ///  Gets the disk's blocks that have the volume's own tables, besides those that are a file's.
    /// </summary>
    protected abstract IEnumerable<int> Tables { get; }

    /// <summary>
    ///  Gets each file's forks, and those of the tables that are files.
    /// </summary>
    /// <returns>
    ///  Each one's file by its number, whether that is a table, whether it is the resource fork, and its allocation
    ///  blocks, from 0, in the fork's order. Some can be outside the volume.
    /// </returns>
    protected abstract IEnumerable<(uint File, bool IsTable, bool IsResource, IEnumerable<int> Blocks)> TaggedForks();

    /// <summary>
    ///  Gets the first eight bytes of the tags that each of the disk's blocks has when it is written, but for those that
    ///  nothing has, or a damaged volume has in two places: the file's number, and then the fork and the block's place in it.
    /// </summary>
    /// <returns>The bytes as a big-endian number, by the disk's block.</returns>
    public Dictionary<int, ulong> TagOwners()
    {
        // The numbers of the volume's own blocks and the bits of the fork's byte are what the Macintosh Plus's ROM writes.
        const ulong Volume = 0x0000_0001_FFFF_FFFF;
        const ulong Written = 0x0100_0000;
        const ulong Resource = 0x0200_0000;
        Dictionary<int, ulong> owners = Tables.Distinct().ToDictionary(block => block, _ => Volume);
        HashSet<int> claimed = [.. owners.Keys];
        foreach ((uint file, bool isTable, bool isResource, IEnumerable<int> blocks) in TaggedForks())
        {
            ulong fork = ((ulong)file << 32) | (isResource ? Resource : 0) | (isTable ? 0 : Written);
            int place = 0;
            foreach (int block in blocks)
            {
                // One outside the volume has a place in the fork too, so those after it keep theirs.
                foreach (int part in Parts(block))
                {
                    if (block < AllocationBlocks)
                    {
                        if (claimed.Add(part)) { owners[part] = fork | (ushort)place; } else { owners.Remove(part); }
                    }

                    place++;
                }
            }
        }

        return owners;
    }
}
