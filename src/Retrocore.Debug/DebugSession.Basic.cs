// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

internal sealed partial class DebugSession
{
    // How much longer, past StatementWaitSeconds, a save runs on to BASIC's own code when no statement came.
    private const double SettleSeconds = 0.25;

    private const ulong HashBasis = 0xCBF29CE484222325;
    private const ulong HashPrime = 0x100000001B3;

    private const string StopFirst = "Stop the program (Ctrl-C or BREAK), then save again.";
    private const string NoPromptMessage =
        $"BASIC is running a program, and the debugger has no source for this ROM to bring it back to its prompt. {StopFirst}";

    // The version of the program in memory the last retro/basic/changed event gave.
    private string? _basicVersion;

    /// <summary>
    ///  Gets or sets how long, in the machine's seconds, a save waits for a running program to reach the start of a
    ///  statement: a quarter of a second, after which it runs on for up to <see cref="SettleSeconds"/> more to BASIC's
    ///  own code. A test sets it to 0 so that the save looks for BASIC's code from where the machine stopped.
    /// </summary>
    internal double StatementWaitSeconds { get; set; } = 0.25;

    /// <summary>
    ///  Registers the BASIC program requests.
    /// </summary>
    /// <param name="transport">The protocol's wire.</param>
    private void RegisterBasic(DapTransport transport)
    {
        transport.On("retro/basic/program", _ => Reply(BasicProgramNow));
        transport.On("retro/basic/write", args => Reply(() => WriteBasic(Required(args, "text"))));
        transport.On("retro/basic/import", args => Reply(() => ImportBasic(Required(args, "path"), args.String("file"), args.Int("volume"))));
        transport.On("retro/basic/disk", args => Reply(() => BasicDiskFiles.List(Required(args, "path"), Basic)));
        transport.On("retro/basic/export", args => Reply(() => ExportBasic(args)));
    }

    private BasicDialect Basic =>
        Interpreter.Dialect ?? throw new InvalidOperationException(UnsupportedBasic);

    // The machine's BASIC, for a request that needs one.
    private IBasicRuntime Interpreter =>
        BasicRuntime ?? throw new InvalidOperationException(UnsupportedBasic);

    private IDebugTarget? _runtimesTarget;
    private IBasicRuntime? _cachedBasicRuntime;
    private PascalRuntime? _cachedPascalRuntime;

    // The BASIC the machine can host, or null when it hosts none the debugger knows; its Dialect is null while the
    // machine sees none in memory, as before SOS loads the Apple III's Business BASIC. Cached per launched target so
    // per-instruction boundary checks avoid scanning Runtimes.
    private IBasicRuntime? BasicRuntime
    {
        get
        {
            IDebugTarget target = Target;
            if (!ReferenceEquals(_runtimesTarget, target)) { RefreshRuntimes(); }
            return _cachedBasicRuntime;
        }
    }

    private void RefreshRuntimes()
    {
        IDebugTarget? current = _target;
        _runtimesTarget = current;
        _cachedBasicRuntime = null;
        _cachedPascalRuntime = null;
        if (current is null) { return; }

        IReadOnlyList<ILanguageRuntime> runtimes = current.Runtimes;
        for (int index = 0; index < runtimes.Count; index++)
        {
            switch (runtimes[index])
            {
                case IBasicRuntime basic when _cachedBasicRuntime is null:
                    _cachedBasicRuntime = basic;
                    break;
                case PascalRuntime pascal when _cachedPascalRuntime is null:
                    _cachedPascalRuntime = pascal;
                    break;
            }
        }
    }

    private const string UnsupportedBasic = "The debugger does not support this machine's BASIC yet.";

    // The program in memory as text, with the version that identifies its bytes.
    private JsonObject BasicProgramNow()
    {
        BasicDialect dialect = Basic;
        IBasicMemory memory = Interpreter.Memory;
        string text = "";
        string? error = null;
        if (BasicProgramAway())
        {
            error = ProgramAwayMessage;
        }
        else
        {
            try
            {
                text = BasicProgram.Read(dialect, memory).ToText();
            }
            catch (InvalidDataException exception)
            {
                error = exception.Message;
            }
        }

        return new JsonObject
        {
            ["dialect"] = dialect.Name,
            ["displayName"] = dialect.DisplayName,
            ["text"] = text,
            ["version"] = BasicVersion(),
            ["running"] = !Interpreter.InDirectMode,
            ["error"] = error
        };
    }

