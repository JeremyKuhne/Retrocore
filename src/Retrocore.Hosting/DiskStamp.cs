// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Which disk a drive held, and how it was: another when a disk goes in or comes out, or the machine writes.
/// </summary>
/// <param name="Generation">The drive's mount generation.</param>
/// <param name="Version">The disk's version.</param>
internal readonly record struct DiskStamp(int Generation, long Version);
