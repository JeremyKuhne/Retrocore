// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal;

/// <summary>
///  A procedure running on the p-machine: the top one, or a caller waiting for the call it made to return.
/// </summary>
/// <param name="Segment">
///  Where its segment's last word (the segment number and procedure count) is, or its first in the p-System's IV.0.
/// </param>
/// <param name="SegmentNumber">
///  Its segment's number, or 0 in IV.0, whose programs number segments each their way.
/// </param>
/// <param name="Procedure">Its procedure number.</param>
/// <param name="LexicalLevel">Its nesting, or 0 in IV.0, whose code doesn't say.</param>
/// <param name="JumpTable">Its attributes, JTAB, or IV.0's Data_Size.</param>
/// <param name="Code">
///  Its IPC: for the top procedure the p-code about to run, and for a caller the p-code after its call.
/// </param>
/// <param name="Entry">Where its code starts.</param>
/// <param name="Offset">Its IPC's offset from its entry, as a compiler listing counts.</param>
/// <param name="Mark">Its mark stack control word (MSCW), MP; its locals follow it.</param>
/// <param name="Words">How many words of parameters and locals it has.</param>
public sealed record PascalFrame(
    PascalPointer Segment,
    int SegmentNumber,
    int Procedure,
    int LexicalLevel,
    PascalPointer JumpTable,
    PascalPointer Code,
    PascalPointer Entry,
    int Offset,
    PascalPointer Mark,
    int Words)
{
    /// <summary>
    ///  Gets the size of its mark stack control word. Apple Pascal's 12 bytes are the static and dynamic links, the
    ///  caller's JTAB, SEG and IPC, the 6502's stack pointer and, on the Apple III, the caller's code X-byte.
    /// </summary>
    public int MarkSize { get; init; } = 12;

    /// <summary>
    ///  Gets the address of its segment's environment record (E_Rec) in the p-System's version IV.0, or 0.
    /// </summary>
    public ushort Environment { get; init; }

    /// <summary>
    ///  Gets whether its segment is in memory. The p-System's version IV.0 can take a caller's out until the call
    ///  returns, when where the procedure starts isn't known, and <see cref="Offset"/> counts from the segment.
    /// </summary>
    public bool InMemory { get; init; } = true;

    /// <summary>
    ///  Gets the size in words of its local variables, which in the p-System's version IV.0 its parameters follow,
    ///  or 0 for Apple Pascal's, whose <see cref="Words"/> have both.
    /// </summary>
    public int Locals { get; init; }

    /// <summary>
    ///  Gets the number of a variable's first word, as <c>LDL</c> numbers it from 1.
    /// </summary>
    /// <param name="variable">The variable.</param>
    /// <returns>The number.</returns>
    public int NumberOf(PascalVariable variable)
    {
        ArgumentNullException.ThrowIfNull(variable);
        return variable.IsArgument ? Locals + variable.Word : variable.Word;
    }

    /// <summary>
    ///  Gets where a local or parameter is, as <c>LDL</c> numbers it from 1.
    /// </summary>
    /// <param name="number">The number.</param>
    /// <returns>Its address.</returns>
    public PascalPointer Local(int number) => Mark.Plus(MarkSize - 2 + (number * 2));
}
