// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Machines.Chips;

namespace Retrocore.Hosting;

// TI Extended BASIC: the BASIC thread, from when the cartridge's BASIC starts until the console resets.
//
// As in TI BASIC, the ROM runs the statements, and the prompt, errors and commands are GPL in the GROMs. The places are
// the SDK's source's, when the cartridge is the one it assembles to. Those in the cartridge's ROM are from its start,
// where no GROM address is.
internal sealed partial class Ti99DebugTarget
{
    // The cartridge ROM's half that is there with either bank.
    private const int CartridgeRom = 0x6000;
    private const int CartridgeHalf = 0x1000;

    // In ROM, where each statement starts, one after THEN or ELSE too. In GROM, NEW, which the cartridge starts with, a
    // warning with its message found, the way from an error or a warning that stops the program back to the prompt, which
    // drops the calls in progress, and the message that needs I/O ERROR's digits.
    private ushort _extendedStatement;
    private ushort _extendedNew;
    private ushort _extendedWarning;
    private ushort _extendedToCommands;
    private ushort _extendedIoMessage;

    // The flags ON WARNING sets, and that of ON WARNING STOP.
    private const int ExtendedFlags = 0x8345;
    private const byte WarningStops = 0x04;

    // The message found for an error, its code, and ON ERROR's line, or 0, in VDP RAM.
    private const int ExtendedMessage = 0x8354;
    private const int ExtendedErrorCode = 0x8356;
    private const int ExtendedErrorLine = 0x038A;

    // A CALL's mark on the value stack: its item is over one with the caller's place.
    private const byte CallMark = 0x6A;

    // A FOR's mark, and the size of its items.
    private const byte ForMark = 0x67;
    private const int ExtendedForSize = 4 * StackItem;

    // The places, when the cartridge is the Extended BASIC the source assembles to, with the console's hooks known.
    private BasicRom? _extendedBasicRom;