    private JsonObject WriteBasic(string text)
    {
        BasicDialect dialect = Basic;
        BasicParseResult parsed = BasicProgram.Parse(text, dialect);
        if (parsed.Dialect is { } named && named.Name != dialect.Name)
        {
            return Unsaved([new(0, BasicSeverity.Error, $"The machine runs {dialect.DisplayName}, not {named.DisplayName}.")]);
        }

        return parsed.Program is { } program ? StoreBasic(program, parsed.Diagnostics) : Unsaved(parsed.Diagnostics);
    }

    private JsonObject ImportBasic(string path, string? file, int? volume)
    {
        BasicDialect dialect = Basic;
        if (file is not null) { return StoreBasic(BasicDiskFiles.Read(path, volume, file, dialect), []); }
        byte[] bytes = File.ReadAllBytes(path);
        if (path.EndsWith(".cas", StringComparison.OrdinalIgnoreCase))
        {
            BasicProgram tape = BasicTape.Read(bytes, out _);
            return tape.Dialect.Name == dialect.Name
                ? StoreBasic(tape, [])
                : throw new InvalidOperationException($"The tape holds a {tape.Dialect.DisplayName} program, not {dialect.DisplayName}.");
        }

        // Every tokenized program has zero bytes, which end its lines; a text file has none. Level I's image may have
        // none, so it is told by its line numbers (Level1Dialect.IsImage).
        bool image = dialect is Level1Dialect
            ? Level1Dialect.IsImage(bytes)
            : bytes.AsSpan().IndexOf((byte)0) >= 0;

        if (image)
        {
            // A disk's own first bytes can read as a program, often an empty one, which would replace the one in memory.
            // Only Business BASIC's programs can be larger than 64K, and one that large has lines.
            bool large = bytes.Length > 0x10000;
            BasicProgram? program = (large && dialect is not BusinessBasicDialect) || BasicDiskFiles.IsDisk(path)
                ? null
                : BasicProgram.FromImage(dialect, bytes);

            if (program is null || (large && program.Lines.Count == 0))
            {
                throw new InvalidDataException($"{Path.GetFileName(path)} is a disk image or other large file, not a BASIC program.");
            }

            return StoreBasic(program, []);
        }

        return WriteBasic(File.ReadAllText(path));
    }

    private JsonObject ExportBasic(JsonObject args)
    {
        string path = Required(args, "path");
        return args.String("file") is { } file
            ? ExportBasicToDisk(path, args.Int("volume"), file, args.Bool("overwrite") ?? false)
            : ExportBasic(path, args.String("format"), args.String("name"));
    }

    private JsonObject ExportBasic(string path, string? format, string? name)
    {
        BasicDialect dialect = Basic;
        RequireBasicProgram();
        BasicProgram program = BasicProgram.Read(dialect, Interpreter.Memory);
        format ??= Path.GetExtension(path).ToLowerInvariant() switch
        {
            ".cas" => "tape",
            ".bas" or ".txt" => "text",
            _ => "tokenized"
        };

        switch (format)
        {
            case "text":
                File.WriteAllText(path, program.ToText(pragma: BasicText.DialectOfPath(path) is null));
                break;
            case "tape":
                char tape = (name ?? Path.GetFileName(path)).ToUpperInvariant().FirstOrDefault(char.IsAsciiLetterOrDigit, 'A');
                File.WriteAllBytes(path, BasicTape.Write(program, tape));
                break;
            case "tokenized":
                File.WriteAllBytes(path, program.ToImage());
                break;
            default:
                throw new ArgumentException($"'{format}' is not a BASIC format; use text, tokenized or tape.");
        }

        return new JsonObject { ["path"] = path, ["format"] = format, ["lines"] = program.Lines.Count };
    }

    // Writes the program as a file on a disk image, as BASIC's SAVE does.
    private JsonObject ExportBasicToDisk(string image, int? volume, string file, bool overwrite)
    {
        RequireBasicProgram();
        BasicProgram program = BasicProgram.Read(Basic, Interpreter.Memory);
        string? note = BasicDiskFiles.Write(image, volume, file, program, overwrite);
        return new JsonObject
        {
            ["path"] = image,
            ["format"] = "disk",
            ["file"] = file,
            ["lines"] = program.Lines.Count,
            ["note"] = note
        };
    }

