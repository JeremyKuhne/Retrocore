// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Debug.Project;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Hosting.Project;
using Retrocore.Isa;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using System.Diagnostics;
using System.Globalization;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

/// <summary>
///  In-process debugger state with side-effect-free inspection and bounded source stepping, for any machine an
///  <see cref="IDebugTarget"/> describes.
/// </summary>
internal sealed partial class DebugSession
{
    // Machine requests the session forwards to the launched target, which may not support them.
    private const string OnlyBasic = "Only BASIC variables can be set here; change registers and memory in a memory view.";

    private static readonly string[] s_machineRequests =
    [
        "apple2/text",
        "retro/video",
        "apple2/beam",
        "apple2/disk",
        "apple2/sound",
        "apple2/button",
        "apple2/mouse",
        "apple2c/mouse",
        "apple2/fastDisk",
        "apple3/beam",
        "apple3/disk",
        "apple3/sound",
        "apple3/button",
        "apple3/fastDisk",
        "retro/media",
        "retro/sound",
        "retro/joystick",
        "apple1/clearScreen",
        "altair/clearScreen",
        "imsai/clearScreen",
        "osi400/clearScreen",
        "retro/paper",
        "trs80m2/key",
        "sol/key",
        "lisa/mouse",
        "atarist/key",
        "atarist/mouse",
        "ibmpc/key",
        "ibmpc/mouse",
        "tandy1000/key",
        "tandy1000/mouse",
        "mac/key",
        "mac/mouse",
        "alto/mouse",
        "alto/keyset",
        "msx/music",
        "apple2gs/key",
        "apple2gs/mouse",
        "atari/pen",
        KoalaPad.RequestName,
        Mouse1351.RequestName
    ];

    private readonly object _gate = new();
    private DebugInfo _debug = new();

    // The index of the first of the SDK's modules in _debug: the program's come before it, and the SDK's and those the
    // machine loads later, such as the Apple III's SOS drivers, from it on. Until a launch adds the SDK's, none is.
    private int _firstSdkModule = int.MaxValue;
    private DebugFrame[]? _frames;
    private DisplayFrame[]? _display;
    private readonly Dictionary<int, DebugFrame[]> _coprocessorFrames = [];
    private readonly Dictionary<int, DisplayFrame[]> _coprocessorDisplay = [];

    // How many innermost macro levels at the PC the top frame hides: a stop on a macro call line shows that line
    // until stepping in moves inward without running anything.
    private int _hidden;
    private IDebugTarget? _target;
    private bool _ended;
    private DapTransport? _transport;

    // The pixels the last retro/frame carried, which a running frame with the same picture leaves out.
    private byte[] _sentPixels = [];

    // The pixels the last retro/frame carried for each display after the main one, by index less one.
    private readonly List<byte[]> _sentOtherPixels = [];

    private CancellationTokenSource? _run;
    private int _nextBreakpoint = 1;
    private bool _stopOnEntry;
    private bool _isVSCode;
    private bool _stoppedInDisassembly;

    // Whether the breakpoints at the PC the last stop left are still to be checked: a data or beam breakpoint stops
    // between instructions, before the next one's breakpoints were looked at, so resuming checks them first.
    private bool _unchecked;

    // The last retro/devices event sent, to send another only when a device changes.
    private string? _devices;

    // The media label and warning the console last gave for each device, by its id, such as a tape for the other
    // Level's ROM: said once while that media stays in, and again once the device has been seen without it.
    private readonly Dictionary<string, string> _mediaWarnings = [];

    // Whether running keeps to the machine's real speed, rather than running as fast as it can.
    // The speed running keeps to, as a multiple of the machine's clock; 0 runs as fast as the host can.
    private double _speed = 1;

    // Set when the speed changes, so the running loop paces again from where the machine is.
    private volatile bool _paceAgain;

    // The measured speed, as a multiple of the clock: machine time against the wall clock over about half a
    // second of running, or NaN until a half second has run.
    private long _measureTime;
    private ulong _measureCycles;
    private ulong _measureTicks;
    private double _measured = double.NaN;
    private double _measuredHertz;

    // Each launch sends the initialized event and waits for its own configurationDone, so the breakpoints and
    // exception filters sent in answer to it are in place before the machine starts. A configurationDone that came
    // before any launch is kept here for the next launch; a launch takes it, so a later launch on the same connection
    // waits for its own.
    private bool _configured;

    // Whether a launch has been asked for on this connection, and whether the last one finished, so that its
    // configurationDone has a machine to start.
    private bool _launchAttempted;
    private bool _launchReady;
    private bool _started;

    // What the launch powers on to: the reset handler, a loaded program's entry, or (null) a BASIC launch already
    // past reset at the prompt.
    private string? _powerOn;
    private readonly Dictionary<string, JsonObject> _requested = [with(StringComparer.OrdinalIgnoreCase)];

    // The cycle the next paced physical key may go at.
    private ulong _typingDue;
    private readonly DebugLineCycles _lineCycles = new();
    private (string Path, int Line)? _cycleSource;
    private bool _cycleChangesOnly;
    private bool _sourceCyclesDirty = true;

    // The cycles run on the current line since they were last added to its count, and whether the line was entered
    // since then, so its count starts over. Counting here keeps the dictionary, and hashing the line's path, off
    // every cycle.
    private ulong _pendingLineCycles;

    // A processor that takes the bus, such as the SoftCard's Z80, while it finishes an instruction beside the machine's
    // CPU, that instruction's line, and the processor's own cycle count already counted on it.
    private IBusTakingProcessor? _busTail;
    private (string Path, int Line)? _busTailLine;
    private ulong _busTailMark;

    // The processors that take the bus, each with its own cycle count when the counts were last cleared.
    private readonly Dictionary<IBusTakingProcessor, ulong> _busClearedAt = [with(ReferenceEqualityComparer.Instance)];

    // The requests waiting for the lock running holds.
    private int _requestsWaiting;
    private bool _lineEntered;
    private readonly DebugCallCycles _callCycles = new();

    // The coprocessor's calls, on its own stack and in its own cycles: the SoftCard Z80's T-states.
    private readonly DebugCallCycles _coprocessorCallCycles = new();

    // Documented Keeps: contracts, checked when calls return; null when off or nothing documents one.
    private DebugContracts? _contracts;

    // Target.Peek, made once rather than at every instruction the contracts observe.
    private Func<uint, byte>? _peek;

    // The machine's recovery journal, when its launch gave a recoveryId, and the checkpoints that keep it.
    private RecoveryJournal? _journal;

    // The journal a launch looked at before building its machine, held until the launch takes it or fails.
    private RecoveryJournal? _looked;
    private JournalCheckpoints? _checkpoints;

    // Whether the last checkpoint could not write the target's own file (such as the Model 100's RAM image).
    private bool _recordingFailing;

    // The launch's recovery id, which names the history of a disk it built.
    private string? _recoveryId;

    // The machine file the machine was launched from, which it writes as its cards and media change; the configuration
    // the machine had as its launch completed, which running it does not write, null once the machine has changed; and
    // whether writing it has failed, said once.
    private MachineFileStart? _machineFile;
    private string? _machineFileLaunched;
    private bool _machineFileFailing;

    // The file the launch built its disk from, such as hello.s, which the notice of a rebuilt disk names; or null.
    private string? _builtFrom;

    // The disks the launch built afresh, for the keeper to keep each drive's last run as rebuilt when it changed.
    private readonly List<IMedium> _launchDisks = [];

    // Whether the console last said the journal cannot be written.
    private bool _journalFailing;
    private readonly SerialActionQueue _historyStatuses = new();

    // The run whose worker is running the machine now, under the lock: a stop the worker makes itself, at a
    // breakpoint or an exception, ends it without cancelling the run.
    private CancellationToken _running;
    private bool _stopOnContracts;

    // The project program's memory guard, whether its first write to an area stops, and that write's warning, which
    // stops at the instruction's end.
    private MemoryGuard? _memoryGuard;
    private bool _stopOnMemoryGuard;
    private string? _memoryGuardHit;
    private uint _instructionStart;

    // Whether the last Execute returned where a device's hold on the CPU ended, before the held instruction.
    private bool _holdReleased;

    // Whether the CPU a step asked the last Execute to follow, without the bus, finished an instruction beside the one
    // that had it.
    private bool _steppedFinished;
    private int _instructionStack;
    private bool _instructionStackInPageOne;

    /// <summary>
    ///  Registers the DAP and machine-view request handlers.
    /// </summary>
    /// <param name="transport">The protocol's wire, which also sends this session's events.</param>
    /// <param name="disconnect">The host shutdown callback.</param>
    internal void Register(DapTransport transport, Action disconnect)
    {
        _transport = transport;

        // An image changed on disk shows in its drive, even while the machine is stopped.
        MediaActions.SourcesChanged += SourcesChanged;
        transport.On("initialize", args =>
        {
            _isVSCode = args.String("clientID") is "vscode";
            return Capabilities();
        });

        transport.On("cancel", args =>
        {
            _ = args.Int("requestId");
            return new JsonObject();
        });

        transport.OnWithFollowUp("launch", args =>
        {
            bool configured = false;
            JsonObject body = Reply(() => LaunchHolding(args, out configured));
            return (body, configured ? StartConfiguredLaunch : null);
        });

        transport.On("setBreakpoints", args => Reply(() => Breakpoints(args)));
        transport.On("setFunctionBreakpoints", args => Reply(() => FunctionBreakpoints(args)));
        transport.On("setInstructionBreakpoints", args => Reply(() => InstructionBreakpoints(args)));
        transport.On("setDataBreakpoints", args => Reply(() => DataBreakpoints(args)));
        transport.On("dataBreakpointInfo", args => Reply(() => DataBreakpointInfo(args)));
        transport.On("setExceptionBreakpoints", args => Reply(() => ExceptionBreakpoints(args)));

        transport.On("exceptionInfo", args => Reply(() =>
        {
            (string id, string description) = _exception
                ?? throw new InvalidOperationException("The machine has not stopped on an exception.");

            return new JsonObject { ["exceptionId"] = id, ["description"] = description, ["breakMode"] = "always" };
        }));

        transport.On("disassemble", args => Reply(() => Disassemble(args)));
        transport.On("retro/breakpoints", args => Reply(() => BreakpointList(args)));
        transport.On("retro/memoryBanks", _ => Reply(MemoryBankList));
        transport.On("retro/memory/read", args => Reply(() => ReadMemoryRange(args)));
        transport.On("retro/memory/unsubscribe", args => Reply(() => UnsubscribeMemory(args)));
        transport.On("retro/memory/labels", args => Reply(() => MemoryLabels(args)));
        transport.On("retro/memory/listing", args => Reply(() => MemoryListing(args)));
        transport.On("retro/memory/mark", args => Reply(() => MemoryMark(args)));
        transport.On("retro/memory/note", args => Reply(() => MemoryNote(args)));
        transport.On("retro/memory/starts", args => Reply(() => MemoryStarts(args)));
        transport.On("retro/memory/find", args => Reply(() => MemoryFind(args)));
        transport.On("retro/memory/inspect", args => Reply(() => MemoryInspect(args)));
        transport.On("retro/memory/map", args => Reply(() => MemoryMap(args)));
        transport.On("retro/memory/numbers", args => Reply(() => MemoryNumbers(args)));
        transport.On("retro/memory/assemble", args => Reply(() => MemoryAssemble(args)));
        transport.On("retro/memory/export", args => Reply(() => MemoryExport(args)));
        transport.On("retro/memory/characters", _ => Reply(MemoryCharacters));
        transport.On("retro/memory/freeze", args => Reply(() => FreezeMemory(args)));
        transport.On("retro/memory/variable", args => Reply(() => MemoryVariable(args)));
        transport.On("configurationDone", args => Reply(() =>
        {
            // It starts the launch it configures. Before the first launch it waits for that launch; after a launch
            // that failed there is no launched machine to start, and once the launch has started, nothing is left to
            // configure.
            if (!_launchAttempted) { _configured = true; }
            else if (_launchReady) { Start(); }
            return [];
        }));

        transport.On("threads", args => Reply(() => new JsonObject { ["threads"] = Threads() }));
        transport.On("stackTrace", args => Reply(() =>
            args.Int("threadId") switch
            {
                BasicThread => BasicStackTrace(),
                PascalThread => PascalStackTrace(),
                _ => StackTrace(args)
            }));

        transport.On("scopes", args => Reply(() =>
            (args.Int("frameId") ?? 0) switch
            {
                >= BasicFrameBase and var frame => InScope(FrameScope(frame), BasicScopes),
                >= PascalFrameBase and var frame => PascalScopesOf(frame),
                _ => Scopes(args)
            }));

        transport.On("variables", args => Reply(() => WithoutMemoryReferences(Variables(args.Int("variablesReference") ?? 0))));
        transport.On("evaluate", args => Reply(() =>
        {
            string expression = Required(args, "expression");
            int frameId = args.Int("frameId") ?? 1;
            if (frameId is >= BasicFrameBase && HasBasicThread)
            {
                // BASIC names no memory, so an address Retrocore Memory opens while a BASIC frame is focused, such
                // as a label, is the CPU's.
                if (args.String("context") != AddressContext)
                {
                    return InScope(FrameScope(frameId), () => EvaluateBasic(expression));
                }

                frameId = 1;
            }

            // In a Pascal frame, a variable its listing names; other expressions are the CPU's, as the machine is now.
            if (frameId is >= PascalFrameBase and < BasicFrameBase)
            {
                if (PascalVariableNamed(frameId, expression.Trim()) is { } named && Pascal is { } pascal)
                {
                    return Evaluated(args, new JsonObject
                    {
                        ["result"] = PascalValue(pascal, named.At, named.Variable),
                        ["type"] = named.Variable.Type,
                        ["variablesReference"] = 0,
                        // On the Apple II, in main or auxiliary RAM by its bank, where Apple Pascal 1.3 keeps it.
                        ["memoryReference"] = PascalReference(named.At)
                    });
                }

                frameId = 1;
            }

            if (LocalNamed(frameId, expression.Trim()) is { } local)
            {
                return Evaluated(args, Local(local, frameId, "result"));
            }

            long value;
            DebugMemoryBank? bank;
            bool cpu;
            try
            {
                value = new ExpressionEvaluator(Target, FrameProcessor(frameId), _debug, expression, FrameRegisters(frameId), locals: () => LocalsOf(frameId))
                    .EvaluateReference(out bank, out cpu);
            }
            catch (FormatException) when (HasBasicThread
                && args.String("context") is "hover" or "watch"
                && !IsMnemonicHover(args, expression))
            {
                // A BASIC variable under the cursor while the CPU's frame is selected. An instruction's mnemonic is
                // not one: the editor shows the language server's hover for it.
                return EvaluateBasic(expression);
            }


            // A value among the CPU's addresses can open a memory view there; a bank-qualified one, in that bank. While
            // debugging, the editor shows this hover in place of the language server's, so a documented name
            // brings its ;; summary along.
            string result = bank is null ? $"${value:X} ({value})" : $"{bank.Name}:${value:X4}";
            if (args.String("context") == "hover" && SymbolSummary(expression) is { } summary)
            {
                result = $"{result} · {summary}";
            }

            if (FrozenIn(expression, frameId)) { result = $"{result} (frozen)"; }
            return Evaluated(args, new JsonObject
            {
                ["result"] = result,
                ["variablesReference"] = 0,
                // A value in a coprocessor's frame, such as the Z80's PC, opens memory in that CPU's address space,
                // unless cpu: names the machine's own.
                ["memoryReference"] = MemoryReferenceTo(value, bank ?? (cpu ? null : ThreadBank(FrameIndex(frameId).Thread)))
            });
        }));

        transport.On("setVariable", args => Reply(() =>
        {
            int reference = (args.Int("variablesReference") ?? 0);
            if (reference < BasicReferences) { throw new InvalidOperationException(OnlyBasic); }
            return SetBasicVariable(reference, Required(args, "name"), Required(args, "value"));
        }));

        transport.On("setExpression", args => Reply(() =>
        {
            if (!HasBasicThread) { throw new InvalidOperationException(OnlyBasic); }
            return InScope(
                FrameScope(args.Int("frameId")),
                () => SetBasic(Required(args, "expression"), Required(args, "value")));
        }));

        transport.On("readMemory", args => Reply(() => ReadMemory(args)));
        transport.On("writeMemory", args => Reply(() => WriteMemory(args)));

        transport.On("continue", args => Reply(() =>
        {
            RequireManualExecution();
            _basicGoal = null;
            _pascalGoal = null;
            Continue();
            return new JsonObject
            {
                ["allThreadsContinued"] = true
            };

        }));

        transport.On("pause", args => Reply(() =>
        {
            if (_interaction is null && OnBasic(args))
            {
                PauseBasic();
                return [];
            }

            if (_interaction is null && OnPascal(args))
            {
                StepPascal(PascalStep.Pause);
                return [];
            }

            Stopped("pause");
            return [];
        }));

        transport.On("next", args => Reply(() =>
        {
            RequireManualExecution();
            if (OnPascal(args)) { StepPascal(PascalStep.Over, Instruction(args)); }
            else if (OnBasic(args)) { StepBasic(BasicStep.Over); }
            else { Step(over: true, outOf: false, Instruction(args), args.Int("threadId") ?? 1); }
            return [];
        }));

        transport.On("stepIn", args => Reply(() =>
        {
            RequireManualExecution();
            if (OnPascal(args)) { StepPascal(PascalStep.Into, Instruction(args)); }
            else if (OnBasic(args)) { StepBasic(BasicStep.Into); }
            else { Step(over: false, outOf: false, Instruction(args), args.Int("threadId") ?? 1); }
            return [];
        }));

        transport.On("stepOut", args => Reply(() =>
        {
            RequireManualExecution();
            if (OnPascal(args)) { StepPascal(PascalStep.Out); }
            else if (OnBasic(args)) { StepBasic(BasicStep.Out); }
            else { Step(over: false, outOf: true, Instruction(args), args.Int("threadId") ?? 1); }
            return [];
        }));

        transport.On("disconnect", args => Reply(() =>
        {
            End();
            disconnect();
            return [];
        }));

        foreach (string name in s_machineRequests)
        {
            transport.On(name, args => Reply(() => MachineRequest(name, args)));
        }

        transport.On("retro/cycles", args => Reply(() =>
        {
            if (args.Bool("changesOnly") is { } changesOnly)
            {
                _cycleChangesOnly = changesOnly;
                _sourceCyclesDirty = true;
            }

            if (args.Bool("clear") == true)
            {
                _lineCycles.Clear();
                _pendingLineCycles = 0;
                _lineEntered = false;

                // The Z80's unfinished instruction, or the one it waits at, counts what it runs from here on.
                if (_busTail is { } tail) { _busTailMark = tail.DrainedAt ?? tail.OwnCycles; }
                _busClearedAt.Clear();
                foreach (IBusTakingProcessor cleared in Coprocessors.OfType<IBusTakingProcessor>())
                {
                    _busClearedAt[cleared] = cleared.OwnCycles;
                }

                _callCycles.Clear();
                _coprocessorCallCycles.Clear();
                _contracts?.Clear();
                _sourceCyclesDirty = true;
            }

            return SourceCycles();
        }));

        transport.On("retro/display", args => Reply(DisplayNow));
        RegisterInteraction(transport);
        transport.On("retro/devices", args => Reply(DevicesBody));
        transport.On("retro/mediaSpeed", args => Reply(() => MediaSpeedRequest(args)));
        transport.On("retro/device", args => Reply(() =>
        {
            string id = args.String("id") ?? throw new ArgumentException("id is required.");
            string action = args.String("action") ?? throw new ArgumentException("action is required.");
            IDevice device = Target.Devices.Installed.FirstOrDefault(device => device.Id == id)
                ?? throw new ArgumentException($"There is no device '{id}'.");

            // A slot whose contacts reset the machine does so with the change.
            ICartridgeSlot? resetting = device is ICartridgeSlot changing
                && changing.Capabilities.HasFlag(CartridgeSlotCapabilities.ResetsMachine)
                    ? changing
                    : null;

            int? mount = resetting?.MountGeneration;

            // The host saves disks, and holds back a changed disk that would leave its drive; the machine does the rest.
            MediaActions.UseCopy(device, action, args);
            JsonObject? answer = MediaActions.Device(device, action, args, (what, with) => Target.Devices.DeviceAction(device, what, with), Target.Devices.Installed);
            if (answer is null) { Target.Devices.DeviceAction(device, action, args); }
            MediaActions.ForgetCopy(device, action, args, answer);
            ReportOutputNotices(Target.Devices.Installed, Say);

            // A disk or tape that went in is kept in the history as it went in.
            _checkpoints?.History.Look(Target.Devices.Installed);

            // The machine has just reset, so pressing its reset changes nothing there; it has the session follow.
            if (resetting?.MountGeneration != mount) { ResetMachine(Target.Reset); } else { NotifyDevices(); }
            return MediaActions.WithAnswer(DevicesBody(), answer);
        }));

        // retro/mediaHistory: a drive's disk's versions, listed or compared, by its id; and clearAll, which empties every
        // medium's history. Each request reads the history's settings from settings.json again.
        transport.On("retro/mediaHistory", args => MediaActions.HistoryRequest(args, action => Reply(() =>
        {
            action(Target.Devices.Installed);
            return [];
        })));

        // retro/speed: the speed running keeps to, from now on: 1, 2, 4 or 8 times the machine's clock, or "max".
        transport.On("retro/speed", args => Reply(() =>
        {
            _speed = Speed(args["speed"]);
            _paceAgain = true;
            StartMeasuring();
            return new JsonObject { ["speed"] = SpeedJson(running: false)["setting"]?.DeepClone() };
        }));

        // retro/hardware: changes the installed hardware, such as putting a Disk II card in a free slot. While
        // stopped, the views show what the slot's addresses now hold.
        transport.On("retro/hardware", args => Reply(() =>
        {
            string id = args.String("id") ?? throw new ArgumentException("id is required.");
            string action = args.String("action") ?? throw new ArgumentException("action is required.");
            CoprocessorThread[] threads = CoprocessorThreads;

            // A card with a changed disk in a drive stays in until the disk is saved or let go.
            string[]? ids = Target.Devices.Hardware().FirstOrDefault(row => row.Id == id)?.Devices;
            if (MediaActions.Hardware(ids, Target.Devices.Installed, action, args) is { } held)
            {
                return MediaActions.WithAnswer(DevicesBody(), held);
            }

            Action? removed = MediaActions.Removed(ids, Target.Devices.Installed, action, Say);
            Target.Devices.HardwareAction(id, action, args);
            removed?.Invoke();
            Invalidate();
            MediaActions.MachineOf(Target.Devices.Installed, _recoveryId);
            MediaActions.HomeOf(Target.Devices.Installed, _machineFile?.Home);
            _checkpoints?.History.Look(Target.Devices.Installed);

            // Putting in or taking out a card with a processor, such as the SoftCard, starts or ends its thread. The
            // card's firmware may come with its source.
            NotifyThreadChanges(threads);
            AddLoadedModules();

            if (_run is not { IsCancellationRequested: false })
            {
                // A card's ROM or RAM now shows at its slot's addresses.
                NotifyMemory();
                Notify("invalidated", new JsonObject { ["areas"] = new JsonArray("all") });

                // The panel's Sound button follows the cards, so a stopped machine sends it a frame too.
                NotifyFrame(running: false);
            }

            NotifyDevices();
            return DevicesBody();
        }));

        RegisterBasic(transport);
        RegisterBasicThread(transport);
        transport.On("retro/key", args => Reply(() =>
        {
            int code = (args.Int("code") ?? 0);
            if (code < 0 || code > (_target?.Input.MaximumKey ?? 127))
            {
                throw new ArgumentOutOfRangeException(nameof(args));
            }

            _startup = null;
            return PhysicalKey(code);
        }));

        // retro/type: types text, as pasted into the display panel, through the keyboard's queue: line endings are
        // RETURN, and characters with no key are left out and counted.
        transport.On("retro/type", args => Reply(() =>
        {
            string text = args.String("text") ?? throw new ArgumentException("text is required.");
            _startup = null;
            return TypeText(text);
        }));

        // retro/screen: shows the video on another of the machine's monitors, such as a green-phosphor one. A new
        // monitor changes the picture, so a stopped machine sends the panel a frame drawn on it.
        transport.On("retro/screen", args => Reply(() =>
        {
            Target.ShowOn(args.String("screen") ?? throw new ArgumentException("screen is required."));
            if (_run is not { IsCancellationRequested: false }) { NotifyFrame(running: false); }
            return new JsonObject { ["screen"] = Target.MainDisplay.Monitor };
        }));

        // retro/hiresColors: shows an Apple IIgs's hi-res in its own colors or a IIe's.
        transport.On("retro/hiresColors", args => Reply(() =>
        {
            if (Target is not IHiresColorsTarget colors)
            {
                throw new ArgumentException("This machine's hi-res colors can't be changed.");
            }

            colors.HiresColors = args.String("hiresColors") ?? throw new ArgumentException("hiresColors is required.");
            if (_run is not { IsCancellationRequested: false }) { NotifyFrame(running: false); }
            return new JsonObject { ["hiresColors"] = colors.HiresColors };
        }));

        transport.On("retro/panel", args => Reply(() => FrontPanel(args)));

        // retro/reset: presses the machine's reset. A cartridge action names its slot and generation.
        transport.On("retro/reset", args => Reply(() =>
        {
            string? id = args.String("id");
            int? generation = args.Int("generation");
            int? mount = args.Int("mountGeneration");
            if (generation is { } first && mount is { } second && first != second)
            {
                throw new ArgumentException("generation and mountGeneration must name the same cartridge mount.");
            }

            generation ??= mount;
            ICartridgeSlot? slot = null;
            if (id is not null || generation is not null)
            {
                if (id is null || generation is not { } named)
                {
                    throw new ArgumentException("id and generation are required together for a cartridge reset.");
                }

                // Reply holds the gate through this check and the reset, as it does for retro/device.
                if (!MediaActions.CartridgeAtGeneration(Target.Devices.Installed, id, named, out slot))
                {
                    return new JsonObject
                    {
                        ["outcome"] = "stale", ["stale"] = true, ["id"] = id,
                        ["generation"] = slot?.MountGeneration, ["mountGeneration"] = slot?.MountGeneration,
                        ["requestedGeneration"] = named, ["resetRequired"] = slot?.ResetRequired
                    };
                }
            }

            // The BBC Micro's shifted BREAK boots its disk or tape.
            ResetMachine(args.Bool("shift") == true && Target is BbcDebugTarget bbc ? bbc.ShiftReset : Target.Reset);
            return id is null ? [] : new JsonObject
            {
                ["outcome"] = "reset", ["stale"] = false, ["id"] = id,
                ["generation"] = slot?.MountGeneration, ["mountGeneration"] = slot?.MountGeneration,
                ["requestedGeneration"] = generation, ["resetRequired"] = slot?.ResetRequired
            };
        }));
    }

