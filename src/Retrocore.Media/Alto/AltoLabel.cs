// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Alto;

/// <summary>
///  A page's label: where it is in which file.
/// </summary>
/// <param name="Next">The next page's real disk address, or 0 on the last.</param>
/// <param name="Previous">The page before's real disk address, or 0 on the first.</param>
/// <param name="Characters">The bytes of the page in use: all of them, or fewer on the last.</param>
/// <param name="Number">The page's place in the file; 0 is the leader page.</param>
/// <param name="Id">The file.</param>
internal readonly record struct AltoLabel(uint Next, uint Previous, ushort Characters, ushort Number, AltoFileId Id);
