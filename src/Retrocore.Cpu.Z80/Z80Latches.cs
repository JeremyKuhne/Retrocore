// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Z80;

/// <summary>
///  The Z80's internal latches: state no instruction names, which later instructions still see. Instructions set
///  them only as a side effect; a test that starts the processor in a recorded state can set them directly.
/// </summary>
public struct Z80Latches
{
    /// <summary>
    ///  Gets or sets MEMPTR (WZ), the internal address register whose high byte shows in some undocumented flags.
    /// </summary>
    public ushort WZ { get; set; }

    /// <summary>
    ///  Gets or sets Q: the flags the last instruction wrote, or zero when it wrote none. <c>SCF</c> and
    ///  <c>CCF</c> take their undocumented flags from it.
    /// </summary>
    public byte Q { get; set; }

    /// <summary>
    ///  Gets or sets whether the last instruction was <c>EI</c>, which holds off a maskable interrupt for one
    ///  more instruction.
    /// </summary>
    public bool AfterEnable { get; set; }

    /// <summary>
    ///  Gets or sets whether the last instruction was <c>LD A,I</c> or <c>LD A,R</c>; an interrupt accepted
    ///  right after it clears the parity flag those set from IFF2.
    /// </summary>
    public bool AfterLoadInterrupt { get; set; }
}
