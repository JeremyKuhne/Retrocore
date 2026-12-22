// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Macintosh;

/// <summary>
///  One of a Macintosh file's two forks.
/// </summary>
/// <param name="Length">Its length in bytes, by the directory.</param>
/// <param name="Allocated">The bytes that the volume keeps for it, by the directory.</param>
/// <param name="Contents">Reads its contents, or null when they do not read.</param>
/// <param name="Problem">Why they do not read, or null.</param>
internal sealed record MacFork(long Length, long Allocated, Func<byte[]>? Contents, string? Problem);
