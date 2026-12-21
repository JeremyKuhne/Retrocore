// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M6809;

/// <summary>
///  The processor's internal latch: state no instruction names, which later instructions still see. Instructions set
///  it only as a side effect; a test that starts the processor in a recorded state can set it directly.
/// </summary>
public struct M6809Latches
{
    /// <summary>
    ///  Gets or sets whether NMI edge detection is armed: an instruction that writes S (a load, TFR or EXG, or an
    ///  indexed auto-increment or decrement of S) arms it, as do PSHS and PULS even with no registers; reset clears it.
    /// </summary>
    public bool NmiArmed { readonly get; set; }
}
