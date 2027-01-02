// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

internal sealed partial class DebugSession
{
    // The version of the program in memory the last retro/basic/changed event gave.
    private string? _basicVersion;

    // Whether the last look for a change of the program found it broken, as while BASIC moves it.
    private bool _basicChangePending;

    /// <summary>
    ///  Gets or sets how long, in the machine's seconds, a save waits for a running program to reach the start of a
    ///  statement: a quarter of a second, after which it runs on for a while more to BASIC's own code. A
    ///  test sets it to 0 so that the save looks for BASIC's code from where the machine stopped.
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

    // Writes a program into memory, and says so when BASIC went back to its prompt for it.
    private JsonObject StoreBasic(BasicProgram program, IReadOnlyList<BasicDiagnostic> diagnostics)
    {
        BasicProgramStore store = BasicStore;
        if (!Interpreter.InDirectMode) { ForgetBoundaries(); }
        bool returned;
        try
        {
            returned = store.Store(program);
        }
        catch (InvalidOperationException)
        {
            // The program is announced again once its memory is back.
            BasicProgramAway();
            if (store.HasRun)
            {
                ForgetBoundaries();
                Refresh(hasMoved: true);
            }

            throw;
        }

        if (store.HasRun) { ForgetBoundaries(); }
        if (returned)
        {
            Notify("output", new JsonObject
            {
                ["category"] = "console",
                ["output"] = "BASIC is back at its prompt; the program is saved.\n"
            });
        }

        Refresh(hasMoved: returned || store.HasRun);
        return new JsonObject
        {
            ["success"] = true,
            ["diagnostics"] = Diagnostics(diagnostics).ToJsonArray(),
            ["version"] = BasicVersion(),
            ["returnedToPrompt"] = returned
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

    private BasicProgramStore BasicStore =>
        new(Target, Interpreter, place => _debug.Knows(Target.Processor, place))
        {
            StatementWaitSeconds = StatementWaitSeconds
        };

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

    // Looks for a change of the program, at any place in BASIC's code. While BASIC moves the program or loads it, a look would
    // find few of its lines or none, and lose the others' breakpoints, so that waits for a later look, or for BASIC to be at a
    // statement or its prompt.
    private void LookForBasicChange()
    {
        if (BasicProgramBroken())
        {
            _basicChangePending = true;
            return;
        }

        NotifyBasic();
    }

    private bool BasicProgramBroken() =>
        _target is not null
            && BasicRuntime is { Dialect: { } dialect, ProgramPagedIn: true } basic
            && !dialect.IsProgramWhole(basic.Memory);

    // Sends retro/basic/changed when the program's bytes have changed since the last one sent. While the machine has other
    // memory in the program's place, its bytes are not the program's, whose breakpoints would go with it.
    // A program that has moved takes the statement that runs along first.
    private void NotifyBasic()
    {
        if (BasicRuntime is not { Dialect: not null, ProgramPagedIn: true } basic) { return; }
        if (basic.ProgramMoves) { FollowStatement(); }
        _basicChangePending = false;
        string version = BasicVersion();
        if (version == _basicVersion) { return; }
        _basicVersion = version;
        Notify("retro/basic/changed", new JsonObject { ["version"] = version });
        RebindBasicBreakpoints();
        RebindBasicFileBreakpoints();
        NoteLaunchedFile();
    }

    // Identifies the program in memory, or "none" while BASIC has not set one up.
    private string BasicVersion()
    {
        // Throws when there is no BASIC in memory that the debugger supports.
        _ = Basic;
        return BasicStore.Version();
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
