// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A register of a <see cref="DebugChip"/>, or a value the chip keeps that no register reads back, as the chip holds
///  it now.
/// </summary>
/// <param name="Name">Its name, such as <c>$DC04 Timer A</c>.</param>
/// <param name="Value">Its value and what it means, such as <c>$4025, latch $4025, running</c>.</param>
/// <param name="Address">
///  Its address, for Open in Retrocore Memory, in the chip's <see cref="DebugChip.Bank"/>; null for a value no address
///  reads.
/// </param>
internal readonly record struct DebugChipRegister(string Name, string Value, ushort? Address = null);
