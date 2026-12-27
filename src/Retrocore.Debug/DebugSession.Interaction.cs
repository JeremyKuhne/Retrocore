// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

internal sealed partial class DebugSession
{
    private InteractionRun? _interaction;
    private InputBatch? _lastInput;
    private readonly Queue<InputBatch> _typing = new();
    private long _launchId;
    private long _nextRun;
    private long _nextBatch;
    private long _textRevision;
    private bool _textOnly;
    private string _textPolicy = "manual";
    private string _textSurface = "visibleText";
    private DebugTextSurface? _lastText;
    private ConsoleCapture? _consoleCapture;
    private bool _captureFailed;

    private void RegisterInteraction(DapTransport transport)
    {
        transport.On("retro/text", args => Reply(() => Snapshot(TextSurface(args.String("surface")))));
        transport.On("retro/snapshot", args => Reply(() => Snapshot(SnapshotSurface(args.String("surface")))));
        transport.On("retro/runUntil", args => Reply(() => RunUntil(args)));
        transport.On("retro/run/cancel", args => Reply(() =>
        {
            if (args.Long("launchId") != _launchId || _interaction is not { } run || args.Long("runId") != run.Id)
            {
                return new JsonObject { ["cancelled"] = false };
            }

            RetireWorker();
            CompleteInteraction("cancelled");
            Stopped("pause", description: "The automation run was cancelled.");
            return new JsonObject { ["cancelled"] = true };
        }));

        transport.On("retro/input/status", _ => Reply(() => WithIdentity(InputStatus())));
        transport.On("retro/console/read", args => Reply(() =>
        {
            ConsoleCapture capture = _consoleCapture ?? throw new InvalidOperationException("No console sink is enabled.");
            int count = args.Int("maxBytes") ?? 4096;
            ArgumentOutOfRangeException.ThrowIfNegativeOrZero(count);
            return WithIdentity(capture.Read(count));
        }));
    }

    private void ConfigureInteraction(JsonObject args)
    {
        _textPolicy = args.String("textPolicy") switch
        {
            null or "manual" => "manual",
            string policy when policy is "onStop" or "onInputWait" or "changes" => policy,
            _ => throw new ArgumentException("textPolicy must be manual, onStop, onInputWait or changes.")
        };

        _textSurface = TextSurface(args.String("textSurface"));
        _lastText = null;
        _textRevision = 0;
        _consoleCapture = null;
        _captureFailed = false;
        if (args.Object("consoleCapture") is { } capture)
        {
            string sink = Required(capture, "sink");
            int capacity = capture.Int("capacity") ?? 65_536;
            ArgumentOutOfRangeException.ThrowIfLessThan(capacity, 1);
            ArgumentOutOfRangeException.ThrowIfGreaterThan(capacity, 1_048_576);
            if (!Target.Input.SetConsoleSink(sink, CaptureConsoleByte))
            {
                throw new ArgumentException($"Console sink '{sink}' is not supported on this target.");
            }

            _consoleCapture = new(capacity);
        }
    }

    private static string TextSurface(string? surface) => surface switch
    {
        null or "visibleText" => "visibleText",
        "textMemory" => "textMemory",
        "editor" => "editor",
        _ => throw new ArgumentException("The text surface must be visibleText, textMemory or editor.")
    };

    // The display that snapshots and text reads look at: the one the machine is shown on first, such as the 128's
    // 80-column screen for a launch with display 80.
    private IDisplay ReadDisplay => Target.StartDisplay;

    private static string SnapshotSurface(string? surface) => surface == "screen" ? "screen" : TextSurface(surface);

    private JsonObject WithIdentity(JsonObject body)
    {
        body["launchId"] = _launchId;
        return body;
    }

