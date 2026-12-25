// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information


namespace Retrocore.Hosting;

/// <summary>
///  What the debugger looks at in an 8086 instruction to follow calls: its opcode, its second byte and, for one that
///  can push a return address, its length.
/// </summary>
/// <param name="Opcode">The opcode, after any prefixes.</param>
/// <param name="Operand">The byte after it, which is mod reg r/m in many.</param>
/// <param name="Prefixes">The bytes of its prefixes.</param>
internal readonly record struct I8086Instruction(byte Opcode, byte Operand, int Prefixes)
{
    // As many prefixes as are looked past. There is no limit to them, but more than one of each is of no use.
    private const int MostPrefixes = 4;

    /// <summary>
    ///  Reads the instruction at an address.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="segment">Its code segment.</param>
    /// <param name="offset">Its offset, where its prefixes begin.</param>
    /// <returns>The instruction.</returns>
    internal static I8086Instruction At(IDebugMemory memory, ushort segment, ushort offset) =>
        At(memory, (uint)segment << 4, I8086Frames.AddressMask, offset);

    /// <summary>
    ///  Reads the instruction at an address of a code segment with another base than its selector's, as an 80286's in
    ///  protected mode has.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="codeBase">The code segment's first address.</param>
    /// <param name="mask">The mask of the address lines.</param>
    /// <param name="offset">The instruction's offset, where its prefixes begin.</param>
    /// <returns>The instruction.</returns>
    internal static I8086Instruction At(IDebugMemory memory, uint codeBase, uint mask, ushort offset)
    {
        int prefixes = 0;
        byte opcode = Next(0);
        while (prefixes < MostPrefixes && IsPrefix(opcode)) { opcode = Next(++prefixes); }
        return new(opcode, Next(prefixes + 1), prefixes);

        byte Next(int index) => memory.Peek((codeBase + (ushort)(offset + index)) & mask);
    }

    /// <summary>
    ///  Gets whether this is a call within its segment.
    /// </summary>
    internal bool IsNearCall => Opcode == 0xE8 || (Opcode == 0xFF && Extension == 2);

    /// <summary>
    ///  Gets whether this is a call to a segment that it names.
    /// </summary>
    internal bool IsFarCall => Opcode == 0x9A || (Opcode == 0xFF && Extension == 3);

    /// <summary>
    ///  Gets whether this is <c>INT</c> with an interrupt's number, by which programs call the system.
    /// </summary>
    internal bool IsSoftwareInterrupt => Opcode == 0xCD;

    /// <summary>
    ///  Gets whether this can interrupt itself: <c>INT3</c>, <c>INTO</c>, a division and <c>AAM</c>.
    /// </summary>
    internal bool CanInterrupt => Opcode is 0xCC or 0xCE or 0xD4 || (Opcode is 0xF6 or 0xF7 && Extension is 6 or 7);

    /// <summary>
    ///  Gets whether this puts a new address in SP, and doesn't push, pop or add to it.
    /// </summary>
    internal bool LoadsStackPointer => Opcode switch
    {
        // MOV SP,imm, POP SP and XCHG AX,SP.
        0xBC or 0x5C or 0x94 => true,
        // MOV or LEA to SP.
        0x8B or 0x8D => Extension == 4,
        // MOV from a register or an immediate, or AND.
        0x89 or 0x21 or 0xC7 => IsStackPointer,
        0x81 or 0x83 => IsStackPointer && Extension == 4,
        0x87 => Extension == 4 || IsStackPointer,
        _ => false
    };

    /// <summary>
    ///  Gets the bytes of an instruction that can push a return address, prefixes included.
    /// </summary>
    internal int Length => Prefixes + Opcode switch
    {
        0xCC or 0xCE => 1,
        0xCD or 0xD4 => 2,
        0xE8 => 3,
        0x9A => 5,
        _ => 2 + DisplacementLength
    };

    // The reg field, which selects among the instructions of an opcode, and here is SP when it is 4 in a word one.
    private int Extension => (Operand >> 3) & 7;

    private bool IsStackPointer => (Operand & 0xC7) == 0xC4;

    private int DisplacementLength => (Operand >> 6) switch
    {
        0 => (Operand & 7) == 6 ? 2 : 0,
        1 => 1,
        2 => 2,
        _ => 0
    };

    // ES, CS, SS, DS, and LOCK, which $F1 is too, REPNE and REP.
    private static bool IsPrefix(byte value) => (value & 0xE7) == 0x26 || (value & 0xFC) == 0xF0;
}
