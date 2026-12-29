// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A file of two volumes that were compared, whether it differs or not.
/// </summary>
/// <param name="First">The file on the first volume, or null when it is not there.</param>
/// <param name="Second">The file on the second volume, or null when it is not there.</param>
/// <param name="Difference">What differs, or null for nothing.</param>
/// <param name="Reads">Whether it reads on either.</param>
public sealed record FilePair(MediaFile? First, MediaFile? Second, FileDifference? Difference, bool Reads = true);
