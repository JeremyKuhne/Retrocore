// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Macintosh;

/// <summary>
///  A fork of a deleted file.
/// </summary>
/// <param name="Length">Its length in bytes.</param>
/// <param name="Blocks">Its allocation blocks in order, from 0, as far as they can be told.</param>
internal sealed record MacDeletedFork(uint Length, IReadOnlyList<int> Blocks);
