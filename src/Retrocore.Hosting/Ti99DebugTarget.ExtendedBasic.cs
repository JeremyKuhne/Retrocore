// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Assembler;
using Retrocore.Basic;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;

namespace Retrocore.Hosting;

// TI Extended BASIC: the BASIC thread, from when the cartridge's BASIC starts until the console resets.
//
// As in TI BASIC, the ROM runs the statements, and the prompt, errors and commands are GPL in the GROMs. There is no
// source of the cartridge, so its places are addresses in the one it was read in, known by the hash of its chips. The
// places in its ROM are from its start, where no GROM address is.
internal sealed partial class Ti99DebugTarget
{
    // SHA-256 of the cartridge's ROM: its first 8 KB, the second bank's half that is not the first's too, and its GROMs.
    private const string ExtendedBasicHash = "6461C28E6955E0452462F11AAC69C508208A1BE4B6D5B2D28B788BC672367075";

    // The cartridge ROM's half that is there with either bank.
    private const int CartridgeRom = 0x6000;
    private const int CartridgeHalf = 0x1000;

    // In ROM, where each statement starts, one after THEN or ELSE too, and STOP's and END's routine, which a SUB that
    // the main program runs into goes to as well.
    private const ushort ExtendedStatement = 0x6576;
    private const ushort ExtendedStop = 0x665E;

    // In GROM, NEW, which the cartridge starts with, the prompt, an error with its message found, RUN with the program
    // ready, and CONTINUE with a place to go on from.
    private const ushort ExtendedNew = 0x63A5;
    private const ushort ExtendedPrompt = 0x6424;
    private const ushort ExtendedError = 0x6DAF;
    private const ushort ExtendedRun = 0x6502;
    private const ushort ExtendedContinue = 0x652A;

    // In GROM, the program's end, a BREAK's or CLEAR's place being kept for CONTINUE, a warning with its message
    // found, and the way from an error or a warning that stops the program back to the prompt, which drops the calls in
    // progress.
    private const ushort ExtendedEnd = 0xA0DF;
    private const ushort ExtendedBreak = 0xA12B;
    private const ushort ExtendedWarning = 0x6D12;
    private const ushort ExtendedToCommands = 0x6D44;

    // The flags ON WARNING sets, and that of ON WARNING STOP.
    private const int ExtendedFlags = 0x8345;
    private const byte WarningStops = 0x04;

    // The message found for an error, its code, the message that needs I/O ERROR's digits, and ON ERROR's line, or 0,
    // in VDP RAM.
    private const int ExtendedMessage = 0x8354;
    private const int ExtendedErrorCode = 0x8356;
    private const int ExtendedIoMessage = 0x62A6;
    private const int ExtendedErrorLine = 0x038A;

    // A CALL's mark on the value stack: its item is over one with the caller's place.
    private const byte CallMark = 0x6A;

    // A FOR's mark, and the size of its items.
    private const byte ForMark = 0x67;
    private const int ExtendedForSize = 4 * StackItem;

    private static readonly BasicRom s_extendedBasicRom = new(
        StatementStart: ExtendedStatement - CartridgeRom,
        Gone: ExtendedStatement - CartridgeRom,
        Prompt: ExtendedPrompt,
        Error: ExtendedError,
        Run: ExtendedRun,
        Continue: ExtendedContinue,
        Stops: new Dictionary<ushort, string>
        {
            [ExtendedStop - CartridgeRom] = "STOP",
            [ExtendedEnd] = "PRGEND",
            [ExtendedBreak] = BasicRom.Breakpoint,
            [ExtendedWarning] = BasicRom.UnhookedError
        });

    // Whether the cartridge is the Extended BASIC whose places these are, with the console's hooks known.
    private bool _hasExtendedBasic;

    private bool InExtendedBasic => _hasExtendedBasic && Stepper.BasicStarted == ExtendedNew;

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

    // Adds Extended BASIC's hooks when the cartridge is the one they are for.
    private void AddExtendedBasic(AssemblyResult rom)
    {
        if (_machine.Cartridge is not { } cartridge || !IsExtendedBasic(cartridge)) { return; }
        _gplGoTo = (ushort)rom.Symbols["Interpreter::GoTo"];
        _hasExtendedBasic = true;
        Stepper.WatchExtendedBasic(ExtendedNew);
    }

    private static bool IsExtendedBasic(Ti99Cartridge cartridge)
    {
        if (cartridge.Rom.Length != Ti99Cartridge.RomSpace || cartridge.Rom2.Length < CartridgeHalf) { return false; }
        using IncrementalHash hash = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        hash.AppendData(cartridge.Rom.Span);
        hash.AppendData(cartridge.Rom2.Span[^CartridgeHalf..]);
        foreach (Tmc0430 grom in cartridge.Groms) { hash.AppendData(grom.Contents); }
        return Convert.ToHexString(hash.GetHashAndReset()) == ExtendedBasicHash;
    }

    // A place in the cartridge: in its GROMs, or in its ROM from the ROM's start.
    private ushort ExtendedPlace(ushort pc)
    {
        if (pc == Stepper.GplFetch && Stepper.GromAddress is >= ConsoleRomEnd and ushort address)
        {
            // A warning is a place only when it stops a program.
            bool goesOn = address == ExtendedWarning
                && (BasicPeek(TiBasicDialect.ProgramRuns) == 0 || (BasicPeek(ExtendedFlags) & WarningStops) == 0);

            return goesOn ? Elsewhere : address;
        }

        return pc is >= CartridgeRom and < CartridgeRom + CartridgeHalf ? (ushort)(pc - CartridgeRom) : Elsewhere;
    }

    // The statement that starts, but for one after THEN or ELSE, which is part of its IF's.
    private (int Line, int Address)? ExtendedStatementStart(ushort pc)
    {
        if (pc != ExtendedStatement) { return null; }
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
        if (message == ExtendedIoMessage) { text = $"{text} {IoErrorDigits()}"; }
        bool handled = BasicPlace((ushort)ProgramCounter) != ExtendedWarning
            && BasicPeek(TiBasicDialect.ProgramRuns) != 0
            && Word(ExtendedErrorLine) != 0;

        return (BasicPeek(ExtendedErrorCode), text, handled);
    }
}
