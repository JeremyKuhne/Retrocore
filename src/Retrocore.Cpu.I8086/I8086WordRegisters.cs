// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

/// <summary>
///  AX, CX, DX, BX, SP, BP, SI and DI, as instructions number them.
/// </summary>
[InlineArray(8)]
internal struct I8086WordRegisters
{
    private ushort _first;
}
