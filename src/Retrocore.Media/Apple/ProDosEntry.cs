// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  A ProDOS directory entry and its position in the image.
/// </summary>
/// <param name="Name">The name.</param>
/// <param name="Storage">The storage type.</param>
/// <param name="Type">The file type.</param>
/// <param name="Key">The key block.</param>
/// <param name="Blocks">The blocks assigned.</param>
/// <param name="Length">The end of file.</param>
/// <param name="Aux">The auxiliary type.</param>
/// <param name="Access">The access bits.</param>
/// <param name="Block">The directory block.</param>
/// <param name="Offset">The entry's offset in that block.</param>
/// <param name="Modified">The last change's date and time, or null when it has none.</param>
internal sealed record ProDosEntry(
    string Name,
    int Storage,
    int Type,
    int Key,
    int Blocks,
    int Length,
    int Aux,
    int Access,
    int Block,
    int Offset,
    DateTime? Modified = null);
