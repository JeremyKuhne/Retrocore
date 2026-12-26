// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Cpc;

namespace Retrocore.Hosting;

// Locomotive BASIC: the BASIC thread, for the 464's ROM, the 664's and the 6128's. The last two are the same BASIC 1.1, a
// few bytes apart. The addresses are what the ROMs' code shows; The Anatomy of the CPC's lists the 664's.
internal sealed partial class CpcDebugTarget
{
    // Where the ROM is, and the firmware's stack below it, which BASIC's prompt starts from.
    private const int BasicRomStart = 0xC000;
    private const ushort StackTop = 0xC000;

    // Where BASIC's and the firmware's own memory starts, up to the stack.
    private const int FirmwareMemory = 0xAC00;

    // The gate array's and the upper ROM's ports, the value that switches the lower ROM off and the upper one on, with
    // the screen's mode in its low bits, and BASIC's ROM.
    private const ushort GateArrayPort = 0x7F00;
    private const ushort UpperRomPort = 0xDF00;
    private const byte BasicMapping = 0x84;
    private const byte BasicRomNumber = 0;

    // BASIC's own stack has an entry of this size for a subroutine: what called it, where it goes back to and that
    // line. For an event's, AFTER's, EVERY's or ON SQ's, and for ON BREAK's, the second is instead the address of a block
    // that has the place after a byte.
    private const int SubroutineSize = 6;
    private const byte GosubCall = 0;
    private const byte EventCall = 1;

    private const byte FirstCharacter = 0x02;

    // How long the firmware may take to look for a key again, in T-states, and what it has after the CALL that looks:
    // JR NC to that CALL, and RET.
    private const int KeyWaitSteps = 80_000;
    private const byte CallInstruction = 0xCD;
    private static readonly byte[] s_untilKey = [0x30, 0xFB, 0xC9];

    // BASIC 1.0's errors end here.
    private const int FirstErrors = 30;

    // The errors from 1, as ERR has them and in the ROM's spelling; the 6128's manual lists them (User Instructions, chapter 7, part 6).
    private static readonly string[] s_basicErrors =
    [
        "Unexpected NEXT", "Syntax error", "Unexpected RETURN", "DATA exhausted", "Improper argument", "Overflow",
        "Memory full", "Line does not exist", "Subscript out of range", "Array already dimensioned", "Division by zero",
        "Invalid direct command", "Type mismatch", "String space full", "String too long", "String expression too complex",
        "Cannot CONTinue", "Unknown user function", "RESUME missing", "Unexpected RESUME", "Direct command found",
        "Operand missing", "Line too long", "EOF met", "File type error", "NEXT missing", "File already open",
        "Unknown command", "WEND missing", "Unexpected WEND", "File not open", "Broken in"
    ];

    private static readonly CpcBasicRom s_basic10 = new(
        new(
            StatementStart: 0xDD85,
            Gone: 0xDD85,
            Prompt: 0xC064,
            Error: 0xCA94,
            Run: 0xE9BD,
            Continue: 0xCBC0,
            new Dictionary<ushort, string>
            {
                [0xCB5B] = BasicRom.StopStatement,
                [0xCB6B] = BasicRom.BreakKey,
                [0xCB66] = "END",
                [0xCB76] = "ENDCON"
            }),
        PromptStart: 0xC056,
        PromptEnd: 0xC0CC,
        UpperRom: 0xB1A8,
        Timers: 0xAC5C,
        StatementCode: [0xCD, 0x3F, 0xDD, 0xC4, 0xAB, 0xDD],
        ErrorCode: [0xCD, 0x04, 0xAC, 0x7B, 0xCD, 0x85, 0xCA],
        PromptCode: [0xCD, 0x01, 0xAC, 0x31, 0x00, 0xC0]);