    private bool InExtendedBasic => _extendedBasicRom is not null && Stepper.BasicStarted == _extendedNew;

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Extended BASIC's GOSUBs and the CALLs of its own subprograms, whose items on the value stack have the place
    ///   after them; TI BASIC has GOSUBs alone.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<(int Line, int TextPointer, string Kind)>? BasicCalls
    {
        get
        {
            if (!InExtendedBasic) { return null; }
            (List<(int, int, string)> calls, _) = ExtendedCalls();
            return calls;
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   Each of Extended BASIC's subprograms has a symbol table, and a CALL's items keep the caller's.
    ///  </para>
    /// </remarks>
    public override IReadOnlyList<BasicScope>? BasicScopes => InExtendedBasic ? ExtendedCalls().Scopes : null;

    // The calls on the value stack, and the variables of the running statement and of each CALL's caller.
    private (List<(int Line, int TextPointer, string Kind)> Calls, List<BasicScope> Scopes) ExtendedCalls()
    {
        List<(int, int, string)> calls = [];
        List<BasicScope> scopes =
        [
            new(Word(TiBasicDialect.SymbolTable), Frame: 0, BasicStack, BasicMemory)
        ];

        int bottom = Word(ValueStackBase);
        for (int item = BasicStack; item > bottom && item < Tms9918.VideoMemorySize;)
        {
            switch (BasicPeek((ushort)(item + 2)))
            {
                case GosubMark:
                    Add(item + 4, "GOSUB");
                    item -= StackItem;
                    break;
                case CallMark:
                    item -= StackItem;
                    Add(item, "CALL");
                    int table = Word(item + 4);
                    item -= StackItem;
                    scopes.Add(new(table, calls.Count, item, new TiSymbolTableMemory(BasicMemory, table)));
                    break;
                case ForMark:
                    item -= ExtendedForSize;
                    break;
                default:
                    item -= StackItem;
                    break;
            }
        }

        return (calls, scopes);

        // The text pointer is past the character after the call: a :: or the line's end after a CALL.
        void Add(int place, string kind) =>
            calls.Add((LineAt(Word(place + 2) - 2), Word(place) - 2, kind));
    }

    // Adds Extended BASIC's hooks and its GROMs' source, given the assemblies of the cartridge's ROM and the console's.
    private void AddExtendedBasic(DebugInfo debug, string? directory, AssemblyResult cartridge, AssemblyResult console)
    {
        if (_machine.Cartridge is not { } inserted
            || Ti99SdkModules.AddExtendedBasic(debug, directory, inserted) is not { } basic)
        {
            return;
        }

        ushort Rom(string name) => (ushort)(cartridge.Symbols[name] - CartridgeRom);
        ushort Grom(string name) => (ushort)basic.Symbols[name];

        _extendedStatement = (ushort)cartridge.Symbols["Execute::NoClear"];
        _extendedNew = Grom("NewProgram");
        _extendedWarning = Grom("ShowWarning::Found");
        _extendedToCommands = Grom("StopProgram");
        _extendedIoMessage = Grom("IoMessage");

        // STOP, END and a SUB that the main program runs into share StatementEnd.
        _extendedBasicRom = new BasicRom(
            StatementStart: Rom("Execute::NoClear"),
            Gone: Rom("Execute::NoClear"),
            Prompt: Grom("NoProgramLeft::TypeLine"),
            Error: Grom("ShowError::InProgram"),
            Run: Grom("CommandRun::Start"),
            Continue: Grom("CommandContinue::GoOn"),
            Stops: new Dictionary<ushort, string>
            {
                [Rom("StatementEnd")] = "STOP",
                [Grom("ServeRom::Ended")] = "PRGEND",
                [Grom("StopAtBreak::KeepPlace")] = BasicRom.Breakpoint,
                [_extendedWarning] = BasicRom.UnhookedError
            });

        _gplGoTo = (ushort)console.Symbols["Interpreter::GoTo"];
        Stepper.WatchExtendedBasic(_extendedNew);
    }

    // A place in the cartridge: in its GROMs, or in its ROM from the ROM's start.
    private ushort ExtendedPlace(ushort pc)
    {
        if (pc == Stepper.GplFetch && Stepper.GromAddress is >= ConsoleRomEnd and ushort address)
        {
            // A warning is a place only when it stops a program.
            bool goesOn = address == _extendedWarning
                && (BasicPeek(TiBasicDialect.ProgramRuns) == 0 || (BasicPeek(ExtendedFlags) & WarningStops) == 0);

            return goesOn ? Elsewhere : address;
        }

        return pc is >= CartridgeRom and < CartridgeRom + CartridgeHalf ? (ushort)(pc - CartridgeRom) : Elsewhere;
    }

    // The statement that starts, but for one after THEN or ELSE, which is part of its IF's.
    private (int Line, int Address)? ExtendedStatementStart(ushort pc)
    {
        if (pc != _extendedStatement) { return null; }
        int address = Word(TiBasicDialect.ProgramPointer);
        bool first = address == Word(Word(TiBasicDialect.LinePointer));
        return !first && BasicPeek((ushort)(address - 1)) is TiExtendedBasicDialect.Then or TiExtendedBasicDialect.Else
            ? null
            : (BasicCurrentLine, address);
    }

    // The error whose message has been found, with the code CALL ERR gives. ON ERROR takes no warning.
    private (int Code, string Message, bool Handled) ExtendedBasicError()
    {
        int message = Word(ExtendedMessage);
        string text = Message(message);
        if (message == _extendedIoMessage) { text = $"{text} {IoErrorDigits()}"; }
        bool handled = BasicPlace((ushort)ProgramCounter) != _extendedWarning
            && BasicPeek(TiBasicDialect.ProgramRuns) != 0
            && Word(ExtendedErrorLine) != 0;

        return (BasicPeek(ExtendedErrorCode), text, handled);
    }
}
