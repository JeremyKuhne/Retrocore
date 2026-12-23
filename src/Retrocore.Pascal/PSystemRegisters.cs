// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal;

/// <summary>
///  The registers of a IV.0 p-machine before a p-code.
/// </summary>
/// <param name="Environment">EREC, the running segment's environment record.</param>
/// <param name="Procedure">CURPROC, the running procedure's number.</param>
/// <param name="Segment">Where the running segment starts.</param>
/// <param name="Code">IPC, the p-code about to run.</param>
/// <param name="Mark">MP, the running procedure's mark stack control word.</param>
/// <param name="Stack">SP, the word on top of the stack.</param>
/// <param name="Base">BASE, the segment's global data.</param>
public sealed record PSystemRegisters(
    ushort Environment,
    int Procedure,
    PascalPointer Segment,
    PascalPointer Code,
    PascalPointer Mark,
    PascalPointer Stack,
    PascalPointer Base);
