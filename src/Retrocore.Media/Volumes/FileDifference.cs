// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A file that differs between two volumes.
/// </summary>
/// <param name="Kind">How it differs.</param>
/// <param name="First">The file on the first volume, or null when it is not there.</param>
/// <param name="Second">The file on the second volume, or null when it is not there.</param>
/// <param name="Text">
///  What differs, for a person to read, giving the first volume's before the second's; or what a file that only one has
///  is.
/// </param>
public sealed record FileDifference(FileDifferenceKind Kind, MediaFile? First, MediaFile? Second, string Text)
{
    /// <summary>
    ///  Gets the file's path, which is the first volume's where that has it.
    /// </summary>
    public string Path => (First ?? Second)?.Path ?? "";
}