    // Presses the machine's reset, and puts down what the session followed.
    private void ResetMachine(Action reset)
    {
        bool scripted = _interaction is { Policy: "scripted" };
        if (scripted) { RetireWorker(); }
        CompleteInteraction("reset");
        CancelPhysicalInput();
        // A reset abandons every call in progress, even where it keeps the stack pointer and RAM, as the 8080's does.
        reset();
        MediaSpeedSettings.ClearPrintPacing();
        NotifyDevices();

        // A reset that abandons the instruction in flight, as the 6502's does, abandons the watchpoints and the
        // memory guard's stop it hit; an NMI that a reset is, as the Model I's, waits for the instruction to finish.
        if (!Target.Processor.InInstruction)
        {
            _dataHits.Clear();
            _memoryGuardHit = null;
        }

        // The program runs again from a reset, so the memory guard reports each area again.
        _memoryGuard?.Reset();
        Target.Processor.CallStack.Reset();
        Pascal?.Reset();
        _pascalFrames = null;
        Invalidate();
        if (!IsRunning)
        {
            // A reset switches banks back, as the language card's ROM does.
            if (!scripted) { NotifyMemory(); }
            Notify("invalidated", new JsonObject { ["areas"] = new JsonArray("all") });
            if (scripted)
            {
                Stopped("pause", description: "The machine reset during an automation run.");
                _unchecked = Cpu.IsInstructionBoundary;
            }
            else
            {
                NotifyFrame(running: false);
            }
        }
    }

    // retro/panel: the front panel's layout, or with a switch and which way it goes, up or down, that press; either way
    // its state too. The spring-return switches act on a CPU that runs or that the panel stopped, not on one that the
    // debugger did.
    private JsonObject FrontPanel(JsonObject args)
    {
        MachinePanel panel = Target.Devices.Panel
            ?? throw new InvalidOperationException("retro/panel is not supported on this machine.");

        bool running = _run is { IsCancellationRequested: false };
        if (args.String("switch") is not { } id)
        {
            return new JsonObject
            {
                ["layout"] = panel.Layout.ToJson(),
                ["panel"] = panel.State(running)
            };
        }

        bool up = args.Bool("up") ?? throw new ArgumentException("up is required.");
        PanelSwitch item = panel.Find(id);
        if (item.Bit is null && !running)
        {
            throw new InvalidOperationException("The debugger has stopped the machine; continue it to use the panel's switches.");
        }

        Action press = () => panel.Press(item, up);
        if (item.Action(up) == PanelSwitchAction.Reset) { ResetMachine(press); }
        else
        {
            press();
            NotifyDevices();
        }

        if (!running) { NotifyFrame(running: false); }
        return new JsonObject { ["panel"] = panel.State(running) };
    }

    // The display as the panel draws it, while running or stopped.
    private JsonObject DisplayNow() => Target.DisplayFrame(running: _run is { IsCancellationRequested: false });

    private JsonObject MachineRequest(string name, JsonObject args)
    {
        if (!Target.Devices.Requests.TryGetValue(name, out Func<JsonObject, JsonObject>? handler))
        {
            throw new InvalidOperationException($"{name} is not supported on this machine.");
        }

        // A key held down on a machine whose keys are not typed takes over from its startup script, as typing does. Letting
        // go of them all, as when the panel loses the keyboard, does not.
        if (args.Bool("pressed") == true && (name.EndsWith("/key", StringComparison.Ordinal) || name == "alto/keyset"))
        {
            _startup = null;
        }

        JsonObject result = handler(args);

        if (name == "sol/key" && result.Bool("restarted") == true)
        {
            ResetMachine(() => { });
        }

        if (name is "apple2/fastDisk" or "apple3/fastDisk")
        {
            MediaSpeedSettings.Set(tape: false, args.Bool("enabled") == true ? MediaSpeed.Fast : MediaSpeed.Normal);
            _paceAgain = true;
        }

        // A tape or disk that goes in or comes out changes the devices, so Retro Devices hears of it even while the
        // machine is stopped, as it does for retro/device.
        if (name == "retro/media") { NotifyDevices(); }

        // Clearing the screen changes the picture, so a stopped machine sends the panel a frame showing it.
        // Looking back along a Teletype's paper does too.
        if (name is "apple1/clearScreen" or "altair/clearScreen" or "imsai/clearScreen" or "osi400/clearScreen" or "retro/paper"
            && _run is not { IsCancellationRequested: false })
        {
            NotifyFrame(running: false);
        }

        return result;
    }

    /// <summary>
    ///  Gets the machine launched, for tests to look at, or null.
    /// </summary>
    internal IDebugTarget? Launched => _target;

    private IDebugTarget Target => _target ?? throw new InvalidOperationException("No machine has been launched.");

    /// <summary>
    ///  Ends the session: the machine stops, what it keeps in a file of its own (such as the Model 100's RAM image) is
    ///  saved and its target is disposed. Disconnect ends it, and so does the client closing the input without one.
    /// </summary>
    /// <exception cref="IOException">
    ///  The file could not be written. The session has not ended, so ending it again tries the save again.
    /// </exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written; likewise.</exception>
    internal void End()
    {
        lock (_gate)
        {
            if (_ended) { return; }
            RetireWorker();
            CompleteInteraction("disconnected");
            CancelPhysicalInput();
            CloseJournal();
            ReleaseTarget();
            _ended = true;
        }

        MediaActions.SourcesChanged -= SourcesChanged;
    }

    // Sends the devices again when an image a disk came from changed on disk. It runs on the thread pool, where an
    // exception would end the process, so a session whose client has gone, or that is between machines, lets it pass:
    // the next devices the client asks for show the image as it is.
    private void SourcesChanged()
    {
        try
        {
            Reply(() =>
            {
                if (_target is not null && !_ended) { NotifyDevices(); }
                return [];
            });
        }
        catch (Exception exception) when (exception is IOException or ObjectDisposedException or InvalidOperationException)
        {
            // The client went away or the machine is changing; nothing is lost, as the watch keeps the image's state.
        }
    }

