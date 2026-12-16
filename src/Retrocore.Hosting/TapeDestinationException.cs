// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A recording destination that changed or could not be written after the host checked it.
/// </summary>
/// <param name="path">The destination.</param>
/// <param name="written">What writing it came to.</param>
internal sealed class TapeDestinationException(string path, ImageWrite written)
    : IOException(written.Outcome == "conflict"
        ? $"{path} changed or already exists; send overwrite's sha256 for the revision to replace."
        : $"{path} could not be written: {written.Reason ?? written.Outcome}.")
{
    /// <summary>
    ///  Gets the destination.
    /// </summary>
    internal string Path { get; } = path;

    /// <summary>
    ///  Gets what writing it came to.
    /// </summary>
    internal ImageWrite Written { get; } = written;
}
