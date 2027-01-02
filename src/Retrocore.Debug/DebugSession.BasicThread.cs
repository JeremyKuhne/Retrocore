// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

// The BASIC thread: the program's statements, GOSUBs, breakpoints, steps and stops, beside the CPU's.
//
// Every statement starts at the ROM's GONE, with the current line set and the text pointer before the statement, or
// where the target says it starts one otherwise (AppleSoft under ProDOS's BASIC.SYSTEM, which skips GONE). The run
// looks at BASIC only there and at the ROM's error and stop routines, so a program without BASIC breakpoints or
// steps runs as before. Frames come from BASIC's own stack, as saved when the statement began.
internal sealed partial class DebugSession
{
    private const int BasicThread = 2;
    private const int BasicFrameBase = 50000;
    private const int MaximumStackEntries = 128;
    private const double PauseSeconds = 0.5;
    private const string BasicGroup = "basic";
    private const string BasicErrorsFilter = "basicErrors";
    private const string BasicHandledFilter = "basicHandledErrors";
    private const string BasicStopFilter = "basicStop";
    private const string BasicStartFilter = "basicStart";

    // A RUN or CONT on its way to its first statement: "RUN starts" or "CONT resumes".
    private string? _basicStarting;

    private const string NotAtStatement =
        "Set Next Statement works when BASIC is at the start of a statement: step on the BASIC thread first.";

    private static readonly HashSet<string> s_machineCalls = ["CALL", "&", "USR", "SYS", "SYSTEM", "PERFORM", "EXFN.", "EXFN%."];


    // Where the machine-program documents live, which the extension gives at the session's start.
    private string? _basicDocumentBase;

    // The machine-program document's URI. Its name follows the BASIC in memory now, as DOS's INT and FP switch it.
    private string? BasicDocument => _basicDocumentBase is null || BasicRuntime?.Dialect is not { } dialect
        ? null
        : $"{_basicDocumentBase}Program.{dialect.Name}.bas";

    // The line, address and BASIC stack of the statement that started last, recorded at GONE.
    private (int Line, int Address, int Stack)? _basicStatement;

    // Where the program was, for a BASIC that moves it as it runs.
    private int? _basicStart;
    private BasicGoal? _basicGoal;
    private BasicView? _basicView;
    private JsonObject? _basicBreakpoints;
    private readonly Dictionary<int, List<(int Line, BreakpointState State)>> _basicSites = [];

    // The BASIC line and statement each of the document's breakpoints is on, by its place in the request, and the
    // text of every line of the program they were set in, which tell a program edited from one replaced.
    private readonly Dictionary<int, (int Number, int Statement)> _basicAnchors = [];
    private HashSet<string> _basicBoundLines = [];

    // AppleSoft's STOP and END run into ENDCON, which also ends a program that runs off its last line.
    private bool _basicEnded;

    /// <summary>
    ///  Registers the BASIC thread's own requests.
    /// </summary>
    /// <param name="transport">The protocol's wire.</param>
    private void RegisterBasicThread(DapTransport transport)
    {
        transport.On("retro/basic/document", args => Reply(() =>
        {
            _basicDocumentBase = Required(args, "base");
            _ = Basic;
            return new JsonObject { ["uri"] = BasicDocument };
        }));

        transport.On("breakpointLocations", args => Reply(() => BreakpointLocations(args)));
        transport.On("gotoTargets", args => Reply(() => GotoTargets(args)));
        transport.On("goto", args => Reply(() => GotoStatement((args.Int("targetId") ?? 0))));
    }

    /// <summary>
    ///  Gets the BASIC filters the Breakpoints view lists.
    /// </summary>
    private static (string Filter, string Label, string Description, bool Default)[] BasicFilters =>
    [
        (BasicStartFilter, "BASIC program start", "Stops at the first statement RUN runs, and where CONT resumes.", true),
        (BasicErrorsFilter, "BASIC errors", "Stops at the statement that fails when no ONERR GOTO or ON ERROR GOTO will take the error.", true),
        (BasicHandledFilter, "Handled BASIC errors", "Stops even when an error handler will take the error.", false),
        (BasicStopFilter, "BASIC program end", "Stops at STOP, END, the end of the program, and Ctrl-C or BREAK.", false)
    ];

    // The BASIC ROM's addresses, when its source or symbols apply to the ROM mapped now.
    private BasicRom? ActiveBasic => BasicRuntime is { Rom: { } rom } basic
        && (basic.RomInMemory || _debug.Knows(Target.Processor, rom.Gone)) ? rom : null;

    private bool BasicDirect => BasicRuntime?.InDirectMode ?? true;

    private int CurrentLine => BasicRuntime?.CurrentLine ?? 0;

    private bool HasBasicThread => _target is not null && BasicRuntime is { Dialect: not null, Rom: not null };

