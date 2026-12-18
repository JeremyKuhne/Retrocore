// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Assembler;

internal partial struct LayoutStatement
{
    /// <summary>
    ///  Which optional values are present.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   One shared field holds the layout flags instead of padding each optional value to its own alignment.
    ///  </para>
    /// </remarks>
    [Flags]
    private enum LayoutValues : ushort
    {
        /// <summary>
        ///  No optional value is present.
        /// </summary>
        None = 0,

        /// <summary>
        ///  The operand syntax allows a narrow (zero-page) alternative to the classified wide form.
        /// </summary>
        NarrowForm = 1,

        /// <summary>
        ///  The instruction has a resolved encoding.
        /// </summary>
        Encoding = 2,

        /// <summary>
        ///  The layout expression's value was fixed by its text alone.
        /// </summary>
        LiteralValue = 4,

        /// <summary>
        ///  A width prefix or suffix requires the absolute form of an address operand.
        /// </summary>
        ForcesAbsolute = 8,

        /// <summary>
        ///  A z: prefix requires zero-page addressing.
        /// </summary>
        ForcesZeroPage = 16,

        /// <summary>
        ///  Address width is fixed by the first layout pass.
        /// </summary>
        SourceOrder = 32,

        /// <summary>
        ///  The statement is in BSS or a dummy region.
        /// </summary>
        NoOutput = 64,

        /// <summary>
        ///  The statement belongs to a dummy region rather than BSS.
        /// </summary>
        IsDummy = 128,

        /// <summary>
        ///  An l: prefix requires the long address form.
        /// </summary>
        ForcesLong = 256,

        /// <summary>
        ///  A cached literal layout value is a qualified linear address.
        /// </summary>
        QualifiedLiteral = 512,

        /// <summary>
        ///  An eight-bit accumulator immediate was asserted.
        /// </summary>
        AccumulatorByte = 1024,

        /// <summary>
        ///  A sixteen-bit accumulator immediate was asserted.
        /// </summary>
        AccumulatorWord = 2048,

        /// <summary>
        ///  An eight-bit index immediate was asserted.
        /// </summary>
        IndexByte = 4096,

        /// <summary>
        ///  A sixteen-bit index immediate was asserted.
        /// </summary>
        IndexWord = 8192,

        /// <summary>
        ///  The dialect keeps only the low bits of an immediate at its asserted width.
        /// </summary>
        TruncatesImmediate = 16384
    }
}
