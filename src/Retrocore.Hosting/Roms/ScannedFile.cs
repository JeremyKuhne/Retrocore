// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Roms;

/// <summary>
///  What was read in a file, which holds while the file has the same size and date.
/// </summary>
/// <param name="Length">The file's size.</param>
/// <param name="Written">When the file was last written.</param>
/// <param name="Files">The files of known sizes: the file itself, or those in a <c>.zip</c>.</param>
internal sealed record ScannedFile(long Length, DateTime Written, IReadOnlyList<RomFile> Files);
