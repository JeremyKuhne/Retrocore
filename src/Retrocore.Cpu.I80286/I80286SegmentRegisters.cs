// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  ES, CS, SS and DS, as instructions number them.
/// </summary>
[InlineArray(4)]
internal struct I80286SegmentRegisters
{
    private I80286SegmentRegister _first;
}
