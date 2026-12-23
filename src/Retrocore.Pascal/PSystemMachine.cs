// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal;

/// <summary>
///  Reads the state of the UCSD p-System's version IV.0 before a p-code, on a processor whose words have the high
///  byte first: the running procedure and the chain of its callers.
/// </summary>
/// <remarks>
///  <para>
///   From the p-System's Internal Architecture guide, chapters 2 and 3. A code segment starts with the offset, in
///   words, of its procedure dictionary, whose first word is the number of procedures and whose words below that one
///   are the offsets, in words, of each procedure's Data_Size. The procedure's code follows that word, and the word
///   before it, Exit_IC, is the offset in bytes of the code that returns.
///  </para>
///  <para>
///   A call leaves the parameters on the stack, takes Data_Size words for the locals, and builds a mark stack control
///   word (MSCW) below them, of five words: the static and dynamic links, the caller's IPC from the start of its
///   segment, the caller's environment record (E_Rec) and the caller's procedure number, negative when the caller is to
///   go on at its Exit_IC in place of that IPC. An E_Rec has the address of the segment's global data, of its vector of
///   E_Recs and of its Segment Information Block. A native procedure, whose Data_Size is negative, has no MSCW.
///  </para>
/// </remarks>
/// <param name="memory">The memory; bank 0 has the stack and the records.</param>
/// <param name="locate">Finds where an E_Rec's segment is, or null when it isn't in memory.</param>
public sealed class PSystemMachine(IPascalMemory memory, Func<ushort, PascalPointer?> locate)
{
    /// <summary>
    ///  The size of a mark stack control word.
    /// </summary>
    public const int MarkSize = 10;

    private const int MaximumFrames = 64;

    /// <summary>
    ///  Reads a word.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="pointer">Where it is.</param>
    /// <returns>The word, most significant byte first.</returns>
    public static ushort Word(IPascalMemory memory, PascalPointer pointer)
    {
        ArgumentNullException.ThrowIfNull(memory);
        PascalPointer low = pointer.Plus(1);
        return (ushort)((memory.Read(pointer.Address, pointer.Bank) << 8) | memory.Read(low.Address, low.Bank));
    }

    /// <summary>
    ///  Reads the running procedure.
    /// </summary>
    /// <param name="registers">The registers.</param>
    /// <returns>The procedure, or null when the registers do not make sense.</returns>
    public PascalFrame? Top(PSystemRegisters registers)
    {
        ArgumentNullException.ThrowIfNull(registers);
        return Frame(registers.Segment, registers.Procedure, registers.Code, registers.Mark, registers.Environment);
    }

    /// <summary>
    ///  Reads the running procedure and its callers.
    /// </summary>
    /// <param name="registers">The registers.</param>
    /// <returns>The frames, the running procedure first; empty when the registers do not make sense.</returns>
    public IReadOnlyList<PascalFrame> Frames(PSystemRegisters registers)
    {
        ArgumentNullException.ThrowIfNull(registers);
        List<PascalFrame> frames = [];
        PascalFrame? frame = Top(registers);
        while (frame is not null && frames.Count < MaximumFrames)
        {
            frames.Add(frame);
            PascalPointer mark = frame.Mark;
            PascalPointer caller = new(Word(mark, 2), mark.Bank);

            // The stack grows down, so a caller's MSCW is higher.
            if (caller.Address <= mark.Address) { break; }

            ushort offset = Word(mark, 4);
            ushort environment = Word(mark, 6);
            int stored = (short)Word(mark, 8);
            int procedure = Math.Abs(stored);
            if (environment == 0 || procedure is 0 or > 255) { break; }

            frame = locate(environment) is { } segment
                ? Frame(segment, procedure, stored > 0 ? segment.Plus(offset) : null, caller, environment)
                : new PascalFrame(
                    Segment: default,
                    SegmentNumber: 0,
                    procedure,
                    LexicalLevel: 0,
                    JumpTable: default,
                    Code: default,
                    Entry: default,
                    offset,
                    caller,
                    Words: 0)
                {
                    MarkSize = MarkSize,
                    Environment = environment,
                    InMemory = false
                };
        }

        return frames;
    }

    // Reads the frame of a procedure at an IPC, or, given none, at its Exit_IC. Null when they do not make sense.
    private PascalFrame? Frame(
        PascalPointer segment,
        int procedure,
        PascalPointer? ipc,
        PascalPointer mark,
        ushort environment)
    {
        int dictionary = Word(segment, 0) * 2;
        int count = Word(segment, dictionary);
        if (dictionary == 0 || procedure < 1 || procedure > count || procedure * 2 >= dictionary) { return null; }

        int attributes = Word(segment, dictionary - (procedure * 2)) * 2;
        if (attributes < 2) { return null; }

        PascalPointer code = ipc ?? segment.Plus(Word(segment, attributes - 2));
        int offset = (ushort)(code.Address - segment.Address);
        if (offset < attributes + 2 || offset >= dictionary) { return null; }

        // The code that returns drops the locals and the parameters, whose number is nowhere else.
        int locals = (short)Word(segment, attributes);
        int words = Math.Max(locals, 0);
        if (locals >= 0
            && PSystemPcode.Decode(at => Byte(segment, at), Word(segment, attributes - 2)) is { } exit
            && exit.Opcode.Mnemonic == "RPU")
        {
            words = Math.Max(words, exit.Operands[0]);
        }

        PascalPointer entry = segment.Plus(attributes + 2);
        return new PascalFrame(
            segment,
            SegmentNumber: 0,
            procedure,
            LexicalLevel: 0,
            segment.Plus(attributes),
            code,
            entry,
            (ushort)(code.Address - entry.Address),
            mark,
            words)
        {
            MarkSize = MarkSize,
            Environment = environment,
            Locals = Math.Max(locals, 0)
        };
    }

    private byte Byte(PascalPointer pointer, int offset)
    {
        PascalPointer at = pointer.Plus(offset);
        return memory.Read(at.Address, at.Bank);
    }

    private ushort Word(PascalPointer pointer, int offset) => Word(memory, pointer.Plus(offset));
}
