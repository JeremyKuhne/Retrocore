// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    /// <summary>
    ///  Memory and immediate forms, named as in the instruction-set description.
    /// </summary>
    private enum MemoryAddressing : byte
    {
        /// <summary>
        ///  An inline accumulator-width operand.
        /// </summary>
        ImmediateM,

        /// <summary>
        ///  An inline index-width operand.
        /// </summary>
        ImmediateX,

        /// <summary>
        ///  A word offset in DBR.
        /// </summary>
        Absolute,

        /// <summary>
        ///  A word data-bank base indexed by X.
        /// </summary>
        AbsoluteIndexedX,

        /// <summary>
        ///  A word data-bank base indexed by Y.
        /// </summary>
        AbsoluteIndexedY,

        /// <summary>
        ///  A complete 24-bit operand address.
        /// </summary>
        AbsoluteLong,

        /// <summary>
        ///  A complete 24-bit base indexed by X.
        /// </summary>
        AbsoluteLongIndexedX,

        /// <summary>
        ///  A byte added to D in bank zero.
        /// </summary>
        DirectPage,

        /// <summary>
        ///  A direct-page location indexed by X.
        /// </summary>
        DirectPageIndexedX,

        /// <summary>
        ///  A direct-page location indexed by Y.
        /// </summary>
        DirectPageIndexedY,

        /// <summary>
        ///  A direct-page pointer naming a word offset in DBR.
        /// </summary>
        DirectPageIndirect,

        /// <summary>
        ///  A direct-page pointer selected by X, naming a word offset in DBR.
        /// </summary>
        DirectPageIndexedIndirect,

        /// <summary>
        ///  A direct-page pointer naming a data-bank base indexed by Y.
        /// </summary>
        DirectPageIndirectIndexedY,

        /// <summary>
        ///  A direct-page pointer to a full bus address.
        /// </summary>
        DirectPageIndirectLong,

        /// <summary>
        ///  A direct-page pointer to a full bus address indexed by Y.
        /// </summary>
        DirectPageIndirectLongIndexedY,

        /// <summary>
        ///  A byte added to S in bank zero.
        /// </summary>
        StackRelative,

        /// <summary>
        ///  A stack-relative pointer naming a data-bank base indexed by Y.
        /// </summary>
        StackRelativeIndirectIndexedY,

        /// <summary>
        ///  The accumulator is the operand and destination; no data transfer occurs.
        /// </summary>
        Accumulator
    }
}
