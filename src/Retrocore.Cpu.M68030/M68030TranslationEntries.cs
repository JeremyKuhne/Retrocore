// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  A word for each entry of the 68030's address translation cache.
/// </summary>
[InlineArray(M68030TranslationCache.EntryCount)]
internal struct M68030TranslationEntries
{
    private uint _entry;
}
