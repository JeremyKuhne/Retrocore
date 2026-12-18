// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Tms9900;

/// <summary>
///  The TMS 9900's Communications Register Unit (CRU) interface: CRUIN, CRUOUT and CRUCLK with the bit address on
///  A3-A14 (TMS 9900 Microprocessor Data Manual, May 1976, §2.3-2.6 and §2.9.3).
/// </summary>
/// <remarks>
///  <para>
///   A bit address is the 12-bit value on A3-A14, 0 to 4,095: the base, half of the software address a program
///   keeps in workspace register 12, plus a single-bit instruction's displacement or a multiple-bit one's bit
///   index. <c>LDCR</c> and <c>STCR</c> move their bits one at a time, lowest address first.
///  </para>
///  <para>
///   The external instructions pulse CRUCLK with a code on A0-A2 instead of a bit address; a system that decodes
///   CRUCLK without A0-A2, as the TI-99/4A does, sees them as CRU writes, which
///   <see cref="External(Tms9900ExternalInstruction)"/> leaves to the implementation to model.
///  </para>
/// </remarks>
public interface ITms9900CruBus
{
    /// <summary>
    ///  Samples CRUIN for a bit, for <c>TB</c> and <c>STCR</c>.
    /// </summary>
    /// <param name="bitAddress">The bit address, 0 to 4,095.</param>
    /// <returns>The bit's level.</returns>
    bool ReadCru(ushort bitAddress);

    /// <summary>
    ///  Puts a bit on CRUOUT and pulses CRUCLK, for <c>SBO</c>, <c>SBZ</c> and <c>LDCR</c>.
    /// </summary>
    /// <param name="bitAddress">The bit address, 0 to 4,095.</param>
    /// <param name="value">The bit.</param>
    void WriteCru(ushort bitAddress, bool value);

    /// <summary>
    ///  Pulses CRUCLK with an external instruction's code on A0-A2.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    void External(Tms9900ExternalInstruction instruction);
}
