// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Where a drive's image is, as <see cref="MediaReferences.Resolve"/> finds it.
/// </summary>
/// <param name="Path">The image's path, or null when it cannot be found.</param>
/// <param name="Problem">Why it cannot be found, or null.</param>
/// <param name="Moved">The path inside its library it was found at by its hash, or null.</param>
internal sealed record MediumPlace(string? Path, string? Problem, string? Moved)
{
    /// <summary>
    ///  Gets the place of an entry that names no image.
    /// </summary>
    internal static MediumPlace None { get; } = new(Path: null, Problem: null, Moved: null);

    /// <summary>
    ///  Gets the place of an image at its path.
    /// </summary>
    /// <param name="path">The image's path.</param>
    /// <returns>The place.</returns>
    internal static MediumPlace At(string path) => new(path, Problem: null, Moved: null);

    /// <summary>
    ///  Gets the place of an image found again in its library by its hash.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <param name="moved">Its path inside the library.</param>
    /// <returns>The place.</returns>
    internal static MediumPlace Found(string? path, string moved) => new(path, Problem: null, moved);

    /// <summary>
    ///  Gets the place of an image that cannot be found.
    /// </summary>
    /// <param name="problem">Why.</param>
    /// <returns>The place.</returns>
    internal static MediumPlace Missing(string problem) => new(Path: null, problem, Moved: null);
}
