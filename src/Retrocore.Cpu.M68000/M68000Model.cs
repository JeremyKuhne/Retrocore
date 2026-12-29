// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M68000;

/// <summary>
///  A processor <see cref="M68000Processor{TBus}"/> can be: the 68000, or the 68008 with its 8-bit bus.
/// </summary>
public enum M68000Model
{
    /// <summary>
    ///  The 68000, which moves a word in one bus cycle.
    /// </summary>
    M68000,

    /// <summary>
    ///  The 68008, which has 8 data lines and moves a word in two bus cycles, the byte at the even address first.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It runs the same instructions with the same internal clocks, and only its bus differs: the M68000 User's
    ///   Manual describes the bus in section 4 and gives the times of its instructions in section 7, with some
    ///   misprints. Each cycle is a byte's, which the bus sees as the 68000's byte cycles: the even address and a
    ///   strobe, the upper one where A0 is low and the lower one where it is high.
    ///   <see cref="M68000BusAccess.ByteAddress"/> gives the address on the pins, and the byte goes on the strobe's
    ///   half of the data, or both.
    ///  </para>
    ///  <para>
    ///   What the packages leave out is the machine's to apply. The 48-pin one has 20 address lines and the 52-pin
    ///   one 22; and the 48-pin one joins IPL0 with IPL2, so <see cref="M68000Processor{TBus}.InterruptLevel"/> is only ever 0,
    ///   2, 5 or 7 there (section 3.5).
    ///  </para>
    /// </remarks>
    M68008
}
