// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.Tms9900;

/// <summary>
///  The TMS 9900's sideband for one memory cycle.
/// </summary>
/// <remarks>
///  <para>
///   With an <see cref="ISignaledBus{TAddress, TData, TAccess}"/> of <c>&lt;ushort, ushort, Tms9900BusAccess&gt;</c>,
///   the address is the even address on A0-A14 (the TMS 9900 has no A15) and the value is the whole 16-bit word, the
///   even byte in its most significant half. The processor reads and writes only words: a byte instruction reads the
///   word, changes one byte and writes the word back. A response's wait clocks are the wait states READY adds to the
///   cycle (TMS 9900 Microprocessor Data Manual, May 1976, §2.9.1 and §3.6).
///  </para>
/// </remarks>
[Flags]
public enum Tms9900BusAccess : byte
{
    /// <summary>
    ///  A data read or write.
    /// </summary>
    None = 0,

    /// <summary>
    ///  IAQ: the read fetches an instruction's first word (data manual Table 2). Operand words that follow an
    ///  instruction, and the word <c>X</c> executes, are read without it.
    /// </summary>
    InstructionAcquisition = 1 << 0,

    /// <summary>
    ///  The read is of an instruction's destination, before the instruction writes it, which the TMS 9900 does for
    ///  byte and word instructions alike (TI-99/4A Console and Peripheral Expansion System Technical Data, B.1.2.1).
    ///  Memory-mapped devices see it as an ordinary read, so it is marked for buses that want to tell it apart.
    ///  <c>ABS</c> of a value that is not negative and <c>DIV</c> that overflows read the destination this way and
    ///  then write nothing.
    /// </summary>
    ReadBeforeWrite = 1 << 1,

    /// <summary>
    ///  The cycle is for a byte operand at the word's even address, its most significant byte. The word moves all the
    ///  same, and a write puts the odd byte back as it was read, so it is marked only for a debugger's sake.
    /// </summary>
    EvenByte = 1 << 2,

    /// <summary>
    ///  The cycle is for a byte operand at the word's odd address, as <see cref="EvenByte"/>.
    /// </summary>
    OddByte = 1 << 3
}
