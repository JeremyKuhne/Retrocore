// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Hosting;

/// <summary>
///  Where a mounted disk came from, as the host keeps it: its medium id, its image, the codec that writes the image
///  back in its own format and order, and the image's baseline, the revision of the file the disk matches.
/// </summary>
/// <param name="Id">The medium id, so two disks from one image, or one disk inserted twice, are never confused.</param>
/// <param name="Path">The image's full path.</param>
/// <param name="Codec">The codec for the image's format, or null for one that can only be read.</param>
/// <param name="Baseline">The image's revision the disk matches.</param>
internal sealed record DiskSource(Guid Id, string Path, IImageCodec? Codec, FileRevision Baseline)
{
    /// <summary>
    ///  Gets the medium id as the protocol gives it, such as <c>m-3f9c…</c>.
    /// </summary>
    internal string MediumId => $"m-{Id:N}";

    /// <summary>
    ///  Gets or sets the image as the host last found it, which watching the file keeps up to date.
    /// </summary>
    internal ImageCheck Check { get; set; } = new(Baseline, ImageCheck.IsReadOnly(Path));

    /// <summary>
    ///  Gets or sets whether the image is in a read-only library, or its own link leads into one: read when the
    ///  source is made, as the disk is read or saved, so a drive's state reads no file, and set again when a save is
    ///  refused for a library marked read-only since.
    /// </summary>
    internal bool InReadOnlyLibrary { get; set; } = MediaLibraries.WritesIntoReadOnly(Path);

    /// <summary>
    ///  Gets or sets the name of the archive the image is in, or links on its way lead into, or null: read when the source
    ///  is made, as <see cref="InReadOnlyLibrary"/> is. A machine saves the disk as a copy of its own.
    /// </summary>
    internal string? Archive { get; set; } = MediaLibraries.ArchiveOf(Path)?.Name;

    /// <summary>
    ///  Gets whether the file no longer matches the baseline: changed or deleted since the disk was read or saved.
    /// </summary>
    internal bool IsStale => !Baseline.SameAs(Check.Current);
}
