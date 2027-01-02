// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Hosting.Project;

namespace Retrocore.Hosting.Roms;

/// <summary>
///  A source an SDK folder's ROM is built from.
/// </summary>
/// <param name="Path">
///  Its path from the folder, or in angle brackets from Retrocore's SDK, such as
///  <c>&lt;Roms/Apple2/System/Monitor.asm&gt;</c>.
/// </param>
/// <param name="Address">The address it starts at, or null when it says so itself.</param>
/// <param name="Dialect">Its assembler's dialect, or null for native.</param>
/// <param name="Size">How many bytes it has at most, or null for no limit but the address space's.</param>
/// <param name="Defines">The symbols it alone is given, which come before the target's.</param>
/// <param name="Cpu">The processor it starts in, or null for the target's.</param>
/// <param name="Place">
///  The address the ROM has its first byte at, or null when that is the address it is assembled for.
/// </param>
internal sealed record RomSource(
    string Path,
    int? Address,
    AssemblyDialect? Dialect,
    int? Size = null,
    IReadOnlyDictionary<string, long>? Defines = null,
    ProjectCpu? Cpu = null,
    int? Place = null);