    // Opens the journal a launch's recoveryId names, puts back the disks it kept, and checkpoints the machine's changed
    // disks into it from then on. A journal that cannot be kept is said in the console; the machine runs without one.
    private void OpenJournal(JsonObject args)
    {
        _journalFailing = false;
        MediaHistory.Configure();
        if (args.String("recoveryId") is not { } id) { return; }

        // A built disk's history is its drive's in this machine, whether or not the session gets the journal.
        _recoveryId = id;
        MediaActions.MachineOf(Target.Devices.Installed, id);
        MediaActions.HomeOf(Target.Devices.Installed, _machineFile?.Home);
        RecoveryJournal? looked = _looked;
        _looked = null;
        List<string> problems = [];
        try
        {
            string? machineFile = _machineFile?.Path;
            _journal = looked is not null
                ? looked.Claim(args.String("name"), machineFile)
                : RecoveryJournal.Open(id, problems, args.String("name"), machineFile: machineFile);

            if (_journal is null)
            {
                problems.Add("Another running session keeps this machine's recovery journal, so this one keeps none: "
                    + "its changed disks are not kept when it stops.");
            }
            else
            {
                problems.AddRange(MediaActions.Recover(Target.Devices.Installed, _journal));
                RecoveryJournal journal = _journal;
                _checkpoints = new(journal, take => UnderMachine(journal, take), Kept);
                _checkpoints.History.Rebuilt = (device, label, version) => Rebuilt(journal, device, label, version);
                _checkpoints.History.StatusChanged = failure => HistoryStatus(journal, failure);
                foreach (IMedium disk in _launchDisks) { _checkpoints.History.LaunchBuilt(disk); }

                // The disks and tapes as the launch put them in, the first versions of their history this session.
                _checkpoints.History.Look(Target.Devices.Installed);
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            // The journal a launch looked at is held until here, and nothing else would let it go once it is forgotten.
            looked?.Release();
            _journal = null;
            problems.Add($"The recovery journal cannot be kept, so changed disks are not kept when the machine stops: {exception.Message}");
        }

        if (_machineFile is not null) { problems.AddRange(_machineFile.Problems); }
        if (_machineFile?.NotWritten() is { } notWritten) { problems.Add(notWritten); }
        foreach (string problem in problems) { Say(problem); }
    }

    // Runs a checkpoint's look at the machine under the lock, while the journal is still the machine's and it runs.
    private List<JournalDisk>? UnderMachine(RecoveryJournal journal, Func<IReadOnlyList<IDevice>, bool, List<JournalDisk>> take)
    {
        List<JournalDisk>? disks = null;
        Reply(() =>
        {
            if (ReferenceEquals(journal, _journal) && _target is not null && !_ended)
            {
                bool running = _running is { CanBeCanceled: true, IsCancellationRequested: false };
                disks = take(_target.Devices.Installed, running);

                // A checkpoint looks again while a drive is writing; the RAM is written with the look that ends it.
                if (!disks.Exists(disk => disk.Waiting)) { CheckpointRecordings(); }
            }

            return [];
        });

        return disks;
    }

    // Writes what the target keeps in a file of its own (such as the Model 100's RAM image) at a checkpoint, if it has
    // changed, saying in the console when it cannot be written, and when it can again.
    private void CheckpointRecordings()
    {
        if (_target is not IRecordingTarget recording) { return; }
        try
        {
            recording.CheckpointRecordings();
            if (_recordingFailing) { Say($"{recording.RecordingName} can be written again."); }
            _recordingFailing = false;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            if (!_recordingFailing)
            {
                Say($"{recording.RecordingName} could not be written at a checkpoint: {exception.Message}");
            }

            _recordingFailing = true;
        }
    }

    // A checkpoint soon, off the machine's thread, as the machine ejects a disk.
    private void CheckpointSoon() => _checkpoints?.Soon();

    // After a commit, tells the client how its drives are kept, and says in the console when the journal cannot be
    // written, and when it can again. A checkpoint of a journal closed meanwhile says nothing.
    private void Kept(RecoveryJournal journal)
    {
        try
        {
            Reply(() =>
            {
                if (!ReferenceEquals(journal, _journal)) { return []; }
                string? failure = journal.Failure;
                if ((failure is not null) != _journalFailing)
                {
                    Say(failure is null
                        ? "The recovery journal can be written again."
                        : $"The recovery journal could not be written: {failure}");

                    _journalFailing = failure is not null;
                }

                if (_target is not null && !_ended) { NotifyDevices(); }
                return [];
            });
        }
        catch (Exception gone) when (gone is IOException or ObjectDisposedException or InvalidOperationException)
        {
            // The client has gone.
        }
    }

    // The media in a machine's drives.
    private static IEnumerable<IMedium> MediaIn(IEnumerable<IDevice> devices) =>
        devices.OfType<IMediumSlot>().Select(slot => slot.Medium).OfType<IMedium>();

    // Says that a launch built a drive's disk afresh while the last run's had changes, which the history keeps: in the
    // console, and to the client as retro/rebuilt, { id, drive, built, source, version, history }, for its notice
    // with Save Disk As... and Show. The keeper tells it on its own thread, which must not wait for the session's lock
    // (the session's end holds it while it waits for the keeper), so it is said from the thread pool.
    private void Rebuilt(RecoveryJournal journal, IDevice device, string label, HistoryVersion version) =>
        ThreadPool.QueueUserWorkItem(_ =>
        {
            try
            {
                Reply(() =>
                {
                    if (!ReferenceEquals(journal, _journal) || _target is null || _ended) { return []; }
                    string built = _builtFrom is { } from ? Path.GetFileName(from) : label;
                    Say($"{device.Info.Name} has a fresh build of {built}. The last run's disk had changes; it is in History.");
                    Notify("retro/rebuilt", new JsonObject
                    {
                        ["id"] = device.Id,
                        ["drive"] = device.Info.Name,
                        ["built"] = built,
                        ["source"] = _builtFrom,
                        ["version"] = version.Id,
                        ["history"] = $"{version.Medium:N}",
                    });

                    return [];
                });
            }
            catch (Exception gone) when (gone is IOException or ObjectDisposedException or InvalidOperationException)
            {
                // The client has gone; the history still keeps the last run's disk.
            }
        });

    // Says when media history cannot be written, or can be again, in the debug console.
    private void HistoryStatus(RecoveryJournal journal, string? failure)
    {
        _historyStatuses.Enqueue(() =>
        {
            try
            {
                Reply(() =>
                {
                    if (!ReferenceEquals(journal, _journal) || _target is null || _ended) { return []; }
                    string message;
                    if (failure is null) { message = "The media history can be written again."; }
                    else { message = $"The media history could not be written: {failure}"; }
                    Say(message);
                    return [];
                });
            }
            catch (Exception gone) when (gone is IOException or ObjectDisposedException or InvalidOperationException)
            {
                // The client has gone.
            }
        });
    }

    // Whether the machine ejected a disk the host has not kept yet, which a checkpoint keeps at once.
    private bool HasEjected() => _journal is not null && _target is not null && JournalCheckpoints.HasEjected(_target.Devices.Installed);

    // Keeps the machine's changed disks one last time and closes its journal as cleanly ended, as the machine stops or
    // another launch replaces it.
    private void CloseJournal()
    {
        JournalCheckpoints? checkpoints = _checkpoints;
        _checkpoints = null;
        if (_journal is not { } journal) { return; }
        _journal = null;
        _journalFailing = false;
        try
        {
            if (checkpoints is not null)
            {
                checkpoints.Close(_target?.Devices.Installed);
            }
            else
            {
                // Every changed disk whole: a checkpoint still being written may drop a snapshot this one would reuse.
                journal.Commit(_target is null ? [] : MediaActions.Journal(_target.Devices.Installed, journal, whole: true), close: true);
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            Say($"The recovery journal could not be written as the machine stopped; it keeps the disks as of its last checkpoint: {exception.Message}");

            // The client hears that the session's disks were not kept, so its stop notice does not say they were.
            if (_target is not null) { Notify("retro/devices", DevicesBody()); }
        }
        finally
        {
            // HistoryStatus normally reports failures on the keeper's thread. At shutdown _journal has already been
            // cleared, so that callback deliberately drops its late reply; report the final state directly here.
            ReportStoppedHistoryFailure(checkpoints?.History.FinishOutcome, Say);
        }
    }

#pragma warning disable TOUKI0024 // The formatter disagrees with the nullable outcome parameter's long XML text.
    /// <summary>
    ///  Reports a history failure captured when the journal closed.
    /// </summary>
    /// <param name="outcome">The immutable outcome captured when the stopped session finished its history keeper.</param>
    /// <param name="report">The established debug-console reporting path.</param>
    internal static void ReportStoppedHistoryFailure(HistoryFinishOutcome? outcome, Action<string> report)
    {
        if (outcome?.Failure is { } failure)
        {
            report($"The media history could not be written as the machine stopped: {failure}");
        }
    }
#pragma warning restore TOUKI0024

    // Says something in the debug console.
    private void Say(string text) => Notify("output", new JsonObject
    {
        ["category"] = "console",
        ["output"] = text + "\n"
    });

    /// <summary>
    ///  Reports successful output cleanup notices through the established debug-console path.
    /// </summary>
    /// <param name="devices">The devices whose notices to take.</param>
    /// <param name="report">The debug-console reporter.</param>
    internal static void ReportOutputNotices(IEnumerable<IDevice> devices, Action<string> report)
    {
        foreach (string notice in MediaActions.TakeOutputNotices(devices)) { report(notice); }
    }

    // Saves what the target keeps in a file of its own (such as the Model 100's RAM image), then disposes it. The save
    // comes first and can be retried, since disposing happens only once: if it fails, the target is left as it was. Its
    // printers' and serial ports' files are closed first, with what they held written.
    private void ReleaseTarget()
    {
        if (_target is { } target)
        {
            foreach (string said in MediaActions.CloseOutput(target.Devices.Installed)) { Say(said); }
        }

        (_target as IRecordingTarget)?.SaveRecordings();
        (_target as IDisposable)?.Dispose();
        _recordingFailing = false;
    }

    private JsonObject Reply(Func<JsonObject> action)
    {
        // Running ends its slice and steps aside while a request waits, so pause and keys answer at once at max.
        Interlocked.Increment(ref _requestsWaiting);
        bool counted = true;
        try
        {
            lock (_gate)
            {
                Interlocked.Decrement(ref _requestsWaiting);
                counted = false;
                return action();
            }
        }
        finally
        {
            if (counted) { Interlocked.Decrement(ref _requestsWaiting); }
        }
    }

    /// <summary>
    ///  Answers initialize: what the debug host supports on every machine, and every machine's exception filters.
    ///  A launch narrows the filters to its machine's and adds what depends on it.
    /// </summary>
    /// <returns>The capabilities.</returns>
    private static JsonObject Capabilities() => new JsonObject
    {
        ["supportsConfigurationDoneRequest"] = true,
        ["supportsCancelRequest"] = true,
        ["supportsRetrocoreMemorySubscriptions"] = true,
        ["supportsConditionalBreakpoints"] = true,
        ["supportsHitConditionalBreakpoints"] = true,
        ["supportsLogPoints"] = true,
        ["supportsFunctionBreakpoints"] = true,
        ["supportsInstructionBreakpoints"] = true,
        ["supportsDataBreakpoints"] = true,
        ["supportsDataBreakpointBytes"] = true,
        ["supportsDisassembleRequest"] = true,
        ["supportsReadMemoryRequest"] = true,
        ["supportsWriteMemoryRequest"] = true,
        ["supportsSteppingGranularity"] = true,
        ["supportsExceptionInfoRequest"] = true,
        ["supportsEvaluateForHovers"] = true,
        ["supportsExceptionFilterOptions"] = true,
        ["exceptionBreakpointFilters"] = FilterJson(ExceptionFilters(machine: null))
    };

    // Exception filters as the protocol lists them, with each hover and, for a filter with a condition, its hint.
    private static JsonArray FilterJson((string Filter, string Label, string Description, bool Default)[] filters) =>
        filters.Select(filter => new JsonObject
            {
                ["filter"] = filter.Filter,
                ["label"] = filter.Label,
                ["description"] = filter.Description,
                ["default"] = filter.Default,
                ["supportsCondition"] = FilterConditionDescription(filter.Filter) is not null,
                ["conditionDescription"] = FilterConditionDescription(filter.Filter)
            }).ToJsonArray();

    // Puts a launch's program on a DOS disk as one binary file, for the IIe to boot and BRUN. BRUN starts a binary
    // at its load address, so the entry must be the program's first address.
    private static void LoadOnDosDisk(
        Apple2DebugTarget target,
        IEnumerable<(int Address, ReadOnlyMemory<byte> Bytes)> segments,
        int? entry,
        string path)
    {
        List<(int Address, ReadOnlyMemory<byte> Bytes)> parts = [.. segments];
        if (parts.Count == 0) { throw new ArgumentException("The program is empty."); }

        int start = parts.Min(part => part.Address);
        long end = parts.Max(part => part.Address + (long)part.Bytes.Length);
        if (start is < 0 or > ushort.MaxValue || end > ushort.MaxValue + 1L)
        {
            throw new ArgumentException("The DOS program must fit in a linear 16-bit address range.");
        }

        if (entry is { } given && given != start)
        {
            throw new ArgumentException("With dos, the program starts at its first address, where BRUN runs it.");
        }

        byte[] image = new byte[(int)(end - start)];
        foreach ((int address, ReadOnlyMemory<byte> bytes) in parts)
        {
            bytes.Span.CopyTo(image.AsSpan(address - start));
        }

        target.LoadOnDosDisk(start, image, DosFileName(path));
    }

    // A DOS file name from a host file's: its name in capitals, letters, digits and dots only, at most 30 characters.
    private static string DosFileName(string path)
    {
        string name = new([.. Path.GetFileNameWithoutExtension(path)
            .ToUpperInvariant()
            .Where(character => character is (>= 'A' and <= 'Z') or (>= '0' and <= '9') or '.')]);

        return name.Length == 0 || !char.IsAsciiLetter(name[0]) ? "PROGRAM" : name[..Math.Min(name.Length, 30)];
    }

    // Runs the machine for a time with nothing tracked, then to the end of its instruction, so a program loaded after
    // starts from an instruction boundary.
    private void Boot(double seconds)
    {
        if (!(seconds is >= 0 and <= 60)) { throw new ArgumentException("bootSeconds must be from 0 to 60."); }
        ForgetBoundaries();
        if (!HasOwnMachineClock)
        {
            Target.RunCycles((int)(seconds * Target.ClockHertz));
        }
        else
        {
            ulong due = Target.MachineTicks + (ulong)(seconds * Target.MachineHertz);
            while (Target.MachineTicks < due)
            {
                Target.RunWithinMachineTicks(due - Target.MachineTicks, 4096);
            }
        }

        while (!Target.Processor.IsInstructionBoundary) { Target.Processor.StepCycle(); }
        Target.Processor.CallStack.Reset();
    }

    // Whether machine time runs apart from debugger cycles, as the CoCo's speed changes and Atari DMA do. Launch
    // loops on other targets count each step as one cycle, as they always have, even where the bus stretches cycles,
    // as the BBC Micro's does.
    private bool HasOwnMachineClock => Target.HasOwnMachineClock;

    // Steps one cycle and returns its launch time: one where the target has no separate machine clock.
    private long StepMachineTime() => StepProcessorTime(Target.Processor);

    // Steps a processor a cycle of its own, and returns the machine time that took: the machine's ticks on a
    // machine with a clock of its own, or for a second processor, whose step, such as the SoftCard Z80's T-state, is
    // part of a tick; else one.
    private long StepProcessorTime(IDebugProcessor processor)
    {
        if (!HasOwnMachineClock && ReferenceEquals(processor, Target.Processor))
        {
            processor.StepCycle();
            return 1;
        }

        ulong before = Target.MachineTicks;
        processor.StepCycle();
        return (long)(Target.MachineTicks - before);
    }

    // Puts a project target's cards in the machine's slots, as a saved machine's go in: every one must, or the launch
    // fails naming the target. A Disk II and the Retrocore Block Controller come with their media from the launch's
    // options, which a saved machine leaves to the launch, so they cannot be cards, except a Disk II on the Apple IIgs.
    private void PutCards(ProjectTarget target, JsonObject cards)
    {
        if (Target.Devices.Cards() is null)
        {
            throw new ProjectException($"{target.Project.File}: target {target.Name}: {target.Machine.Id} has no slots for its cards.");
        }

        JsonObject? current = Target.Devices.Cards();
        foreach ((string slot, JsonNode? card) in cards)
        {
            if (card?.GetValueKind() == JsonValueKind.String
                && card.GetValue<string>() is { } name
                && LaunchOwned(name))
            {
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: slot {slot}'s {card} comes with its media from the target's options, such as diskImage, not from its cards.");
            }

            // A slot the options filled with a Disk II or the Retrocore Block Controller keeps it: a target that wants
            // another card there, or none, leaves that option out.
            if (current?[slot] is JsonValue held && held.GetValueKind() == JsonValueKind.String && LaunchOwned(held.GetValue<string>()))
            {
                throw new ProjectException(
                    $"{target.Project.File}: target {target.Name}: slot {slot} holds the {held} its options give, so it cannot take {card}.");
            }
        }

        List<string> problems = [.. Target.Devices.RestoreCards(cards)];
        if (problems.Count != 0)
        {
            throw new ProjectException($"{target.Project.File}: target {target.Name}'s cards: {string.Join(" ", problems)}");
        }
    }

    // The cards a launch's media options put in, which a saved machine and a target's cards leave to the launch. The
    // Apple IIgs has its own 5.25-inch drives, so no option puts a Disk II in it.
    private bool LaunchOwned(string card) =>
        card == "blockController"
            || (card.StartsWith("diskII", StringComparison.Ordinal) && Target is not Apple2gsDebugTarget);

    // A launch that fails before taking the journal it looked at lets it go.
    private JsonObject LaunchHolding(JsonObject args, out bool configured)
    {
        try
        {
            return Launch(args, out configured);
        }
        finally
        {
            _looked?.Release();
            _looked = null;
        }
    }

    /// <summary>
    ///  Gets the places whose ROM library launches use, or null for Retrocore's own alone, as a test's do.
    /// </summary>
    internal RetrocorePlaces? RomLibrary { get; init; }

    private JsonObject Launch(JsonObject args, out bool configured)
    {
        // The launch takes a configurationDone that came before it, even if it fails.
        configured = _configured;
        _configured = false;
        _launchAttempted = true;
        _transport?.ThrowIfLaunchCancelled();

        // Only a completed launch can pass its assembly results on. No machine or debug modules go with them.
        Apple2LaunchRomSources? previousApple2Roms = null;
        if (_launchReady && _target is Apple2DebugTarget previousApple2)
        {
            previousApple2Roms = previousApple2.TakeLaunchRomSources();
        }

        _launchReady = false;
        // A project launch builds its target, as retrocore build does, and launches the target's machine with the
        // target's options, which the saved media then goes over as over any launch's.
        TargetBuild? built = null;
        if (args.ContainsKey("project")) { (args, built) = ProjectLaunch.Prepare(args); }

        // A machine file gives the machine, its cards and media, and its recovery id; the launch's own options go over
        // it for this launch only.
        _machineFile = null;
        _machineFileLaunched = null;
        _machineFileFailing = false;
        if (args.ContainsKey("machineFile"))
        {
            _machineFile = MachineFileStart.From(args, PlaceFolders.System, project: built is not null);
            args = _machineFile.Arguments;
        }

        if (RomLibrary is { } library && LaunchRoms.WithLibrary(args, library) is { } unread) { Say(unread); }

        CheckForth(args);

        // Built while the machine before is still there, for a program with errors to leave it.
        BcplLaunch? bcpl = BcplLaunch.Build(args, Say, () => _transport?.ThrowIfLaunchCancelled());

        bool textOnly = args.Bool("textOnly") ?? false;
        bool fastIo = args.String("ioMode") switch
        {
            null or "realistic" => false,
            "fast" => true,
            _ => throw new ArgumentException("ioMode must be 'realistic' or 'fast'.", nameof(args))
        };

        args = LaunchMedia.WithSaved(LaunchMedia.Unpacked(args), args["machineState"]);
        var mediaSpeed = MediaSpeedPolicy.LaunchModes(args);
        bool fastPaste = MediaSpeedPolicy.LaunchPasteSpeed(args) ?? false;

        StartupScript? startup = StartupScript.Read(args);
        string? startupImage = null;
        if (startup is null && built is null && _machineFile?.File.Title is not null && !MachineFileStart.GivesProgram(args))
        {
            // A machine started from a library's title has what loads its image typed, while that is in a drive.
            (startup, startupImage) = LoadScript.Of(args) is { } load ? (load.Script, load.Path) : default;
        }

        if (args["throttle"] is not null)
        {
            throw new ArgumentException("throttle is now speed: 1, 2, 4 or 8 times the machine's clock, or \"max\".");
        }

        double speed = Speed(args["speed"]);
        bool fastPrint = MediaSpeedPolicy.LaunchPrintSpeed(args) ?? false;
        string machine = DebugMachines.Require(args.String("machine"));
        string? sourceFile = args.String("source");
        string? program = args.String("program");
        string? basicFile = args.String("basic");

        // The Altair's BASIC is itself a program in RAM, so there a BASIC file runs in the program given with it, or in
        // the Disk BASIC its first disk boots.
        bool basicImage = machine == DebugMachines.Altair && basicFile is not null;
        if (new[] { sourceFile, basicImage ? null : program, basicFile }.Count(given => given is not null) > 1)
        {
            throw new ArgumentException("Give one of source, program and basic.");
        }

        if (basicImage && program is null && args["disks"] is null)
        {
            throw new ArgumentException("basic on the Altair needs program too, the memory image of the BASIC to run it in, or disks, with a Disk BASIC disk first.");
        }

        // A target whose environment boots its image loads nothing as the machine is built: the machine boots the image
        // once it is in (BootImage), so no ROM runs before then.
        bool booted = built?.Target.Built?.BootsImage == true;
        bool loads = sourceFile is not null || program is not null || (built is not null && !booted);

        // The old machine's changed disks and tapes are kept and its RAM image saved, and it is disposed before the new
        // one is built, as machines can share host resources, such as the game controllers SDL reads. A launch that then
        // fails leaves no machine, rather than the disposed one.
        _transport?.ThrowIfLaunchCancelled();
        RetireWorker();
        CompleteInteraction("replaced");
        CancelPhysicalInput();
        _lastInput = null;
        _textOnly = false;
        CloseJournal();
        ReleaseTarget();
        _speed = speed;
        _fastPaste = fastPaste;
        _target = null;
        _mediaSpeed = null;
        ForgetBoundaries();

        // A launch image that is gone, of a disk the journal kept, leaves its drive for the kept disk, as the machine
        // while off does. The journal, once the old machine has let it go, is looked at here and held for OpenJournal.
        List<string> gone = [];
        args = OffMachine.WithoutGoneImages(args, gone, out _looked);
        foreach (string problem in gone) { Say(problem); }
        _target = machine switch
        {
            DebugMachines.Trs80Model1 => LaunchModelI(args, loads),
            DebugMachines.Trs80Model3 => LaunchModelIII(args, loads),
            DebugMachines.Trs80Model2 => LaunchModelII(args, loads),
            DebugMachines.Apple2gs => Apple2gsDebugTarget.Launch(args),
            DebugMachines.Apple3 => Apple3DebugTarget.Launch(args),
            DebugMachines.Apple1 => LaunchApple1(args, loads || args.String("basic") is not null),
            DebugMachines.Coco or DebugMachines.Dragon => LaunchCoco(args, loads),
            DebugMachines.Pet => LaunchPet(args, loads),
            DebugMachines.Vic20 => LaunchVic20(args, loads),
            DebugMachines.C64 => LaunchC64(args, loads),
            DebugMachines.C128 => LaunchC128(args, loads),
            DebugMachines.Altair => AltairDebugTarget.Launch(args, loads),
            DebugMachines.Imsai => ImsaiDebugTarget.Launch(args),
            DebugMachines.Sol => LaunchSol(args, loads),
            DebugMachines.Osi400 => LaunchOsi400(args, loads),
            DebugMachines.Bbc => LaunchBbc(args, loads),
            DebugMachines.Kaypro2 => LaunchKaypro(args),
            DebugMachines.Trs80Model100 => LaunchModel100(args, loads),
            DebugMachines.Atari => LaunchAtari(args, loads),
            DebugMachines.AtariSt => StDebugTarget.Launch(args),
            DebugMachines.Lisa => LisaDebugTarget.Launch(args, writesMedia: false),
            DebugMachines.Mac128K
                or DebugMachines.Mac512K
                or DebugMachines.MacPlus
                or DebugMachines.MacSE => MacDebugTarget.Launch(args),
            DebugMachines.ColecoVision => ColecoDebugTarget.Launch(args),
            DebugMachines.Adam => AdamDebugTarget.Launch(args),
            DebugMachines.Alto => AltoDebugTarget.Launch(args),
            DebugMachines.Ti99 => Ti99DebugTarget.Launch(args),
            DebugMachines.Msx => LaunchMsx(args, loads),
            DebugMachines.Spectrum => LaunchSpectrum(args, loads),
            DebugMachines.Zx81 => LaunchZx81(args, loads),
            DebugMachines.JupiterAce => LaunchJupiterAce(args, loads),
            DebugMachines.Cpc => LaunchCpc(args, loads),
            DebugMachines.IbmPc when AtDebugTarget.IsAskedFor(args) => LaunchIbmPcAt(args, loads),
            DebugMachines.IbmPc => LaunchIbmPc(args, loads),
            DebugMachines.Pcjr => LaunchPcjr(args, loads),
            DebugMachines.Tandy1000 => LaunchTandy1000(args, loads),
            _ => Apple2DebugTarget.Launch(args, prepareSdkModules: true, previousRomSources: previousApple2Roms)
        };

        ConfigureMediaSpeed(mediaSpeed);
        MediaSpeedSettings.FastPrint = fastPrint;
        if (!Target.Input.SetFastIo(fastIo))
        {
            throw new ArgumentException($"Fast I/O is not supported for machine '{machine}'.", nameof(args));
        }

        _textOnly = textOnly;
        _startup = startup is null ? null : new StartupRun(startup);
        _startupImage = startupImage;
        _startupDue = 0;
        _launchId++;
        ConfigureInteraction(args);

        // A bare program calls the ROM's routines, such as COUT, which the Apple II's Monitor sets up as it resets, so
        // the ROM runs first, as the other machines' ROMs do before a program loads. It runs before the target's cards
        // and a saved machine's cards and disks go in; a disk the target's own options insert is in the drive from the
        // start, and the ROM starts booting it for that time, which bootSeconds: 0 leaves out. A target whose environment
        // boots its image is booted to its entry once its image is in (BootImage), so it takes no bootSeconds.
        if (built is not null && !booted && Target is Apple2DebugTarget) { Boot(args.Double("bootSeconds") ?? 0.25); }

        if (args.String("screen") is { } screen) { Target.ShowOn(screen); }

        // A project target's cards go in its slots; a saved machine's, restored next, replace them.
        if (built?.Target.Cards is { } cards) { PutCards(built.Target, cards); }

        // A disk that goes in an IMSAI's drive 0 from here on, restored or by hand, is not to boot over the program.
        if (loads && Target is ImsaiDebugTarget unbooted) { unbooted.PassDiskCheck(); }

        // The cards and media the editor saved from the last session of this launch configuration replace the
        // launch's own; a DOS launch's disk, built below, still goes in drive 1.
        if (args["machineState"] is JsonObject saved)
        {
            foreach (string problem in MachineConfiguration.Restore(Target, saved))
            {
                Notify("output", new JsonObject
                {
                    ["category"] = "console",
                    ["output"] = $"The saved machine could not be fully restored: {problem}\n"
                });
            }
        }

        // The firmware gives the slots to their cards only as it starts, so it runs, as it does before a program loads,
        // once the cards above are in.
        if (Target is Apple2gsDebugTarget iigs)
        {
            iigs.Boot(args.Double("bootSeconds") ?? (loads ? 2 : 0), forProgram: loads);
        }

        _devices = null;
        _builtFrom = null;
        _launchDisks.Clear();
        if (Target is LisaDebugTarget lisa)
        {
            OpenJournal(args);
            lisa.CreateMissingProfileImage();
            if (args.Double("bootSeconds") is > 0 and var seconds) { lisa.Boot(seconds); }
        }
        else if (Target is MacDebugTarget mac)
        {
            // A program loads once the ROM has tested memory, which it would clear, and taken the overlay off it.
            OpenJournal(args);
            double seconds = args.Double("bootSeconds") ?? (loads ? mac.StartupSeconds : 0);
            if (seconds > 0) { mac.Boot(seconds); }
        }
        else if (Target is StDebugTarget st)
        {
            // A program loads once TOS has cleared memory and shown the desktop. An executable's disk is one the
            // launch built.
            if (st.ProgramDisk is { } programDisk) { _launchDisks.Add(programDisk); }

            OpenJournal(args);
            double seconds = args.Double("bootSeconds") ?? (loads ? st.StartupSeconds : 0);
            if (seconds > 0) { st.Boot(seconds, forProgram: loads); }
        }

        IDebugModule? startedProgram = null;
        if (Target is StDebugTarget { LaunchProgram: not null } starting) { startedProgram = StartProgram(starting); }
        if (bcpl is not null && Target is AltoDebugTarget alto)
        {
            OpenJournal(args);
            StartProgram(alto, bcpl);
            startedProgram = bcpl.Names;
        }

        if (Target is JupiterAceDebugTarget ace && args.String("forth") is { } forth)
        {
            startedProgram = CompileForth(ace, forth, args.FullPath("sdkRoms"));
        }

        _basicVersion = null;
        _basicChangePending = false;
        _basicStatement = null;
        _basicStart = null;
        _basicGoal = null;
        _basicStarting = null;
        _basicView = null;
        ForgetPascal();
        _basicEnded = false;
        _lineCycles.Clear();
        _callCycles.Clear();
        _coprocessorCallCycles.Clear();
        _sourceCyclesDirty = true;
        _contracts?.Clear();
        _cycleSource = null;
        _pendingLineCycles = 0;
        _lineEntered = false;
        _busTail = null;
        _busTailLine = null;
        _busClearedAt.Clear();
        Target.Processor.CallStack.Reset();
        Invalidate();

        _debug = new() { AddressMask = Target.Processor.InstructionSet.AddressMask };
        _firstSdkModule = int.MaxValue;
        LoadHints(args, sourceFile, program);
        if (startedProgram is not null) { _debug.Add(startedProgram); }
        if (built is not null || sourceFile is not null)
        {
            // The retrocore assembler builds any dialect in place, and the debugger reads its source map directly.
            // A project's target is already built, each of its sources in its own dialect.
            AssemblyDialect? dialect = built is null ? SourceBuild.Dialect(args.String("dialect")) : null;

            // A source whose .cpu is a processor's that takes the bus, as a .cpu Z80 or I8080 source on a machine with the
            // SoftCard is the Z80's, is that processor's: it loads where its addresses reach, and it takes the bus at its
            // entry. A bare project target is the machine's own CPU's.
            IDebugProcessor? taker = sourceFile is null
                ? null
                : Coprocessors.FirstOrDefault(processor => processor is IBusTakingProcessor
                    && processor.Loader is not null
                    && SourceBuild.DeclaresCpu(sourceFile, dialect, Target.Processor.Cpu, processor.Cpu));

            IBusTakingProcessor? takesBus = taker as IBusTakingProcessor;

            // The build preprocesses as the check did, starting on the machine's CPU; the first .cpu that remains, which
            // made the source the other processor's, selects its instructions.
            // A coprocessor is picked only with a loader; the machine's CPU always has one, its target's Program.
            IDebugProcessor runner = taker ?? Target.Processor;
            IProgramLoader loader = runner.Loader ?? Target.Program;
            _programBase = built?.Map?.Base ?? 0;
            AssemblyResult result = built?.Result ?? SourceBuild.Assemble(
                sourceFile ?? "",
                dialect,
                Target.Processor.Cpu,
                args.Int("loadAddress") ?? loader.DefaultLoadAddress,
                args.String("linkerConfiguration"),
                supportedCpus: [.. Target.Processors.Where(cpu => cpu is not IBesideProcessor).Select(cpu => cpu.Cpu)]);

            if (sourceFile is not null && taker is null && Target is Apple2DebugTarget { Dos: not null } dosTarget)
            {
                LoadOnDosDisk(dosTarget, SourceBuild.Emitted(result), args.Int("entryAddress"), sourceFile);
                _builtFrom = sourceFile;
                if (((IMediumSlot)dosTarget.BootDrive).Medium is { } disk) { _launchDisks.Add(disk); }
            }
            else if (booted)
            {
                // A target whose environment boots its image loads nothing here: its image goes in once the saved
                // machine and the journal's disks have, and the machine boots it to the entry, or for a BASIC entry stays at power-on (BootImage).
            }
            else
            {
                // A target with a segment, an 8088's, is assembled at the offsets in it.
                ISegmentedProgramLoader? segmented = built?.Map?.Segment is null ? null : (ISegmentedProgramLoader)Target;
                segmented?.Settle();
                int? first = null;
                foreach ((int address, ReadOnlyMemory<byte> bytes) in SourceBuild.Emitted(result))
                {
                    loader.Load(_programBase + address, bytes.Span);
                    first ??= address;
                }

                takesBus?.TakeBus();
                if (segmented is not null && built?.Map?.Segment is { } segment)
                {
                    segmented.Enter((ushort)segment, (ushort)built.Entry);
                }
                else
                {
                    runner.ProgramCounter = CheckedAddress(built?.Entry ?? args.Int("entryAddress") ?? first ?? loader.DefaultLoadAddress);
                }

                takesBus?.Begin();
            }

            // MACRO-10 sources define instructions as macros, so a single-statement expansion debugs as its call. A
            // booted image's program is mapped once the machine is at its entry (BootImage), in the memory it runs in.
            if (!booted)
            {
                _debug.Add(new SourceMapModule(result, loader.ProgramArea, loader.CollapsesMacros(dialect), relocation: _programBase));
            }
        }
        else if (program is not null)
        {
            int address = args.Int("loadAddress") ?? (basicImage ? 0 : Target.Program.DefaultLoadAddress);
            if (Target is Apple2DebugTarget { Dos: not null } dosTarget)
            {
                LoadOnDosDisk(dosTarget, [(address, File.ReadAllBytes(program))], args.Int("entryAddress"), program);
                _builtFrom = program;
                if (((IMediumSlot)dosTarget.BootDrive).Medium is { } disk) { _launchDisks.Add(disk); }
            }
            else if (Target is PetDebugTarget pet && Path.GetExtension(program).Equals(".prg", StringComparison.OrdinalIgnoreCase))
            {
                // A PET program file gives its own address; one at BASIC's start is a BASIC program, which RUN starts.
                pet.LoadPrg(File.ReadAllBytes(program), args.Bool("run") ?? true, args.Int("entryAddress"));
            }
            else if (Target is Vic20DebugTarget vic20 && Path.GetExtension(program).Equals(".prg", StringComparison.OrdinalIgnoreCase))
            {
                // As on the PET; a BASIC program moves to where this machine's BASIC starts, which its RAM decides.
                vic20.LoadPrg(File.ReadAllBytes(program), args.Bool("run") ?? true, args.Int("entryAddress"));
            }
            else if (Target is C64DebugTarget c64
                && Path.GetExtension(program).Equals(".prg", StringComparison.OrdinalIgnoreCase))
            {
                // As on the VIC-20: a BASIC program, at $0801, goes where BASIC's program starts.
                c64.LoadPrg(File.ReadAllBytes(program), args.Bool("run") ?? true, args.Int("entryAddress"));
            }
            else if (Target is C128DebugTarget c128
                && Path.GetExtension(program).Equals(".prg", StringComparison.OrdinalIgnoreCase))
            {
                // As on the 64: a BASIC program, saved from $1C01 or $4001, goes where BASIC's program starts.
                c128.LoadPrg(File.ReadAllBytes(program), args.Bool("run") ?? true, args.Int("entryAddress"));
            }
            else
            {
                byte[] image = File.ReadAllBytes(program);
                _ = CheckedAddress(address);
                if (image.Length != 0) { _ = CheckedAddress(address + (long)image.Length - 1); }
                Target.Program.Load(address, image);
                Target.Processor.ProgramCounter = CheckedAddress(args.Int("entryAddress") ?? address);
            }
        }

        if (sourceFile is null && args.String("debugFile") is { } debugFile)
        {
            if (Path.GetExtension(debugFile).Equals(".bs", StringComparison.OrdinalIgnoreCase))
            {
                _debug.Add(new BcplMapModule(File.ReadAllText(debugFile)));
            }
            else
            {
                SymbolTable symbols = new();
                symbols.Load(debugFile);
                _debug.Add(new DebugFileModule(symbols, program is null ? null : Target.Program.ProgramArea));
            }
        }

        // The disks the last run kept go back in their drives, over what the launch and saved machine put there. They
        // already are for a launch whose program has started.
        if (Target is not (LisaDebugTarget or MacDebugTarget or StDebugTarget) && bcpl is null) { OpenJournal(args); }

        // An IMSAI boots the disk the saved machine or the journal put in drive 0, as it does the launch's own.
        if (Target is ImsaiDebugTarget restored && !loads && !booted) { restored.BootInserted(); }

        // A project target whose environment boots its image boots it now, over them, to its program's entry (BootImage).
        if (built is not null && booted)
        {
            try
            {
                _builtFrom = built.Media.Image;
                HashSet<IMedium> before = [with(ReferenceEqualityComparer.Instance), .. MediaIn(Target.Devices.Installed)];
                BootImage(built);
                _transport?.ThrowIfLaunchCancelled();

                // The disk it booted is kept in the history as built, after the last run's disk if that one changed; a
                // tape it booted is not a disk the notice speaks of.
                foreach (IMedium medium in MediaIn(Target.Devices.Installed))
                {
                    if (!before.Contains(medium) && MediaActions.Source(medium) is null && !MediaActions.IsTape(medium.GetType().Name))
                    {
                        _checkpoints?.History.LaunchBuilt(medium);
                    }
                }

                _checkpoints?.History.Look(Target.Devices.Installed);
            }
            catch (OperationCanceledException)
            {
                CloseJournal();
                ReleaseTarget();
                _target = null;
                _mediaSpeed = null;
                throw;
            }

            // Its program's lines apply in the memory the CPU reads them in once it is at the entry: under SOS, the
            // switched bank SOS gives the interpreter below $A000 and the fixed system RAM above it, not bank 0. A
            // module for each area the program spans.
            foreach (Enum area in ProgramAreas(built))
            {
                _debug.Add(new SourceMapModule(built.Result, area, Target.Program.CollapsesMacros(dialect: null), relocation: _programBase));
            }
        }

        // A command, or a Kaypro's MBASIC for a BASIC file, is typed at CP/M's prompt from the disks the session mounts.
        switch (Target)
        {
            case KayproDebugTarget kaypro when (args.String("command") ?? (basicFile is not null ? "MBASIC" : null)) is { } command:
                kaypro.TypeAtPrompt(command, seconds: 30);
                break;
            case AltairDebugTarget altair when args.String("command") is { } command:
                altair.TypeAtPrompt(command, seconds: 30);
                break;
            case ImsaiDebugTarget imsai when args.String("command") is { } command:
                imsai.TypeAtPrompt(command, seconds: 60);
                break;
        }

        // The SDK's ROM sources follow the program, each applying only where its memory area is mapped.
        // The SDK's sources can come from the repository instead, so breakpoints set in the files being edited bind.
        string? sdkRoms = args.FullPath("sdkRoms");
        _firstSdkModule = _debug.Modules.Count;
        Target.Program.AddSdkModules(_debug, sdkRoms);
        foreach (string notice in _debug.Notices) { Say(notice); }
        _debug.Notices.Clear();
        SetLoadPoints(Target.Program.LoadPoints);
        string contracts = args.String("checkContracts") ?? "warn";
        _stopOnContracts = contracts == "stop";

        _contracts = contracts == "off" ? null : Contracts(Target.Program.ContractModel, args.Bool("checkUses") ?? false);

        // A project program's writes into the memory its map keeps warn, or stop, from its entry on.
        string guard = args.String("memoryGuard") ?? "warn";
        if (guard is not ("warn" or "stop" or "off"))
        {
            throw new ArgumentException("memoryGuard must be warn, stop or off.");
        }

        _stopOnMemoryGuard = guard == "stop";
        _memoryGuardHit = null;
        _memoryGuard = null;
        // A cpm program on the Apple II runs on the SoftCard's Z80, whose writes the guard does not see.
        if (guard != "off"
            && built?.Map is { } guardedMap
            && ReferenceEquals(ProgramProcessor(built), Target.Processor)
            && (Target.Processor.InstructionSet.AddressMask <= 0xFFFF || Target is Apple2gsDebugTarget))
        {
            // A TMS 9900 has no stack, so none of its writes are a stack's. A 65C816's is anywhere in bank $00, but in
            // page 1 in emulation mode, which each write says.
            MemoryGuard made = new(
                guardedMap,
                built.Segments,
                stackPage: built.Target.Cpu.Runs(ProjectCpu.Mos6502)
                    && Target.Processor.InstructionSet.AddressMask <= 0xFFFF,
                hasStack: !built.Target.Cpu.Runs(ProjectCpu.Tms9900));

            if (made.Watches) { _memoryGuard = made; }
        }

        _hidden = 0;
        _exception = null;
        _basicLaunched = null;
        _basicStatement = null;
        _basicStart = null;
        _stopOnEntry = args.Bool("stopOnEntry") ?? true;
        _powerOn = "The machine reset as it powered on.";
        if (loads || booted || startedProgram is not (null or JupiterAceForthModule))
        {
            _powerOn = "The machine reset as it powered on, and is at the program's entry.";
        }

        if (booted && built?.Target.BasicEntry is { } basicEntry)
        {
            string started = built.Target.Built?.BasicProgramName(basicEntry) ?? basicEntry;
            _powerOn = built.Target.Environment switch
            {
                "basic" or "level2" or "colorbasic" => $"BASIC has loaded {started}, and RUN is typed: it runs as the machine does.",
                "diskbasic" => $"RUN\"{started}\" is typed at BASIC's OK: Disk BASIC loads it and runs it as the machine does.",
                _ => $"The machine reset as it powered on: its disk boots as it runs, and starts {started}."
            };
        }

        if (basicFile is not null) { _powerOn = null; }
        if (basicFile is not null)
        {
            if (Target is Apple2DebugTarget apple2 && IsIntegerBasic(apple2, basicFile))
            {
                StartIntegerBasic(apple2, basicFile);
            }

            // Apple-1 BASIC is loaded with the machine: E000R starts it.
            if (Target is Apple1DebugTarget apple1) { apple1.StartBasic(); }
            if (Target is Apple2gsDebugTarget apple2gs) { apple2gs.StartBasic(); }
            if (Target is Apple2DebugTarget { IsIIc: true } iic) { iic.StartBasic(); }

            LaunchBasic(basicFile, args.Bool("run") ?? true);
        }

        _basicEntry = basicFile is not null && _stopOnEntry && (args.Bool("run") ?? true);
        RebindBreakpoints();
        _memoryViews.Clear();
        ThawAll();
        _memoryFrames = 0;
        _sentPixels = [];
        _sentOtherPixels.Clear();

        int? limit = args.Int("logpointLimit");
        if (limit < 0) { throw new ArgumentException("logpointLimit must be 0 or more."); }
        _logpointLimit = limit ?? DefaultLogpointLimit;
        _logged = 0;
        _dropped = 0;
        _started = false;

        // The Breakpoints view lists the launched machine's exception filters, and what a BASIC thread adds.
        Notify("capabilities", new JsonObject
        {
            ["capabilities"] = new JsonObject
{
                ["supportsBreakpointLocationsRequest"] = HasBasicThread,
                ["supportsSetVariable"] = HasBasicThread,
                ["supportsSetExpression"] = HasBasicThread,
                ["supportsGotoTargetsRequest"] = HasBasicThread,
                ["exceptionBreakpointFilters"] = FilterJson(ExceptionFilters(machine, _contracts is not null, HasBasicThread, Target.Processor.Cpu))
}
        });

        Notify("initialized", []);

        _launchReady = true;
        if (_machineFile is not null) { _machineFileLaunched = MachineConfiguration.Capture(Target).ToJsonString(); }

        // A project launch says which machine it started, which only the target said, for the editor to follow.
        JsonObject launched = new() { ["mediaSpeed"] = MediaSpeedSettings.ToJson() };
        if (_bootMediaSpeed is { } outcome) { launched["mediaSpeedResult"] = outcome; }
        if (built is not null)
        {
            JsonObject project = new()
            {
                ["file"] = built.Target.Project.File,
                ["target"] = built.Target.Name,
                ["catalogMachine"] = built.Target.Machine.Id,
                ["machine"] = built.Target.Machine.Machine,
                ["model"] = built.Target.Machine.Model,
                ["rom"] = built.Target.Machine.Rom,
                ["binary"] = built.Binary,
                ["entry"] = _programBase + built.Entry
            };

            // A BASIC entry is what the environment starts; the program starts when BASIC calls it.
            if (built.Target.BasicEntry is { } basicStart) { project["basicEntry"] = basicStart; }
            launched["project"] = project;
        }

        return WithIdentity(launched);
    }

    // Runs an Atari ST until TOS starts the launch's executable, from its disk even if the journal had another for
    // drive A, as with a project's image (BootImage). GEMDOS then has loaded it for its symbols to name.
    private StProgramModule StartProgram(StDebugTarget target)
    {
        try
        {
            StProgramModule module = target.StartProgram(() => _transport?.ThrowIfLaunchCancelled());
            ForgetBoundaries();
            if (target.ProgramDisk is { } disk) { _checkpoints?.History.LaunchBuilt(disk); }
            _checkpoints?.History.Look(target.Devices.Installed);
            if (target.LaunchProgram is { Program.HasOtherSymbols: true } launch)
            {
                Say($"{Path.GetFileName(launch.Path)} has symbols in a format of its compiler's own, which aren't read.");
            }

            return module;
        }
        catch
        {
            CloseJournal();
            ReleaseTarget();
            _target = null;
            _mediaSpeed = null;
            throw;
        }
    }

    // Runs an Alto until it starts the launch's BCPL program, from the pack built for it, even if the journal had another
    // for drive 0.
    private void StartProgram(AltoDebugTarget target, BcplLaunch program)
    {
        try
        {
            _builtFrom = program.Source;
            IMedium pack = target.InsertProgram(program.Image, $"{Path.GetFileName(program.Source)}, on a pack built for it");

            // The history has the pack as it was built, before the operating system writes on it.
            _checkpoints?.History.LaunchBuilt(pack);
            _checkpoints?.History.Look(target.Devices.Installed);
            target.StartProgram(
                program.Names.Start,
                () => program.Names.InMemory(target),
                () => _transport?.ThrowIfLaunchCancelled());

            ForgetBoundaries();
        }
        catch
        {
            CloseJournal();
            ReleaseTarget();
            _target = null;
            _mediaSpeed = null;
            throw;
        }
    }

    // The Monitor sets up the PIA as it starts, so a loaded program's output through ECHO, and BASIC's own, reaches
    // the terminal: it runs briefly first when a program or a BASIC file loads.
    private static Apple1DebugTarget LaunchApple1(JsonObject args, bool loads)
    {
        Apple1DebugTarget target = Apple1DebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? 0.05 : 0));
        return target;
    }

