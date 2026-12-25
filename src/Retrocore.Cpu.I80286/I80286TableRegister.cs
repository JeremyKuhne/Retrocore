// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  GDTR or IDTR: where a descriptor table is.
/// </summary>
/// <param name="Base">The table's 24-bit physical address.</param>
/// <param name="Limit">The offset of its last byte.</param>
public readonly record struct I80286TableRegister(uint Base, ushort Limit);