    // The threads: the CPU's, and BASIC's on a machine with a BASIC the debugger knows.
    // Pascal's too once its interpreter is found, and each other processor's while the machine has it.
    private JsonArray Threads()
    {
        // As a JsonNode, so the array takes it with Add(JsonNode) rather than Add<T>, which Native AOT cannot compile.
        string name = _target?.Processor.ThreadName ?? "CPU";
        JsonArray threads = [(JsonNode)new JsonObject { ["id"] = 1, ["name"] = name }];
        if (_target is not null && HasBasicThread)
        {
            threads.Add((JsonNode)new JsonObject
            {
                ["id"] = BasicThread, ["name"] = "BASIC"
            });
        }

        if (_target is not null && HasPascalThread)
        {
            threads.Add((JsonNode)new JsonObject
            {
                ["id"] = PascalThread, ["name"] = "Pascal"
            });
        }

        foreach (CoprocessorThread coprocessor in CoprocessorThreads)
        {
            threads.Add((JsonNode)new JsonObject
            {
                ["id"] = coprocessor.Id, ["name"] = coprocessor.Processor.ThreadName
            });
        }

        return threads;
    }

    // Records the statement that starts at GONE, for the BASIC thread's top frame.
    private void ObserveBasic(ushort pc)
    {
        if (BasicRuntime is not { Rom: not null } basic
            || basic.StatementStart(pc) is not { } start
            || basic.InDirectMode)
        {
            return;
        }

        if (basic.ProgramMoves) { FollowProgram(); }
        _basicStatement = (start.Line, start.Address, basic.LiveStack);
        _basicEnded = false;
    }

    // Takes the statement and the breakpoints along when the program has gone to another place as it ran.
    private void FollowProgram()
    {
        if (FollowStatement()) { NotifyBasic(); }
    }

    // Takes the statement that runs along when the program has gone to another place, and says whether it has. A stop in the
    // middle of a statement comes here too, on its way to say what changed in memory.
    private bool FollowStatement()
    {
        int start = Basic.ProgramBounds(Interpreter.Memory).Start;
        if (_basicStart == start) { return false; }
        if (_basicStart is { } was && _basicStatement is { } last)
        {
            _basicStatement = last with { Address = last.Address + start - was };
        }

        _basicStart = start;
        return true;
    }

    /// <summary>
    ///  Checks where BASIC is before an instruction runs: a statement's start, an error, a stop, the prompt, or a
    ///  step leaving BASIC for machine code.
    /// </summary>
    /// <param name="pc">The instruction's address.</param>
    /// <returns>Whether the run stopped.</returns>
    private bool BasicStops(uint pc)
    {
        if (BasicRuntime is not { Rom: { } rom } basic) { return false; }
        if (_basicGoal is { } goal)
        {
            if (goal.Step == BasicStep.Into && goal.CallsMachine && !basic.InRom(pc))
            {
                Stopped("step", description: $"Machine code at ${pc:X4}");
                return true;
            }

            // A pause's deadline holds even while another ROM, such as the DFS, is paged in where BASIC is.
            if (goal.Step == BasicStep.Pause && Target.MachineTicks >= goal.Deadline)
            {
                Stopped("pause", threadId: BasicThread);
                return true;
            }
        }

        // BASIC's own addresses, all in the first 64 KB, mean BASIC only while it is paged in.
        if (pc > ushort.MaxValue || !basic.PagedIn) { return false; }

        if (basic.StatementStart((ushort)pc) is { } start)
        {
            // The program is back or whole again, before a statement of it that a breakpoint can be on.
            if (_basicVersion is null || _basicChangePending) { NotifyBasic(); }
            if (basic.ProgramMoves) { FollowProgram(); }
            return StatementStops(start.Line, start.Address);
        }

        pc = basic.Place((ushort)pc);
        if (pc == rom.Run) { _basicStarting = "RUN starts"; }
        if (pc == rom.Continue) { _basicStarting = "CONT resumes"; }
        if (pc == rom.Prompt)
        {
            _basicStarting = null;

            // BASIC is done with the program here, so it is as it will be, even where it does not look whole.
            if (_basicChangePending || BasicProgramBroken()) { NotifyBasic(); }
        }

        if (pc == rom.Prompt && _basicGoal is not null && ActiveBasic is not null)
        {
            Stopped("step", description: "BASIC is at its prompt.", threadId: BasicThread);
            return true;
        }

        if (basic.ProgramMoves && (pc == rom.Error || rom.Stops.ContainsKey((ushort)pc))) { FollowProgram(); }
        if (pc == rom.Error)
        {
            // An error stops the program by its own route, which passes the stop routines after it, unless it is one
            // that the program goes on from, as from a wrong answer to INPUT.
            _basicEnded = !Interpreter.Error().Handled;
            return ErrorStops();
        }

        if (!rom.Stops.TryGetValue((ushort)pc, out string? kind)) { return false; }
        if (kind is BasicRom.IntegerRanOff or BasicRom.UnhookedError)
        {
            // Running off the last line is an error, reported once BASIC has left the program, and an error raised
            // past the error routine's entry never reaches it: stop for either here.
            _basicEnded = true;
            return ErrorStops();
        }

        return EndStops(kind);
    }