    private JsonObject Snapshot(string surface, DebugTextSurface? state = null)
    {
        JsonObject snapshot = WithIdentity(new JsonObject
        {
            ["surface"] = surface,
            ["revision"] = ++_textRevision,
            ["cycles"] = Target.CycleCount
        });

        if (surface == "screen")
        {
            IDisplay display = ReadDisplay;
            JsonObject? video = display.Video();
            snapshot["supported"] = video is not null;
            if (video is not null)
            {
                video["pixels"] = Convert.ToBase64String(display.Render());
                snapshot["video"] = video;
                snapshot["monitor"] = display.Monitor;
                bool terminal = Target is Apple1DebugTarget
                    or AltairDebugTarget
                    or ImsaiDebugTarget
                    or Trs80Model100DebugTarget
                    or IOsi400DebugTarget;

                snapshot["semantics"] = terminal ? "displayBuffer" : "scanned";
            }

            return snapshot;
        }

        state ??= ReadDisplay.ReadTextSurface(surface);
        snapshot["supported"] = state is not null;
        if (state is null) { return snapshot; }

        snapshot["machine"] = state.Machine;
        snapshot["model"] = state.Model;
        snapshot["mode"] = state.Mode;
        snapshot["columns"] = state.Columns;
        snapshot["displayRows"] = state.DisplayRows;
        snapshot["firstRow"] = state.FirstRow;
        snapshot["rowCount"] = state.Rows.Length;
        snapshot["rows"] = state.Rows.ToJsonArray();
        snapshot["decoding"] = state.Decoding;
        if (state.Cursor is { } cursor)
        {
            snapshot["cursor"] = new JsonObject { ["row"] = cursor.Row, ["column"] = cursor.Column };
        }

        return snapshot;
    }

    private void NotifyTextChanges()
    {
        if (_textPolicy != "changes" || ReadDisplay.ReadTextSurface(_textSurface) is not { } next) { return; }
        if (_lastText is { } last
            && last with { Rows = next.Rows } == next
            && last.Rows.AsSpan().SequenceEqual(next.Rows))
        {
            return;
        }

        _lastText = next;
        Notify("retro/text/update", Snapshot(_textSurface, next));
    }

