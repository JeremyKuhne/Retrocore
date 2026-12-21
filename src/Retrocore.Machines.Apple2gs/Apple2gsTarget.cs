// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  What an address reaches under the current memory map.
/// </summary>
/// <param name="Area">The area.</param>
/// <param name="Offset">The place in the area's memory: the fast RAM, the slow RAM or the ROM image.</param>
/// <param name="Slow">Whether the Mega II takes part, so the access takes one of its cycles at either speed.</param>
/// <param name="InSlotSpace">
///  Whether the address is in the slots' ROM space, whose accesses the Mega II follows.
/// </param>
internal readonly record struct Apple2gsTarget(
    Apple2gsMemoryArea Area, int Offset, bool Slow, bool InSlotSpace = false);