    // Writes a program into memory. A running program is first brought to the start of a statement, and BASIC goes
    // back to its prompt afterwards, as it does when a line is typed.
    private JsonObject StoreBasic(BasicProgram program, IReadOnlyList<BasicDiagnostic> diagnostics)
    {
        BasicRom? prompt = null;
        if (!Interpreter.InDirectMode)
        {
            // A machine that knows another program is running, the Model 100 at its menu or in TEXT, refuses at once.
            if (!Interpreter.PagedIn && Interpreter.AwayMessage is { } away)
            {
                throw new InvalidOperationException(away);
            }

            // The ROM's addresses where its source maps them, or where the target says BASIC's code is in memory.
            prompt = Interpreter.Rom is { } rom
                && (Interpreter.RomInMemory || _debug.Position(Target.Processor, rom.StatementStart) is not null)
                    ? rom
                    : throw new InvalidOperationException(Interpreter.AwayMessage ?? NoPromptMessage);

            if (!ReachStatement(prompt))
            {
                // A program that ended while it was waited for is at the prompt already, which is where it is going.
                if (Interpreter.InDirectMode)
                {
                    prompt = null;
                }
                else
                {
                    // In the ROM, BASIC is between statements, but only if it is the ROM paged in, as a BBC Micro may
                    // be running the DFS in BASIC's place, and not in an interrupt's handler (ReachStatement).
                    if (!Interpreter.InRom(Target.Processor.ProgramCounter))
                    {
                        throw new InvalidOperationException(
                            $"BASIC did not reach a statement, and the CPU is at ${Target.Processor.ProgramCounter:X4}, outside the ROM. {StopFirst}");
                    }

                    if (!Interpreter.PagedIn)
                    {
                        throw new InvalidOperationException(
                            $"BASIC did not reach a statement, and another ROM is paged in at ${Target.Processor.ProgramCounter:X4}. {StopFirst}");
                    }

                    if (Target.Processor.CallStack.InInterrupt())
                    {
                        throw new InvalidOperationException(
                            $"BASIC did not reach a statement, and the CPU is in an interrupt's handler at ${Target.Processor.ProgramCounter:X4}. {StopFirst}");
                    }
                }
            }
        }

        RequireBasicProgram();

        // The ZX81 runs to where BASIC waits for a key, and then until it has shown the program, or gives up.
        ulong ticks = Target.MachineTicks;
        try
        {
            Interpreter.Write(program);
        }
        catch (InvalidOperationException) when (Target.MachineTicks != ticks)
        {
            ForgetBoundaries();
            Refresh(hasMoved: true);
            throw;
        }

        bool hasRun = Target.MachineTicks != ticks;
        if (hasRun) { ForgetBoundaries(); }
        if (prompt is not null)
        {
            Interpreter.EnterPrompt(prompt);
            Notify("output", new JsonObject
            {
                ["category"] = "console",
                ["output"] = "BASIC is back at its prompt; the program is saved.\n"
            });

        }

        Refresh(hasMoved: prompt is not null || hasRun);
        return new JsonObject
        {
            ["success"] = true,
            ["diagnostics"] = Diagnostics(diagnostics).ToJsonArray(),
            ["version"] = BasicVersion(),
            ["returnedToPrompt"] = prompt is not null
        };

        // Forgets what was read of the machine, and has a client that shows it stopped read all of it again if it has moved.
        void Refresh(bool hasMoved)
        {
            Invalidate();
            _hidden = 0;
            NotifyMemory();
            if (!hasMoved || _run is { IsCancellationRequested: false }) { return; }
            Notify("invalidated", new JsonObject { ["areas"] = new JsonArray("all") });
            NotifyFrame(running: false);
        }
    }

