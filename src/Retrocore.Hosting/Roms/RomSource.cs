// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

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
internal sealed record RomSource(string Path, int? Address, AssemblyDialect? Dialect);
