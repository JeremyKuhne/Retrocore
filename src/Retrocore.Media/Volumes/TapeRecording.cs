// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A file as it is found on a tape.
/// </summary>
/// <param name="Start">Where its leader starts in the image.</param>
/// <param name="End">Where the next file's starts, or the image ends.</param>
/// <param name="NameAt">Where its name is in the image, or null when it has none.</param>
/// <param name="File">The file.</param>
/// <param name="Contents">Its contents, or null when they did not read.</param>
/// <param name="HostName">An exact copy's name.</param>
internal sealed record TapeRecording(int Start, int End, int? NameAt, MediaFile File, byte[]? Contents, string HostName);
