// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

// The program in memory and in the files that SAVE writes, which are the same bytes: each line's length, number, tokens
// and a zero, and a length of zero after the last.
internal sealed partial class LocomotiveBasicDialect
{
    // LOAD keeps this much free above a program.
    private const int SpareRoom = 0x80;

    // Where the first line is, unless another ROM's workspace is below it.
    private const int ProgramStart = 0x0170;

    // A line's length and its number.
    private const int HeaderSize = 4;

    // A line's number in a line, or its place.
    private const int LineNumberSize = 3;

    // The type that every name has until DEFINT and the like: a real.
    private const byte RealType = LocomotiveNumber.Size;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A program that runs has its variables' and lines' places in its text.
    ///  </para>
    /// </remarks>
    internal override bool RewritesLines => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The current line is where its number is, and 0 for a line that was typed.
    ///  </para>
    /// </remarks>
    public override bool InDirectMode(IBasicMemory memory) => BasicProgram.Word(memory, Layout.CurrentLine) == 0;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The end is after the zeros that follow the last line.
    ///  </para>
    /// </remarks>
    internal override (int Start, int End) ProgramBounds(IBasicMemory memory) =>
        (BasicProgram.Word(memory, Layout.ProgramBase) + 1, BasicProgram.Word(memory, Layout.ProgramEnd));

    /// <inheritdoc/>
    internal override int WriteLimit(IBasicMemory memory) => BasicProgram.Word(memory, Layout.StringTop) + 1 - SpareRoom;

    /// <summary>
    ///  Reads the program in a machine's memory.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <returns>The program.</returns>
    /// <exception cref="InvalidDataException">The pointers or a line's length do not describe a program.</exception>
    internal BasicProgram Read(IBasicMemory memory)
    {
        (int start, int end) = ProgramBounds(memory);
        if (start <= 1 || end < start + 2)
        {
            throw new InvalidDataException($"BASIC is not set up: its program is at ${start:X4} and ends at ${end:X4}.");
        }

        byte[] bytes = new byte[end - start];
        for (int index = 0; index < bytes.Length; index++) { bytes[index] = memory.Read(start + index); }
        return FromImage(bytes, start);
    }

    /// <summary>
    ///  Reads a program as it is in memory, and as SAVE writes it.
    /// </summary>
    /// <param name="bytes">The lines, and what is after them if there is anything.</param>
    /// <param name="start">Where the first line was in memory.</param>
    /// <returns>The program.</returns>
    /// <exception cref="InvalidDataException">A line isn't one, or the bytes end before the program does.</exception>
    internal BasicProgram FromImage(ReadOnlySpan<byte> bytes, int start = ProgramStart)
    {
        List<BasicLine> lines = [];
        int at = 0;
        while (true)
        {
            if (at + 2 > bytes.Length)
            {
                throw new InvalidDataException("The program ends before the zeros that end it.");
            }

            int length = Word(bytes, at);
            if (length == 0) { return new BasicProgram(this, lines); }
            if (length <= HeaderSize || at + length > bytes.Length || bytes[at + length - 1] != 0)
            {
                throw new InvalidDataException($"There is no line of Locomotive BASIC at offset {at}.");
            }

            byte[] tokens = bytes[(at + HeaderSize)..(at + length - 1)].ToArray();
            if (TerminatorIn(tokens) >= 0)
            {
                throw new InvalidDataException($"The line at offset {at} ends before its length says.");
            }

            Restore(tokens, bytes, start);
            lines.Add(new(Word(bytes, at + 2), tokens));
            at += length;
        }
    }

    /// <summary>
    ///  Gets a program as it is in memory before it runs, and as SAVE writes it.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <returns>The lines' bytes, and the zeros after them.</returns>
    internal static byte[] Image(BasicProgram program)
    {
        List<byte> bytes = [];
        foreach (BasicLine line in program.Lines)
        {
            int length = HeaderSize + line.Tokens.Length + 1;
            bytes.AddRange([(byte)length, (byte)(length >> 8), (byte)line.Number, (byte)(line.Number >> 8)]);
            bytes.AddRange(line.Tokens.Span);
            bytes.Add(0);
        }

        bytes.AddRange([0, 0]);
        return [.. bytes];
    }

