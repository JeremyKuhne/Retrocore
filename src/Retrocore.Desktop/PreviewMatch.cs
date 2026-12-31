// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  A place in a file's preview that has what is sought.
/// </summary>
/// <param name="Number">The number of the volume the file is on, from 1, or 0.</param>
/// <param name="Path">The file's path on it, or null when no volume's file is shown.</param>
/// <param name="IsBytes">Whether it is in the file's bytes in hex, and not in its text.</param>
/// <param name="Start">Where it starts, in the bytes or in the text that the preview shows.</param>
/// <param name="End">Where it ends.</param>
internal sealed record PreviewMatch(int Number, string? Path, bool IsBytes, int Start, int End);