    private static readonly CpcBasicRom s_basic6128 = new(
        new(
            StatementStart: 0xDE69,
            Gone: 0xDE69,
            Prompt: 0xC058,
            Error: 0xCB55,
            Run: 0xEA78,
            Continue: 0xCC93,
            new Dictionary<ushort, string>
            {
                [0xCC27] = BasicRom.StopStatement,
                [0xCC3E] = BasicRom.BreakKey,
                [0xCC32] = "END",
                [0xCC49] = "ENDCON"
            }),
        PromptStart: 0xC04A,
        PromptEnd: 0xC0D7,
        UpperRom: 0xB8D6,
        Timers: 0xAC42,
        StatementCode: [0xCD, 0x2C, 0xDE, 0xC4, 0x8F, 0xDE],
        ErrorCode: [0xCD, 0x3B, 0xCB, 0x2A, 0x1B, 0xAE],
        PromptCode: [0x31, 0x00, 0xC0, 0xCD, 0x66, 0xC1]);

    private static readonly CpcBasicRom s_basic664 = new(
        new(
            StatementStart: 0xDE6E,
            Gone: 0xDE6E,
            Prompt: 0xC058,
            Error: 0xCB58,
            Run: 0xEA7D,
            Continue: 0xCC96,
            new Dictionary<ushort, string>
            {
                [0xCC2A] = BasicRom.StopStatement,
                [0xCC41] = BasicRom.BreakKey,
                [0xCC35] = "END",
                [0xCC4C] = "ENDCON"
            }),
        PromptStart: 0xC04A,
        PromptEnd: 0xC0D7,
        UpperRom: 0xB8D5,
        Timers: 0xAC42,
        StatementCode: [0xCD, 0x31, 0xDE, 0xC4, 0x94, 0xDE],
        ErrorCode: [0xCD, 0x3E, 0xCB, 0x2A, 0x1B, 0xAE],
        PromptCode: [0x31, 0x00, 0xC0, 0xCD, 0x66, 0xC1]);

    private bool? _basicKnown;

    private LocomotiveBasicDialect Locomotive => _machine.Model == CpcModel.Cpc464
        ? LocomotiveBasicDialect.Version10
        : LocomotiveBasicDialect.Version11;

    private CpcBasicRom LocomotiveRom => _machine.Model switch
    {
        CpcModel.Cpc464 => s_basic10,
        CpcModel.Cpc664 => s_basic664,
        _ => s_basic6128
    };

    /// <inheritdoc/>
    public override bool HostsBasic => true;

    /// <inheritdoc/>
    public override BasicDialect? Basic => Locomotive;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Null when the machine's ROM has other code where BASIC's statements, errors and prompt are.
    ///  </para>
    /// </remarks>
    public override BasicRom? BasicRom => (_basicKnown ??= IsBasicKnown()) ? LocomotiveRom.Places : null;

    /// <inheritdoc/>
    public override bool BasicRomInMemory => true;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   While BASIC calls the firmware, its own ROM is switched off but still the one that is selected.
    ///  </para>
    /// </remarks>
    public override bool BasicPagedIn => _machine.Bus.IsBasicSelected
        && (_machine.Processor.Registers.PC < BasicRomStart
            || _machine.Bus.AreaAt(BasicRomStart) == CpcMemoryArea.Basic);

    /// <inheritdoc/>
    public override double BasicBootSeconds => 10;

    /// <inheritdoc/>
    public override bool PressesReturnForPrompt => false;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The line that ran last stays the current one until the next is typed. The prompt's code is running then, or has
    ///   called what does: it starts with an empty stack, and goes on to a program without leaving anything there. After a
    ///   syntax error in a program the same code has the line edited first. That part is <c>EDIT</c>'s too, so its
    ///   errors, such as a missing line's, are the program's.
    ///  </para>
    /// </remarks>
    public override bool BasicInDirectMode
    {
        get
        {
            if (Locomotive.InDirectMode(BasicMemory)) { return true; }
            Z80Registers registers = _machine.Processor.Registers;
            if (registers.PC == LocomotiveRom.Places.Error && BasicWord(StackTop - 2) < LocomotiveRom.Places.Prompt)
            {
                return false;
            }

            return (IsPrompt(registers.PC) && _machine.Bus.AreaAt(registers.PC) == CpcMemoryArea.Basic)
                || (registers.SP is >= FirmwareMemory and < StackTop && IsPrompt(BasicWord(StackTop - 2)));
        }
    }

