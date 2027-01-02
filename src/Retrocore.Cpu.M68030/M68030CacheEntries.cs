// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  The tags or the longwords of one of the 68030's caches.
/// </summary>
[InlineArray(M68030CacheLines.EntryCount)]
internal struct M68030CacheEntries
{
    private uint _entry;
}