    private bool StatementStops(int line, int address)
    {
        bool idle = _basicSites.Count == 0 && _basicGoal is null && _basicWatches.Count == 0 && _basicStarting is null;
        if (idle || ActiveBasic is null || BasicDirect) { return false; }

        // The program's first statement after RUN or CONT; a breakpoint or step stopping there is its one stop.
        string? starting = _basicStarting;
        _basicStarting = null;
        _basicStatement = (line, address, Interpreter.LiveStack);
        _basicEnded = false;
        if (_basicSites.TryGetValue(address, out List<(int Line, BreakpointState State)>? sites))
        {
            List<int> ids = [];
            string? error = null;
            foreach ((int number, BreakpointState state) in sites)
            {
                if (number != line || !BasicTriggers(state, out string? failed)) { continue; }
                ids.Add(state.Id);
                error ??= failed;
            }

            if (ids.Count != 0)
            {
                Stopped("breakpoint", [.. ids], description: error, threadId: BasicThread);
                return true;
            }
        }

        if (_basicWatches.Count != 0 && BasicWatchStops()) { return true; }

        if (starting is not null && BreaksOn(BasicStartFilterBit) && _basicGoal?.Step is not BasicStep.Entry)
        {
            Stopped("breakpoint", description: $"{starting} at {line}.", threadId: BasicThread);
            return true;
        }

        if (_basicGoal is not { } goal) { return false; }
        bool done = goal.Step switch
        {
            BasicStep.Over => BasicDepth() <= goal.Depth,
            BasicStep.Out => BasicDepth() < goal.Depth,
            _ => true
        };

        string reason = goal.Step switch
        {
            BasicStep.Pause => "pause",
            BasicStep.Entry => "entry",
            _ => "step"
        };

        if (done) { Stopped(reason, threadId: BasicThread); }
        return done;
    }

    private bool ErrorStops()
    {
        if (!BreaksOn(BasicErrorsFilterBit | BasicHandledFilterBit)) { return false; }
        // Another program at BASIC's error entry, one the Model 100's menu, TEXT or TELCOM catches with its own error
        // hook, or another ROM paged in, is not BASIC's error.
        if (ActiveBasic is null || BasicDirect || !Interpreter.PagedIn) { return false; }
        (int code, string message, bool handled) = Interpreter.Error();
        if (!BreaksOn(handled ? BasicHandledFilterBit : BasicErrorsFilterBit)) { return false; }
        string error = code == BasicRom.NoLine
            ? message
            : $"{message} in {CurrentLine}{(code < 0 ? "" : $" (code {code})")}";

        string description = handled ? $"{error}; the error handler will take it." : $"{error}.";

        Stopped("exception", description: description, exception: "basic-error", threadId: BasicThread);
        return true;
    }

    private bool EndStops(string kind)
    {
        if (ActiveBasic is null || BasicDirect) { return false; }
        if (kind is BasicRom.IntegerStop or BasicRom.Apple1Stop or BasicRom.IntegerEnd)
        {
            // Integer BASIC's errors and Control-C, and Apple-1 BASIC's errors and keys, stop at STOPPED AT, which
            // runs into END: only the first says why.
            bool reported = _basicEnded;
            _basicEnded = true;
            if (reported || !BreaksOn(BasicStopFilterBit)) { return false; }
            string why = kind switch
            {
                BasicRom.IntegerStop => "Ctrl-C",
                BasicRom.Apple1Stop => "A key",
                _ => "END"
            };

            Stopped("exception", description: $"{why} in {CurrentLine}.", exception: "basic-stop", threadId: BasicThread);
            return true;
        }

        string? what = kind switch
        {
            // Extended BASIC's main program ends at a SUB too, where it does what STOP does.
            "STOP" when StatementWord() == "SUB" => "the end of the program",
            "STOP" => StatementWord() is "STOP" or "END" ? StatementWord() : "Ctrl-C",
            BasicRom.StopOrInput => StatementWord() switch
            {
                "STOP" or "END" => StatementWord(),
                "INPUT" => "Ctrl-C or an empty INPUT",
                _ => "Ctrl-C"
            },
            BasicRom.StopOrBreak => StatementWord() == "STOP" ? "STOP" : "BREAK",
            BasicRom.StopStatement => "STOP",
            BasicRom.BreakKey => "BREAK",
            BasicRom.StopInInput => "STOP in INPUT",
            BasicRom.Breakpoint => StatementWord() == "BREAK" && _basicStatement?.Line == CurrentLine
                ? "BREAK"
                : "CLEAR or a breakpoint",
            "END" => "END",
            "ENDCON" or "PRGEND" => _basicEnded ? null : "the end of the program",
            _ => StatementWord() is "STOP" or "END" ? StatementWord() : "BREAK"
        };

        _basicEnded = kind is "STOP" or "END" or BasicRom.StopOrBreak or BasicRom.StopOrInput;
        if (what is null)
        {
            _basicEnded = false;
            return false;
        }

        if (!BreaksOn(BasicStopFilterBit)) { return false; }
        Stopped("exception", description: $"{what} in {CurrentLine}.", exception: "basic-stop", threadId: BasicThread);
        return true;
    }

