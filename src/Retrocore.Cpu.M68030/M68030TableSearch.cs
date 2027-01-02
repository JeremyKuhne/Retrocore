// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  What a search of the translation tables found.
/// </summary>
/// <param name="Physical">The physical address, if the page is there.</param>
/// <param name="Status">The MMU status register's bits for it.</param>
/// <param name="IsInhibited">Whether the page's descriptor keeps it out of the caches.</param>
/// <param name="Descriptor">The physical address of the last descriptor read, or 0.</param>
/// <param name="Clocks">The time that the search took, from the start of the bus cycle that needed it.</param>
internal readonly record struct M68030TableSearch(
    uint Physical,
    uint Status,
    bool IsInhibited,
    uint Descriptor,
    int Clocks);