    /// <inheritdoc/>
    public override int BasicCurrentLine =>
        BasicWord(Locomotive.Layout.CurrentLine) is int number and not 0 ? BasicWord(number) : 0;

    /// <inheritdoc/>
    public override int BasicTextPointer => BasicWord(Locomotive.Layout.StatementText);

    /// <inheritdoc/>
    public override int BasicStack => BasicWord(Locomotive.Layout.StatementStack);

    /// <inheritdoc/>
    public override int BasicLiveStack => BasicWord(Locomotive.Layout.StackPointer);

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The RAM, as BASIC reads it through the firmware: part of the program or its strings can be under a ROM.
    ///  </para>
    /// </remarks>
    public override byte BasicPeek(ushort address) => _machine.Bus.Ram[RamOffset(address)];

    /// <inheritdoc/>
    public override void BasicPoke(ushort address, byte value) => _machine.Bus.Ram[RamOffset(address)] = value;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The loop also comes here for a statement with nothing in it, and for ELSE, where the statements after THEN have
    ///   run and the rest of the line is passed over.
    ///  </para>
    /// </remarks>
    public override (int Line, int Address)? BasicStatementStart(ushort pc)
    {
        if (BasicRom is not { } rom || pc != rom.Gone) { return null; }
        int address = BasicTextPointer + 1;
        return IsStatement(address) ? (BasicCurrentLine, address) : null;
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   A subroutine that a timer, the sound or ESC calls comes back to a statement's start, and GOSUB's to its statement's end.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<(int Line, int TextPointer, string Kind)>? BasicCalls
    {
        get
        {
            List<(int, int, string)> calls = [];
            foreach ((int address, int size) in Enumerable.Reverse(BasicVariables.LocomotiveStack(Locomotive, BasicMemory)))
            {
                if (size != SubroutineSize) { continue; }
                byte kind = BasicPeek((ushort)address);
                int place = BasicWord(address + 1);
                int number = BasicWord(address + 3);
                calls.Add((
                    number == 0 ? 0 : BasicWord(number),
                    kind == GosubCall ? place - 1 : BasicWord(place + 1),
                    kind switch
                    {
                        GosubCall => "GOSUB",
                        EventCall => place < LocomotiveRom.Timers ? "ON SQ" : "AFTER or EVERY",
                        _ => "ON BREAK"
                    }));
            }

            return calls;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   ON ERROR GOTO takes an error of a program's, but not one in what it does for another.
    ///  </para>
    /// </remarks>
    public override (int Code, string Message, bool Handled) BasicError()
    {
        LocomotiveLayout layout = Locomotive.Layout;
        Z80Registers registers = _machine.Processor.Registers;
        int code = _machine.Model == CpcModel.Cpc464 ? registers.E : registers.A;
        int errors = _machine.Model == CpcModel.Cpc464 ? FirstErrors : s_basicErrors.Length;
        string message = code >= 1 && code <= errors ? s_basicErrors[code - 1] : "Unknown error";
        bool handled = BasicWord(layout.ErrorHandler) != 0
            && BasicPeek((ushort)layout.InErrorHandler) == 0
            && BasicWord(layout.CurrentLine) != 0;

        return (code, message, handled);
    }

    /// <inheritdoc/>
    public override void SetBasicStatement(int line, int textPointer)
    {
        int start = Locomotive.ProgramBounds(BasicMemory).Start;
        while (BasicWord(start) is int length and not 0 && BasicWord(start + 2) != line) { start += length; }
        if (BasicWord(start) == 0) { throw new ArgumentException($"There is no line {line}."); }
        if (!IsStatement(textPointer + 1))
        {
            throw new ArgumentException($"Line {line} has no statement there, so BASIC goes past it.");
        }

        SetBasicWord(Locomotive.Layout.CurrentLine, start + 2);
        SetBasicWord(Locomotive.Layout.StatementText, textPointer);
        _machine.Processor.Registers = _machine.Processor.Registers with { HL = (ushort)textPointer };
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   With BASIC's ROM switched on, as the firmware's calls leave it: it keeps the gate array's port and value in BC',
    ///   and in AF' that no interrupt is being handled. The firmware counts the keys that wait, and would have one too few if
    ///   it were left while it takes one, so a wait for a key ends where the firmware looks again.
    ///  </para>
    /// </remarks>
    public override void EnterBasicPrompt(BasicRom rom)
    {
        for (int step = 0; step < KeyWaitSteps && !IsAtKeyWait(); step++) { StepCycle(); }
        while (!IsInstructionBoundary) { StepCycle(); }
        byte mapping = (byte)(BasicMapping | _machine.Bus.Video.Mode);
        _machine.Bus.Out(GateArrayPort, mapping);
        _machine.Bus.Out(UpperRomPort, BasicRomNumber);
        BasicPoke(LocomotiveRom.UpperRom, BasicRomNumber);
        SetBasicWord(Locomotive.Layout.CurrentLine, 0);
        _machine.Processor.Registers = _machine.Processor.Registers with
        {
            SP = StackTop,
            PC = rom.Prompt,
            AlternateAF = 0,
            AlternateBC = (ushort)(GateArrayPort | mapping),
            Iff1 = true,
            Iff2 = true
        };

        Stepper.Calls.Reset();
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   With the firmware's restarts and the memory above HIMEM's first value, where the firmware has the code that
    ///   switches the ROMs, its jumps, and BASIC's hooks (SOFT 968, sections 2.1 and 2.2).
    ///  </para>
    /// </remarks>
    public override bool InRom(uint address) => address is < ProgramStart or (>= FirmwareMemory and < BasicRomStart)
        || _machine.Bus.AreaAt((ushort)address) != _machine.Bus.RamAreaAt((ushort)address);

    // Whether BASIC runs, or the firmware is where it starts to look for a key, in KM WAIT CHAR or KM WAIT KEY.
    private bool IsAtKeyWait()
    {
        if (!IsInstructionBoundary || CallStack.InInterrupt()) { return false; }
        ushort at = _machine.Processor.Registers.PC;
        return _machine.Bus.AreaAt(at) switch
        {
            CpcMemoryArea.Basic => true,
            CpcMemoryArea.Firmware => _machine.Bus.FirmwareRom[at] == CallInstruction
                && _machine.Bus.FirmwareRom[(at + 3)..].StartsWith(s_untilKey),
            _ => false
        };
    }

    private bool IsPrompt(int address) =>
        address >= LocomotiveRom.PromptStart && address < LocomotiveRom.PromptEnd;

    // Whether a statement that runs is at an address, after any spaces.
    private bool IsStatement(int address)
    {
        while (BasicPeek((ushort)address) == ' ') { address++; }
        return BasicPeek((ushort)address) is >= FirstCharacter and not LocomotiveBasicDialect.Else;
    }

    private int RamOffset(ushort address) =>
        (_machine.Bus.BlockAt(address) * CpcBus.BlockSize) | (address & (CpcBus.BlockSize - 1));

    private bool IsBasicKnown()
    {
        CpcBasicRom rom = LocomotiveRom;
        ReadOnlySpan<byte> code = _machine.Bus.BasicRom;
        return Has(code, rom.Places.Gone, rom.StatementCode)
            && Has(code, rom.Places.Error, rom.ErrorCode)
            && Has(code, rom.Places.Prompt, rom.PromptCode);

        static bool Has(ReadOnlySpan<byte> code, ushort address, byte[] bytes) =>
            code[(address - BasicRomStart)..].StartsWith(bytes);
    }

    private int BasicWord(int address) => BasicPeek((ushort)address) | (BasicPeek((ushort)(address + 1)) << 8);

    private void SetBasicWord(int address, int value)
    {
        BasicPoke((ushort)address, (byte)value);
        BasicPoke((ushort)(address + 1), (byte)(value >> 8));
    }
}