    private JsonObject RunUntil(JsonObject args)
    {
        if (!_launchReady || !_started)
        {
            throw new InvalidOperationException("The machine is not ready; finish launch and configurationDone first.");
        }

        if (_interaction is not null) { throw new InvalidOperationException("An automation run is already waiting."); }

        JsonObject stop = args.Object("stopOn") ?? throw new ArgumentException("stopOn is required.");

        string condition = Required(stop, "kind");
        string surface = TextSurface(stop.String("surface"));
        string? contains = null;
        ConsoleMatch? transcript = null;
        ushort? marker = null;
        switch (condition)
        {
            case "inputDemand":
                RequireGuestInput();
                break;
            case "screenContains":
            case "transcriptContains":
                contains = Required(stop, "contains");
                if (contains.Length is <= 0 or > 4096)
                {
                    throw new ArgumentException("contains must have 1–4096 characters.");
                }

                if (condition == "transcriptContains")
                {
                    if (_consoleCapture is null || _consoleCapture.Overflowed || contains.Any(character => character > '\x7F'))
                    {
                        throw new ArgumentException("A working ASCII console sink is required for transcriptContains.");
                    }

                    transcript = new(contains);
                }
                else if (ReadDisplay.ReadTextSurface(surface) is null)
                {
                    throw new ArgumentException($"Text surface '{surface}' is unavailable on this target.");
                }

                break;
            case "instruction":
                int address = stop.Int("address") ?? throw new ArgumentException("An instruction address is required.");
                ArgumentOutOfRangeException.ThrowIfNegative(address);
                ArgumentOutOfRangeException.ThrowIfGreaterThan(address, ushort.MaxValue);
                marker = (ushort)address;
                break;
            default:
                throw new ArgumentException($"Unknown stop condition '{condition}'.");
        }

        string policy = args.String("policy") switch
        {
            null or "scripted" => "scripted",
            "live" => "live",
            _ => throw new ArgumentException("policy must be scripted or live.")
        };

        // maxSeconds gives the budget in the machine's own time, for a client that does not know its clock.
        int seconds = 60;
        if (args.Long("maxCycles") is null && args.Int("maxSeconds") is { } maxSeconds)
        {
            if (maxSeconds <= 0) { throw new ArgumentException("maxSeconds must be positive."); }
            seconds = maxSeconds;
        }

        long maxCycles = args.Long("maxCycles") ?? (long)Target.ClockHertz * seconds;
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(maxCycles);
        string? snapshot = args.Object("snapshot") is { } output ? SnapshotSurface(output.String("surface")) : null;

        InputBatch? batch = null;
        if (args["input"] is not (null or JsonObject))
        {
            throw new ArgumentException("input must be an object.");
        }

        if (args.Object("input") is { } input)
        {
            string text = Required(input, "text");
            if (_typing.Count != 0)
            {
                throw new InvalidOperationException("A physical paste is still queued.");
            }

            bool guest = input.String("backend") switch
            {
                null or "guestDemand" => true,
                "physical" => false,
                _ => throw new ArgumentException("The input backend must be guestDemand or physical.")
            };

            if (guest) { RequireGuestInput(); }
            batch = NewInput(text, guest, out _);
            _startup = null;
        }

        ulong start = Target.CycleCount;
        InteractionRun run = new(++_nextRun, start, (ulong)maxCycles)
        {
            Condition = condition,
            Policy = policy,
            Contains = contains,
            IgnoreCase = condition == "screenContains" && stop.Bool("ignoreCase") == true,
            Address = marker,
            Transcript = transcript,
            Snapshot = snapshot,
            Surface = surface,
            Input = batch,
            MatchArmed = stop.Bool("fresh") != true
        };

        _interaction = run;
        if (!IsRunning) { Continue(); }
        return WithIdentity(new JsonObject
        {
            ["runId"] = run.Id,
            ["startCycle"] = start,
            ["maxCycles"] = maxCycles,
            ["policy"] = policy,
            ["input"] = batch?.ToJson()
        });
    }

    private bool IsRunning => _run is { IsCancellationRequested: false };

    private void RequireManualExecution()
    {
        if (_interaction is not null)
        {
            throw new InvalidOperationException("Cancel or pause the automation run before stepping or continuing.");
        }
    }

    private void RequireGuestInput()
    {
        if (!Target.Input.SupportsGuestInput)
        {
            throw new InvalidOperationException("This target has no supported guest-input profile.");
        }
    }

    private GuestInputPath? InputDemand()
    {
        IDebugTarget target = Target;
        IDebugProcessor cpu = target.Processor;
        if (!ReferenceEquals(target.ActiveProcessor, cpu) || !cpu.IsInstructionBoundary || cpu.IsHeld)
        {
            return null;
        }

        if (target is Apple3DebugTarget { MayBeUnmappedConsoleWait: true }) { AddLoadedModules(); }
        return target.Input.WaitingForInput();
    }

    private JsonObject InputStatus(GuestInputPath? demand = null, InputBatch? batch = null)
    {
        demand ??= InputDemand();
        return new JsonObject
        {
            ["status"] = demand is not null ? "waiting" : Target.Input.SupportsGuestInput ? "unknown" : "unsupported",
            ["kind"] = demand is not null ? "blockingRead" : null,
            ["profile"] = demand?.Profile,
            ["source"] = demand is not null ? "keyboard" : null,
            ["delivery"] = demand?.Backend,
            ["devicePending"] = Target.Input.PendingKeys,
            ["cycles"] = Target.CycleCount,
            ["running"] = IsRunning,
            ["input"] = (batch ?? _interaction?.Input ?? _lastInput)?.ToJson()
        };
    }

