// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Floppy;

/// <summary>
///  What a CP/M disk's file system takes from its disk parameter block: where the blocks start, their size and count,
///  and the directory's entries and blocks.
/// </summary>
/// <param name="ReservedTracks">The system's tracks, before the first block (OFF).</param>
/// <param name="TrackBytes">The bytes on a track, its 128-byte records (SPT) in CP/M's order.</param>
/// <param name="BlockSize">The bytes in a block.</param>
/// <param name="Blocks">The blocks the disk has (DSM + 1).</param>
/// <param name="DirectoryEntries">The directory's entries (DRM + 1).</param>
/// <param name="DirectoryBlocks">
///  The blocks from block 0 that the allocation vector reserves (AL0's bits), which no file may take: the directory's,
///  and on some systems the end of the system itself.
/// </param>
public sealed record CpmGeometry(int ReservedTracks, int TrackBytes, int BlockSize, int Blocks, int DirectoryEntries, int DirectoryBlocks)
{
    /// <summary>
    ///  Gets the extent mask (EXM): how many 16K extents past the first a directory entry holds.
    /// </summary>
    public int ExtentMask { get; init; }

    /// <summary>
    ///  Gets how many more blocks a file may have, numbered on from <see cref="Blocks"/>, which lie on the reserved
    ///  tracks. <see cref="CpmDisk"/> reads files in them and never puts one there.
    /// </summary>
    public int ReservedBlocks { get; init; }

    /// <summary>
    ///  Gets the Apple II's with the Z-80 SoftCard, as its CP/M 2.2 disks' BIOS gives it: three reserved tracks of
    ///  sixteen 256-byte sectors, 128 1K blocks, and 48 entries (DRM 47) in blocks 0 and 1, whose last quarter is not
    ///  used. Its sectors are in the order <see cref="CpmSectorOrder.SoftCard(ReadOnlySpan{byte})"/> reads.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The SoftCard ///'s CP/M disks are the same but for their count of blocks, 140 (DSM 139): blocks 128 to 139 are
    ///   the reserved tracks, which a system disk gives to a file of user 31, <c>cp/m.sys</c>, and a disk without the
    ///   system to any file.
    ///  </para>
    /// </remarks>
    public static CpmGeometry SoftCard { get; } = new(
        ReservedTracks: 3,
        TrackBytes: 16 * 256,
        BlockSize: 1024,
        Blocks: 128,
        DirectoryEntries: 48,
        DirectoryBlocks: 2)
    {
        ReservedBlocks = 12
    };

    /// <summary>
    ///  Gets the TRS-80 Model 4's, as its CP/M 2.2 disk's BIOS gives it for a single-sided double-density disk: two
    ///  reserved tracks of eighteen 256-byte sectors (SPT 36), 85 2K blocks, 128 entries in blocks 0 and 1, and two
    ///  extents to an entry (EXM 1). Its sectors are in the order <see cref="CpmSectorOrder.Model4(FloppyDisk)"/>
    ///  reads.
    /// </summary>
    public static CpmGeometry Model4 { get; } = new(
        ReservedTracks: 2,
        TrackBytes: 18 * 256,
        BlockSize: 2048,
        Blocks: 85,
        DirectoryEntries: 128,
        DirectoryBlocks: 2)
    {
        ExtentMask = 1
    };

    /// <summary>
    ///  Gets the Altair's 8-inch disk's, as CP/M 2.2b's BIOS gives it: two reserved tracks of 32 128-byte records, 150
    ///  2K blocks, 64 entries in blocks 0 and 1, and one extent to an entry (EXM 0). Its sectors are in the order
    ///  <see cref="CpmSectorOrder.Altair(ReadOnlySpan{byte})"/> reads.
    /// </summary>
    public static CpmGeometry Altair { get; } = new(
        ReservedTracks: 2,
        TrackBytes: 32 * 128,
        BlockSize: 2048,
        Blocks: 150,
        DirectoryEntries: 64,
        DirectoryBlocks: 2);

    /// <summary>
    ///  Gets the Altair's Minidisk's, as CP/M 2.2b's BIOS gives it: four reserved tracks of 16 128-byte records, 62 1K
    ///  blocks, and 32 entries in block 0. Its sectors are in the order
    ///  <see cref="CpmSectorOrder.Altair(ReadOnlySpan{byte})"/> reads.
    /// </summary>
    public static CpmGeometry AltairMinidisk { get; } = new(
        ReservedTracks: 4,
        TrackBytes: 16 * 128,
        BlockSize: 1024,
        Blocks: 62,
        DirectoryEntries: 32,
        DirectoryBlocks: 1);

    /// <summary>
    ///  Gets the 8-inch single-density disk's in IBM's 3740 format, CP/M's standard one, as the CP/M 1.3 and 2.2 disks for
    ///  the IMSAI's FIF have it: two reserved tracks of 26 128-byte records, 243 1K blocks, and 64 entries in blocks 0 and
    ///  1. Its sectors are in the order <see cref="CpmSectorOrder.Ibm3740(ReadOnlySpan{byte})"/> reads.
    /// </summary>
    public static CpmGeometry Ibm3740 { get; } = new(
        ReservedTracks: 2,
        TrackBytes: 26 * 128,
        BlockSize: 1024,
        Blocks: 243,
        DirectoryEntries: 64,
        DirectoryBlocks: 2);

    /// <summary>
    ///  Gets the Kaypro II's, as its ROM's disk table gives it: one reserved track of ten 512-byte sectors, 195 1K
    ///  blocks, and 64 entries in blocks 0 and 1. AL0 (<c>$F0</c>) reserves blocks 0 to 3, as the system goes on in
    ///  blocks 2 and 3: the ROM's boot reads it from track 1's record 16 (<c>TRACK_1_FIRST_RECORD</c> in Kaypro2.asm).
    /// </summary>
    public static CpmGeometry KayproII { get; } = new(
        ReservedTracks: 1,
        TrackBytes: 10 * 512,
        BlockSize: 1024,
        Blocks: 195,
        DirectoryEntries: 64,
        DirectoryBlocks: 4);

    /// <summary>
    ///  Gets the Kaypro 4's, as its ROM's (81-232's) disk table gives it: tracks of ten 512-byte sectors, each
    ///  cylinder's side 0 then its side 1, the first track reserved; 197 2K blocks, 64 entries in block 0, and two
    ///  extents to an entry (EXM 1). AL0 (<c>$C0</c>) reserves block 1 too, as the system goes on there.
    /// </summary>
    public static CpmGeometry Kaypro4 { get; } = new(
        ReservedTracks: 1,
        TrackBytes: 10 * 512,
        BlockSize: 2048,
        Blocks: 197,
        DirectoryEntries: 64,
        DirectoryBlocks: 2)
    {
        ExtentMask = 1
    };

    /// <summary>
    ///  Gets where a block starts in the image.
    /// </summary>
    /// <param name="block">The block.</param>
    /// <returns>Its offset.</returns>
    public int BlockOffset(int block) =>
        block < Blocks ? (ReservedTracks * TrackBytes) + (block * BlockSize) : (block - Blocks) * BlockSize;

    /// <summary>
    ///  Gets whether the disk has a block, one of its own or of the reserved tracks'.
    /// </summary>
    /// <param name="block">The block.</param>
    /// <returns>Whether it does.</returns>
    public bool HasBlock(int block) => block >= 0 && block < Blocks + ReservedBlocks;
}