    // The monitor sets up the ACIA as it starts, so a loaded program's output through it reaches the terminal: it runs
    // briefly first when a program loads.
    private static IDebugTarget LaunchOsi400(JsonObject args, bool loads)
    {
        IDebugTarget target = Osi400Launch.Launch(args);
        ((IOsi400DebugTarget)target).Boot(args.Double("bootSeconds") ?? (loads ? 0.05 : 0));
        return target;
    }

    // A program on a Model I calls the ROM through the RAM vectors and device control blocks, so the ROM runs
    // briefly first to set them up.
    private static Trs80DebugTarget LaunchModelI(JsonObject args, bool loads)
    {
        Trs80DebugTarget target = Trs80DebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? 1 : 0));
        return target;
    }

    // A program on a Model III, 4 or 4P loads once the ROM has set up its RAM, as on a Model I.
    private static Trs80Model3DebugTarget LaunchModelIII(JsonObject args, bool loads)
    {
        Trs80Model3DebugTarget target = Trs80Model3DebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? 1 : 0));
        return target;
    }

    // A program on a Model II, 12 or 16 loads at once unless the launch asks the boot ROM to run first.
    private static Trs80Model2DebugTarget LaunchModelII(JsonObject args, bool loads)
    {
        Trs80Model2DebugTarget target = Trs80Model2DebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? 0);
        return target;
    }

    // A Kaypro II boots CP/M from drive A as it powers on. The launch's command, or MBASIC for a BASIC file, is typed
    // at CP/M's first prompt once the saved and kept disks are in their drives.
    private static KayproDebugTarget LaunchKaypro(JsonObject args)
    {
        KayproDebugTarget target = KayproDebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? 0);
        return target;
    }

    // A program on a Model 100 or Tandy 102 calls the ROM, which sets up its RAM variables and hooks as it cold-starts
    // to the menu, so the ROM runs first, as on a Model I.
    private static Trs80Model100DebugTarget LaunchModel100(JsonObject args, bool loads)
    {
        Trs80Model100DebugTarget target = Trs80Model100DebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? 3 : 0));
        return target;
    }

    // A program on a Color Computer or a Dragon calls Color BASIC's routines through RAM hooks it sets up as it starts, so the
    // ROM runs first; Disk BASIC takes longer, as it resets the drives.
    private static CocoDebugTarget LaunchCoco(JsonObject args, bool loads)
    {
        CocoDebugTarget target = CocoDebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? 2 : 0));
        return target;
    }

    // A program on a BBC Micro calls the MOS through its vectors, which it sets up as it starts, so the MOS and BASIC
    // run first.
    private static BbcDebugTarget LaunchBbc(JsonObject args, bool loads)
    {
        BbcDebugTarget target = BbcDebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? 2 : 0));
        return target;
    }

    // A program on an Atari calls the OS through its vectors, which the OS sets up as it starts, and BASIC builds its
    // tables, so the ROMs run first.
    private static AtariDebugTarget LaunchAtari(JsonObject args, bool loads)
    {
        AtariDebugTarget target = AtariDebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? 2 : 0));
        return target;
    }

    // A program on a PET calls the kernal, and a BASIC program needs BASIC's pointers, so the ROMs run first, through
    // the RAM test to READY.
    private static PetDebugTarget LaunchPet(JsonObject args, bool loads)
    {
        PetDebugTarget target = PetDebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? 3 : 0));
        return target;
    }

    // As on the PET: the kernal tests RAM and BASIC starts before a program loads; with 32K the RAM test alone takes
    // over two seconds.
    private static Vic20DebugTarget LaunchVic20(JsonObject args, bool loads)
    {
        Vic20DebugTarget target = Vic20DebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? 4 : 0));
        return target;
    }

    // The BIOS looks for RAM and cartridges and shows its logo, and BASIC starts, before a program loads.
    private static MsxDebugTarget LaunchMsx(JsonObject args, bool loads)
    {
        MsxDebugTarget target = MsxDebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? target.StartupSeconds : 0));
        return target;
    }

    // The ROM tests the RAM, under two seconds, and BASIC starts, before a program loads; a snapshot has BASIC started.
    private static SpectrumDebugTarget LaunchSpectrum(JsonObject args, bool loads)
    {
        SpectrumDebugTarget target = SpectrumDebugTarget.Launch(args);
        bool starts = loads && args.String("executable") is null;
        target.Boot(args.Double("bootSeconds") ?? (starts ? 3 : 0));
        if (starts) { target.LeaveMenu(); }
        return target;
    }

    // BASIC starts and waits for a key, after about four seconds with 16 KB, before a program loads.
    private static Zx81DebugTarget LaunchZx81(JsonObject args, bool loads)
    {
        Zx81DebugTarget target = Zx81DebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? 5 : 0));
        if (loads) { target.LeaveBasic(); }
        return target;
    }

    // FORTH starts and waits for a line, in less than a second, before a program loads.
    private static JupiterAceDebugTarget LaunchJupiterAce(JsonObject args, bool loads)
    {
        JupiterAceDebugTarget target = JupiterAceDebugTarget.Launch(args);
        bool starts = loads && args.String("executable") is null;
        target.Boot(args.Double("bootSeconds") ?? (starts ? 1 : 0));
        if (starts) { target.LeaveForth(); }
        return target;
    }

    // FORTH source goes to the Jupiter Ace's ROM, in place of another program.
    private static void CheckForth(JsonObject args)
    {
        if (args["forth"] is null) { return; }
        if (args.String("machine") != DebugMachines.JupiterAce)
        {
            throw new ArgumentException("forth is a source file for the jupiterace.");
        }

        foreach (string other in (string[])["source", "program", "basic", "executable", "debugFile"])
        {
            if (args[other] is not null)
            {
                throw new ArgumentException($"forth is the launch's program, so it can't give {other} too.");
            }
        }
    }

    // A file with errors leaves no machine, rather than one with half of the program.
    private JupiterAceForthModule CompileForth(JupiterAceDebugTarget target, string file, string? sdkRoms)
    {
        try
        {
            return target.Compile(file, sdkRoms, () => _transport?.ThrowIfLaunchCancelled());
        }
        catch
        {
            ReleaseTarget();
            _target = null;
            _mediaSpeed = null;
            throw;
        }
    }

    // SOLOS sets up its stack in system RAM ($C87F), clears display RAM to spaces and initializes its pseudo-ports
    // in under a tenth of a second before a bare program loads.
    private static SolDebugTarget LaunchSol(JsonObject args, bool loads)
    {
        SolDebugTarget target = SolDebugTarget.Launch(args);
        double seconds = args.Double("bootSeconds") ?? (loads ? 0.1 : 0);
        if (seconds is < 0 or > 60 || !double.IsFinite(seconds))
        {
            throw new ArgumentException("bootSeconds must be between 0 and 60.");
        }

        if (seconds > 0) { target.Boot(seconds); }
        return target;
    }

    // Before a program loads the machine runs for 1.5 seconds, in which the firmware and BASIC start, and then the
    // firmware leaves BASIC for it.
    private static CpcDebugTarget LaunchCpc(JsonObject args, bool loads)
    {
        CpcDebugTarget target = CpcDebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? 1.5 : 0));
        if (loads) { target.LeaveBasic(); }
        return target;
    }

    // The BIOS sets up its vectors, its data, the screen and the interrupts before a program loads.
    private static PcDebugTarget LaunchIbmPc(JsonObject args, bool loads)
    {
        PcDebugTarget target = PcDebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? target.ReadySeconds : 0));
        return target;
    }

    // As on the IBM PC.
    private static AtDebugTarget LaunchIbmPcAt(JsonObject args, bool loads)
    {
        AtDebugTarget target = AtDebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? target.ReadySeconds : 0));
        return target;
    }

    // As on the IBM PC.
    private static PcjrDebugTarget LaunchPcjr(JsonObject args, bool loads)
    {
        PcjrDebugTarget target = PcjrDebugTarget.Launch(args);
        if (args.Double("bootSeconds") is { } seconds)
        {
            target.Boot(seconds);
        }
        else if (loads)
        {
            target.BootForProgram();
        }

        return target;
    }

    // As on the IBM PC.
    private static Tandy1000DebugTarget LaunchTandy1000(JsonObject args, bool loads)
    {
        Tandy1000DebugTarget target = Tandy1000DebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? target.ReadySeconds : 0));
        return target;
    }

    // As on the VIC-20: the kernal tests RAM, about two seconds, and BASIC starts before a program loads.
    private static C64DebugTarget LaunchC64(JsonObject args, bool loads)
    {
        C64DebugTarget target = C64DebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? 4 : 0));
        return target;
    }

    // The launch has run the Z80's start-up to the 8502's first instruction; the kernal and BASIC start before a program
    // loads.
    private static C128DebugTarget LaunchC128(JsonObject args, bool loads)
    {
        C128DebugTarget target = C128DebugTarget.Launch(args);
        target.Boot(args.Double("bootSeconds") ?? (loads ? 4 : 0));
        return target;
    }

    // Send startup stops after the launch response when configurationDone arrived early.
    private void StartConfiguredLaunch()
    {
        try
        {
            lock (_gate) { Start(); }
        }
        catch (Exception exception) when (IsRunFailure(exception))
        {
            ExecutionFailed(exception, CancellationToken.None);
        }
    }

    /// <summary>
    ///  Starts the launched machine once, after configuration: stopping on entry, on a breakpoint at the first
    ///  instruction (the reset handler, when booting), or running.
    /// </summary>
    private void Start()
    {
        if (_started) { return; }
        if (_basicEntry)
        {
            // A BASIC file that RUNs stops on its first statement.
            _started = true;
            _basicGoal = new(BasicStep.Entry, Depth: 0, CallsMachine: false, ulong.MaxValue);
            Continue();
            return;
        }

        _started = true;

        // Continue skips the breakpoints where it starts, unless the stop left them unchecked, so that continuing
        // from a breakpoint moves on.
        uint pc = Cpu.ProgramCounter;
        if (_stopOnEntry)
        {
            Stopped("entry");
        }
        else if (_powerOn is { } powerOn && BreaksOn(MachineResetFilterBit))
        {
            // One stop at the first instruction: the reset stop, with its breakpoints checked on resuming.
            Stopped("breakpoint", description: powerOn);
            _unchecked = true;
        }
        else if (Hit(pc) is { } hit)
        {
            Stopped(hit);
        }
        else
        {
            Continue();
        }
    }

    private DebugFrame[] Frames => _frames ??= Target.Processor.CallStack.Frames(Target.Processor.Frame);

    private DebugFrame[] FramesOf(int thread)
    {
        if (!IsCoprocessorThread(thread)) { return Frames; }
        if (!_coprocessorFrames.TryGetValue(thread, out DebugFrame[]? frames))
        {
            IDebugProcessor processor = ThreadProcessor(thread);
            frames = processor.CallStack.Frames(processor.Frame);
            _coprocessorFrames[thread] = frames;
        }

        return frames;
    }

    private DisplayFrame[] DisplayOf(int thread)
    {
        if (!IsCoprocessorThread(thread)) { return Display; }
        if (!_coprocessorDisplay.TryGetValue(thread, out DisplayFrame[]? display))
        {
            display = BuildDisplay(thread);
            _coprocessorDisplay[thread] = display;
        }

        return display;
    }

    /// <summary>
    ///  Gets the stack as shown: each CPU frame expands into one frame per macro level at its PC, innermost first.
    /// </summary>
    private DisplayFrame[] Display => _display ??= BuildDisplay(1);

    // A thread's frames as shown. The thread that stopped hides the macro levels its stop hides.
    private DisplayFrame[] BuildDisplay(int thread)
    {
        List<DisplayFrame> frames = [];
        IDebugProcessor processor = ThreadProcessor(thread);
        DebugFrame[] cpuFrames = FramesOf(thread);
        for (int cpu = 0; cpu < cpuFrames.Length; cpu++)
        {
            uint pc = cpuFrames[cpu].ProgramCounter;
            if (_debug.Position(processor, pc) is not { } position)
            {
                frames.Add(new(cpu, pc, Line: null));
                continue;
            }

            int first = cpu == 0 && thread == _stoppedThread ? Math.Min(_hidden, position.Chain.Count - 1) : 0;
            for (int level = first; level < position.Chain.Count; level++)
            {
                frames.Add(new(cpu, pc, position.Chain[level]));
            }
        }

        return [.. frames];
    }

    private void Invalidate()
    {
        _frames = null;
        _display = null;
        if (_coprocessorFrames.Count != 0) { _coprocessorFrames.Clear(); }
        if (_coprocessorDisplay.Count != 0) { _coprocessorDisplay.Clear(); }
    }

    private DebugFrame FrameRegisters(int frameId)
    {
        (int thread, int index) = FrameIndex(frameId);
        DisplayFrame[] display = DisplayOf(thread);
        return index < 0 || index >= display.Length
            ? throw new ArgumentOutOfRangeException(nameof(frameId))
            : FramesOf(thread)[display[index].Cpu];
    }

    private JsonObject StackTrace(JsonObject args)
    {
        int start = args.Int("startFrame") ?? 0;
        int levels = args.Int("levels") ?? 0;
        if (start < 0 || levels < 0) { throw new ArgumentOutOfRangeException(nameof(args)); }
        int thread = args.Int("threadId") is int asked && IsCoprocessorThread(asked) ? asked : 1;
        IDebugProcessor processor = ThreadProcessor(thread);
        DisplayFrame[] display = DisplayOf(thread);
        int frameBase = FrameBase(thread);

        // A thread shows only the frames its ids hold; a deeper stack's bottom is left out.
        int total = Math.Min(display.Length, MaximumFrames(thread));
        List<JsonNode?> frames = [];
        int end = levels == 0 ? total : (int)Math.Min(total, (long)start + levels);
        // The shown stack pointer, which a request may one day change while stopped, judges the callers. But a step
        // can end with the CPU held partway through an instruction, as the 64's 6510 is by the VIC-II's RDY during an
        // RTS that has moved S past its caller's return address, a frame that ends only when the RTS does; there the
        // tracker's own, from the last instruction it followed, judges them.
        int? stackPointer = processor.IsInstructionBoundary ? FramesOf(thread)[0].StackPointer : null;
        IDebugCallStack calls = processor.CallStack;
        for (int index = start; index < end; index++)
        {
            (int cpu, uint pc, SourceLine? line) = display[index];

            // A macro body frame is named by its invocation; other frames by the closest label. A caller on a stack the
            // CPU has moved away from is suspended, and comes back once the stack does.
            string name = line?.Name ?? _debug.Label(processor, pc) ?? $"${Hex(pc)}";
            bool suspended = cpu != 0 && (stackPointer is { } shown ? calls.IsSuspended(cpu, shown) : calls.IsSuspended(cpu));

            // The routine an operating system call reached is named with the call, such as a CP/M program's OPEN_FILE.
            DebugFrame[] callers = FramesOf(thread);
            if (cpu + 1 < callers.Length
                && !calls.IsInterrupted(cpu + 1)
                && processor.SystemCallMade(callers[cpu + 1]) is { } made)
            {
                name += $" ({made})";
            }

            if (suspended) { name += " (suspended)"; }
            frames.Add(new JsonObject
            {
                ["id"] = frameBase + index + 1, ["name"] = name,
                ["presentationHint"] = suspended ? "subtle" : null,
                ["source"] = line is { } value ? new JsonObject
{
                    ["name"] = Path.GetFileName(value.Path), ["path"] = value.Path
} : null,
                ["line"] = line?.Line ?? 1, ["column"] = 1,
                ["instructionPointerReference"] = Reference(ThreadBank(thread), (int)pc)
            });
        }

        return new JsonObject { ["stackFrames"] = frames.ToJsonArray(), ["totalFrames"] = total };
    }

    private JsonObject Scopes(JsonObject args)
    {
        int frameId = (args.Int("frameId") ?? 0);
        FrameRegisters(frameId);
        List<JsonNode?> scopes = [];
        if (LocalsOf(frameId).Count != 0)
        {
            scopes.Add(new JsonObject
            {
                ["name"] = "Locals",
                ["presentationHint"] = "locals",
                ["variablesReference"] = LocalsScope + frameId,
                ["expensive"] = false
            });
        }

        scopes.AddRange(
        [
            new JsonObject
            {
                ["name"] = FrameIndex(frameId).Index == 0 ? "Registers" : "Caller registers at call",
                ["variablesReference"] = frameId * 2 - 1,
                ["expensive"] = false
            },
            new JsonObject
            {
                ["name"] = FrameProcessor(frameId).MemoryScope.Name,
                ["variablesReference"] = frameId * 2,
                ["expensive"] = false
            },
        ]);

        // The machine's chips, as they are now, beside the frame the machine stopped in.
        if (FrameIndex(frameId) is (1, 0) && Target.Devices.Chips.Count != 0)
        {
            scopes.Add(new JsonObject
            {
                ["name"] = "Chips",
                ["variablesReference"] = ChipScope,
                ["expensive"] = false
            });
        }

        // The documented routine the frame is in: its summary names the scope, and its sections fill it.
        if (FrameTopic(frameId) is { } topic)
        {
            string summary = topic.Summary.Length > 80 ? $"{topic.Summary[..77]}..." : topic.Summary;
            string name = summary.Length == 0 ? topic.Name : $"{topic.Name}: {summary}";
            scopes.Add(new JsonObject
            {
                ["name"] = name,
                ["variablesReference"] = DocumentationScope + frameId,
                ["expensive"] = false
            });
        }

        return new JsonObject { ["scopes"] = scopes.ToJsonArray() };
    }

    // Variables references at and above this are documentation scopes, by frame.
    private const int DocumentationScope = 100000;

    // Variables references at and above this are the scopes of local variables, by frame.
    private const int LocalsScope = 300000;

    // The Chips scope's variables reference; each chip's registers are the ones after it, by the chip's place.
    private const int ChipScope = 500000;

    /// <summary>
    ///  Gets the <c>;;</c> summary of a name the program's or the ROMs' sources document, inheritance followed, as
    ///  plain text: a link shows its name.
    /// </summary>
    /// <param name="name">The name, as the hover's expression gives it.</param>
    /// <returns>The summary, or null when the name is not a documented one.</returns>
    private string? SymbolSummary(string name)
    {
        if (name.Length == 0 || !name.All(character => char.IsAsciiLetterOrDigit(character) || character is '_' or '.'))
        {
            return null;
        }

        // The module whose definition the value came from, as evaluation resolves it: the first that defines the
        // name, in the case given or else in any. Its documentation, or none, describes it; another module's same name
        // is a different symbol.
        IDebugModule? defining = _debug.Modules.FirstOrDefault(module => module.Spells(name))
            ?? _debug.Modules.FirstOrDefault(module => module.TryResolve(name, out _));

        return defining is null ? null : SymbolSummary(defining, name);
    }

    /// <summary>
    ///  Gets the summary of a module's documentation for one of its names.
    /// </summary>
    /// <param name="defining">The module the name is from.</param>
    /// <param name="name">The name.</param>
    /// <returns>The summary, or null when the module documents no such name.</returns>
    private string? SymbolSummary(IDebugModule defining, string name)
    {
        DocumentationSet[] sets = [.. _debug.Modules.Select(module => module.Documentation)];
        DocumentationSet documentation = defining.Documentation;
        if ((documentation.Find(name) ?? documentation.FindRoutine(name)) is not { } topic) { return null; }
        string summary = new DocumentationResolver(documentation, sets).Effective(topic).Summary;

        // A link shows its name without its module.
        return summary.Length == 0 ? null : Plain(summary);
    }

    // Documentation text with each link as its name, without its module.
    private static string Plain(string summary) =>
        LinkPattern().Replace(summary, link => link.Groups[1].Value.Split(':')[^1]);

    // A documentation link, such as <XAMH> or <Monitor:A1L>.
    [GeneratedRegex(@"<([A-Za-z_][\w.]*(?::[A-Za-z_][\w.]*)?)>")]
    private static partial Regex LinkPattern();

    /// <summary>
    ///  Finds the documented routine a frame is in: the nearest documented routine at or before its PC.
    /// </summary>
    private DocumentationTopic? FrameTopic(int frameId)
    {
        (int thread, int index) = FrameIndex(frameId);
        DisplayFrame[] display = DisplayOf(thread);
        if (index < 0 || index >= display.Length) { return null; }
        uint pc = display[index].Pc;
        IDebugProcessor processor = ThreadProcessor(thread);
        DocumentationSet[] sets = [.. _debug.Modules.Select(module => module.Documentation)];
        (DocumentationTopic Topic, IDebugModule Module)? best = null;
        foreach (IDebugModule module in _debug.Modules)
        {
            foreach (DocumentationTopic topic in module.Documentation.Topics)
            {
                bool before = topic.Value is { } value
                    && value <= pc
                    && (topic.Kind == DocumentationKind.Routine || (module is SymbolModule && module.Covers((uint)value)));

                if (!before || (best is { } found && found.Topic.Value >= topic.Value)) { continue; }
                if (DebugInfo.Active(module, processor, pc) && module.DocumentsAt(processor, pc))
                {
                    best = (topic, module);
                }
            }
        }

        return best is { } routine ? new DocumentationResolver(routine.Module.Documentation, sets).Effective(routine.Topic) : null;
    }

    private JsonObject DocumentationVariables(int frameId)
    {
        List<JsonNode?> variables = [];
        if (FrameTopic(frameId) is not { } topic) { return new JsonObject { ["variables"] = variables.ToJsonArray() }; }
        DebugFrame registers = FrameRegisters(frameId);
        foreach (DocumentationSection section in topic.Sections)
        {
            string heading = section.Condition is { } condition ? $"{section.Name} ({condition})" : section.Name;
            if (section.Entries.Count != 0)
            {
                foreach (DocumentationEntry entry in section.Entries)
                {
                    string? current = Current(FrameProcessor(frameId), entry.Name, registers);
                    string value = current is null ? entry.Meaning : $"{current} — {entry.Meaning}";
                    variables.Add(new JsonObject
                    {
                        ["name"] = $"{heading} {entry.Name}",
                        ["value"] = value,
                        ["variablesReference"] = 0
                    });
                }
            }
            else if (section.Name is not ("Inherit" or "Include"))
            {
                string value = section.Items.Count != 0 ? string.Join(", ", section.Items) : section.Text;
                variables.Add(new JsonObject { ["name"] = heading, ["value"] = value, ["variablesReference"] = 0 });
            }
        }

        return new JsonObject { ["variables"] = variables.ToJsonArray() };
    }

    // The current value of a documented register or byte of memory, or null.
    private string? Current(IDebugProcessor processor, string name, in DebugFrame registers)
    {
        if (processor.Registers.Value(registers, name) is { } value)
        {
            return value > 0xFF ? $"${value:X4}" : $"${value:X2}";
        }

        // The modules that spell the name as it is given come first, as in DebugInfo.Resolve.
        foreach (IDebugModule module in _debug.Modules.OrderByDescending(module => module.Spells(name)))
        {
            if (module.TryResolve(name, out long address)
                && address >= 0
                && address <= processor.InstructionSet.AddressMask)
            {
                return $"${processor.Peek((uint)address):X2}";
            }
        }

        return null;
    }

    private JsonObject Variables(int reference)
    {
        if (reference >= PascalReferences) { return PascalVariablesOf(reference); }
        if (reference >= BasicReferences) { return BasicVariablesOf(reference); }
        if (reference >= ChipScope) { return ChipVariables(reference - ChipScope); }
        if (reference > LocalsScope) { return LocalVariables(reference - LocalsScope); }
        if (reference > DocumentationScope) { return DocumentationVariables(reference - DocumentationScope); }
        List<JsonNode?> variables = [];
        int frameId = (reference + 1) / 2;
        (int thread, int index) = FrameIndex(frameId);
        if (reference < 1 || index < 0 || index >= DisplayOf(thread).Length)
        {
            throw new ArgumentOutOfRangeException(nameof(reference));
        }

        IDebugProcessor processor = ThreadProcessor(thread);
        DebugMemoryBank? bank = ThreadBank(thread);
        DebugFrame r = FrameRegisters(frameId);
        if ((reference & 1) != 0)
        {
            // The instruction set names the registers; the frame holds their values.
            foreach (IsaRegister register in processor.Registers.Listed)
            {
                long value = processor.Registers.Value(r, register.Name) ?? 0;
                int? address = processor.PointsTo(register, value);
                variables.Add(new JsonObject
                {
                    ["name"] = register.Name,
                    ["value"] = $"${value:X}",
                    ["variablesReference"] = 0,
                    ["memoryReference"] = address is { } pointer ? Reference(bank, pointer) : null
                });
            }
        }
        else
        {
            (_, ushort start, int length) = processor.MemoryScope;
            for (int i = 0; i < length; i++)
            {
                ushort address = (ushort)(start + i);
                string name = start == 0 ? $"${i:X2}" : $"${address:X4}";
                variables.Add(new JsonObject
                {
                    ["name"] = name,
                    ["value"] = $"${processor.Peek(address):X2}",
                    ["variablesReference"] = 0,
                    ["memoryReference"] = Reference(bank, address)
                });
            }
        }

        return new JsonObject { ["variables"] = variables.ToJsonArray() };
    }

    // The Chips scope (0): each chip with what it is doing; or a chip's registers (its place from 1).
    private JsonObject ChipVariables(int index)
    {
        IReadOnlyList<DebugChip> chips = Target.Devices.Chips;
        if (index < 0 || index > chips.Count) { throw new ArgumentOutOfRangeException(nameof(index)); }
        IEnumerable<JsonObject> variables = index == 0
            ? chips.Select((chip, place) => new JsonObject
            {
                ["name"] = chip.Name,
                ["value"] = chip.Summary(),
                ["variablesReference"] = ChipScope + place + 1
            })
            : chips[index - 1].Registers().Select(register => new JsonObject
            {
                ["name"] = register.Name,
                ["value"] = register.Value,
                ["variablesReference"] = 0,
                ["memoryReference"] = register.Address is { } address ? Reference(chips[index - 1].Bank, address) : null
            });

        return new JsonObject { ["variables"] = variables.ToJsonArray() };
    }

    // Whether a request is for the BASIC thread.
    private bool OnBasic(JsonObject args) => args.Int("threadId") == BasicThread && _target is not null && HasBasicThread;

    // Whether a step request steps by instruction, as the Disassembly view's steps do.
    private static bool Instruction(JsonObject args) => args.String("granularity") == "instruction";

    private void Step(bool over, bool outOf, bool instruction, int thread)
    {
        _run?.Cancel();

        // A step runs until the thread's own CPU has stepped. While the other CPU has the bus, it runs, and its
        // breakpoints stop the step.
        IDebugProcessor cpu = ThreadProcessor(thread);
        bool running = ReferenceEquals(cpu, Cpu);

        // A CPU waiting for an interrupt has not reached the instruction at its PC, as a halted Z80 waits at the one
        // after its HALT, so its breakpoints are neither checked nor passed until it goes on.
        bool waits = cpu.IsWaiting;
        bool boundary = cpu.IsInstructionBoundary && !waits;
        uint start = boundary || waits || !running ? cpu.ProgramCounter : _instructionStart;

        // After a data or beam stop the breakpoints at the PC of the CPU with the bus are still to be checked,
        // whichever CPU steps.
        bool check = Resume(Cpu.IsInstructionBoundary && !Cpu.IsWaiting);
        if (check && Hit(Cpu.ProgramCounter) is { } waiting)
        {
            Stopped(waiting);
            return;
        }

        // A step passes the boundary it starts at, as continuing does.
        if (!check && boundary && running) { PassBoundary(cpu, start); }

        // A processor beside the one with the bus passes the boundary its step starts at too, unless the last stop left
        // it unchecked; the others' boundaries are met as the step runs, as their breakpoints stop it.
        if (!_besideUnchecked && boundary && !running) { MetBeside(cpu); }

        DebugPosition? position = _debug.Position(cpu, start);
        int hiddenNow = ThreadOf(cpu) == _stoppedThread ? _hidden : 0;
        int hidden = position is null ? 0 : Math.Min(hiddenNow, position.Chain.Count - 1);
        SourceLine[]? shown = instruction ? null : position?.Chain.Skip(hidden).ToArray();

        // On a macro call line whose invocation starts here, stepping in moves one level inward without running.
        if (!instruction && !over && !outOf && boundary && position is not null && hidden > 0 && hidden <= position.EntryDepth)
        {
            _hidden = hidden - 1;
            Stopped("step", hidden: _hidden, threadId: ThreadOf(cpu));
            return;
        }

        // Stepping out of a macro body leaves its invocation; anywhere else it returns from the current call.
        bool inMacro = shown is { Length: > 1 };
        // Step out watches its caller's frame, suspended or not, to see it return; the frames a step begins have this
        // identity or a later one.
        ulong? caller = outOf && !inMacro ? cpu.CallStack.Innermost : null;
        if (outOf && !inMacro && caller is null)
        {
            throw new InvalidOperationException("No tracked caller is available for step out.");
        }

        if (caller is { } watched) { cpu.CallStack.Watch(watched); }
        ulong begun = cpu.CallStack.Next;
        ulong? heldSince = null;

        // A step that starts held runs the held instruction once the device lets go.
        bool startedHeld = Held(cpu);
        for (int count = 0; count < StepInstructionBudget;)
        {
            IDebugProcessor ran = Cpu;
            bool own = ReferenceEquals(ran, cpu);

            // A SoftCard Z80 halted without the bus cannot be woken until it has the bus again, so the step stops
            // there before the other CPU runs, unless the card starts it from zero when it next has the bus, as after
            // the Apple's RESET: that step waits for the bus as for a hold. Only the Z80 stops here; any other
            // waiting CPU's step waits for the bus and then for its wait, as below.
            if (!own && cpu.IsWaiting && cpu is IBusTakingProcessor { RestartPending: false })
            {
                Stopped("step", threadId: ThreadOf(cpu));
                return;
            }

            // The other CPU runs while it has the bus, and the stepped one may run beside it: the 6502 finishing the
            // instruction in which it gave the Z80 the bus, or starting its next as the Z80 finishes the one in which
            // it gave the bus back, or the Z80 finishing that instruction beside the 6502.
            if (!Execute(stepped: own ? null : cpu) || StopOnCaptureOverflow()) { return; }

            // A device that holds the CPU, as a disk controller's HALT or the VIC-II's RDY does, lets it go in its own
            // time, so the step waits it out without counting its cycles; a hold that lasts five seconds of the
            // machine's time pauses the step. Where a hold the step started in ends, at a boundary, the step goes on
            // into the held instruction; where one that began during the step ends, the step is judged as at any
            // boundary. On the SoftCard, a CPU waiting for the other to give the bus back is held the same way, once
            // it has not run beside it; one whose own instruction gave the bus away has finished it.
            bool beside = !own && _steppedFinished;
            bool within = own && RunsBesideWithin(cpu);
            bool stillHeld = within || (Held(cpu) && (own ? ReferenceEquals(Cpu, cpu) : !beside));
            bool deferred = own && !stillHeld && _holdReleased && startedHeld;
            if (own && !stillHeld) { startedHeld = false; }
            bool held = stillHeld || deferred;
            if (stillHeld)
            {
                heldSince ??= Target.MachineTicks;
                if (Target.MachineTicks - heldSince.Value >= (ulong)(Target.MachineHertz * HoldSeconds))
                {
                    Stopped(
                        "pause",
                        description: within
                            ? $"{Beside.First(other => other.Beside.RunsWithinInstruction).Processor.ThreadName} runs within the instruction; "
                                + "step on its thread or continue."
                            : "The CPU is still held by a device; step or continue to go on.",
                        threadId: ThreadOf(cpu));

                    return;
                }
            }
            else
            {
                // Each hold is timed from its start. The release of a hold the step started in is not an instruction.
                heldSince = null;
                if (!deferred) { count++; }
            }

            // A step that puts its CPU into a wait for an interrupt stops at the wait, which may never end: over HALT,
            // HLT, WAI, SYNC or CWAI, or a routine that waits. A step that starts in a wait runs until the wait ends,
            // and then as it would have; if nothing ends the wait, the budget pauses it.
            if (!cpu.IsWaiting) { waits = false; }
            else if (!waits && (own || beside))
            {
                Stopped("step", threadId: ThreadOf(cpu));
                return;
            }

            // The other CPU's instruction, unless the stepped CPU finished one beside it: only its breakpoints can stop
            // the step. While the stepping CPU is idle no instruction of its has finished, so the step neither ends nor
            // meets a breakpoint of its own; a halted Z80 waits at a boundary, but has not reached the instruction
            // there.
            if (!(own || beside) || !cpu.IsInstructionBoundary || cpu.IsWaiting || held)
            {
                if (Cpu is { IsInstructionBoundary: true, IsWaiting: false } active
                    && Hit(active.ProgramCounter) is { } other)
                {
                    Stopped(other);
                    return;
                }

                continue;
            }

            DebugFrame r = cpu.Frame;
            DebugPosition? now = _debug.Position(cpu, r.ProgramCounter);

            // Step over and out never stop inside a call or interrupt entered during the step while it is tracked,
            // even suspended while its routine runs on another stack; one lost no longer holds them. Step out ends
            // once its caller's frame returns, wherever that goes: its return address, past it when the routine skips
            // inline data, or a rewritten address.
            bool inner = cpu.CallStack.TrackedSince(begun);
            FrameEnding? ending = caller is { } frame ? cpu.CallStack.Ending(frame) : null;
            bool complete = outOf
                ? inMacro
                    ? !inner && shown is not null && !Within(now, shown[1..], shown.Length)
                    : ending == FrameEnding.Returned
                : over
                    ? !inner && !Within(now, shown, shown?.Length ?? 0)
                    : shown is null || now is null || !Arrival(now).SequenceEqual(shown);

            // A breakpoint inside what the step runs over stops it, as it would stop running; so does one where the
            // step ends, which counts the hit, applies its condition and writes its log message. The other CPU may
            // have the bus now, after an instruction that handed it over.
            if (Cpu is { IsInstructionBoundary: true, IsWaiting: false } at
                && Hit(at.ProgramCounter) is { } hit)
            {
                Stopped(hit);
                return;
            }

            // A stepped CPU that finished its instruction beside the one with the bus meets its own breakpoints there,
            // as at the end of a step on its own. Each is met once at that boundary, so it does not count again when
            // the CPU goes on from there with the bus. A processor that runs beside the CPU meets only a new boundary:
            // not one its interrupt's handler returns to, which it met before the interrupt was taken.
            bool arrived = beside && !ReferenceEquals(Cpu, cpu) && (MetBeside(cpu) || cpu is not IBesideProcessor);
            if (arrived && Hit(cpu.ProgramCounter, cpu) is { } mine)
            {
                Stopped(mine, ThreadOf(cpu));
                return;
            }

            if (complete)
            {
                Stopped("step", threadId: ThreadOf(cpu));
                return;
            }

            // A caller whose frame was overwritten, replaced or forgotten will not return to be met.
            if (ending == FrameEnding.Lost)
            {
                Stopped(
                    "step",
                    description: "The tracked caller was lost: its stack was reused, it was abandoned when an outer call "
                        + "returned, or a reset or stack overflow forgot it; step or continue from here.",
                    threadId: ThreadOf(cpu));

                return;
            }
        }

        // The step pauses where it is, between instructions, as a pause request would; stepping or continuing goes on.
        Stopped(
            "pause",
            description: $"The step did not finish within {StepInstructionBudget.ToString("N0", CultureInfo.InvariantCulture)} "
                + "instructions and waiting cycles; step or continue to go on.",
            threadId: ThreadOf(cpu));
    }

    // The instructions and waiting cycles a step runs before it pauses, as its pause message says. On the SoftCard the
    // other CPU's instructions count too, unless the stepped CPU waits for the bus. Cycles its own CPU is held by a
    // device, or waits for the other to give the bus back, or for a processor that runs within its instruction, count
    // toward HoldSeconds instead. A step of that processor counts 1,024 of the CPU's cycles as one where none of its own
    // instructions ends in them.
    private const int StepInstructionBudget = 1_000_000;

    // The machine time a step waits for a device to let its CPU go, or for a processor that runs within its instruction,
    // before it pauses.
    private const double HoldSeconds = 5;

    // Whether a processor beside the machine's CPU runs within the CPU's instruction, as Mesa does on an Alto.
    private bool RunsBesideWithin(IDebugProcessor cpu) =>
        IsMachineCpu(cpu) && Beside.Any(other => other.Beside.RunsWithinInstruction);

    // Whether a device holds the CPU: by its WAIT, RDY or HALT line, rather than waiting for an interrupt or power.
    private static bool Held(IDebugProcessor cpu) =>
        cpu.IsHeld || (cpu.IsIdle && !cpu.IsWaiting);

    /// <summary>
    ///  Gets the levels shown on arriving at a position: from the line making the calls that start there.
    /// </summary>
    /// <param name="position">The position.</param>
    /// <returns>The shown levels, innermost first.</returns>
    private static IEnumerable<SourceLine> Arrival(DebugPosition position) => position.Chain.Skip(position.EntryDepth);

    /// <summary>
    ///  Tests whether a position is still inside the given source levels: the same or a deeper line whose
    ///  outermost levels are those.
    /// </summary>
    /// <param name="position">The position, or null for code without source.</param>
    /// <param name="levels">The levels to stay within, innermost first, or null.</param>
    /// <param name="depth">The fewest levels the position must have.</param>
    /// <returns>Whether the position is within.</returns>
    private static bool Within(DebugPosition? position, SourceLine[]? levels, int depth)
    {
        if (position is null || levels is null || position.Chain.Count < depth) { return false; }
        int offset = position.Chain.Count - levels.Length;
        for (int index = 0; index < levels.Length; index++)
        {
            if (position.Chain[offset + index] != levels[index]) { return false; }
        }

        return true;
    }

    // Runs the rest of the current instruction, or the next one, or an interrupt's response, within the CPU's
    // InstructionSteps. A Z80 interrupt response, which counts as an instruction, and an indexed bit instruction
    // together stay under the 64 most CPUs take. A run (continuing, which BASIC's and Pascal's steps and pauses do)
    // also meets BASIC's, Pascal's and BRK stops where the 6502 resumes beside the SoftCard's Z80, as its loop does at
    // every other boundary; a machine-code step meets none of them anywhere.
    private bool Execute(bool allowMediaSkip = false, IDebugProcessor? stepped = null, bool running = false)
    {
        Invalidate();
        _holdReleased = false;
        _steppedFinished = false;

        if (_startup is not null) { RunStartup(); }

        // Pasted keys go in as the machine runs, whether continuing or stepping.
        if (_typing.Count != 0 || _interaction?.Input is { GuestDemand: false, Pending: > 0 }) { TypeNext(); }

        // The instruction is that of the CPU with the bus as it starts. One that hands the bus over finishes on the
        // CPU itself; the SoftCard's Z80 runs its last T-states beside the 6502.
        IDebugProcessor cpu = Cpu;
        bool instruction = cpu.InInstruction;

        // Starting between instructions, the CPU leaves the boundary for the instruction there or for an interrupt's
        // response, or stays while it idles. An interrupt keeps what was checked there for its return; the
        // instruction forgets it. On the SoftCard, the 6502 may leave its boundary beside the Z80.
        bool atBoundary = !instruction && cpu.IsInstructionBoundary;
        bool met = atBoundary && _metBoundaries.Count != 0 && FindMet(cpu, cpu.ProgramCounter) >= 0;
        bool left = false;
        if (!atBoundary && !cpu.IsIdle) { LeftBoundary(cpu); }
        bool isMachineCpu = IsMachineCpu(cpu);
        IBusTakingProcessor? busTaker = cpu as IBusTakingProcessor;
        bool isZ80CardHost = busTaker is null && cpu is IZ80CardHost;
        IDebugProcessor? host = busTaker is not null && !isMachineCpu ? Target.Processor : null;

        // A held CPU can resume on the last cycle of an interrupt response, which clears IsTakingInterrupt.
        bool responding = !instruction && !atBoundary && cpu.IsTakingInterrupt;

        // Once the 6502 starts an instruction beside the Z80, its line counts the Apple's cycles from there, each as it
        // ends, as the 6502's own steps do; the Z80's line counts the rest of its instruction's T-states (_busTail).
        bool hostLine = false;

        // The stepped CPU, when the other has the bus, finishes an instruction beside it once it has left its boundary
        // and reached the next, though it began held there: the Z80 as its count of finished instructions shows, the
        // 6502 from its cycles beside the Z80, a one-cycle 65C02 NOP's fetch among them. A processor beside this one may
        // run a whole instruction in one of its cycles, as the count of boundaries it has come to shows.
        IBusTakingProcessor? steppedTaker = stepped as IBusTakingProcessor;
        ulong steppedFrom = steppedTaker?.Instructions ?? 0;
        IBesideProcessor? steppedBeside = stepped as IBesideProcessor;
        ulong steppedBoundaries = steppedBeside?.Boundaries ?? 0;
        bool steppedLeft = stepped is { IsInstructionBoundary: false, IsIdle: false };

        int budget = cpu.InstructionSteps;
        for (int count = 0; count < budget; count++)
        {
            if (cpu.CycleBreak() is { } beam && BeamStop(beam) is { } stop)
            {
                Stopped(stop);
                _unchecked = cpu.IsInstructionBoundary;
                _besideUnchecked = true;
                return false;
            }

            // A processor beside this one, such as one of the Adam's 6801s, stops at its breakpoints wherever this one
            // is, as a beam break does; it reached them in the cycles stepped before. While DMA has the bus those beside
            // run on: their boundaries are met a cycle at a time, as this one's step would run them all, and pass many.
            IDmaHeldProcessor? held = Beside.Length == 0 ? null : cpu as IDmaHeldProcessor;
            while (Beside.Length != 0)
            {
                if (!BesideStops(check: _breakpoints.Count != 0))
                {
                    _unchecked = cpu.IsInstructionBoundary;
                    _besideUnchecked = true;
                    return false;
                }

                if (held is null || !held.RunDmaCycle()) { break; }
                if (steppedBeside is not null
                    && steppedBeside.Boundaries != steppedBoundaries
                    && stepped is { IsInstructionBoundary: true })
                {
                    if (_breakpoints.Count == 0) { BesideStops(check: false); }
                    _steppedFinished = true;
                    _besideUnchecked = true;
                    return true;
                }
            }

            // A reset sequence ends at its handler with neither an instruction nor an interrupt's response: the
            // watchpoints its vector reads hit stop there, as that reset's stop.
            if (_dataHits.Count != 0 && isMachineCpu && cpu.IsInstructionBoundary && !DataStop(cpu))
            {
                return false;
            }

            if (cpu.IsInstructionBoundary && (ResetStops() || !Observe(cpu))) { return false; }

            if (allowMediaSkip
                && cpu.IsInstructionBoundary
                && isMachineCpu)
            {
                bool moved = MediaSpeedSettings.TrySkip(out IDevice? skipped);
                if (skipped is not null) { NotifyMediaSkip(skipped); }
                if (moved)
                {
                    LeaveFor(cpu, _instructionStart, _instructionStack, interrupt: false, met);
                    return true;
                }
            }

            // The Z80 finishes its instruction after giving the bus back, and the 6502 runs beside it: a step that
            // starts an Apple cycle may fetch the 6502's next opcode, so a breakpoint there stops first.
            bool startsHostCycle = busTaker is { StartsHostCycle: true };
            if (startsHostCycle && !ReferenceEquals(Cpu, cpu) && Cpu.IsInstructionBoundary)
            {
                // The rest of the Z80's instruction counts on its line, whether or not a stop comes first.
                if (!hostLine && _busTail is null && _cycleSource is { } own && busTaker is { } taker)
                {
                    _busTail = taker;
                    _busTailLine = own;
                    _busTailMark = taker.OwnCycles;
                }

                if (Hit(Cpu.ProgramCounter) is { } resumed)
                {
                    Stopped(resumed);
                    return false;
                }

                // The run loop next sees the 6502 inside the instruction it starts here, so the stops it checks at a
                // boundary are checked here, in its order: breakpoints, BASIC's, Pascal's and BRK stops, then an
                // automation run (a console capture's overflow waits for the run loop). Breakpoints and BASIC's,
                // Pascal's and BRK stops are met here once, with this boundary's token, so continuing from a stop here
                // does not meet it again. No guest-demand key goes in from here; a keyboard read polls, so the run loop
                // delivers at a later boundary where the run can advance (any boundary, for a scripted run).
                if (running
                    && !Cpu.IsWaiting
                    && BoundaryStops(
                        Cpu,
                        Cpu.ProgramCounter,
                        BoundaryToken(Cpu, Cpu.ProgramCounter),
                        passed: false))
                {
                    return false;
                }

                if (_interaction is { } run && ObserveInteraction(run, Cpu, boundary: true, canAdvance: false))
                {
                    return false;
                }

                // The 6502's instruction is observed as at any boundary, for its line and the call it may start.
                if (!Observe(Cpu)) { return false; }
                hostLine = true;
            }

            IDebugProcessor? hostCpu = host;
            ushort? hostBoundary = hostCpu is { IsInstructionBoundary: true } ? (ushort)hostCpu.ProgramCounter : null;
            bool wasWaiting = cpu.IsWaiting;
            bool wasHeld = Held(cpu);
            instruction |= cpu.StepCycle();
            CountBusTail();

            // With no breakpoints to check, the boundaries the processors beside it reach are noted as the cycle that
            // reaches them ends, so none is left over for a breakpoint set while stopped. With some, a stop before the
            // next cycle leaves them for resuming to check.
            if (Beside.Length != 0)
            {
                if (_breakpoints.Count == 0) { BesideStops(check: false); }
                else { _besideUnchecked = true; }
            }

            ProcessorCycle? hostCycle = host is null ? null : busTaker?.HostCycle;
            bool hostFetched = hostCycle is { IsOpcodeFetch: true, IsStalled: false };
            if (host is not null
                && (hostFetched || host is { IsInstructionBoundary: false, IsIdle: false })
                && hostBoundary is { } hostAddress)
            {
                // The 6502's stack has not moved on its response's first cycle, which pushes nothing.
                IDebugProcessor hostProcessor = host;
                LeaveFor(host, hostAddress, hostProcessor.Frame.StackPointer, hostProcessor.IsTakingInterrupt, met: null);
            }

            // It latches on the response's first cycle, as IsTakingInterrupt asks; it is not read after an opcode
            // fetch, where an 8080 RST instruction's internal cycle looks like the 8085's vectored response.
            responding |= !instruction && cpu.IsTakingInterrupt;
            if (atBoundary && !left && !cpu.IsInstructionBoundary && !cpu.IsIdle)
            {
                left = true;
                LeaveFor(cpu, _instructionStart, _instructionStack, cpu.IsTakingInterrupt, met);
            }

            if (_frozen.Count is > 0 and <= FreezesChecked) { FreezeCycle(cpu); }
            // Each access is the watchpoints of the CPU that made it, in the cycle or T-state it ran: the Z80's in its
            // own steps, the 6502's in its own or beside the Z80.
            if (_watches.Count != 0)
            {
                if (busTaker is { } taker)
                {
                    if (taker.Stepped) { WatchCoprocessor(cpu, taker); }
                    if (taker.HostCycle is { } beside) { Watch(beside, ownCycle: null, _dataHits); }
                }
                else if (!isZ80CardHost || ((IZ80CardHost)cpu).Stepped)
                {
                    WatchStep(cpu);
                }
            }

            bool endsHostCycle = hostLine && busTaker is { StartsHostCycle: true };
            if (_cycleSource is not null && (!hostLine || endsHostCycle))
            {
                _pendingLineCycles += (ulong)Target.LineCycles;
            }

            // Either CPU's instruction may end in the other's steps; its watchpoints stop then, on its own thread.
            if (_coprocessorDataHits.Count != 0 && !CoprocessorDataStop()) { return false; }
            if (_dataHits.Count != 0 && host is { IsInstructionBoundary: true } && !DataStop(host))
            {
                return false;
            }

            if (_memoryGuard is { } memoryGuard && isMachineCpu && !GuardStep(memoryGuard, cpu, instruction))
            {
                return false;
            }

            if (stepped is not null)
            {
                steppedLeft |= hostFetched
                    || stepped is { IsInstructionBoundary: false, IsIdle: false }
                    || (steppedBeside is not null && steppedBeside.Boundaries != steppedBoundaries);

                _steppedFinished = steppedTaker is not null
                    ? steppedTaker.Instructions != steppedFrom
                    : steppedLeft && stepped.IsInstructionBoundary;
            }

            if (instruction && cpu.IsInstructionBoundary) { return HitsStop(cpu); }

            // A wait or a device's hold can end at a boundary with neither an instruction nor an interrupt's response,
            // as a masked interrupt ends SYNC or a disk controller lets HALT go; the caller checks the breakpoints there
            // before the next instruction starts. A step goes on from a hold into the held instruction.
            bool waitEnded = wasWaiting && !cpu.IsWaiting;
            bool holdEnded = wasHeld && !Held(cpu);
            if (cpu.IsInstructionBoundary && !responding && (waitEnded || holdEnded))
            {
                _holdReleased = holdEnded;
                return HitsStop(cpu);
            }

            // That response ends at the handler's first instruction, whose breakpoints the caller checks. The
            // watchpoints its stacking hit stop now.
            if (responding && cpu.IsInstructionBoundary) { return HitsStop(cpu); }

            // The stepped CPU finished its instruction beside this one, which may still be in the middle of its own.
            if (_steppedFinished) { return true; }

            // A Z80 that handed the bus back mid-instruction, as a 16-bit store to the switch does, waits there. Its
            // instruction has not finished, so the watchpoints it hit wait for its end.
            if (busTaker is { Running: false }) { return true; }

            // An idle CPU may stay so for any time, so its cycles go back to the run loop one at a time; the next
            // instruction is observed once the CPU goes on. An instruction that ends by waiting, as CWAI does, has
            // made its writes, so the watchpoints they hit stop now. A CPU idle at a boundary stays at it, with what
            // was checked there.
            if (cpu.IsIdle) { return !instruction || HitsStop(cpu); }

            // A held CPU may stay so for any time too. Its instruction has not finished, so the watchpoints it hit
            // wait for the instruction's end.
            if (cpu.IsHeld) { return true; }

            // Neither has one that a processor beside the CPU runs within, for as long as that runs.
            if ((count & 0x3FF) == 0x3FF && RunsBesideWithin(cpu)) { return true; }
        }

        throw new InvalidOperationException($"Instruction execution exceeded its {budget}-step budget.");
    }

    // Counts the T-states the Z80 runs finishing its instruction beside the 6502 on that instruction's line, in
    // whichever CPU's steps they run, a stop between them included, up to the boundary the Z80 drains to.
    private void CountBusTail()
    {
        if (_busTail is not { } taker) { return; }
        ulong now = taker.DrainedAt ?? taker.OwnCycles;
        if (now > _busTailMark && _busTailLine is { } line)
        {
            _lineCycles.Update(line, now - _busTailMark, entered: false, _cycleChangesOnly && !_sourceCyclesDirty);
        }

        _busTailMark = now;
        if (taker.DrainedAt is not null || !taker.Running || taker.OwnsBus || !IsCoprocessor(taker))
        {
            _busTail = null;
            _busTailLine = null;
        }
    }

    // Stops where a reset reaches its handler, at a breakpoint there if one hits, so that the two stop once. A data
    // breakpoint its vector reads hit has stopped there first, in Execute, and that stop took the reset's.
    private bool ResetStops()
    {
        if (!Target.TakeResetStop()) { return false; }

        // The reset abandons the interrupts it cut short, and the boundaries they would return to.
        ForgetBoundaries();
        if (!BreaksOn(MachineResetFilterBit)) { return false; }
        if (Hit(Cpu.ProgramCounter) is { } hit)
        {
            Stopped(hit);
        }
        else
        {
            Stopped("breakpoint", description: "The machine reset.");
        }

        return true;
    }

    // Observes an instruction boundary: its source line's cycles, the calls it starts and the contracts calls
    // returning to it break. Returns false when a broken contract stops.
    private bool Observe(IDebugProcessor cpu)
    {
        // Only a contract needs every register, so the rest of the frame is read only for one.
        uint pc = cpu.ProgramCounter;
        int stack = cpu.StackPointer;
        _instructionStart = pc;
        _instructionStack = stack;
        if (_memoryGuard is not null) { _instructionStackInPageOne = cpu.IsStackInPageOne; }
        bool machineCpu = IsMachineCpu(cpu);
        if (machineCpu)
        {
            // BASIC runs in the first 64 KB, and the p-machine only on 16-bit CPUs.
            if (pc <= ushort.MaxValue) { ObserveBasic((ushort)pc); }
            ObservePascal((ushort)pc);
        }

        (string Path, int Line)? next = _debug.Position(cpu, pc)?.Chain[0] is { } line
            ? (line.Path, line.Line)
            : null;

        // Each line shows its latest run: entering it again starts its count over, while consecutive
        // instructions on one line (a macro, or several statements) add up.
        if (next != _cycleSource)
        {
            FlushLineCycles();
            _cycleSource = next;
            _lineEntered = next is not null;
        }

        // Each CPU's calls count in the cycles its lines do, on its own stack: the SoftCard Z80's in its T-states.
        // Contracts follow the machine's CPU, whose routines the SDK documents.
        if (!machineCpu)
        {
            if (cpu is IBusTakingProcessor taker)
            {
                // An instruction the Z80 goes on with once the 6502 gives the bus back started before: its fetch's
                // first T-state and the wait states ran while the 6502 had the bus. Those before a clear are gone.
                ulong held = taker.HeldCycles;
                if (_busClearedAt.TryGetValue(taker, out ulong cleared))
                {
                    held = Math.Min(held, taker.OwnCycles - cleared);
                }

                _pendingLineCycles += held;
                _sourceCyclesDirty |= _coprocessorCallCycles.Observe(
                    pc, cpu.CallAt(pc)?.Length, stack, taker.OwnCycles - held, _cycleSource);
            }

            return true;
        }

        (uint Target, int Length)? call = Target.Processor.CallAt(pc);
        _sourceCyclesDirty |= _callCycles.Observe(
            pc,
            call?.Length,
            stack,
            Target.CycleCount,
            _cycleSource,
            Target.Processor.InstructionSet.AddressMask);

        if (_contracts is not { } contracts || !contracts.Observes(stack, call is not null)) { return true; }
        if (_peek?.Target != _target?.Processor) { _peek = Target.Processor.Peek; }
        if (_peek is { } peek && contracts.Observe(cpu.Frame, call, peek) is { Count: > 0 } broken)
        {
            foreach (string message in broken)
            {
                Notify("output", new JsonObject { ["category"] = "console", ["output"] = $"{message}\n" });
            }

            if (_stopOnContracts || BreaksOn(ContractsFilterBit))
            {
                Stopped("exception", description: broken[0], exception: "contract");
                return false;
            }
        }

        return true;
    }

    private void Continue()
    {
        bool check = Resume(Cpu.IsInstructionBoundary && !Cpu.IsWaiting);

        // Continuing passes the boundaries the processors beside the CPU are at, as it passes the CPU's, unless the
        // last stop left some unchecked.
        if (!_besideUnchecked) { PassBeside(); }
        bool trapReported = _exception is ("brk", _);
        RetireWorker();
        CancellationTokenSource source = new();
        _run = source;
        CancellationToken token = source.Token;
        if (OperatingSystem.IsWindows())
        {
            _ = Task.Factory.StartNew(
                RunMachine, CancellationToken.None, TaskCreationOptions.LongRunning, TaskScheduler.Default).Unwrap();
        }
        else
        {
            _ = Task.Run(RunMachine);
        }

        async Task RunMachine()
        {
            bool first = !check;
            long paceTime = Stopwatch.GetTimestamp();
            long framePeriod = Stopwatch.Frequency / 30;
            long nextFrame = paceTime + framePeriod;
            try
            {
                using FineTimer timer = new();
                ulong paceCycles;
                lock (_gate)
                {
                    if (token.IsCancellationRequested) { return; }

                    // Sound made while stopped would play as a burst; the panel hears only what runs from here.
                    DropAudio();
                    paceCycles = Target.MachineTicks;
                    StartMeasuring();
                    _running = token;
                }

                while (!token.IsCancellationRequested)
                {
                    bool ahead;
                    lock (_gate)
                    {
                        if (token.IsCancellationRequested) { return; }
                        if (_transport is { OutputFailed: true })
                        {
                            RetireWorker();
                            CompleteInteraction("disconnected");
                            CancelPhysicalInput();
                            return;
                        }

                        timer.SetRunning(_speed != 0);
                        // Each slice runs until it has kept up with the machine's clock, or for a few milliseconds.
                        long slice = Stopwatch.GetTimestamp();

                        // Frozen bytes go back to their values before each slice runs.
                        if (_frozen.Count != 0) { ApplyFreezes(); }
                        ulong due = _interaction?.Policy == "scripted" ? ulong.MaxValue : Due(ref paceTime, ref paceCycles);

                        bool allowMediaSkip = (HostAllowsMediaSkip || MediaSpeedSettings.ControllerSkips) && MediaSpeedSettings.MaySkip;
                        for (int count = 0; !token.IsCancellationRequested; count++)
                        {
                            bool canAdvance = Target.MachineTicks < due;
                            InteractionRun? interaction = _interaction;
                            if (!canAdvance && interaction is null) { break; }

                            if (_transport is { Backpressured: true } or { OutputFailed: true } || ((count & 63) == 0
                                && (Volatile.Read(ref _requestsWaiting) != 0
                                    || Stopwatch.GetElapsedTime(slice).TotalMilliseconds >= SliceMilliseconds)))
                            {
                                break;
                            }

                            // Each check runs once at a boundary, and not again where an interrupt taken there
                            // returns, or while the CPU idles there. Continuing passes the boundary it starts at. A
                            // CPU waiting for an interrupt has not reached the instruction at its PC.
                            IDebugProcessor cpu = Cpu;
                            uint pc = cpu.ProgramCounter;
                            bool boundary = cpu.IsInstructionBoundary && !cpu.IsWaiting;
                            interaction?.Input?.Observe();
                            long here = boundary ? BoundaryToken(cpu, pc) : 0;
                            if (boundary && first) { PassBoundary(cpu, pc); }
                            if (boundary && Hit(pc) is { } hit)
                            {
                                Stopped(hit);
                                return;
                            }

                            // Continuing from a BRK stop runs the BRK.
                            if (boundary && BoundaryStops(cpu, pc, here, passed: first && trapReported)) { return; }

                            if ((_consoleCapture is not null && StopOnCaptureOverflow())
                                || (interaction is not null && ObserveInteraction(interaction, cpu, boundary, canAdvance)))
                            {
                                return;
                            }

                            if (!canAdvance) { break; }
                            first = false;
                            if (!Execute(allowMediaSkip, running: true)) { return; }
                        }

                        if (token.IsCancellationRequested) { return; }
                        bool backpressured = _transport is { Backpressured: true };
                        ahead = backpressured || Target.MachineTicks >= due;

                        // A disk the machine ejected is kept in the journal as it goes, not at the next checkpoint.
                        if (HasEjected()) { CheckpointSoon(); }
                        if (!backpressured && Stopwatch.GetTimestamp() >= nextFrame)
                        {
                            AddLoadedModules();
                            Measure();
                            if (!_textOnly)
                            {
                                NotifyFrame(running: true);
                                NotifyAudio();
                                NotifySourceCycles();
                            }
                            else
                            {
                                DropAudio();
                            }

                            NotifyStatus();
                            NotifyRunningMemory();
                            NotifyTextChanges();
                            // Keep the cadence across short waits, without sending a burst after a stall.
                            nextFrame += framePeriod;
                            long now = Stopwatch.GetTimestamp();
                            if (nextFrame <= now) { nextFrame = now + framePeriod; }
                        }
                    }

                    // Task.Delay uses the coarse Windows clock even when the process requests fine waits.
                    // A cancellable wait on the dedicated Windows thread uses the requested resolution.
                    if (ahead)
                    {
                        if (OperatingSystem.IsWindows())
                        {
                            token.WaitHandle.WaitOne(1);
                        }
                        else
                        {
                            await Task.Delay(millisecondsDelay: 1, token).ConfigureAwait(continueOnCapturedContext: false);
                        }
                    }
                    else
                    {
                        // A waiting request gets the lock before the next slice takes it again.
                        for (int spin = 0; spin < 1000 && Volatile.Read(ref _requestsWaiting) != 0; spin++)
                        {
                            Thread.Yield();
                        }

                        if (!OperatingSystem.IsWindows()) { await Task.Yield(); }
                    }
                }
            }
            catch (Exception exception) when (token.IsCancellationRequested && IsRunFailure(exception))
            {
                // A worker cancelled by a launch or stop reports nothing: its machine may be gone.
            }
            catch (InvalidOperationException exception)
            {
                ExecutionFailed(exception, token);
            }
            catch (FormatException exception)
            {
                ExecutionFailed(exception, token);
            }
            catch (OverflowException exception)
            {
                ExecutionFailed(exception, token);
            }
            catch (IOException exception)
            {
                ExecutionFailed(exception, token);
            }
            finally
            {
                // However the worker ends, the machine it ran is not running; a later run's worker is its own.
                lock (_gate)
                {
                    if (_running == token) { _running = default; }
                    if (ReferenceEquals(_run, source)) { _run = null; }
                    source.Dispose();
                }
            }
        }
    }

    /// <summary>
    ///  Checks BASIC's and Pascal's stops and a BRK at a boundary of the CPU with the bus, each once at that boundary:
    ///  what a run checks there after its breakpoints.
    /// </summary>
    /// <param name="cpu">The CPU with the bus, between instructions.</param>
    /// <param name="pc">Its program counter.</param>
    /// <param name="here">The boundary's token.</param>
    /// <param name="passed">Whether a BRK reported here is being continued from, so it runs.</param>
    /// <returns>Whether the run stopped.</returns>
    private bool BoundaryStops(IDebugProcessor cpu, uint pc, long here, bool passed)
    {
        if (IsMachineCpu(cpu))
        {
            if (_basicToken != here)
            {
                _basicToken = here;
                if (BasicStops(pc)) { return true; }
            }

            if (_pascalToken != here)
            {
                _pascalToken = here;
                if (PascalStops((ushort)pc)) { return true; }
            }
        }

        if (_trapToken != here && BreaksOn(BrkFilterBit))
        {
            _trapToken = here;
            if (!passed && cpu.Trap(pc) is { } trap)
            {
                Stopped("exception", description: trap, exception: "brk");
                return true;
            }
        }

        return false;
    }

    private void RetireWorker()
    {
        CancellationTokenSource? previous = _run;
        _run = null;
        previous?.Cancel();
    }

    // The exceptions a run's worker catches: its cancellation, and the failures it reports.
    private static bool IsRunFailure(Exception exception) => exception is OperationCanceledException
        or InvalidOperationException
        or FormatException
        or OverflowException
        or IOException;

    private const double SliceMilliseconds = 10;

    // The machine tick running should reach by now: elapsed machine time since pacing started, or no limit when
    // unthrottled. Falling far behind starts the pacing over rather than racing to catch up.
    private ulong Due(ref long paceTime, ref ulong paceCycles)
    {
        if (_speed == 0) { return ulong.MaxValue; }
        if (_paceAgain)
        {
            _paceAgain = false;
            paceTime = Stopwatch.GetTimestamp();
            paceCycles = Target.MachineTicks;
        }

        bool mediaAccelerated = MediaSpeedSettings.Accelerated;
        if (mediaAccelerated || (_fastPaste && _typing.Count != 0))
        {
            // Pacing starts over once the acceleration ends, rather than waiting for the clock to catch up.
            paceTime = Stopwatch.GetTimestamp();
            paceCycles = Target.MachineTicks;
            return ulong.MaxValue;
        }

        double hertz = Target.MachineHertz * _speed;
        double seconds = Stopwatch.GetElapsedTime(paceTime).TotalSeconds;
        ulong due = paceCycles + (ulong)(seconds * hertz);
        if (due > Target.MachineTicks + (ulong)(hertz / 10))
        {
            paceTime = Stopwatch.GetTimestamp();
            paceCycles = Target.MachineTicks;
            due = paceCycles + (ulong)(hertz / 100);
        }

        return due;
    }

    // The speed a launch or retro/speed asks for: 1, 2, 4 or 8 times the machine's clock, or "max" (0), as fast as
    // the host can.
    private static double Speed(JsonNode? value) => value switch
    {
        null => 1,
        JsonValue text when text.GetValueKind() == JsonValueKind.String && text.GetValue<string>() == "max" => 0,
        JsonValue number when number.GetValueKind() == JsonValueKind.Number && number.GetValue<double>() is 1 or 2 or 4 or 8 =>
            number.GetValue<double>(),
        _ => throw new ArgumentException("speed must be 1, 2, 4, 8 or \"max\".")
    };

    private void StartMeasuring()
    {
        _measureTime = Stopwatch.GetTimestamp();
        _measureCycles = Target.CycleCount;
        _measureTicks = Target.MachineTicks;
        _measured = double.NaN;
    }

    // Measures the speed once at least half a second has run since the last measure.
    private void Measure()
    {
        long now = Stopwatch.GetTimestamp();
        double seconds = Stopwatch.GetElapsedTime(_measureTime, now).TotalSeconds;
        if (seconds < 0.5) { return; }
        _measured = (Target.MachineTicks - _measureTicks) / seconds / Target.MachineHertz;
        _measuredHertz = (Target.CycleCount - _measureCycles) / seconds;
        _measureTime = now;
        _measureCycles = Target.CycleCount;
        _measureTicks = Target.MachineTicks;
    }

    // A frame's speed: the setting, and while running the measured multiple and the clock it amounts to.
    private JsonObject SpeedJson(bool running)
    {
        JsonObject speed = new()
        {
            ["setting"] = _speed == 0 ? "max" : (JsonNode)_speed,
            ["accelerated"] = running && _speed != 0 && MediaSpeedSettings.DriveAccelerated
        };

        bool measured = running && !double.IsNaN(_measured);
        speed["actual"] = measured ? Math.Round(_measured, 3) : null;
        speed["hertz"] = measured ? Math.Round(_measuredHertz) : null;
        return speed;
    }

    // Reports a run that failed, unless a launch or stop cancelled it first: the check is under the lock, as a launch
    // that takes the lock between the failure and this report replaces or clears the machine the failure was in.
    private void ExecutionFailed(Exception exception, CancellationToken token)
    {
        lock (_gate)
        {
            if (token.IsCancellationRequested) { return; }
            Console.Error.WriteLine(exception);
            Stopped("exception", description: exception.Message, exception: "error");
        }
    }

    /// <summary>
    ///  Builds the Keeps: contracts of every module's documented routines.
    /// </summary>
    /// <param name="model">The launched model, for model-specific sections.</param>
    /// <param name="checkUses">Whether to also report registers changed that Uses: does not list.</param>
    /// <returns>The checker, or null when no routine documents a contract.</returns>
    private DebugContracts? Contracts(string model, bool checkUses)
    {
        DocumentationSet[] sets = [.. _debug.Modules.Select(module => module.Documentation)];
        List<(IDebugModule Module, Dictionary<uint, DebugContract> Contracts)> modules = [];
        foreach (IDebugModule module in _debug.Modules)
        {
            DocumentationResolver resolver = new(module.Documentation, sets);
            long? Symbol(string name) => module.TryResolve(name, out long value) ? value : null;
            uint mask = Target.Processor.InstructionSet.AddressMask;
            modules.Add((module, DebugContracts.Build(resolver, model, Target.Processor.Registers, Symbol, mask)));
        }

        if (modules.All(module => module.Contracts.Count == 0)) { return null; }
        return new DebugContracts(
            address =>
            {
                foreach ((IDebugModule module, Dictionary<uint, DebugContract> contracts) in modules)
                {
                    // A routine's contract holds only where its module is mapped and places the routine, as it places
                    // its source lines: a source map module only where memory holds the routine's first instruction
                    // (for a whole image, every statement's), so not in a language card that ProDOS fills where Integer
                    // BASIC's routines were mapped; a debug file's only where it gives the address a line.
                    if (contracts.TryGetValue(address, out DebugContract? contract)
                        && DebugInfo.Active(module, Target.Processor, address)
                        && module.Position(Target.Processor, address) is not null)
                    {
                        return contract;
                    }
                }

                return null;
            },
            checkUses,
            Target.Processor.Registers,
            Target.Processor.UsedRegisters,
            Target.Processor.InstructionSet.AddressMask);
    }

    /// <summary>
    ///  Reports a stop.
    /// </summary>
    /// <param name="reason">The DAP reason.</param>
    /// <param name="breakpoints">The breakpoints hit, if any.</param>
    /// <param name="description">A description of the stop.</param>
    /// <param name="hidden">
    ///  The innermost macro levels to hide at the PC, or null to show the line making the calls that start there.
    /// </param>
    /// <param name="exception">What an exception stop is, for exceptionInfo: brk, contract or error.</param>
    /// <param name="threadId">The thread that stopped: the CPU's, or BASIC's.</param>
    private void Stopped(
        string reason,
        int[]? breakpoints = null,
        string? description = null,
        int? hidden = null,
        string? exception = null,
        int? threadId = null)
    {
        RetireWorker();
        CompleteInteraction(reason == "exception" ? "exception" : "stopped");
        Invalidate();
        if (HasEjected()) { CheckpointSoon(); }
        int thread = threadId ?? (_target is null ? 1 : ThreadOf(Cpu));
        _stoppedThread = thread;
        _basicGoal = null;
        _pascalGoal = null;
        _pascalFrames = null;
        ForgetBasicReferences();
        _unchecked = false;
        AddLoadedModules();

        // A stop where a reset reaches its handler is that reset's stop.
        if (_target is not null && Target.Processor.IsInstructionBoundary && Target.TakeResetStop())
        {
            ForgetBoundaries();
        }

        ReportDropped();
        _exception = reason == "exception" ? (exception ?? "error", description ?? "The machine stopped.") : null;
        IDebugProcessor? stopped = _target is null ? null : ThreadProcessor(thread);
        _hidden = hidden ?? (stopped is { IsInstructionBoundary: true }
            ? _debug.Position(stopped, stopped.ProgramCounter)?.EntryDepth ?? 0
            : 0);

        bool hasSource = stopped is null
            || thread is BasicThread or PascalThread
            || reason == "exception"
            || _debug.Position(stopped, stopped.ProgramCounter) is not null;

        (reason, description) = Shown(reason, description, hasSource);
        Notify("stopped", new JsonObject
        {
            ["reason"] = reason,
            ["description"] = description,
            ["retroSource"] = hasSource,
            ["threadId"] = thread,
            ["allThreadsStopped"] = true,
            ["hitBreakpointIds"] = breakpoints?.ToJsonArray()
        });

        NotifyFrame(running: false);
        NotifySourceCycles(force: true);
        NotifyStatus();
        NotifyMemory();
        if (_textPolicy == "onStop") { Notify("retro/text/update", Snapshot(_textSurface)); }
        else { NotifyTextChanges(); }
    }

    // VS Code passes over a frame with no source for the nearest caller that has one, unless the stop is an instruction
    // breakpoint's, for which it opens the Disassembly view. It stays in that view after a step of an instruction, so
    // a step back to source goes by another reason too. What stopped is said in the description, which it shows.
    private (string Reason, string? Description) Shown(string reason, string? description, bool hasSource)
    {
        bool wasDisassembly = _stoppedInDisassembly;
        _stoppedInDisassembly = !hasSource;
        if (!_isVSCode || (hasSource && !(wasDisassembly && reason == "step"))) { return (reason, description); }
        return (hasSource ? "source" : "instruction breakpoint", description ?? $"Paused on {reason}");
    }

    // Whether resuming from the last stop checks the breakpoints at the PC before running, and forgets it.
    private bool Resume(bool boundary)
    {
        bool check = _unchecked && boundary;
        _unchecked = false;
        return check;
    }

    private void NotifyStatus()
    {
        foreach ((string name, JsonObject body) in Target.StatusEvents()) { Notify(name, body); }
        MediaActions.FlushOutput(Target.Devices.Installed);

        // retro/serial: what each serial port a terminal watches sent since the last, as base64.
        foreach ((string id, byte[] bytes) in MediaActions.TakeWatched(Target.Devices.Installed))
        {
            Notify("retro/serial", new JsonObject { ["id"] = id, ["data"] = Convert.ToBase64String(bytes) });
        }

        NotifyDevices();
        NotifyMediaSpeed();
        NotifyHits();
        FlushLog();
    }

    // The retro/devices body: the devices, the machine's installed hardware they sit on, and the configuration the
    // editor saves for the next launch.
    private JsonObject DevicesBody()
    {
        JsonObject body = DeviceJson.Write(Target.Devices.Installed);
        body["hardware"] = HardwareRow.Json(Target.Devices.Hardware());
        body["configuration"] = MachineConfiguration.Capture(Target);

        // Whether its changed disks are kept past the session, which the client's stop notice says, and how each
        // changed disk is kept.
        body["recovery"] = _journal is not null;
        if (_journal is { } journal)
        {
            MediaActions.Recovery(body, Target.Devices.Installed, journal, JournalCheckpoints.Interval);
        }

        return body;
    }

    // Sends retro/devices when any device's state has changed since the last one sent.
    private void NotifyDevices()
    {
        JsonObject devices = DevicesBody();
        string text = devices.ToJsonString();
        if (text == _devices) { return; }
        _devices = text;
        SayMediaWarnings();
        KeepMachineFile(devices["configuration"]);
        Notify("retro/devices", devices);
    }

    // Writes the machine's cards and media into the machine file it was launched from, once they differ from what the
    // machine was launched with, so a file is written when the machine's configuration changes and never by running it;
    // a file that cannot be written is said once, and the machine runs on.
    private void KeepMachineFile(JsonNode? configuration)
    {
        if (!_launchReady || _machineFile is not { Writes: true } file || configuration is not JsonObject captured)
        {
            return;
        }

        // Once changed, every change is written, a change back included; a library image saved changes its hash, which
        // the file keeps, though the configuration is the same, and a write that failed is tried again at the next change
        // the drives show.
        if (_machineFileLaunched is not null)
        {
            bool same = captured.ToJsonString() == _machineFileLaunched;
            if (!file.LibraryImagesChanged() && same && !_machineFileFailing) { return; }
            if (!same) { _machineFileLaunched = null; }
        }

        try
        {
            file.Keep((JsonObject)captured.DeepClone(), PlaceFolders.System);
            _machineFileFailing = false;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            if (!_machineFileFailing)
            {
                Say($"Changes to the machine are not kept in {Path.GetFileName(file.Path)}: {exception.Message}");
            }

            _machineFileFailing = true;
        }
    }

    // Says in the console why the machine cannot read media just put in, once for each insertion.
    private void SayMediaWarnings()
    {
        foreach (IDevice device in Target.Devices.Installed)
        {
            if (device.Media is not { Warning: { } warning } media)
            {
                _mediaWarnings.Remove(device.Id);
                continue;
            }

            string said = $"{media.Label}|{warning}";
            if (_mediaWarnings.TryGetValue(device.Id, out string? last) && last == said) { continue; }
            _mediaWarnings[device.Id] = said;
            Say($"{device.Info.Name}: {Path.GetFileName(media.Label)}: {warning}");
        }
    }

    // Adds the cycles run since the last time to the current line's count, starting it over if the line was entered.
    private void FlushLineCycles()
    {
        if (_cycleSource is { } source && (_pendingLineCycles != 0 || _lineEntered))
        {
            _lineCycles.Update(source, _pendingLineCycles, _lineEntered, _cycleChangesOnly && !_sourceCyclesDirty);
        }

        _pendingLineCycles = 0;
        _lineEntered = false;
    }

    private JsonObject SourceCycles()
    {
        FlushLineCycles();
        return SourceCyclesJson();
    }

    private void NotifySourceCycles(bool force = false)
    {
        FlushLineCycles();
        if (_textOnly) { return; }
        if (_cycleChangesOnly && !force && !_sourceCyclesDirty && !_lineCycles.Changed) { return; }

        Notify("retro/cycles", SourceCyclesJson());
        _sourceCyclesDirty = false;
        _lineCycles.Sent();
    }

    private JsonObject SourceCyclesJson() => new JsonObject
    {
        ["lines"] = _lineCycles.Ordered
            .Select(line => new JsonObject
            {
                ["path"] = line.Path,
                ["line"] = line.Line,
                ["cycles"] = _lineCycles.Last[line]
            }).ToJsonArray(),

        // Each calling line's latest completed call, counting the call, the subroutine and its return, in its CPU's
        // cycles.
        ["calls"] = _callCycles.Last.Concat(_coprocessorCallCycles.Last)
            .OrderBy(pair => pair.Key.Path, StringComparer.OrdinalIgnoreCase).ThenBy(pair => pair.Key.Line)
            .Select(pair => new JsonObject
            {
                ["path"] = pair.Key.Path,
                ["line"] = pair.Key.Line,
                ["cycles"] = pair.Value
            }).ToJsonArray(),
        ["cycles"] = Target.CycleCount
    };

    // Sends retro/frame. A running frame whose picture has not changed leaves out its pixels, which the panel
    // keeps; a stopped one always has them, so the picture is whole wherever the machine stops.
    private void NotifyFrame(bool running)
    {
        if (_textOnly) { return; }

        JsonObject state = Target.DisplayState(running);
        state["speed"] = SpeedJson(running);
        state["mediaSpeed"] = MediaSpeedFrame();
        if (Target.Devices.Requests.ContainsKey("retro/paper")) { state["paper"] = true; }
        if (Target.Displays.Count > 1)
        {
            DisplayEntries.AddPixels(
                state,
                Target.Displays,
                (index, pixels) => OtherPixelsChanged(index, pixels, running));
        }

        ReadOnlySpan<byte> pixels = Target.MainDisplay.Render();
        bool changed = !running || !pixels.SequenceEqual(_sentPixels);
        if (changed)
        {
            if (_sentPixels.Length != pixels.Length) { _sentPixels = new byte[pixels.Length]; }
            pixels.CopyTo(_sentPixels);
        }

        DapTransport transport = _transport ?? throw new InvalidOperationException("The session is not registered with a transport.");
        transport.SendFrame(state, changed ? _sentPixels : ReadOnlyMemory<byte>.Empty);
    }

    // Whether a display after the main one shows a new picture, as the main one's pixels are compared: a running
    // frame leaves out a picture it last sent, a stopped one always has it.
    private bool OtherPixelsChanged(int index, ReadOnlySpan<byte> pixels, bool running)
    {
        while (_sentOtherPixels.Count < index) { _sentOtherPixels.Add([]); }
        byte[] sent = _sentOtherPixels[index - 1];
        if (running && pixels.SequenceEqual(sent)) { return false; }
        if (sent.Length != pixels.Length) { _sentOtherPixels[index - 1] = sent = new byte[pixels.Length]; }
        pixels.CopyTo(sent);
        return true;
    }

    // Sends retro/audio for each sound output that made any, naming it as the body's source.
    private void NotifyAudio()
    {
        IReadOnlyList<IAudioOutput> sources = Target.Audio;
        for (int index = 0; index < sources.Count; index++)
        {
            if (sources[index].Take() is { } audio)
            {
                audio["source"] = sources[index].Id;
                Notify("retro/audio", audio);
            }
        }
    }

    // Takes and drops the sound every output has made.
    private void DropAudio()
    {
        IReadOnlyList<IAudioOutput> sources = Target.Audio;
        for (int index = 0; index < sources.Count; index++)
        {
            sources[index].Take(out _);
        }
    }

    private void Notify(string method, JsonObject body) =>
        (_transport ?? throw new InvalidOperationException("The session is not registered with a transport.")).SendEvent(method, body);
    private static string Required(
        JsonObject args,
        string name) => args.String(
            name) ?? throw new ArgumentException(
                $"{name} is required.");
    private static int Address(string value) => Convert.ToInt32(
        value.StartsWith("0x", StringComparison.OrdinalIgnoreCase) ? value[2..] : value.TrimStart('$'),
        fromBase: 16);
}