    private InputBatch NewInput(string text, bool guest, out int skipped)
    {
        List<int> codes = TypedText.Codes(Target, text, out skipped);

        return _lastInput = new InputBatch(++_nextBatch, codes, skipped, guest);
    }

    private JsonObject TypeText(string text)
    {
        if (_interaction?.Input is not null) { throw new InvalidOperationException("An automation run owns input."); }
        InputBatch batch = NewInput(text, guest: false, out int skipped);
        if (batch.Pending > 0)
        {
            if (Target.Input.TypingPace is not null || _typing.Count != 0) { _typing.Enqueue(batch); }
            else
            {
                while (batch.Pending != 0) { batch.DeliverPhysical(Target, out _); }
            }
        }

        return new JsonObject
        {
            ["typed"] = batch.Pending + batch.Delivered,
            ["skipped"] = skipped + batch.Rejected
        };
    }

    private JsonObject PhysicalKey(int code)
    {
        if (code == 3)
        {
            // End automation but leave the worker running at the launch's speed so the guest can process the key.
            CompleteInteraction("interrupted");
            CancelPhysicalInput();
        }
        else if (_interaction?.Input is not null)
        {
            throw new InvalidOperationException("An automation run owns input.");
        }
        else if (_typing.Count != 0)
        {
            _lastInput = new InputBatch(++_nextBatch, [code], 0, guestDemand: false);
            _typing.Enqueue(_lastInput);
            return _lastInput.ToJson();
        }

        return new JsonObject { ["delivered"] = Target.Input.Key(code) ? 1 : 0 };
    }

    // The launch's startup script, until it is done, or the person types, or an automation run does.
    private StartupRun? _startup;
    private ulong _startupDue;

    // The image that the script loads, until it was seen that a drive has it.
    private string? _startupImage;

    private void RunStartup()
    {
        if (_startup is not { } startup || Target.MachineTicks < _startupDue) { return; }
        if (_startupImage is { } image)
        {
            _startupImage = null;
            if (!HasImage(image))
            {
                _startup = null;
                return;
            }
        }

        _startupDue = Target.MachineTicks + (ulong)(Target.MachineHertz * StartupRun.Pace);
        if (startup.Next(Target, ReadDisplay, typing: _typing.Count != 0) is { } text) { TypeText(text); }
        if (!startup.Done) { return; }
        _startup = null;
        if (startup.Failure is { } failure) { Say(failure); }
    }

    // Whether a drive has an image, or the machine's own copy of it, which can be known only by its name.
    private bool HasImage(string image)
    {
        string? copy = _machineFile?.Home?.CopyOf(image);
        string? folder = Path.GetDirectoryName(_machineFile?.Path);
        return Target.Devices.Installed.Select(device => device.Media?.Label).Any(label => label is not null
            && Path.IsPathFullyQualified(label)
            && (string.Equals(label, image, LaunchMedia.PathComparison)
                || string.Equals(label, copy, LaunchMedia.PathComparison)
                || (folder is not null
                    && MediaLibrary.Inside(folder, label) is not null
                    && string.Equals(Path.GetFileName(label), Path.GetFileName(image), LaunchMedia.PathComparison))));
    }

    private void CancelPhysicalInput()
    {
        _startup = null;
        while (_typing.TryDequeue(out InputBatch? batch)) { batch.Cancel(); }
        _typingDue = 0;
    }

    private void TypeNext()
    {
        InputBatch? batch = _typing.TryPeek(out InputBatch? paste)
            ? paste
            : _interaction?.Input is { GuestDemand: false } input ? input : null;

        if (batch is null || batch.Pending == 0) { return; }

        if (Target.Input.TypingPace is { } pace)
        {
            if (Target.MachineTicks < _typingDue) { return; }
            batch.DeliverPhysical(Target, out int code);
            _typingDue = Target.MachineTicks
                + (ulong)((code == '\r' ? pace.Line : pace.Key) * Target.MachineHertz / Target.ClockHertz);
        }
        else
        {
            while (batch.Pending != 0) { batch.DeliverPhysical(Target, out _); }
        }

        if (ReferenceEquals(batch, paste) && batch.Pending == 0) { _typing.Dequeue(); }
    }