    // Starts a step on the BASIC thread, which the run finishes at the next statement it is for.
    private void StepBasic(BasicStep step)
    {
        int depth = BasicDepth();
        if (step == BasicStep.Out && depth == 0)
        {
            throw new InvalidOperationException("BASIC is not in a GOSUB, a subprogram, a PROC or an FN.");
        }

        _basicGoal = new(step, depth, step == BasicStep.Into && CallsMachine(), ulong.MaxValue);
        Continue();
    }

    // Pauses the BASIC thread at the next statement, or now when BASIC is not running a program.
    private void PauseBasic()
    {
        if (ActiveBasic is null || BasicDirect || _run is not { IsCancellationRequested: false })
        {
            _run?.Cancel();
            Stopped("pause", threadId: BasicThread);
            return;
        }

        ulong deadline = Target.MachineTicks + (ulong)(Target.MachineHertz * PauseSeconds);
        _basicGoal = new(BasicStep.Pause, Depth: 0, CallsMachine: false, deadline);
    }

    // The GOSUBs in progress, from BASIC's stack as the statement began.
    private int BasicDepth() => BasicStackEntries().Count;

    // The GOSUB entries on BASIC's stack, most recent first: the line each was in and its text pointer.
    private List<(int Line, int TextPointer)> BasicStackEntries() => [.. BasicCallEntries().Select(entry => (entry.Line, entry.TextPointer))];

    // The calls in progress, most recent first: GOSUBs, and a BASIC's other kinds, as BBC BASIC's PROCs and FNs.
    private List<(int Line, int TextPointer, string Kind)> BasicCallEntries()
    {
        if (BasicRuntime?.Calls is { } calls) { return [.. calls]; }
        return [.. GosubEntries().Select(entry => (entry.Line, entry.TextPointer, "GOSUB"))];
    }

    // The GOSUB entries on BASIC's stack, most recent first: the line each was in and its text pointer.
    private List<(int Line, int TextPointer)> GosubEntries()
    {
        List<(int, int)> entries = [];
        if (BasicRuntime is not { Dialect: { } dialect } basic) { return entries; }
        if (basic.Gosubs is { } gosubs) { return [.. gosubs]; }
        int gosub = dialect.StackGosubToken;
        int forToken = dialect.StackForToken;
        int at = BasicStackTop;

        // BASIC 7.0's stack ends at STKBOT, and holds DO entries among the others.
        bool basic7 = dialect == BasicDialect.Basic7;
        int end = basic7 ? PetBasicDialect.Basic7StackBottom : 0xFFFB;
        for (int count = 0; count < MaximumStackEntries && at < end; count++)
        {
            int token = basic.Memory.Read(at);
            if (basic7 && token == PetBasicDialect.Basic7DoToken)
            {
                at += PetBasicDialect.Basic7DoSize;
            }
            else if (token == forToken)
            {
                at += basic.ForSize;
            }
            else if (token == gosub)
            {
                entries.Add((Word(at + 1), Word(at + 3)));
                at += basic.GosubSize;
            }
            else
            {
                break;
            }
        }

        return entries;
    }

    // BASIC's most recent stack entry: as the current statement began, else as BASIC saved it.
    private int BasicStackTop => _basicStatement is { } last && last.Line == CurrentLine ? last.Stack : Interpreter.Stack;

    // The program as the machine-program document shows it, made again when the program changes.
    private BasicView? View()
    {
        string version = BasicVersion();
        if (_basicView?.Version == version) { return _basicView; }
        BasicDialect dialect = Basic;
        try
        {
            BasicProgram program = BasicProgram.Read(dialect, Interpreter.Memory);
            Dictionary<int, int> addresses = [];
            if (dialect.LineAddresses(Interpreter.Memory) is { } placed)
            {
                foreach ((int number, int start) in placed) { addresses[number] = start; }
            }
            else
            {
                int address = dialect.ProgramBounds(Interpreter.Memory).Start;
                foreach (BasicLine line in program.Lines)
                {
                    addresses.TryAdd(line.Number, address);
                    address += line.Tokens.Length + dialect.LineOverhead;
                }
            }

            _basicView = new(version, BasicSource.Analyze(program.ToText(), dialect), addresses);
        }
        catch (InvalidDataException)
        {
            _basicView = null;
        }

        return _basicView;
    }

    // The line, statement and text of an address in the program.
    private static (BasicSourceLine Line, int Statement)? Locate(BasicView view, int number, int address)
    {
        if (view.Line(number) is not { } line || !view.Addresses.TryGetValue(number, out int start)) { return null; }
        return (line, line.StatementAt(address - start - (view.Source.Dialect?.LineHeader ?? 4)));
    }

