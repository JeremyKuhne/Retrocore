// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The libraries <see cref="MediaLibraries"/> found, where it found them from and when.
/// </summary>
/// <param name="Where">
///  The <c>locations.json</c> they were found from, with its length and time then, and the data folder.
/// </param>
/// <param name="When">When they were found, in UTC.</param>
/// <param name="Libraries">The libraries used.</param>
/// <param name="Unused">
///  The libraries not used: another has their name, or they are zips that are on no list or not there, of which a machine
///  can still have a disk.
/// </param>
/// <param name="ReadOnlyRoots">
///  The full paths of the folders of the libraries <c>locations.json</c> marks read-only and of what the zips are
///  unpacked to, and, for such a folder that is
///  reached through a link, of where the link leads.
/// </param>
/// <param name="RealRoots">
///  Where a library's folder leads, by its path as written, for each reached through a link.
/// </param>
internal sealed record FoundLibraries(
    string Where,
    DateTime When,
    List<MediaLibrary> Libraries,
    List<MediaLibrary> Unused,
    List<string> ReadOnlyRoots,
    Dictionary<string, string> RealRoots)
{
    /// <summary>
    ///  Gets the libraries used and those not used.
    /// </summary>
    internal IEnumerable<MediaLibrary> Everything => Libraries.Concat(Unused);
}