    private bool _fastPaste;

    private void CaptureConsoleByte(byte code)
    {
        if (_consoleCapture?.Add(code, Target.CycleCount) == true) { _interaction?.Transcript?.Add(code); }
    }

    private bool StopOnCaptureOverflow()
    {
        if (_consoleCapture is not { Overflowed: true } || _captureFailed) { return false; }

        _captureFailed = true;
        RetireWorker();
        CompleteInteraction("captureOverflow");
        Stopped(
            "exception",
            description: "The console capture buffer overflowed. Its retained prefix can still be read.",
            exception: "consoleCapture");

        return true;
    }

    private bool ObserveInteraction(InteractionRun run, IDebugProcessor cpu, bool boundary, bool canAdvance)
    {
        ulong cycles = Target.CycleCount;
        // Execute can yield during a device hold, before the instruction or interrupt response has finished.
        bool deadline = cycles >= run.Deadline && (boundary || cpu is { IsIdle: true, InInstruction: false });
        InputBatch? batch = run.Input;
        GuestInputPath? demand = null;
        DebugTextSurface? captured = null;
        string? reason = null;
        if (batch is not null && (batch.Rejected != 0 || batch.Unconfirmed != 0))
        {
            reason = "inputNotAccepted";
        }
        else if (run.Condition == "instruction"
            && ReferenceEquals(cpu, Target)
            && boundary
            && Target.Processor.ProgramCounter == run.Address)
        {
            reason = "matched";
        }
        else if (run.Transcript is { Matched: true })
        {
            reason = "matched";
        }
        else if (run.Condition == "screenContains" && run.Contains is { } text && (deadline
            || run.LastSample is not { } last
            || Target.MachineTicks - last >= (ulong)Math.Max(1, Target.MachineHertz / 30)))
        {
            run.LastSample = Target.MachineTicks;
            captured = ReadDisplay.ReadTextSurface(run.Surface);
            StringComparison comparison = run.IgnoreCase ? StringComparison.OrdinalIgnoreCase : StringComparison.Ordinal;
            bool matched = captured is not null && string.Join('\n', captured.Rows).Contains(text, comparison);
            if (matched && run.MatchArmed) { reason = "matched"; }
            if (!matched) { run.MatchArmed = true; }
        }

        if (reason is null && (run.Condition == "inputDemand" || batch is { GuestDemand: true, NeedsInput: true }))
        {
            demand = InputDemand();
            if (demand is not null && run.Condition == "inputDemand" && batch is not { NeedsInput: true })
            {
                reason = "inputDemand";
            }
        }

        reason ??= deadline ? "cycleBudgetExceeded" : null;
        if (reason is not null)
        {
            if (run.Policy != "live") { RetireWorker(); }
            CompleteInteraction(reason, captured, demand);
            if (run.Policy == "live") { return false; }
            Stopped("pause", description: $"Automation run: {reason}.");
            _unchecked = Cpu.IsInstructionBoundary;
            return true;
        }

        if (canAdvance && demand is not null && batch is { GuestDemand: true, Pending: > 0, InFlight: false })
        {
            batch.Deliver(demand);
        }

        return false;
    }

    private void CompleteInteraction(string reason, DebugTextSurface? captured = null, GuestInputPath? demand = null)
    {
        if (_interaction is not { } run) { return; }
        _interaction = null;
        if (run.Policy == "scripted") { _paceAgain = true; }

        run.ReportResult(
            _launchId,
            Target.CycleCount,
            reason,
            () => InputStatus(demand, run.Input),
            surface => Snapshot(surface, surface == run.Surface ? captured : null),
            _textPolicy == "onInputWait" && reason == "inputDemand" ? _textSurface : null,
            Notify);
    }
}
