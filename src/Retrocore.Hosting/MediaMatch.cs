// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;

namespace Retrocore.Hosting;

/// <summary>
///  A file on a disk image that <see cref="MediaSearch"/> found.
/// </summary>
/// <param name="Image">The image's path.</param>
/// <param name="Volume">The volume's number in its image, from 1, as <c>retrocore media info</c> gives it.</param>
/// <param name="FileSystem">The volume's file system.</param>
/// <param name="File">The file.</param>
/// <param name="Line">The line that holds the text, a long one cut about it, or null when the name matched.</param>
public sealed record MediaMatch(string Image, int Volume, string FileSystem, MediaFile File, string? Line = null);
