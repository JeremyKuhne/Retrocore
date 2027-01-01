// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting.Project;

/// <summary>
///  A file of a boot media set.
/// </summary>
/// <param name="Name">Its usual name, which a launch that loads it by name takes.</param>
/// <param name="Size">Its size in bytes.</param>
/// <param name="Sha1">Its SHA-1, in lowercase hex, or that of its first <paramref name="Start"/> bytes.</param>
/// <param name="Start">
///  How many of its first bytes say what it is, such as the tracks of DOS 3.3 on a disk with any files; or null for all.
/// </param>
internal sealed record BootMediaFile(string Name, int Size, string Sha1, int? Start = null);
