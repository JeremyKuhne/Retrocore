// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A disk image written in another format (<see cref="ImageConverter"/>).
/// </summary>
/// <param name="Format">The format's name, as <see cref="ImageConverter"/> takes it, such as <c>WOZ</c>.</param>
/// <param name="Extension">The extension its file has, without the dot, such as <c>woz</c>.</param>
/// <param name="Image">The image, and what it could not hold.</param>
public sealed record ConvertedImage(string Format, string Extension, EncodedImage Image);