    /// <summary>
    ///  Writes a program into memory in place of the one that is there, without variables, as LOAD does.
    /// </summary>
    /// <param name="program">The program.</param>
    /// <param name="memory">The memory.</param>
    /// <exception cref="InvalidOperationException">There is no room for it, or BASIC isn't set up.</exception>
    internal void Write(BasicProgram program, IBasicMemory memory)
    {
        int start = ProgramBounds(memory).Start;
        byte[] image = Image(program);
        int end = start + image.Length;
        int limit = WriteLimit(memory);
        if (start <= 1 || end > limit)
        {
            throw new InvalidOperationException(
                $"Memory full: the program needs {image.Length} bytes from ${start:X4}, but BASIC has room up to ${limit:X4}.");
        }

        for (int index = 0; index < image.Length; index++) { memory.Write(start + index, image[index]); }
        BasicProgram.WriteWord(memory, Layout.ProgramEnd, end);
        Clear(memory);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As the ROM does after LOAD: no variables, strings, functions, loops or subroutines, <c>ON ERROR GOTO 0</c>,
    ///   <c>DEFREAL a-z</c> and <c>RESTORE</c>.
    ///  </para>
    /// </remarks>
    internal override void Clear(IBasicMemory memory)
    {
        int end = BasicProgram.Word(memory, Layout.ProgramEnd);
        BasicProgram.WriteWord(memory, Layout.Variables, end);
        BasicProgram.WriteWord(memory, Layout.Arrays, end);
        BasicProgram.WriteWord(memory, Layout.FreeStart, end);
        BasicProgram.WriteWord(memory, Layout.StringBottom, BasicProgram.Word(memory, Layout.StringTop));

        // The functions' list is between the variables' and the arrays', and the types are after them.
        for (int at = Layout.VariableLists; at < Layout.DefaultTypes; at++) { memory.Write(at, 0); }
        for (int letter = 0; letter < LetterCount; letter++) { memory.Write(Layout.DefaultTypes + letter, RealType); }
        memory.Write(Layout.Stack, 0);
        BasicProgram.WriteWord(memory, Layout.StackPointer, Layout.Stack + 1);
        BasicProgram.WriteWord(memory, Layout.StatementStack, Layout.Stack + 1);
        BasicProgram.WriteWord(memory, Layout.DataText, BasicProgram.Word(memory, Layout.ProgramBase));
        BasicProgram.WriteWord(memory, Layout.ContinueText, 0);
        BasicProgram.WriteWord(memory, Layout.ErrorHandler, 0);
        memory.Write(Layout.InErrorHandler, 0);
    }

    /// <summary>
    ///  Finds where the interpreter starts each of a line's statements: at the line's first byte, or after a separator.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It goes past an empty statement, so those are left out unless the line has no other. An <c>ELSE</c> has a
    ///   separator before it, but it is a part of the <c>IF</c>, or ends the line after what <c>THEN</c> did.
    ///  </para>
    /// </remarks>
    /// <param name="line">The line's tokens.</param>
    /// <returns>The places, in order; at least one.</returns>
    internal static List<int> StatementStarts(ReadOnlySpan<byte> line)
    {
        List<int> starts = [];
        int start = 0;
        foreach (LocomotiveElement element in Elements(line))
        {
            byte value = line[element.Start];
            if (element.Kind == LocomotiveElementKind.Separator)
            {
                start = element.End;
            }
            else if (start >= 0 && value != ' ')
            {
                if (value != Else || element.Kind != LocomotiveElementKind.Word) { starts.Add(start); }
                start = -1;
            }
        }

        return starts.Count > 0 ? starts : [0];
    }

    /// <summary>
    ///  Gets whether a statement in memory calls machine code: <c>CALL</c> or a command after a bar.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   What <c>THEN</c> and <c>ELSE</c> start with runs as a part of its <c>IF</c>.
    ///  </para>
    /// </remarks>
    /// <param name="memory">The memory.</param>
    /// <param name="address">The statement's first byte.</param>
    /// <returns>Whether it does.</returns>
    internal static bool CallsMachine(IBasicMemory memory, int address)
    {
        byte[] line = new byte[MaximumTokens];
        for (int index = 0; index < line.Length; index++) { line[index] = memory.Read(address + index); }
        bool isPart = true;
        bool isCondition = false;
        foreach (LocomotiveElement element in Elements(line))
        {
            byte value = line[element.Start];
            bool isWord = element.Kind == LocomotiveElementKind.Word;
            if (element.Kind == LocomotiveElementKind.Separator)
            {
                if (!isCondition) { return false; }
                isPart = false;
            }

            isCondition |= isWord && value == Condition;
            isPart |= isWord && value == Else;
            bool calls = element.Kind == LocomotiveElementKind.Command || (isWord && value == MachineCall);
            if (isPart && calls) { return true; }
        }

        return false;
    }

    /// <summary>
    ///  How many letters a name can start with.
    /// </summary>
    internal const int LetterCount = 26;

    // Takes out what running puts in a line: a variable's place and the type a DEFINT or DEFSTR gave it, and a line's
    // place, which is the byte before it, for its number.
    private static void Restore(byte[] tokens, ReadOnlySpan<byte> program, int start)
    {
        foreach (LocomotiveElement element in Elements(tokens))
        {
            bool whole = element.Length == LineNumberSize;
            if (element.Kind == LocomotiveElementKind.Variable)
            {
                if (tokens[element.Start] is >= FirstUntyped and < Untyped) { tokens[element.Start] = Untyped; }
                tokens.AsSpan(element.Start + 1, Math.Min(2, element.Length - 1)).Clear();
            }
            else if (element.Kind == LocomotiveElementKind.LineNumber && tokens[element.Start] == LinePlace && whole)
            {
                int line = Word(tokens, element.Start + 1) + 1 - start;
                if (line < 0 || line + HeaderSize > program.Length) { continue; }
                tokens[element.Start] = LineNumber;
                tokens[element.Start + 1] = program[line + 2];
                tokens[element.Start + 2] = program[line + 3];
            }
        }
    }

    private static int Word(ReadOnlySpan<byte> bytes, int at) => bytes[at] | (bytes[at + 1] << 8);
}
