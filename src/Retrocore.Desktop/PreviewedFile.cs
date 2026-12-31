// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What a preview shows, for its box to find in.
/// </summary>
/// <param name="On">The image explored, or null when the file is on none.</param>
/// <param name="Number">The number of the volume the file is on, from 1, or 0.</param>
/// <param name="Path">The file's path on it, or null when no volume's file is shown.</param>
/// <param name="FileSystem">The volume's file system, or nothing.</param>
/// <param name="Bytes">The file's bytes when they are shown in hex, or null when text is.</param>
/// <param name="IsAuto">Whether it shows in the form that its type says.</param>
internal sealed record PreviewedFile(ImageLocation? On, int Number, string? Path, string FileSystem, byte[]? Bytes, bool IsAuto = false);
