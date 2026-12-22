// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A format that <see cref="ImageConverter"/> can write a disk in.
/// </summary>
/// <param name="Format">The format's name, such as <c>WOZ</c>.</param>
/// <param name="Extension">The extension its files have, without the dot.</param>
/// <param name="Write">Writes the disk, or throws when the format has no place for one of its shape.</param>
internal sealed record ConversionTarget(string Format, string Extension, Func<EncodedImage> Write);
