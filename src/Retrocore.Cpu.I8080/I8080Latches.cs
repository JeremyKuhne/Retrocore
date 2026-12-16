// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8080;

/// <summary>
///  The 8080's internal latch: state no instruction names, which the next instruction still sees. Instructions set
///  it only as a side effect; a test that starts the processor in a recorded state can set it directly.
/// </summary>
public struct I8080Latches
{
    /// <summary>
    ///  Gets or sets whether the last instruction was <c>EI</c>, which holds off interrupts for one instruction.
    /// </summary>
    public bool AfterEnable { get; set; }
}
