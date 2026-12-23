// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A drive's disk as an image.
/// </summary>
/// <param name="Bytes">The image.</param>
/// <param name="Extension">Its extension, without the dot.</param>
/// <param name="IsWhole">Whether the image holds all of the disk, so that a disk made from it is the same.</param>
/// <param name="Stamp">Which disk it is, and how it was.</param>
internal sealed record DriveImage(byte[] Bytes, string Extension, bool IsWhole, DiskStamp Stamp);
