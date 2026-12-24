// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A deleted file that can still be recovered: the disk still says where all of it is, and no file has taken any of that
///  since.
/// </summary>
/// <param name="Path">
///  Its path, as <see cref="IMediaVolume.Read"/> would take it, as far as the directory has kept its name.
/// </param>
/// <param name="Name">
///  The name that it comes back with, without its directory: its own, or the nearest to it that no file has now.
/// </param>
/// <param name="Type">Its type, as <see cref="MediaFile.Type"/> gives it.</param>
/// <param name="Length">Its length in bytes, or null when only the file itself says it.</param>
/// <param name="Sectors">How many sectors of the volume's map it has.</param>
/// <param name="Place">What tells it from others with its name, such as where its entry is.</param>
/// <param name="Doubt">Why what comes back may not be what was deleted, or null when nothing says so.</param>
public sealed record DeletedFile(string Path, string Name, string Type, long? Length, int Sectors, int Place, string? Doubt = null);
