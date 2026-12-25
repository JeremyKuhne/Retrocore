// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Chd;

/// <summary>
///  Where the bytes of a CHD's hunk are.
/// </summary>
/// <param name="Kind">What they are.</param>
/// <param name="Offset">Their place in the image, or the eight bytes that repeat.</param>
/// <param name="Length">How many the image has.</param>
/// <param name="Codec">What they are compressed with, one of <see cref="ChdCodec"/>'s.</param>
/// <param name="Other">The hunk that this one is the same as, or a negative number.</param>
/// <param name="Crc16">The checksum of the hunk in version 5, or null.</param>
/// <param name="Crc32">The checksum of the hunk in versions 3 and 4, or null.</param>
internal readonly record struct ChdHunk(
    ChdHunkKind Kind,
    ulong Offset = 0,
    int Length = 0,
    uint Codec = 0,
    int Other = -1,
    ushort? Crc16 = null,
    uint? Crc32 = null);