    // The first reserved word of the statement that started last, in English.
    private string? StatementWord()
    {
        if (_basicStatement is not { } statement || BasicRuntime?.Dialect is not { } dialect) { return null; }
        IBasicMemory text = TextMemory;
        if (dialect is Level1Dialect) { return Level1Dialect.StatementWord(text, statement.Address); }

        // A SmartBASIC statement is its length byte, then its token.
        if (dialect is SmartBasicDialect) { return SmartBasicSyntax.StatementName(text.Read(statement.Address + 1)); }
        if (dialect is AtariBasicDialect)
        {
            // An Atari BASIC statement is its offset byte, then the statement's token, which numbers its word up to the
            // implied LET's and ERROR-'s tokens, which have none.
            int code = text.Read(statement.Address + 1);
            return code < AtariBasicSyntax.ImpliedLet ? dialect.Keywords[code] : null;
        }

        // In Extended BASIC it may be one after THEN or ELSE.
        int at = dialect is TiExtendedBasicDialect ? Word(TiExtendedBasicDialect.StatementPointer) : statement.Address;
        for (int count = 0; text.Read(at) == ' ' && count < 8; count++) { at++; }
        ReadOnlySpan<byte> token = [text.Read(at), text.Read(at + 1)];
        return dialect.KeywordAt(token, 0, out _) is { } word ? dialect.EnglishWord(word) : null;
    }

    // Whether an Atari BASIC statement calls USR: its tokens after its offset byte and token, passing over constants
    // and strings, to the ":" or the line's end. REM and DATA keep text, and an ERROR- line its text as typed.
    private static bool AtariCallsMachine(IBasicMemory text, int address)
    {
        if (text.Read(address + 1) is AtariBasicDialect.RemStatement or AtariBasicDialect.DataStatement or AtariBasicSyntax.ErrorToken)
        {
            return false;
        }

        for (int at = address + 2, count = 0; count < 256; count++)
        {
            byte value = text.Read(at);
            if (value == AtariBasicDialect.NumberToken)
            {
                at += 1 + AtariNumbers.Size;
            }
            else if (value == AtariBasicDialect.StringToken)
            {
                at += 2 + text.Read(at + 1);
            }
            else if (value is AtariUsr)
            {
                return true;
            }
            else if (value is AtariStatementEnd or AtariBasicDialect.LineEnd)
            {
                return false;
            }
            else
            {
                at++;
            }
        }

        return false;
    }

    // Atari BASIC's USR token, and the ":" that ends a statement.
    private const byte AtariUsr = 0x3F;
    private const byte AtariStatementEnd = 0x14;

    // Whether the statement that started last calls machine code: CALL, &, USR or SYSTEM, Business BASIC's PERFORM
    // and EXFN., or Color BASIC's and the Dragon's EXEC.
    private bool CallsMachine()
    {
        if (_basicStatement is not { } statement || BasicRuntime?.Dialect is not { } dialect) { return false; }
        if (dialect is IntegerBasicDialect)
        {
            byte[] tokens = new byte[256];
            for (int index = 0; index < tokens.Length; index++)
            {
                tokens[index] = TextMemory.Read(statement.Address + index);
            }

            return IntegerBasic.CallsMachine(tokens);
        }

        // SmartBASIC's is CALL's, &'s or USR's, among its statement's tokens.
        if (dialect is SmartBasicDialect) { return SmartBasicDialect.CallsMachine(TextMemory, statement.Address); }

        // TI BASIC has only CALL's subprograms, with one statement on a line, and in Extended BASIC it can be after THEN
        // or ELSE.
        if (dialect is TiExtendedBasicDialect) { return TiExtendedBasicDialect.Calls(TextMemory, statement.Address); }
        if (dialect is TiBasicDialect) { return TextMemory.Read(statement.Address) == TiBasicDialect.Call; }

        // Atari BASIC's machine code is USR's: its token, past the statement's offset and token.
        if (dialect is AtariBasicDialect)
        {
            return AtariCallsMachine(TextMemory, statement.Address);
        }

        // Spectrum BASIC's and ZX81 BASIC's is USR's, and the values of the statement's numbers can have any bytes.
        if (dialect is SinclairBasicDialect sinclair)
        {
            return sinclair.CallsMachine(TextMemory, statement.Address);
        }

        // Locomotive BASIC's is CALL's or a command's after a bar, and its numbers can have any bytes too.
        if (dialect is LocomotiveBasicDialect)
        {
            return LocomotiveBasicDialect.CallsMachine(TextMemory, statement.Address);
        }

        bool inString = false;
        IBasicMemory text = TextMemory;
        for (int at = statement.Address; at < statement.Address + 256; at++)
        {
            byte value = text.Read(at);
            if (value == 0 || (value == ':' && !inString)) { break; }
            if (value == '"') { inString = !inString; }

            // A function after a prefix, such as Business BASIC's $FF, is read with it: REC('s token alone would be
            // EXFN.
            ReadOnlySpan<byte> token = [value, text.Read(at + 1)];
            if (!inString && dialect.KeywordAt(token, 0, out int length) is { } word)
            {
                // Color BASIC's and the Dragon's EXEC runs machine code; Business BASIC's reads a file as typed input.
                string english = dialect.EnglishWord(word);
                if (s_machineCalls.Contains(english)
                    || (english == "EXEC" && dialect.Name is "colorbasic" or "dragonbasic"))
                {
                    return true;
                }

                at += length - 1;
            }
        }

        return false;
    }

