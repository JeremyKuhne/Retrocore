// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media.Volumes;

namespace Retrocore.Debug.Language;

/// <summary>
///  An image that <see cref="MediaImages"/> has read.
/// </summary>
/// <param name="Path">Its full path.</param>
/// <param name="Modified">When its file was last written, in UTC, as it was read.</param>
/// <param name="Length">Its file's length then.</param>
/// <param name="Bytes">The image, with its changes.</param>
/// <param name="Extension">Its extension, with the dot: for one that is compressed, the image's in it.</param>
/// <param name="Readings">What it reads as.</param>
internal sealed record OpenMediaImage(string Path, DateTime Modified, long Length, byte[] Bytes, string Extension, IReadOnlyList<MediaReading> Readings);
