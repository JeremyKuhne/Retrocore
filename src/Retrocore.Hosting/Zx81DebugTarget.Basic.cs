// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Zx81;

namespace Retrocore.Hosting;

// ZX81 BASIC: the BASIC thread, for every version of the 8K ROM, whose routines are at the same addresses where BASIC runs
// lines. They are found by address, so that a dump needs no source; the names are the SDK source's. The ZX80's BASIC is
// another.
internal sealed partial class Zx81DebugTarget
{
    // In NewLineKey: RunLine, its call for the line's statement, and where the program stops for any reason.
    private const ushort RunLine = 0x066C;
    private const ushort CallStatement = 0x0673;
    private const ushort Stop = 0x06AE;

    // The editor's code, from the empty line at NewLine through StoreLine, with NewLineKey in it.
    private const ushort Editor = Zx81EmptyLine;
    private const ushort EditorEnd = 0x072C;

    // NewLineKey's last instruction, where BASIC is ready after a report; ReportErrorInL; and the handlers of RUN and CONT.
    private const ushort Ready = 0x06DD;
    private const ushort ReportErrorInL = 0x0058;
    private const ushort RunProgram = 0x0EAF;
    private const ushort ContStatement = 0x0E7C;

    // Where STOP and BREAK are shown to be, so that they aren't the program's end; and where they are in the errors' routine,
    // which comes to the same stop. Each is in the middle of an instruction, where the Z80 never is.
    private const ushort StopStatement = Stop + 1;
    private const ushort BreakKey = Stop + 2;
    private const ushort PassedOver = ReportErrorInL + 1;

    // The system variables, by the source's names.
    private const ushort ErrorNumber = Zx81BasicDialect.ErrorNumber;
    private const ushort ErrorStack = Zx81BasicDialect.ErrorStack;
    private const ushort LineNumber = Zx81BasicDialect.CurrentLine;
    private const ushort TextPointer = Zx81BasicDialect.TextPointer;
    private const ushort NextProgramLine = 0x4029;
    private const ushort AssignmentFlags = Zx81BasicDialect.AssignmentFlags;

    // AssignmentFlags: INPUT edits, rather than the main loop.
    private const byte InputMode = 0x20;

    // The machine's code of a space.
    private const byte Space = 0;

    // What the machine's stack has at its base, where a GOSUB would have its line's high byte.
    private const byte GosubEnd = 0x3E;
    private const int MaximumGosubs = 256;

    // ErrorNumber's codes, one less than the reports' numbers, that aren't errors.
    private const byte StopCode = 0x08;
    private const byte BreakCode = 0x0C;
    private const byte OkCode = 0xFF;

    // The seconds that a write waits for BASIC to end a command, or to show the program: a full screen takes 3 in SLOW.
    private const int LongestCommand = 20;

    // Reports without a name in the manual say what makes them.
    private static readonly string[] s_errors =
    [
        "1 NEXT without FOR", "2 Variable not found", "3 Subscript wrong", "4 Out of memory", "5 Out of screen",
        "6 Number too big", "7 RETURN without GOSUB", "8 INPUT as a command", "9 STOP", "A Invalid argument",
        "B Integer out of range", "C Nonsense", "D BREAK", "E Not used", "F No program name"
    ];

    private static readonly BasicRom s_basicRom = new(
        CallStatement,
        Gone: CallStatement,
        Prompt: Zx81EmptyLine,
        Error: ReportErrorInL,
        Run: RunProgram,
        Continue: ContStatement,
        new Dictionary<ushort, string>
        {
            [StopStatement] = BasicRom.StopStatement,
            [BreakKey] = BasicRom.BreakKey,
            [Stop] = "ENDCON"
        });

    private bool? _basicKnown;

    /// <inheritdoc/>
    public override bool HostsBasic => !HasZx80Rom;