    // The BASIC thread's frames: the current statement, then each GOSUB's.
    private JsonObject BasicStackTrace()
    {
        List<JsonNode?> frames = [];
        BasicView? view = ActiveBasic is null ? null : View();
        BasicFile? file = view is null ? null : InSyncFile();
        if (ActiveBasic is null)
        {
            frames.Add(new JsonObject
            {
                ["id"] = BasicFrameBase,
                ["name"] = "BASIC: not running",
                ["line"] = 0,
                ["column"] = 0
            });
        }
        else if (BasicDirect)
        {
            frames.Add(new JsonObject
            {
                ["id"] = BasicFrameBase,
                ["name"] = "BASIC: ready",
                ["line"] = 0,
                ["column"] = 0
            });
        }
        else
        {
            int line = CurrentLine;
            int address = _basicStatement is { } last && last.Line == line
                ? last.Address
                : view?.Addresses.GetValueOrDefault(line) + Basic.LineHeader ?? 0;

            string note = Interpreter.InRom(Target.Processor.ProgramCounter) ? "" : $" (in machine code at ${Target.Processor.ProgramCounter:X4})";
            frames.Add(BasicFrame(view, file, frames.Count, line, address, note));

            // A pointer is to the character before one in the calling statement, but for MBASIC's, Altair Extended BASIC's
            // and MSX BASIC's, which is past the line number, at the end of the statement.
            int into = Basic is MbasicDialect ? 0 : 1;
            foreach ((int caller, int pointer, string kind) in BasicCallEntries())
            {
                frames.Add(BasicFrame(view, file, frames.Count, caller, pointer + into, $" ({kind})"));
            }
        }

        return new JsonObject { ["stackFrames"] = frames.ToJsonArray(), ["totalFrames"] = frames.Count };
    }

    private JsonObject BasicFrame(BasicView? view, BasicFile? file, int index, int number, int address, string note)
    {
        string name = number.ToString(CultureInfo.InvariantCulture);
        if (view is null || Locate(view, number, address) is not { } at)
        {
            return new JsonObject
            {
                ["id"] = BasicFrameBase + index,
                ["name"] = name + note,
                ["line"] = 0,
                ["column"] = 0
            };
        }

        name = $"{number}: {view.Text(at.Line, at.Statement)}{note}";
        if (file is not null && FilePlace(file, number, at.Statement) is { } place)
        {
            return new JsonObject
            {
                ["id"] = BasicFrameBase + index,
                ["name"] = name,
                ["source"] = new JsonObject { ["name"] = Path.GetFileName(file.Path), ["path"] = file.Path },
                ["line"] = place.Line,
                ["column"] = place.Column
            };
        }

        string? path = BasicDocument;
        return new JsonObject
        {
            ["id"] = BasicFrameBase + index,
            ["name"] = name,
            ["source"] = path is null ? null : new JsonObject
            {
                ["name"] = path[(path.LastIndexOf('/') + 1)..],
                ["path"] = path
            },
            ["line"] = at.Line.Line + 1,
            ["column"] = at.Line.Statements[at.Statement].Column + 1
        };
    }

    private static bool IsBasicDocument(string? path) => path?.StartsWith("retrocore-basic:", StringComparison.OrdinalIgnoreCase) == true;

    // Whether the machine has other memory in the program's place. Breakpoints set then are bound, and a document read
    // then is read again, at its next statement, as after a change.
    private bool BasicProgramAway()
    {
        if (_target is null || BasicRuntime is not { ProgramPagedIn: false }) { return false; }
        _basicVersion = null;
        return true;
    }

    private const string ProgramAwayMessage = BasicProgramStore.AwayMessage;

    // Refuses to read or write the program for good while other memory is in its place.
    private void RequireBasicProgram()
    {
        if (BasicProgramAway())
        {
            throw new InvalidOperationException($"{ProgramAwayMessage} Let it run on, and try again.");
        }
    }

