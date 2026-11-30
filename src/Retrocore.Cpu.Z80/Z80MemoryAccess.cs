// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Z80;

/// <summary>
///  A memory access the Z80 makes in a machine cycle, as its M1, MREQ, RD and WR lines show it.
/// </summary>
public enum Z80MemoryAccess : byte
{
    /// <summary>
    ///  No memory access: an I/O cycle, an interrupt acknowledge, an internal cycle or no cycle.
    /// </summary>
    None,

    /// <summary>
    ///  An M1 opcode fetch, M1 with MREQ and RD, including a halted processor's and an NMI's ignored fetch.
    /// </summary>
    OpcodeFetch,

    /// <summary>
    ///  A memory read other than an opcode fetch, MREQ with RD.
    /// </summary>
    Read,

    /// <summary>
    ///  A memory write, MREQ with WR.
    /// </summary>
    Write
}