    // Runs to the statement dispatch, ignoring breakpoints, for at most StatementWaitSeconds of the machine's time,
    // then SettleSeconds more as below; ends between instructions either way. Returns whether it got there.
    //
    // A program waiting for a key, at INPUT or at the prompt after it ended, never gets there. Then it runs on, for at
    // most SettleSeconds more, to an instruction in BASIC's own code: in the ROM, BASIC's paged in, and in no
    // interrupt's handler. Where the wait happened to end is no place to save from: an IRQ may be at the RAM vector it
    // goes through, as the CoCo's $010C, or in its ROM handler, whose stacked registers the prompt would drop with
    // interrupts still masked; a handler returns long before the time runs out. For the same reason a statement start
    // reached inside a handler does not count.
    private bool ReachStatement(BasicRom rom)
    {
        ForgetBoundaries();
        ulong end = Target.MachineTicks + (ulong)(Target.MachineHertz * StatementWaitSeconds);
        ulong settled = end + (ulong)(Target.MachineHertz * SettleSeconds);
        while (true)
        {
            if (Target.Processor.IsInstructionBoundary)
            {
                if (Target.Processor.ProgramCounter <= ushort.MaxValue
                    && Interpreter.Place((ushort)Target.Processor.ProgramCounter) == rom.StatementStart
                    && Interpreter.PagedIn
                    && !Target.Processor.CallStack.InInterrupt())
                {
                    return true;
                }

                if (Target.MachineTicks >= end && (Target.MachineTicks >= settled || InBasicCode)) { return false; }
            }

            Target.Processor.StepCycle();
        }
    }

    // Whether the CPU is in BASIC's code, between instructions, rather than in another ROM, RAM or a handler.
    private bool InBasicCode =>
        Interpreter.InRom(Target.Processor.ProgramCounter)
            && Interpreter.PagedIn
            && !Target.Processor.CallStack.InInterrupt();

    private JsonObject Unsaved(IReadOnlyList<BasicDiagnostic> diagnostics) =>
        new JsonObject
        {
            ["success"] = false,
            ["diagnostics"] = Diagnostics(diagnostics),
            ["version"] = BasicVersion()
        };

    private static JsonArray Diagnostics(IReadOnlyList<BasicDiagnostic> diagnostics) =>
        diagnostics.Select(diagnostic => new JsonObject
            {
                ["line"] = diagnostic.Line,
                ["severity"] = diagnostic.Severity == BasicSeverity.Error ? "error" : "warning",
                ["message"] = diagnostic.Message
            }).ToJsonArray();

    // Sends retro/basic/changed when the program's bytes have changed since the last one sent. While the machine has other
    // memory in the program's place, its bytes are not the program's, whose breakpoints would go with it.
    // A program that has moved takes the statement that runs along first.
    private void NotifyBasic()
    {
        if (BasicRuntime is not { Dialect: not null, ProgramPagedIn: true } basic) { return; }
        if (basic.ProgramMoves) { FollowStatement(); }
        string version = BasicVersion();
        if (version == _basicVersion) { return; }
        _basicVersion = version;
        Notify("retro/basic/changed", new JsonObject { ["version"] = version });
        RebindBasicBreakpoints();
        RebindBasicFileBreakpoints();
        NoteLaunchedFile();
    }

    // Identifies the program in memory: a hash of where it is and its bytes, or "none" when BASIC is not set up. An
    // interpreter that rewrites its lines as it runs, as MBASIC caches line pointers, is hashed by the lines read
    // back, as VersionOf hashes a file.
    private string BasicVersion()
    {
        (int start, int end) = Basic.ProgramBounds(Interpreter.Memory);
        if (start == 0 || end < start + 2) { return "none"; }
        if (Basic.RewritesLines)
        {
            try
            {
                return VersionOf(BasicProgram.Read(Basic, Interpreter.Memory));
            }
            catch (InvalidDataException)
            {
                // A program being changed: its bytes say it is a different one.
            }
        }

        IBasicMemory text = TextMemory;
        ulong hash = HashBasis;
        hash = (hash ^ (ulong)start) * HashPrime;
        for (int address = start; address < end; address++)
        {
            hash = (hash ^ text.Read(address)) * HashPrime;
        }

        return hash.ToString("X16", CultureInfo.InvariantCulture);
    }

    private int Word(int address)
    {
        IBasicMemory memory = Interpreter.Memory;
        return memory.BigEndian
            ? (memory.Read(address) << 8) | memory.Read(address + 1)
            : memory.Read(address) | (memory.Read(address + 1) << 8);
    }

    // The machine's memory by the addresses BASIC's program and text pointers hold, which may reach banked memory.
    private IBasicMemory TextMemory => Basic.Text(Interpreter.Memory);
}