    // Breakpoints in the machine-program document: each on a statement, the line's first unless a column says.
    private JsonObject BasicBreakpoints(JsonObject args)
    {
        _basicBreakpoints = args;
        string path = Required((JsonObject)(args["source"] ?? new JsonObject()), "path");
        RemoveBasicSites(BasicGroup);
        HashSet<string> kept = [];
        List<JsonObject> responses = [];
        BasicView? view = _target is null || BasicRuntime?.Dialect is null || BasicProgramAway() ? null : View();
        _basicAnchors.Clear();
        _basicBoundLines = view is null ? [] : [.. view.Source.NumberedLines.Select(line => view.Source.Lines[line.Line])];
        JsonArray requested = args["breakpoints"] as JsonArray ?? [];
        for (int index = 0; index < requested.Count; index++)
        {
            if (requested[index] is not JsonObject breakpoint) { continue; }
            int line = (breakpoint.Int("line") ?? 0);
            int? column = breakpoint.Int("column");
            BreakpointState state = State(BasicGroup, $"{line}:{column}", breakpoint, kept);
            state.Kind = "breakpoint";
            state.Line = new(path, line);
            state.Location = $"BASIC line {line}";
            int? at = null;
            if (view is null || line < 1 || line > view.Source.NumberedLines.Count)
            {
                state.Problem ??= BasicProgramAway() ? ProgramAwayMessage : "There is no BASIC line here.";
            }
            else
            {
                BasicSourceLine source = view.Source.NumberedLines[line - 1];
                int statement = column is { } value ? source.StatementAtColumn(value - 1) : 0;
                at = source.Statements[statement].Column + 1;
                int address = view.Addresses[source.Number] + Basic.LineHeader + source.Statements[statement].Offset;
                state.Location = $"BASIC {view.Text(source, statement)} (line {source.Number})";
                if (!_basicSites.TryGetValue(address, out List<(int, BreakpointState)>? sites))
                {
                    sites = [];
                    _basicSites.Add(address, sites);
                }

                sites.Add((source.Number, state));
                _basicAnchors[index] = (source.Number, statement);
            }

            state.Response = new JsonObject
            {
                ["id"] = state.Id,
                ["verified"] = state.Problem is null,
                ["line"] = line,
                ["column"] = at,
                ["source"] = new JsonObject { ["name"] = path[(path.LastIndexOf('/') + 1)..], ["path"] = path }
            };

            responses.Add(Describe(state, changed: false));
        }

        Forget(BasicGroup, kept);
        return new JsonObject { ["breakpoints"] = responses.ToJsonArray() };
    }

    // Binds the BASIC breakpoints again after the program changes, and tells VS Code where each is now. A breakpoint
    // follows its BASIC line as the program is edited, and goes with it when the line is deleted. When the program is
    // gone, erased or replaced by another that keeps none of its lines, or BASIC itself changed, they all go.
    // retro/basic/breakpointsMoved tells the extension, which moves them in VS Code's list.
    private void RebindBasicBreakpoints()
    {
        if (_basicBreakpoints is not { } request) { return; }
        string path = Required((JsonObject)(request["source"] ?? new JsonObject()), "path");
        BasicView? view = BasicRuntime?.Dialect is null ? null : View();
        bool gone = view is null
            || view.Source.NumberedLines.Count == 0
            || !string.Equals(path, BasicDocument, StringComparison.OrdinalIgnoreCase)
            || (_basicBoundLines.Count > 0
                && !view.Source.NumberedLines.Any(line => _basicBoundLines.Contains(view.Source.Lines[line.Line])));

        JsonArray requested = request["breakpoints"] as JsonArray ?? [];
        List<JsonObject> kept = [];
        List<JsonObject> moves = [];
        for (int index = 0; index < requested.Count; index++)
        {
            if (requested[index] is not JsonObject breakpoint) { continue; }
            (int Line, int? Column) from = ((breakpoint.Int("line") ?? 0), breakpoint.Int("column"));
            (int Line, int? Column)? to = from;
            if (gone || view is null)
            {
                to = null;
            }
            else if (_basicAnchors.TryGetValue(index, out (int Number, int Statement) anchor))
            {
                to = Follow(view, anchor, from.Column);
            }

            if (to is { } place)
            {
                JsonObject copy = (JsonObject)breakpoint.DeepClone();
                copy["line"] = place.Line;
                if (place.Column is { } column) { copy["column"] = column; }
                kept.Add(copy);
            }

            if (to == from) { continue; }
            JsonObject move = new() { ["line"] = from.Line, ["column"] = from.Column };
            if (to is { } moved)
            {
                move["toLine"] = moved.Line;
                move["toColumn"] = moved.Column;
            }

            moves.Add(move);
        }

        if (moves.Count > 0)
        {
            Notify("retro/basic/breakpointsMoved", new JsonObject { ["path"] = path, ["moves"] = moves.ToJsonArray() });
        }

        JsonObject rebound = (JsonObject)request.DeepClone();
        rebound["breakpoints"] = kept.ToJsonArray();
        foreach (JsonObject breakpoint in (BasicBreakpoints(rebound)["breakpoints"] as JsonArray ?? []).OfType<JsonObject>())
        {
            Notify("breakpoint", new JsonObject
            {
                ["reason"] = "changed",
                ["breakpoint"] = breakpoint.DeepClone()
            });
        }
    }

