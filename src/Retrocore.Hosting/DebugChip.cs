// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A chip whose registers the Variables view lists under Chips, such as the 64's VIC-II, SID and CIAs.
/// </summary>
/// <param name="Name">The chip, such as <c>CIA 1</c>.</param>
/// <param name="Summary">What it is doing now, in a few words, shown beside its name.</param>
/// <param name="Registers">Reads its registers now, without side effects.</param>
/// <param name="Bank">
///  The bank its registers' addresses open in Retrocore Memory, which reads them whatever the CPU has mapped there,
///  such as the 64's <c>io</c>; null for the CPU's view.
/// </param>
internal sealed record DebugChip(
    string Name,
    Func<string> Summary,
    Func<IReadOnlyList<DebugChipRegister>> Registers,
    DebugMemoryBank? Bank = null);
