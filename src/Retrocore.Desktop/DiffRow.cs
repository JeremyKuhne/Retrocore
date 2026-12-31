// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A line of two texts or of two files' bytes, lined up.
/// </summary>
/// <param name="First">
///  The line in the first text, or where the row's bytes start in the block's, or -1 for none there.
/// </param>
/// <param name="Second">The same in the second.</param>
/// <param name="Differs">Whether the two differ, which one that only one has does.</param>
/// <param name="Block">Which block the bytes are of, or -1 for text.</param>
/// <param name="IsHeading">Whether it is the block's heading instead.</param>
/// <param name="Length">How many bytes it has at most, fewer before both sides are lined up again.</param>
internal readonly record struct DiffRow(int First, int Second, bool Differs, int Block = -1, bool IsHeading = false, int Length = DiffDocument.RowLength);
