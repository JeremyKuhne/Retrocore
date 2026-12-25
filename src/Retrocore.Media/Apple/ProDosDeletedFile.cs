// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Volumes;

namespace Retrocore.Media;

/// <summary>
///  A deleted file of a ProDOS or SOS volume, as far as its entry and its index blocks still say.
/// </summary>
/// <param name="File">The file, or null when what is left does not name as many blocks as its entry counts.</param>
/// <param name="Directory">The key block of its directory.</param>
/// <param name="Storage">Its kind of storage: 1 to 3, or 5 for an extended file.</param>
/// <param name="Blocks">Its blocks, its index blocks among them, as far as they can be followed.</param>
/// <param name="Swapped">Its index blocks whose halves ProDOS exchanged.</param>
internal sealed record ProDosDeletedFile(DeletedFile? File, int Directory, int Storage, IReadOnlyList<int> Blocks, IReadOnlyList<int> Swapped);
