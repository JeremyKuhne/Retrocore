// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Tms9900;

/// <summary>
///  The TMS 9900's external instructions, each valued as the code it puts on A0-A2 (A0 the most significant bit)
///  with a CRUCLK pulse (TMS 9900 Microprocessor Data Manual, May 1976, §2.6 and §3.5.13).
/// </summary>
public enum Tms9900ExternalInstruction : byte
{
    /// <summary>
    ///  <c>IDLE</c> (A0-A2 = LHL), which also suspends execution until an interrupt, LOAD or RESET, repeating the code
    ///  and the pulse while it waits.
    /// </summary>
    Idle = 0b010,

    /// <summary>
    ///  <c>RSET</c> (LHH), which also clears the interrupt mask.
    /// </summary>
    Reset = 0b011,

    /// <summary>
    ///  <c>CKON</c> (HLH), user defined.
    /// </summary>
    ClockOn = 0b101,

    /// <summary>
    ///  <c>CKOF</c> (HHL), user defined.
    /// </summary>
    ClockOff = 0b110,

    /// <summary>
    ///  <c>LREX</c> (HHH), user defined.
    /// </summary>
    LoadOrRestart = 0b111
}
