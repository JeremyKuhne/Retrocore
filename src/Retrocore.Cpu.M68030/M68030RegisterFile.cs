// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68030;

/// <summary>
///  D0-D7 then A0-A7, A7 being the active stack pointer.
/// </summary>
[InlineArray(16)]
internal struct M68030RegisterFile
{
    private uint _register;
}
