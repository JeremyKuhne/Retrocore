// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  A file or directory in an image, in its filesystem's order.
/// </summary>
/// <param name="Name">Its name, as the filesystem stores it.</param>
/// <param name="Path">Its path from the volume root, without a leading slash.</param>
/// <param name="Type">Its filesystem-specific type, or <c>DIR</c> for a directory.</param>
/// <param name="Length">Its logical length in bytes, or null when the directory does not give it.</param>
/// <param name="IsDirectory">Whether it holds other files.</param>
/// <param name="Locked">Whether the filesystem protects it from replacement.</param>
/// <param name="Address">A load address or auxiliary type, when the filesystem gives one.</param>
/// <param name="ExecutionAddress">A DFS execution address, when present.</param>
/// <param name="Sectors">The sectors it takes, or the larger units its volume counts, when known.</param>
/// <param name="TypeCode">A numeric filesystem type, when it has one.</param>
/// <param name="Hidden">Whether the system's own directory command leaves it out unless asked.</param>
/// <param name="Modified">When it was last changed, when the filesystem says, in the machine's own time.</param>
/// <param name="Problem">Why it does not read whole, or null when nothing is wrong with it.</param>
/// <param name="ResourceLength">Its resource fork's length in bytes, when it can have one.</param>
public sealed record MediaFile(
    string Name,
    string Path,
    string Type,
    long? Length = null,
    bool IsDirectory = false,
    bool Locked = false,
    long? Address = null,
    long? ExecutionAddress = null,
    int? Sectors = null,
    int? TypeCode = null,
    bool Hidden = false,
    DateTime? Modified = null,
    string? Problem = null,
    long? ResourceLength = null)
{
    /// <summary>
    ///  Gets the characters of the name that its computer shows in inverse or flashing, the first in bit 0.
    /// </summary>
    public uint Inverse { get; init; }
}
