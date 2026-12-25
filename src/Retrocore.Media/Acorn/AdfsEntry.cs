// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Acorn;

/// <summary>
///  An entry of an ADFS directory: a file, or another directory.
/// </summary>
/// <param name="Name">The name, with <c>:</c> for a <c>/</c>, which no name here can have.</param>
/// <param name="IsDirectory">Whether it is a directory.</param>
/// <param name="Locked">Whether it has the L attribute, which keeps it from being deleted or written over.</param>
/// <param name="LoadAddress">Where it loads.</param>
/// <param name="ExecutionAddress">Where <c>*RUN</c> starts it.</param>
/// <param name="Length">Its length in bytes.</param>
/// <param name="Start">Its first sector.</param>
/// <param name="Offset">Where the entry is in the volume's bytes, which tells it from every other.</param>
internal sealed record AdfsEntry(
    string Name,
    bool IsDirectory,
    bool Locked,
    uint LoadAddress,
    uint ExecutionAddress,
    uint Length,
    int Start,
    int Offset)
{
    /// <summary>
    ///  Gets how many sectors it has.
    /// </summary>
    internal int Sectors => (int)((Length + (long)AdfsDiskFormat.SectorSize - 1) / AdfsDiskFormat.SectorSize);
}
