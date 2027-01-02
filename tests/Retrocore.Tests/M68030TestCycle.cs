// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M68030;

namespace Retrocore.Tests;

/// <summary>
///  One cycle on the 68030's bus.
/// </summary>
/// <param name="Address">The address.</param>
/// <param name="Access">The sideband.</param>
/// <param name="Value">The data bus.</param>
/// <param name="IsWrite">Whether the processor wrote.</param>
internal readonly record struct M68030TestCycle(uint Address, M68030BusAccess Access, uint Value, bool IsWrite);
