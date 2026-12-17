// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    /// <summary>
    ///  Operations that share memory address resolution and width-dependent transfers.
    /// </summary>
    private enum MemoryOperation : byte
    {
        /// <summary>
        ///  The opcode uses its own sequence.
        /// </summary>
        None,

        /// <summary>
        ///  Loads the accumulator.
        /// </summary>
        Lda,

        /// <summary>
        ///  Loads X.
        /// </summary>
        Ldx,

        /// <summary>
        ///  Loads Y.
        /// </summary>
        Ldy,

        /// <summary>
        ///  Stores the accumulator.
        /// </summary>
        Sta,

        /// <summary>
        ///  Stores X.
        /// </summary>
        Stx,

        /// <summary>
        ///  Stores Y.
        /// </summary>
        Sty,

        /// <summary>
        ///  Stores zero at the accumulator width.
        /// </summary>
        Stz,

        /// <summary>
        ///  Adds the operand and carry to the accumulator.
        /// </summary>
        Adc,

        /// <summary>
        ///  Subtracts the operand and inverted carry from the accumulator.
        /// </summary>
        Sbc,

        /// <summary>
        ///  Computes logical AND with the accumulator.
        /// </summary>
        And,

        /// <summary>
        ///  Computes logical OR with the accumulator.
        /// </summary>
        Ora,

        /// <summary>
        ///  Computes exclusive OR with the accumulator.
        /// </summary>
        Eor,

        /// <summary>
        ///  Compares against the accumulator.
        /// </summary>
        Cmp,

        /// <summary>
        ///  Compares against X.
        /// </summary>
        Cpx,

        /// <summary>
        ///  Compares against Y.
        /// </summary>
        Cpy,

        /// <summary>
        ///  Tests accumulator bits against the operand.
        /// </summary>
        Bit,

        /// <summary>
        ///  Shifts left, copying the top bit into carry.
        /// </summary>
        Asl,

        /// <summary>
        ///  Shifts right, copying the low bit into carry.
        /// </summary>
        Lsr,

        /// <summary>
        ///  Rotates left through carry.
        /// </summary>
        Rol,

        /// <summary>
        ///  Rotates right through carry.
        /// </summary>
        Ror,

        /// <summary>
        ///  Increments the operand.
        /// </summary>
        Inc,

        /// <summary>
        ///  Decrements the operand.
        /// </summary>
        Dec,

        /// <summary>
        ///  Tests and sets the bits named by the accumulator.
        /// </summary>
        Tsb,

        /// <summary>
        ///  Tests and clears the bits named by the accumulator.
        /// </summary>
        Trb
    }
}