    // Where a breakpoint on a BASIC line's statement is in the document now: the line's place, and the statement's
    // column when the breakpoint has one; null when the line is gone.
    private static (int Line, int? Column)? Follow(BasicView view, (int Number, int Statement) anchor, int? column)
    {
        if (view.Line(anchor.Number) is not { } line) { return null; }
        int statement = Math.Min(anchor.Statement, line.Statements.Count - 1);
        return (line.Line + 1, column is null ? null : line.Statements[statement].Column + 1);
    }

    // The statements on a line of the machine-program document, where inline breakpoints can go.
    private JsonObject BreakpointLocations(JsonObject args)
    {
        string? path = (args["source"] as JsonObject)?.String("path");
        int line = (args.Int("line") ?? 0);
        if (path is not null && IsBasicFile(path) && InSyncFile() is { } file && Same(file.Path, Path.GetFullPath(path)))
        {
            BasicSourceLine? statementLine = file.Source.NumberedLines.FirstOrDefault(found => found.Line == line - 1);
            IReadOnlyList<BasicStatement> starts = statementLine?.Statements ?? [];
            JsonArray places = starts.Select(statement => new JsonObject
            {
                ["line"] = line,
                ["column"] = statement.Column + 1
            }).ToJsonArray();

            return new JsonObject { ["breakpoints"] = places };
        }

        if (!IsBasicDocument(path))
        {
            return new JsonObject { ["breakpoints"] = new JsonArray(new JsonObject { ["line"] = line }) };
        }

        if (View() is not { } view || line < 1 || line > view.Source.NumberedLines.Count)
        {
            return new JsonObject { ["breakpoints"] = new JsonArray() };
        }

        IEnumerable<BasicStatement> statements = view.Source.NumberedLines[line - 1].Statements;
        JsonArray locations = statements.Select(statement => new JsonObject
        {
            ["line"] = line,
            ["column"] = statement.Column + 1
        }).ToJsonArray();

        return new JsonObject { ["breakpoints"] = locations };
    }

    // Where Set Next Statement can go on a line of the machine-program document: its statements.
    private JsonObject GotoTargets(JsonObject args)
    {
        string? path = (args["source"] as JsonObject)?.String("path");
        int line = (args.Int("line") ?? 0);
        int? column = args.Int("column");
        if (View() is not { } view) { return new JsonObject { ["targets"] = new JsonArray() }; }

        // A workspace file's line is its program line in the machine-program document, whose index the target names.
        BasicSourceLine? place = null;
        int machineLine = line;
        if (path is not null && IsBasicFile(path) && InSyncFile() is { } file && Same(file.Path, Path.GetFullPath(path)))
        {
            place = file.Source.NumberedLines.FirstOrDefault(found => found.Line == line - 1);
            machineLine = place is null ? 0 : view.Source.NumberedLines.ToList().FindIndex(found => found.Number == place.Number) + 1;
        }
        else if (!IsBasicDocument(path))
        {
            return new JsonObject { ["targets"] = new JsonArray() };
        }

        if (machineLine < 1 || machineLine > view.Source.NumberedLines.Count)
        {
            return new JsonObject { ["targets"] = new JsonArray() };
        }

        BasicSourceLine source = view.Source.NumberedLines[machineLine - 1];
        BasicSourceLine shown = place ?? source;
        int first = column is { } value ? shown.StatementAtColumn(value - 1) : 0;
        int count = column is null ? Math.Min(source.Statements.Count, shown.Statements.Count) : 1;
        return new JsonObject
        {
            ["targets"] = Enumerable.Range(first, count).Select(statement => new JsonObject
{
                ["id"] = (machineLine << 8) | statement,
                ["label"] = $"{source.Number}: {view.Text(source, statement)}",
                ["line"] = line,
                ["column"] = shown.Statements[statement].Column + 1
}).ToJsonArray()
        };
    }

    // Set Next Statement: BASIC continues at another statement, as a GOTO would, keeping its GOSUBs and FORs.
    private JsonObject GotoStatement(int target)
    {
        if (ActiveBasic is null
            || !Target.Processor.IsInstructionBoundary
            || Interpreter.StatementStart((ushort)Target.Processor.ProgramCounter) is null
            || BasicDirect)
        {
            throw new InvalidOperationException(NotAtStatement);
        }

        BasicView view = View() ?? throw new InvalidOperationException("BASIC has no program.");
        int line = target >> 8;
        int statement = target & 0xFF;
        BasicSourceLine source = view.Source.NumberedLines[line - 1];
        int address = view.Addresses[source.Number] + Basic.LineHeader + source.Statements[statement].Offset;
        Interpreter.SetStatement(source.Number, address - 1);
        _basicStatement = (source.Number, address, Interpreter.LiveStack);
        Stopped("goto", threadId: BasicThread);
        return [];
    }
}