    /// <inheritdoc/>
    public override BasicDialect? Basic => HostsBasic ? BasicDialect.Zx81 : null;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Null when the machine's ROM isn't Sinclair's, or has another statement loop.
    ///  </para>
    /// </remarks>
    public override BasicRom? BasicRom =>
        HostsBasic && (_basicKnown ??= Known(_machine.Bus.Rom)) ? s_basicRom : null;

    /// <inheritdoc/>
    public override bool BasicRomInMemory => true;

    /// <inheritdoc/>
    public override double BasicBootSeconds => 10;

    /// <inheritdoc/>
    public override bool PressesReturnForPrompt => false;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A line that was typed runs as number -2, but the last line of a program stays the current one when the program
    ///   ends. The editor is running then: it is in its own code with nothing on its stack, or has a return there, but
    ///   not for INPUT. <c>RUNNING</c> doesn't tell, as it stays set.
    ///  </para>
    /// </remarks>
    public override bool BasicInDirectMode
    {
        get
        {
            if (BasicDialect.Zx81.InDirectMode(BasicMemory)) { return true; }
            if ((Peek(AssignmentFlags) & InputMode) != 0) { return false; }
            Z80Registers registers = _machine.Processor.Registers;
            int handler = Word(ErrorStack);
            return IsEditor(registers.SP == handler + 2 ? registers.PC : Word(handler));

            // The program's loop and its stop are in the middle of the editor's code.
            static bool IsEditor(int address) => address is >= Editor and < EditorEnd and not (>= RunLine and <= Stop);
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   One before the statement's first character.
    ///  </para>
    /// </remarks>
    public override int BasicTextPointer => Word(TextPointer) - 1;

    /// <inheritdoc/>
    public override int BasicStack => Word(ErrorStack);

    /// <inheritdoc/>
    public override int BasicLiveStack => _machine.Processor.Registers.SP;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The same call assigns the answer to INPUT, which is a part of its statement. The ROM passes the spaces before a
    ///   statement after this.
    ///  </para>
    /// </remarks>
    public override (int Line, int Address)? BasicStatementStart(ushort pc)
    {
        if (pc != CallStatement || BasicRom is null || (Peek(AssignmentFlags) & InputMode) != 0) { return null; }
        int address = Word(TextPointer);
        while (Peek((ushort)address) == Space && address < ushort.MaxValue) { address++; }
        return (BasicCurrentLine, address);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   STOP comes to the errors' routine and then to the program's stop, as BREAK in a statement does. BREAK between
    ///   lines comes only to the stop, so both are taken there. A report leaves an empty line without coming to where BASIC
    ///   starts one.
    ///  </para>
    /// </remarks>
    public override ushort BasicPlace(ushort pc) => pc switch
    {
        ReportErrorInL when _machine.Processor.Registers.L is StopCode or BreakCode => PassedOver,
        Stop when Peek(ErrorNumber) == StopCode => StopStatement,
        Stop when Peek(ErrorNumber) == BreakCode => BreakKey,
        Ready => Zx81EmptyLine,
        _ => pc
    };

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   They are above the errors' address, each the number after its line's. One that was typed isn't in the program.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<(int Line, int TextPointer)>? BasicGosubs
    {
        get
        {
            List<(int, int)> gosubs = [];
            int at = Word(ErrorStack) + 2;
            for (int count = 0; count < MaximumGosubs && Peek((ushort)(at + 1)) != GosubEnd; count++, at += 2)
            {
                int line = Word(at) - 1;
                if (Zx81BasicDialect.Instance.FindLine(BasicMemory, line) is not { } found) { continue; }
                gosubs.Add((line, found.Address + Zx81BasicDialect.Instance.StatementStarts(found.Text)[0] - 1));
            }

            return gosubs;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   An error in a line that is typed, for INPUT too, goes back to the editor.
    ///  </para>
    /// </remarks>
    public override (int Code, string Message, bool Handled) BasicError()
    {
        int code = _machine.Processor.Registers.L;
        string message = code < s_errors.Length ? s_errors[code] : $"error {code}";
        return (-1, message, Word(Word(ErrorStack)) != Zx81AfterCommand);
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   As the ROM starts a line.
    ///  </para>
    /// </remarks>
    public override void SetBasicStatement(int line, int textPointer)
    {
        (int start, byte[] text) = Zx81BasicDialect.Instance.FindLine(BasicMemory, line)
            ?? throw new ArgumentException($"There is no line {line}.");

        SetWord(LineNumber, line);
        SetWord(NextProgramLine, start + text.Length + 1);
        SetWord(TextPointer, textPointer + 1);
        _machine.Processor.Registers = _machine.Processor.Registers with
        {
            HL = (ushort)(textPointer + 1),
            A = Peek((ushort)(textPointer + 1))
        };
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A program of another length moves the screen, which the Z80 runs through as it makes the picture. So at the prompt
    ///   BASIC first comes to wait for a key, and then shows the new program, as after a line that is typed. A running
    ///   program is at a statement, or in the ROM, as at INPUT, and the caller sends BASIC to its prompt.
    ///  </para>
    /// </remarks>
    public override void WriteBasicProgram(BasicProgram program)
    {
        const int Cycles = LongestCommand * Zx81Machine.ClockHertz;
        bool isDirect = BasicInDirectMode;
        if (isDirect)
        {
            // The calls aren't followed while it runs.
            bool isIdle = WaitForBasic(Cycles, leave: false);
            Stepper.Calls.Reset();
            if (!isIdle)
            {
                throw new InvalidOperationException("BASIC is busy with a command. Wait until it ends, or press BREAK.");
            }
        }

        program.Write(BasicMemory);
        if (!isDirect) { return; }

        // Until it has shown the program, so that a key typed next isn't lost.
        EnterBasicPrompt(s_basicRom);
        WaitForBasic(Cycles, leave: false);
        Stepper.Calls.Reset();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The stack as the ROM starts it, without any GOSUB, and an empty line to edit. Interrupts stay off, as the ROM
    ///   has them on only as it makes a picture.
    ///  </para>
    /// </remarks>
    public override void EnterBasicPrompt(BasicRom rom)
    {
        FinishInstruction();
        int top = Word(Zx81BasicDialect.MemoryEnd) - 1;
        Poke((ushort)top, GosubEnd);
        SetWord(ErrorStack, top - 3);
        Poke(ErrorNumber, OkCode);
        Poke(Flags, (byte)(Peek(Flags) & ~RunsLine));
        Poke(AssignmentFlags, (byte)(Peek(AssignmentFlags) & ~InputMode));
        _machine.Processor.Registers = _machine.Processor.Registers with
        {
            SP = (ushort)(top - 1),
            IY = ErrorNumber,
            PC = Zx81EmptyLine,
            Iff1 = false,
            Iff2 = false
        };

        Stepper.Calls.Reset();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Or the screen, which the Z80 runs through above $8000 as it makes the picture.
    ///  </para>
    /// </remarks>
    public override bool InRom(uint address) => address is < RamStart or >= 2 * RamStart;

    // Whether the ROM's statement loop is there: RunLine's LD [NextProgramLine],HL, EX and calls; Stop's BIT; and the errors'
    // LD [IY],L.
    private static bool Known(ReadOnlySpan<byte> rom) =>
        rom[RunLine..].StartsWith((ReadOnlySpan<byte>)[0x22, 0x29, 0x40, 0xEB, 0xCD, 0x4D, 0x00, 0xCD, 0xC1, 0x0C])
            && rom[Stop..].StartsWith((ReadOnlySpan<byte>)[0xFD, 0xCB, 0x38, 0x7E])
            && rom[ReportErrorInL..].StartsWith((ReadOnlySpan<byte>)[0xFD, 0x75, 0x00]);

    private int Word(int address) => Peek((ushort)address) | (Peek((ushort)(address + 1)) << 8);

    private void SetWord(int address, int value)
    {
        Poke((ushort)address, (byte)value);
        Poke((ushort)(address + 1), (byte)(value >> 8));
    }
}
