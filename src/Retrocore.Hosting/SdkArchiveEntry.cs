// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

namespace Retrocore.Hosting;

/// <summary>
///  Where a file is in <see cref="SdkArchive"/>.
/// </summary>
/// <param name="Offset">Where its frame starts in the archive.</param>
/// <param name="Compressed">The frame's length.</param>
/// <param name="Whole">What the frame decompresses to: the tar's header, the file and its padding.</param>
/// <param name="Length">The file's own length.</param>
[StructLayout(LayoutKind.Auto)]
internal readonly record struct SdkArchiveEntry(long Offset, int Compressed, int Whole, int Length);
