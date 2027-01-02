// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Hosting;
using System.Diagnostics;
using System.Globalization;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using Touki.Text;

namespace Retrocore.Debug;

// Breakpoints of every kind: source lines, functions (labels and addresses), instructions and data, each with a
// condition, a hit count condition and a log message.
internal sealed partial class DebugSession
{
    private const string FunctionGroup = "function";
    private const string InstructionGroup = "instruction";
    private const string DataGroup = "data";

    // Every breakpoint by its group and key, so setting a group again keeps the ids and hits of those that stay.
    private readonly Dictionary<string, BreakpointState> _states = [];
    private readonly Dictionary<uint, List<BreakpointSite>> _breakpoints = [];
    private readonly ulong[] _breakpointBits = new ulong[1024];

    // Where the machine goes on to code it has just loaded; their bits are set too, though most have no breakpoint.
    private uint[] _loadPoints = [];

    // Scanline breakpoints, each at a beam position: the scanline times 65, plus the column.
    private readonly List<(int Position, BreakpointState State)> _beamBreakpoints = [];

    // The positions the scanline filter stops at while it is ticked, from its condition.
    private int[] _scanlinePositions = [192 * 65];

    // The Apple III Plus's lines a frame, the most of the machines with a beam.
    private const int MostBeamLines = 263;
    private readonly List<DataWatch> _watches = [];

    // Logpoints write at most this many lines a second, so one in a loop cannot flood the Debug Console; the launch
    // configuration's logpointLimit changes it, and 0 lifts it.
    private const int DefaultLogpointLimit = 100;
    private int _logpointLimit = DefaultLogpointLimit;
    private long _logWindow;
    private int _logged;
    private int _dropped;

    // Data breakpoints the machine CPU's current instruction has hit, checked when it finishes, on its thread. The
    // 6502's cycles beside a SoftCard's Z80 count here too.
    private readonly List<(BreakpointState Breakpoint, string Description)> _dataHits = [];

    // Data breakpoints the SoftCard Z80's current instruction has hit, checked when it finishes, on its thread: in
    // either CPU's steps, as it finishes beside the 6502 after giving the bus back. They are dropped if that
    // instruction is abandoned, by a reset that starts the Z80 from zero or the card's replacement, so they are kept
    // with the processor, its count of finished instructions and its restarts when the first was hit.
    private readonly List<(BreakpointState Breakpoint, string Description)> _coprocessorDataHits = [];
    private IDebugProcessor? _coprocessorHitsOf;
    private ulong _coprocessorHitsAfter;
    private int _coprocessorHitsRestarts;
    private JsonObject? _functionRequest;
    private JsonObject? _instructionRequest;
    private JsonObject? _dataRequest;

    // The exception filters on in the Breakpoints view; BRK stops until VS Code says otherwise.
    private byte _filterMask = BrkFilterBit;

    // What the last exception stop was, for exceptionInfo.
    private (string Id, string Description)? _exception;

    private const string BrkFilter = "brk";
    private const string ContractsFilter = "contracts";
    private const string ScanlineFilter = "scanline";
    private const string NoBeam = "Only the Apple II family and the Apple III have a video beam to stop on.";
    private const string MachineResetFilter = "machineReset";

    private const byte BrkFilterBit = 1 << 0;
    private const byte ContractsFilterBit = 1 << 1;
    private const byte ScanlineFilterBit = 1 << 2;
    private const byte MachineResetFilterBit = 1 << 3;
    private const byte BasicErrorsFilterBit = 1 << 4;
    private const byte BasicHandledFilterBit = 1 << 5;
    private const byte BasicStopFilterBit = 1 << 6;
    private const byte BasicStartFilterBit = 1 << 7;

    // System call breakpoints, such as sos OPEN: each with its call's number, or null for every call.
    private readonly List<(SystemCallSet Set, int? Number, BreakpointState State)> _systemCallBreakpoints = [];

    // The sites at an address with none, so checking each instruction allocates nothing.
    private static readonly List<BreakpointSite> s_noSites = [];

    /// <summary>
    ///  Gets the exception filters the Breakpoints view lists for a machine.
    /// </summary>
    /// <param name="machine">The launched machine, or null for every machine's.</param>
    /// <param name="contracts">Whether any routine's <c>;; Keeps:</c> contract is checked, as the filter needs.</param>
    /// <param name="basic">
    ///  On the Model III family, whether the launched machine has a BASIC thread: the Model III's and Model 4's BASIC
    ///  does when its ROM is one the SDK's source builds; the 4P's boot ROM has none.
    /// </param>
    /// <param name="cpu">
    ///  On the Model 400, the launched machine's CPU, whose break instruction the filter stops at.
    /// </param>
    /// <returns>The filters.</returns>
    internal static (string Filter, string Label, string Description, bool Default)[] ExceptionFilters(
        string? machine,
        bool contracts = true,
        bool basic = true,
        string? cpu = null)
    {
        (string, string, string, bool) reset = (
            MachineResetFilter,
            "Machine reset",
            "Stops when the machine resets: as it powers on, and at each reset after.",
            true);

        (string, string, string, bool) brk = (
            BrkFilter,
            "BRK instructions",
            "Stops before a 6502 BRK runs.",
            true);

        (string, string, string, bool) bbcBrk = (
            BrkFilter,
            "BRK instructions",
            "Stops before a 6502 BRK runs: on the BBC Micro, each error the MOS, BASIC or a filing system raises.",
            false);

        // SOS calls are BRKs, so on the Apple III the BRK filter stops at the rest; an sos function breakpoint stops
        // at calls.
        (string, string, string, bool) sosBrk = (
            BrkFilter,
            "BRK instructions",
            "Stops before a 6502 BRK runs that is not an SOS call, and at SOS's debug call, BRK $FE.",
            true);

        (string, string, string, bool) swi = (
            BrkFilter,
            "SWI instructions",
            "Stops before a 6800 SWI runs.",
            true);

        (string, string, string, bool) scanline = (
            ScanlineFilter,
            "Video beam reaches a scanline",
            "Stops each frame when the video beam reaches a scanline. The default is 192, where vertical blanking starts.",
            false);

        (string, string, string, bool) keeps = (
            ContractsFilter,
            "Routine broke its Keeps: promise",
            "Stops where a call returns with a register, flag or memory location changed that the routine's ;; Keeps: "
                + "comment promises to keep. The Debug Console reports these either way.",
            false);

        (string, string, string, bool)[] checks = contracts ? [keeps] : [];
        return machine switch
        {
            DebugMachines.Trs80Model1 => [reset, .. checks, .. BasicFilters],

            // The Model III's and Model 4's BASIC is Level II's; the Model II's boot ROM has no BASIC.
            DebugMachines.Trs80Model3 => basic ? [reset, .. checks, .. BasicFilters] : [reset, .. checks],
            DebugMachines.Trs80Model2 => [reset, .. checks],
            DebugMachines.Kaypro2 => [reset, .. checks, .. BasicFilters],

            // The Apple III has no BASIC in ROM to stop in.
            DebugMachines.Apple3 => [reset, sosBrk, scanline, .. checks],
            DebugMachines.Apple1 => [reset, brk, .. checks, .. BasicFilters],
            DebugMachines.Coco or DebugMachines.Dragon => [reset, .. checks],

            // A BRK on BASIC 2 enters its machine-language monitor.
            DebugMachines.Pet => [reset, brk, .. checks, .. BasicFilters],

            // A BRK on the VIC-20 goes to the kernal's BRK handler, which warm starts BASIC.
            DebugMachines.Vic20 => [reset, brk, .. checks, .. BasicFilters],

            // And on the 64, the same.
            DebugMachines.C64 => [reset, brk, .. checks, .. BasicFilters],

            // A BRK on the 128 enters its monitor; its BASIC thread is BASIC 7.0's.
            DebugMachines.C128 => [reset, brk, .. checks, .. BasicFilters],

            // The Model 100's BASIC is not a dialect here yet, and the 8085 has no break instruction.
            DebugMachines.Trs80Model100 => [reset, .. checks],

            // The Altair and the IMSAI have no ROM or break instruction to stop in; the Altair's BASIC is loaded.
            DebugMachines.Altair => [reset, .. checks, .. BasicFilters],
            DebugMachines.Imsai => [reset, .. checks],
            DebugMachines.Sol => [reset, .. checks],

            // The Model 400's monitors have no BASIC; its 6502 breaks with BRK and its 6800 with SWI.
            DebugMachines.Osi400 => cpu == M6800Isa.Name ? [reset, swi, .. checks] : [reset, brk, .. checks],

            // BASIC and the MOS raise their errors with BRK.
            DebugMachines.Bbc => [reset, bbcBrk, .. checks, .. BasicFilters],

            // The ColecoVision has no BASIC, and the Z80 no break instruction.
            DebugMachines.ColecoVision => [reset, .. checks],

            // The Adam's BASIC is SmartBASIC, which loads from tape; the Z80 has no break instruction.
            DebugMachines.Adam => [reset, .. checks, .. BasicFilters],

            // The Alto has no BASIC here, and the debugger stops at no break instruction of its emulator.
            DebugMachines.Alto => [reset, .. checks],

            // The debugger stops at no break instruction of the TMS 9900.
            DebugMachines.Ti99 => [reset, .. checks, .. BasicFilters],

            // The Z80 has no break instruction.
            DebugMachines.Msx => [reset, .. checks, .. BasicFilters],

            // The 16K's and 48K's BASIC; a 128's is another, which the debugger doesn't read.
            DebugMachines.Spectrum => basic ? [reset, .. checks, .. BasicFilters] : [reset, .. checks],

            // The 8K ROM's BASIC; the ZX80's is another, which the debugger doesn't read.
            DebugMachines.Zx81 => basic ? [reset, .. checks, .. BasicFilters] : [reset, .. checks],

            // It has no BASIC, and the Z80 has no break instruction.
            DebugMachines.JupiterAce => [reset, .. checks],

            // Locomotive BASIC's, in all three models' ROMs; the Z80 has no break instruction.
            DebugMachines.Cpc => [reset, .. checks, .. BasicFilters],

            // The debugger reads neither BASICA's or GW-BASIC's lines nor INT 3 as a stop.
            DebugMachines.IbmPc or DebugMachines.Pcjr or DebugMachines.Tandy1000 => [reset, .. checks],

            // The Lisa has no BASIC; its ROMs have no source to stop in.
            DebugMachines.Lisa => [reset, .. checks],

            // The Apple IIgs's break instruction is not the debugger's to stop at yet, nor has it a beam position.
            DebugMachines.Apple2gs => [reset, .. checks, .. BasicFilters],

            // The Atari ST has no BASIC in its ROM, and no beam position to stop at yet.
            DebugMachines.AtariSt => [reset, .. checks],

            // The Macintosh has none of these either.
            DebugMachines.Mac128K
                or DebugMachines.Mac512K
                or DebugMachines.MacPlus
                or DebugMachines.MacSE => [reset, .. checks],

            // The Atari has no beam position to stop at yet.
            DebugMachines.Atari => [reset, brk, .. checks, .. BasicFilters],
            _ => [reset, brk, scanline, .. checks, .. BasicFilters]
        };
    }

    /// <summary>
    ///  Gets the hint the Breakpoints view shows for an exception filter's condition.
    /// </summary>
    /// <param name="filter">The filter.</param>
    /// <returns>The hint, or null for a filter without a condition.</returns>
    internal static string? FilterConditionDescription(string filter) =>
        filter == ScanlineFilter ? "Scanline:column positions, such as 192:0 or 0:25, 100:25" : null;

    // Answers setExceptionBreakpoints: the ticked filters, and those with a condition. A scanline condition that
    // does not read leaves the filter unverified, saying why.
    private JsonObject ExceptionBreakpoints(JsonObject args)
    {
        byte mask = 0;
        List<JsonNode?> responses = [];
        foreach (JsonNode? filter in args["filters"] as JsonArray ?? [])
        {
            string id = (filter as JsonValue)?.GetValue<string>() ?? "";
            mask |= FilterBit(id);
            responses.Add(FilterResponse(id, condition: null));
        }

        foreach (JsonObject option in (args["filterOptions"] as JsonArray ?? []).OfType<JsonObject>())
        {
            string id = option.String("filterId") ?? "";
            mask |= FilterBit(id);
            responses.Add(FilterResponse(id, option.String("condition")));
        }

        _filterMask = mask;
        ApplyBeamBreaks();
        return new JsonObject { ["breakpoints"] = responses.ToJsonArray() };
    }

    private static byte FilterBit(string filter) => filter switch
    {
        BrkFilter => BrkFilterBit,
        ContractsFilter => ContractsFilterBit,
        ScanlineFilter => ScanlineFilterBit,
        MachineResetFilter => MachineResetFilterBit,
        BasicErrorsFilter => BasicErrorsFilterBit,
        BasicHandledFilter => BasicHandledFilterBit,
        BasicStopFilter => BasicStopFilterBit,
        BasicStartFilter => BasicStartFilterBit,
        _ => 0
    };

    private JsonObject FilterResponse(string id, string? condition)
    {
        if (id != ScanlineFilter) { return new JsonObject { ["verified"] = true }; }
        string? problem = _target is not null && !Target.MainDisplay.HasBeam ? NoBeam : null;
        List<int> positions = [];
        string[] items = (condition ?? "").Split(',', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries);
        foreach (string item in items)
        {
            if (BeamPosition($"scanline {item}") is not { } beam)
            {
                problem ??= $"'{item}' is not a position: use scanline:column, such as 192:0.";
            }
            else if (beam.Problem is { } invalid)
            {
                problem ??= invalid;
            }
            else
            {
                positions.Add(beam.Position);
            }
        }

        _scanlinePositions = problem is not null ? [] : positions.Count == 0 ? [192 * 65] : [.. positions];
        return problem is null ? new JsonObject
        {
            ["verified"] = true
        } : new JsonObject { ["verified"] = false, ["message"] = problem };
    }

    // Gives the target every beam position to stop at: the scanline function breakpoints', and the filter's while
    // it is ticked.
    private void ApplyBeamBreaks()
    {
        if (_target is null || !Target.MainDisplay.HasBeam) { return; }

        // Positions read before the launch may be past the machine's last line, which the beam never reaches.
        int positions = Target.MainDisplay.BeamLines * 65;
        IEnumerable<int> filter = BreaksOn(ScanlineFilterBit)
            ? _scanlinePositions.Where(position => position < positions)
            : [];

        Target.Processor.SetBeamBreaks([.. _beamBreakpoints.Select(beam => beam.Position).Concat(filter)]);
    }

    private bool BreaksOn(byte filterBit) => (_filterMask & filterBit) != 0;

    // Adds modules for code the machine has loaded, such as SOS's drivers, and binds the source and function
    // breakpoints again so lines and names in that code stop; each binding the editor shows is updated.
    private void AddLoadedModules()
    {
        if (_target is null) { return; }
        ScanPascal();
        if (!Target.Program.AddLoadedModules(_debug)) { return; }
        foreach (JsonObject request in _requested.Values.ToArray())
        {
            JsonObject response = Breakpoints(request);
            foreach (JsonObject breakpoint in (response["breakpoints"] as JsonArray ?? []).OfType<JsonObject>())
            {
                Notify("breakpoint", new JsonObject
                {
                    ["reason"] = "changed",
                    ["breakpoint"] = breakpoint.DeepClone()
                });
            }
        }

        RebindFunctionBreakpoints();
    }

    // Binds the function breakpoints again, as when the hints file's names change, and updates each binding the
    // editor shows.
    private void RebindFunctionBreakpoints()
    {
        if (_functionRequest is not { } functions) { return; }
        JsonObject response = FunctionBreakpoints(functions);
        foreach (JsonObject breakpoint in (response["breakpoints"] as JsonArray ?? []).OfType<JsonObject>())
        {
            Notify("breakpoint", new JsonObject
            {
                ["reason"] = "changed",
                ["breakpoint"] = breakpoint.DeepClone()
            });
        }
    }

    // Binds every breakpoint again for a new launch, with no hits.
    private void RebindBreakpoints()
    {
        _beamBreakpoints.Clear();
        _systemCallBreakpoints.Clear();
        _pascalBreakpoints.Clear();
        _states.Clear();
        _breakpoints.Clear();
        ClearBreakpointBits();
        _basicSites.Clear();
        _watches.Clear();
        _dataHits.Clear();
        _coprocessorDataHits.Clear();
        foreach (JsonObject request in _requested.Values.ToArray())
        {
            Breakpoints(request);
        }

        if (_functionRequest is { } functions) { FunctionBreakpoints(functions); }
        if (_instructionRequest is { } instructions) { InstructionBreakpoints(instructions); }
        if (_dataRequest is { } data) { DataBreakpoints(data); }
        if (_basicBreakpoints is { } basic) { BasicBreakpoints(basic); }
        foreach ((string path, JsonObject request) in _basicFileBreakpoints.ToArray())
        {
            BasicFileBreakpoints(request, path);
        }

        ApplyBeamBreaks();

    }

    private JsonObject Breakpoints(JsonObject args)
    {
        string requested = Required(args["source"] as JsonObject ?? throw new ArgumentException("source is required."), "path");

        // Breakpoints set while BASIC moves the program bind again once it has, even if the program ends up as it was.
        if (BasicProgramBroken()) { _basicVersion = null; }
        if (IsBasicDocument(requested)) { return BasicBreakpoints(args); }
        if (IsBasicFile(requested)) { return BasicFileBreakpoints(args, requested); }
        string path = Path.GetFullPath(requested);
        if (IsPascalSource(path)) { return PascalSourceBreakpoints(args, path); }

        _requested[path] = args;
        string group = $"source\n{path.ToUpperInvariant()}";
        RemoveSites(group);
        HashSet<string> kept = [];
        List<JsonObject> responses = [];
        foreach (JsonObject breakpoint in (args["breakpoints"] as JsonArray ?? []).OfType<JsonObject>())
        {
            int line = (breakpoint.Int("line") ?? 0);
            BreakpointState state = State(group, line.ToString(CultureInfo.InvariantCulture), breakpoint, kept);
            state.Kind = "breakpoint";
            state.Line = new(path, line);
            state.Location = $"{Path.GetFileName(path)}:{line}";
            int count = 0;
            bool outside = false;

            // A breakpoint belongs to each module that has code on the line, and stops only where that module applies;
            // code assembled for addresses the CPU doesn't have can never run.
            foreach (IDebugModule module in _debug.Modules)
            {
                foreach (uint address in module.Entries(path, line))
                {
                    if (_target is not null && address > AddressMask(bank: null))
                    {
                        outside = true;
                        continue;
                    }

                    AddSite(address, new(module, state.Line, state));
                    count++;
                }
            }

            if (count == 0)
            {
                // Only a launched machine's CPU skips code outside its addresses.
                state.Problem ??= outside
                    ? $"The line's code is outside the CPU's addresses, $0-${AddressMask(bank: null):X}."
                    : "No executable debug span on this line.";
            }

            state.Response = new JsonObject
            {
                ["id"] = state.Id,
                ["verified"] = state.Problem is null,
                ["line"] = line,
                ["source"] = new JsonObject { ["name"] = Path.GetFileName(path), ["path"] = path }
            };

            responses.Add(Describe(state, changed: false));
        }

        Forget(group, kept);
        return new JsonObject { ["breakpoints"] = responses.ToJsonArray() };
    }

    // Function breakpoints name a label or an address expression, and stop whenever the PC reaches it; or name a
    // scanline, and stop whenever the video beam reaches it.
    private JsonObject FunctionBreakpoints(JsonObject args)
    {
        _functionRequest = args;
        RemoveSites(FunctionGroup);
        _beamBreakpoints.Clear();
        _systemCallBreakpoints.Clear();
        _pascalBreakpoints.RemoveAll(entry => entry.State.Line is null);
        HashSet<string> kept = [];
        List<JsonObject> responses = [];
        foreach (JsonObject breakpoint in (args["breakpoints"] as JsonArray ?? []).OfType<JsonObject>())
        {
            string name = breakpoint.String("name") ?? throw new ArgumentException("name is required.");
            BreakpointState state = State(FunctionGroup, name.Trim(), breakpoint, kept);
            state.Kind = "function breakpoint";
            state.Location = name;
            if (BeamPosition(name) is { } beam)
            {
                BindBeam(state, beam.Position, beam.Problem);
                responses.Add(Describe(state, changed: false));
                continue;
            }

            if (PascalBreakpointName().Match(name.Trim()) is { Success: true } pascal)
            {
                BindPascal(state, pascal);
                responses.Add(Describe(state, changed: false));
                continue;
            }

            if (SystemCallBreakpoint().Match(name.Trim()) is { Success: true } call
                && CallSet(call.Groups["set"].Value) is { } calls)
            {
                BindSystemCall(state, calls, call.Groups["call"].Success ? call.Groups["call"].Value : null);
                responses.Add(Describe(state, changed: false));
                continue;
            }

            uint? address = null;
            DebugMemoryBank? bank = null;
            if (_target is null)
            {
                state.Problem ??= "Binds when the machine launches.";
            }
            else if (state.Problem is null)
            {
                // A name such as bank1:$D000 stops only while the CPU runs that bank's code there.
                try
                {
                    string rest = ExpressionEvaluator.SplitBank(Target, name.Trim(), out bank);
                    address = CheckedAddress(new ExpressionEvaluator(Target, Target.Processor, _debug, rest, bank: bank).Evaluate(), bank);
                    if (bank is not null && bank.PeekByte((uint)address.Value) is null)
                    {
                        state.Problem = $"{bank.Label} has no byte at ${address:X4}.";
                        address = null;
                    }
                }
                catch (Exception exception) when (IsEvaluationError(exception))
                {
                    state.Problem = $"'{name}' is not a label or an address: {exception.Message}";
                }
            }

            if (address is { } value)
            {
                AddSite(value, new(Module: null, Line: null, state, bank));
                state.Location = $"{name} ({(bank is null ? "" : $"{bank.Name}:")}${Hex(value)})";
                state.Address = (int)value;
            }

            state.Response = new JsonObject
            {
                ["id"] = state.Id,
                ["verified"] = state.Problem is null,
                ["instructionReference"] = address is { } bound ? $"{SpaceOf(bank)}0x{Hex(bound)}" : null
            };

            responses.Add(Describe(state, changed: false));
        }

        ApplyBeamBreaks();
        Forget(FunctionGroup, kept);
        return new JsonObject { ["breakpoints"] = responses.ToJsonArray() };
    }

    // A scanline breakpoint stops when the Apple II's or III's beam reaches a scanline and column, between any two cycles: mid-
    // instruction, if need be.
    private void BindBeam(BreakpointState state, int position, string? problem)
    {
        if (_target is null)
        {
            state.Problem ??= "Binds when the machine launches.";
        }
        else if (!Target.MainDisplay.HasBeam)
        {
            state.Problem ??= NoBeam;
        }
        else
        {
            state.Problem ??= problem;
        }

        if (state.Problem is null) { _beamBreakpoints.Add((position, state)); }
        state.Location = $"scanline {position / 65}:{position % 65} (video beam)";
        state.Response = new JsonObject { ["id"] = state.Id, ["verified"] = state.Problem is null };
    }

    // The system whose calls a breakpoint or a placeholder starts with: one of the machine's, or before it launches any.
    // Elsewhere sos still means SOS, while the others, such as tool, trap and bios, can be labels.
    private SystemCallSet? CallSet(string id)
    {
        IReadOnlyList<SystemCallSet> sets = _target is null
            ? [SosCalls.Set, ToolboxCalls.Set, GsOsCalls.Set, MacTraps.Set, .. StTraps.Sets]
            : [.. Target.Processor.SystemCallSets, SosCalls.Set];

        return sets.FirstOrDefault(set => set.Id.Equals(id, StringComparison.OrdinalIgnoreCase));
    }

    // A system call breakpoint, sos OPEN or sos $C8, stops before a program makes that call; sos alone, before any.
    private void BindSystemCall(BreakpointState state, SystemCallSet set, string? call)
    {
        int? number = null;
        if (call is not null)
        {
            number = set.Parse(call);
            if (number is null)
            {
                state.Problem ??= $"'{call.Trim()}' is not {CallOf(set)}: use a name or number, such as {set.Example}.";
            }
        }

        if (_target is null)
        {
            state.Problem ??= "Binds when the machine launches.";
        }
        else if (!Target.Processor.SystemCallSets.Contains(set))
        {
            state.Problem ??= "Only the Apple III makes SOS calls.";
        }

        if (state.Problem is null) { _systemCallBreakpoints.Add((set, number, state)); }
        state.Location = number is { } known
            ? $"{set.Id} {new SystemCall(set, known).Name} ({set.Title} call {set.Format(known)})"
            : $"{set.Id} (every {set.Title} call)";

        state.Response = new JsonObject { ["id"] = state.Id, ["verified"] = state.Problem is null };
    }

    private static string CallOf(SystemCallSet set) => $"{(set.Title is "SOS" or "AES" or "XBIOS" ? "an" : "a")} {set.Title} call";

    /// <summary>
    ///  Reads a scanline breakpoint's name: <c>scanline S:C</c>, <c>scanline S</c> (column 0) or <c>scanline vbl</c>
    ///  (192:0, where vertical blanking starts). Scanlines run 0-261, or 0-262 on the
    ///  Apple III Plus, and columns 0-64; a position is the scanline times 65, plus the column.
    /// </summary>
    /// <param name="name">The function breakpoint's name.</param>
    /// <returns>The beam position and why it is invalid, or null when not one.</returns>
    private (int Position, string? Problem)? BeamPosition(string name)
    {
        Match match = ScanlineBreakpoint().Match(name.Trim());
        if (!match.Success) { return null; }
        if (match.Groups["vbl"].Success) { return (192 * 65, null); }
        int scanline = int.Parse(match.Groups["scanline"].Value, CultureInfo.InvariantCulture);
        int column = match.Groups["column"].Success ? int.Parse(match.Groups["column"].Value, CultureInfo.InvariantCulture) : 0;

        // Before the launch, the most lines a machine has: a filter's condition is not read again after it.
        int lines = _target is { MainDisplay: { HasBeam: true } display } ? display.BeamLines : MostBeamLines;
        return scanline < lines && column < 65
            ? ((scanline * 65) + column, null)
            : (0, $"A scanline is 0-{lines - 1} and a column 0-64.");
    }

    // Stops for the scanline breakpoints at the beam's position, if their conditions and hit counts say to.
    private BreakpointStop? BeamStop(int position)
    {
        List<BreakpointState> stops = [];
        string? description = null;
        foreach ((int at, BreakpointState state) in _beamBreakpoints)
        {
            if (at != position || !Triggers(state, access: null, out string? error)) { continue; }
            stops.Add(state);
            description ??= error;
        }

        string reached = $"The video beam reached scanline {position / 65}, column {position % 65}.";
        if (stops.Count != 0)
        {
            return new("function breakpoint", [.. stops.Select(state => state.Id)], Hidden: null, description ?? reached);
        }

        return BreaksOn(ScanlineFilterBit) && _scanlinePositions.Contains(position)
            ? new("breakpoint", [], Hidden: null, reached)
            : null;
    }

    // Instruction breakpoints are set in the Disassembly view, by address.
    private JsonObject InstructionBreakpoints(JsonObject args)
    {
        _instructionRequest = args;
        RemoveSites(InstructionGroup);
        HashSet<string> kept = [];
        List<JsonObject> responses = [];
        foreach (JsonObject breakpoint in (args["breakpoints"] as JsonArray ?? []).OfType<JsonObject>())
        {
            string reference = breakpoint.String("instructionReference")
                ?? throw new ArgumentException("instructionReference is required.");

            // A reference may name a bank, such as bank1:0xD000, to stop only while the CPU runs that bank's code.
            DebugMemoryBank? bank = null;
            string? problem = null;
            long address = 0;
            try
            {
                address = (_target is null ? Address(reference) : MemoryReference(reference, out bank))
                    + (breakpoint.Int("offset") ?? 0);
            }
            catch (Exception exception) when (IsEvaluationError(exception))
            {
                problem = exception.Message;
            }

            string prefix = bank is null ? "" : $"{bank.Name}:";
            BreakpointState state = State(
                InstructionGroup,
                $"{prefix}{address.ToString(CultureInfo.InvariantCulture)}",
                breakpoint,
                kept);

            state.Kind = "instruction breakpoint";
            state.Location = $"{prefix}${Hex(address)}";
            if (problem is not null)
            {
                state.Problem ??= problem;
            }
            else if (_target is not null && (address < 0 || address > AddressMask(bank)))
            {
                state.Problem ??= $"The address is outside the CPU's addresses, $0-${AddressMask(bank):X}.";
            }
            else if (_target is null && address is < 0 or > 0xFFFF)
            {
                state.Problem ??= "The address is outside the CPU's 64K.";
            }
            else if (bank is not null && bank.PeekByte((uint)address) is null)
            {
                state.Problem ??= $"{bank.Label} has no byte at ${address:X4}.";
            }
            else
            {
                AddSite((uint)address, new(Module: null, Line: null, state, bank));
                state.Address = (int)address;
            }

            state.Response = new JsonObject
            {
                ["id"] = state.Id,
                ["verified"] = state.Problem is null,
                ["instructionReference"] = $"{SpaceOf(bank)}0x{Hex(address)}"
            };

            responses.Add(Describe(state, changed: false));
        }

        Forget(InstructionGroup, kept);
        return new JsonObject { ["breakpoints"] = responses.ToJsonArray() };
    }

    // Data breakpoints watch memory, or a Z80's I/O ports, for reads, writes or both.
    private JsonObject DataBreakpoints(JsonObject args)
    {
        _dataRequest = args;
        _watches.Clear();
        _basicWatches.Clear();
        _basicWatchValues.Clear();
        HashSet<string> kept = [];
        List<JsonObject> responses = [];
        try
        {
            AddDataBreakpoints(args, kept, responses);
        }
        finally
        {
            // An instruction stopped part way keeps the hits of the watches still set and valid, even when the
            // request fails part way, for when it finishes.
            _dataHits.RemoveAll(hit => !Watched(hit.Breakpoint));
            _coprocessorDataHits.RemoveAll(hit => !Watched(hit.Breakpoint));
        }

        Forget(DataGroup, kept);
        return new JsonObject { ["breakpoints"] = responses.ToJsonArray() };
    }

    // Whether a data breakpoint is set and valid.
    private bool Watched(BreakpointState state)
    {
        foreach (DataWatch watch in _watches)
        {
            if (watch.Breakpoint == state) { return state.Problem is null; }
        }

        return false;
    }

    // Sets each requested data breakpoint, with its response.
    private void AddDataBreakpoints(JsonObject args, HashSet<string> kept, List<JsonObject> responses)
    {
        foreach (JsonObject breakpoint in (args["breakpoints"] as JsonArray ?? []).OfType<JsonObject>())
        {
            string id = breakpoint.String("dataId") ?? throw new ArgumentException("dataId is required.");
            string access = breakpoint.String("accessType") ?? "write";
            BreakpointState state = State(DataGroup, $"{id}\n{access}", breakpoint, kept);
            state.Kind = "data breakpoint";
            if (id.StartsWith(BasicDataPrefix, StringComparison.Ordinal))
            {
                WatchBasic(state, id);
            }
            else if (DataId().Match(id) is not { Success: true } match)
            {
                state.Problem ??= $"'{id}' is not a Retrocore data breakpoint.";
            }
            else
            {
                bool port = match.Groups["kind"].Value == "port";
                string? name = match.Groups["bank"].Success ? match.Groups["bank"].Value : null;
                DebugMemoryBank? bank = name is null ? null
                    : _target?.Banks.FirstOrDefault(bank => string.Equals(bank.Name, name, StringComparison.OrdinalIgnoreCase));

                int start = int.Parse(match.Groups["start"].Value, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
                int length = int.Parse(match.Groups["length"].Value, NumberStyles.None, CultureInfo.InvariantCulture);
                state.Location = $"{Describe(port, start, length, bank?.Name ?? name, bank?.AddressDigits ?? 4)} ({Access(access)})";
                if (port && _target?.Processor is { HasPorts: false })
                {
                    state.Problem ??= "This CPU has no I/O ports.";
                }
                else if (name is not null && bank is null)
                {
                    // Before launch there is no machine to name the bank; launch sets the breakpoints again.
                    if (_target is not null) { state.Problem ??= $"This machine has no memory bank '{name}'."; }
                }
                else if ((port && start > 0xFFFF) || (!port && _target is not null && start > AddressMask(bank)))
                {
                    // A start past the ports' or the space's addresses names nothing, as before ids took six digits.
                    state.Problem ??= $"'{id}' is not a Retrocore data breakpoint.";
                }
                else if (!port && _target is not null && AddressMask(bank) > 0xFFFF && start + (long)length > AddressMask(bank) + 1L)
                {
                    // A CPU wider than 16 bits, as the Lisa's 68000, refuses bytes past its addresses.
                    state.Problem ??= $"The bytes watched must be within the CPU's addresses, $0-${AddressMask(bank):X}.";
                }
                else if (bank?.Wide is not null)
                {
                    state.Problem ??= NoWatch(bank);
                }
                else if (state.Problem is null)
                {
                    _watches.Add(new(start, length, port, access != "write", access != "read", state, bank, bank is not null && IsTakersSpace(bank)));
                }
            }

            state.Response = new JsonObject { ["id"] = state.Id, ["verified"] = state.Problem is null };
            responses.Add(Describe(state, changed: false));
        }
    }

    private static string Access(string access) => access switch
    {
        "read" => "read",
        "readWrite" => "read or write",
        _ => "write"
    };

    private string Describe(bool port, int start, int length, string? bank = null, int bankDigits = 4)
    {
        string prefix = port ? "port " : bank is null ? "" : $"{bank}:";
        // The CPU's own memory takes as many digits as its addresses do, six on the Lisa's 68000.
        int own = bank is null && !port ? _target?.Processor.InstructionSet.AddressDigits ?? 4 : bankDigits;
        string digits = port && start + length <= 0x100 ? "X2" : $"X{own}";
        string first = start.ToString(digits, CultureInfo.InvariantCulture);
        if (length == 1) { return $"{prefix}${first}"; }
        string last = (start + length - 1).ToString(digits, CultureInfo.InvariantCulture);
        return $"{prefix}${first}-${last}";
    }

    /// <summary>
    ///  Answers dataBreakpointInfo: what a variable, watch expression or address can watch.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A memory variable watches its byte, a local variable its word, and registers cannot be watched. An expression
    ///   watches the bytes <c>[address]</c>, <c>[address].w</c> or <c>[address].l</c> read, a local variable's word, the
    ///   byte at a label, or <c>port N</c>'s I/O port; an address from Add Data Breakpoint at Address watches the bytes
    ///   it asks for.
    ///  </para>
    /// </remarks>
    private JsonObject DataBreakpointInfo(JsonObject args)
    {
        string name = Required(args, "name").Trim();
        int reference = args.Int("variablesReference") ?? 0;
        bool basic = (reference >= BasicReferences && reference < PascalReferences) || (reference == 0 && args.Int("frameId") is >= BasicFrameBase);
        if (basic && HasBasicThread)
        {
            string description = $"'{name}' is not a BASIC variable or array element.";
            return BasicDataBreakpointInfo(reference, name, args.Int("frameId")) ?? new JsonObject
            {
                ["dataId"] = (string?)null,
                ["description"] = description
            };
        }

        string[] accessTypes = ["write", "read", "readWrite"];
        string? reason = null;
        (bool Port, DebugMemoryBank? Bank, int Start, int Length)? watch = null;
        try
        {
            int frameId = args.Int("frameId") ?? 1;
            watch = reference != 0
                ? Variable(reference, name, out reason)
                : args.Bool("asAddress") == true
                    ? AddressWatch(name, args.Int("bytes") ?? 1)
                    : LocalWatch(frameId, name) ?? Expression(name, () => LocalsOf(frameId), out reason);
        }
        catch (Exception exception) when (IsEvaluationError(exception))
        {
            reason = exception.Message;
        }

        if (watch is { } value && (value.Length < 1 || value.Start + value.Length > (value.Port ? 0x10000 : AddressMask(value.Bank) + 1L)))
        {
            string within = value.Port || AddressMask(value.Bank) == 0xFFFF ? "the CPU's 64K"
                : $"{value.Bank?.Name ?? "the CPU"}'s addresses, $0-${AddressMask(value.Bank):X}";

            reason = $"The bytes watched must be within {within}.";
            watch = null;
        }
        else if (watch?.Bank is { Wide: not null } wide)
        {
            reason = NoWatch(wide);
            watch = null;
        }
        else if (watch is { Bank: { } bank } banked && Missing(bank, banked.Start, banked.Length) is { } missing)
        {
            reason = $"{bank.Label} has no byte at ${missing:X4}.";
            watch = null;
        }

        if (watch is not { } found)
        {
            return new JsonObject
            {
                ["dataId"] = (string?)null,
                ["description"] = reason ?? $"'{name}' cannot be watched."
            };
        }

        string place = Describe(found.Port, found.Start, found.Length, found.Bank?.Name, found.Bank?.AddressDigits ?? 4);
        bool named = found.Bank is null
            && !name.StartsWith('$')
            && !name.StartsWith("0x", StringComparison.OrdinalIgnoreCase);

        string kind = found.Port ? "port" : found.Bank is { } watched ? $"bank:{watched.Name}" : "mem";
        return new JsonObject
        {
            ["dataId"] = $"{kind}:{found.Start:X4}:{found.Length}",
            ["description"] = named && reference == 0 ? $"{name} ({place})" : place,
            ["accessTypes"] = accessTypes.ToJsonArray(),
            ["canPersist"] = true
        };
    }

    // A variable in the Variables view: the memory scope's bytes and local variables can be watched, and registers
    // cannot. A coprocessor frame's scope, whose reference is twice its frame's id, is in that CPU's address space, such
    // as the Z80's.
    private (bool, DebugMemoryBank?, int, int)? Variable(int reference, string name, out string? reason)
    {
        reason = null;
        if (reference is > LocalsScope and < ChipScope && LocalWatch(reference - LocalsScope, name) is { } local)
        {
            return local;
        }

        if (reference > DocumentationScope || (reference & 1) != 0)
        {
            reason = "Only memory can be watched; registers and documentation cannot.";
            return null;
        }

        return (false, ThreadBank(FrameIndex(reference / 2).Thread), Address(name), 1);
    }

    // Add Data Breakpoint at Address: an address expression, which may name a bank, such as aux:$0400.
    private (bool, DebugMemoryBank?, int, int) AddressWatch(string name, int bytes)
    {
        long address = MemoryReference(name, out DebugMemoryBank? bank);
        return (false, bank, (int)CheckedAddress(address, bank), bytes);
    }

    // A wide bank is the memory of a processor whose reads and writes the debugger isn't told of, such as Mesa's.
    private static string NoWatch(DebugMemoryBank bank) =>
        $"The debugger can't tell when {bank.Name}'s bytes are read or written, so they can't be watched.";

    // The first address of a range a bank has no byte for, or null when it has them all.
    private static int? Missing(DebugMemoryBank bank, int start, int length)
    {
        for (int address = start; address < start + length; address++)
        {
            if (bank.PeekByte((uint)address) is null) { return address; }
        }

        return null;
    }

    private (bool, DebugMemoryBank?, int, int)? Expression(
        string name,
        Func<IReadOnlyList<DebugLocal>> locals,
        out string? reason)
    {
        reason = null;
        if (PortExpression().Match(name) is { Success: true } port)
        {
            if (!Target.Processor.HasPorts)
            {
                reason = "This CPU has no I/O ports.";
                return null;
            }

            int value = checked((ushort)Evaluate(port.Groups[1].Value, locals));
            return (true, null, value, 1);
        }

        if (MemoryExpression().Match(name) is { Success: true } memory)
        {
            long address = MemoryReference(memory.Groups[1].Value, out DebugMemoryBank? bank, locals);
            return (false, bank, (int)CheckedAddress(address, bank), ReadLength(memory));
        }

        if (Target.Processor.Registers.Value(Target.Processor.Frame, name) is not null)
        {
            reason = "Registers cannot be watched; watch memory, such as [$0400].";
            return null;
        }

        return (false, null, (int)CheckedAddress(Evaluate(name, locals)), 1);
    }

    /// <summary>
    ///  Answers retro/breakpoints: every breakpoint with its hits, after zeroing them when asked.
    /// </summary>
    private JsonObject BreakpointList(JsonObject args)
    {
        if (args.Bool("reset") == true)
        {
            foreach (BreakpointState state in _states.Values) { state.Hits = 0; }
            NotifyHits();
        }

        return new JsonObject
        {
            ["breakpoints"] = _states.Values.OrderBy(state => state.Id).Select(state => new JsonObject
{
                ["id"] = state.Id,
                ["kind"] = state.Kind,
                ["location"] = state.Location,
                ["path"] = state.Line?.Path,
                ["line"] = state.Line?.Line,
                ["address"] = state.Address is { } address ? $"0x{Hex(address)}" : null,
                ["verified"] = state.Problem is null,
                ["hits"] = state.Hits,
                ["condition"] = state.Condition,
                ["hitCondition"] = state.HitText,
                ["logMessage"] = state.LogMessage,
                ["message"] = state.Problem
}).ToJsonArray()
        };
    }

    // Finds or creates a group's breakpoint and takes its condition, hit count and log message from the request.
    private BreakpointState State(string group, string key, JsonNode request, HashSet<string> kept)
    {
        string full = $"{group}\n{key}";
        kept.Add(full);
        if (!_states.TryGetValue(full, out BreakpointState? state))
        {
            state = new(_nextBreakpoint++, group);
            _states.Add(full, state);
        }

        state.Condition = Text(request, "condition");
        state.HitText = Text(request, "hitCondition");
        state.LogMessage = Text(request, "logMessage");
        state.Problem = null;
        state.HitTest = null;
        if (state.HitText is { } hits)
        {
            try
            {
                state.HitTest = HitCondition.Parse(hits);
            }
            catch (FormatException exception)
            {
                state.Problem = exception.Message;
            }
        }

        return state;
    }

    private static string? Text(JsonNode request, string name) =>
        request.String(name) is { } text && !string.IsNullOrWhiteSpace(text) ? text.Trim() : null;

    // Forgets a group's breakpoints that its latest request no longer lists.
    private void Forget(string group, HashSet<string> kept)
    {
        foreach (string key in _states.Keys.ToArray())
        {
            if (_states[key].Group == group && !kept.Contains(key)) { _states.Remove(key); }
        }
    }

    private void RemoveSites(string group)
    {
        if (_breakpoints.Count == 0) { return; }
        List<uint>? empty = null;
        foreach ((uint address, List<BreakpointSite> sites) in _breakpoints)
        {
            sites.RemoveAll(site => site.Breakpoint.Group == group);
            if (sites.Count == 0)
            {
                (empty ??= []).Add(address);
            }
        }

        if (empty is null) { return; }
        foreach (uint address in empty)
        {
            _breakpoints.Remove(address);
        }

        ClearBreakpointBits();
        foreach (uint address in _breakpoints.Keys)
        {
            SetBreakpointBit(address);
        }
    }

    private void AddSite(uint address, BreakpointSite site)
    {
        if (!_breakpoints.TryGetValue(address, out List<BreakpointSite>? sites))
        {
            sites = [];
            _breakpoints.Add(address, sites);
            SetBreakpointBit(address);
        }

        sites.Add(site);
    }

    // Sets where the machine goes on to code it has just loaded, for Hit to look for its modules there.
    private void SetLoadPoints(IReadOnlyList<uint> addresses)
    {
        _loadPoints = [.. addresses];
        foreach (uint address in _loadPoints) { SetBreakpointBit(address); }
    }

    // Clears every bit but the load points'.
    private void ClearBreakpointBits()
    {
        Array.Clear(_breakpointBits);
        foreach (uint address in _loadPoints) { SetBreakpointBit(address); }
    }

    private void SetBreakpointBit(uint address) =>
        _breakpointBits[(address >> 6) & 1023] |= 1UL << (int)(address & 63);

    private bool HasBreakpointBit(uint address) =>
        (_breakpointBits[(address >> 6) & 1023] & (1UL << (int)(address & 63))) != 0;

    private List<BreakpointSite> SitesAt(uint address) =>
        _breakpoints.Count != 0 && HasBreakpointBit(address)
            ? (_breakpoints.GetValueOrDefault(address) ?? s_noSites)
            : s_noSites;

    // A breakpoint as DAP reports it, with its problem or its hits as the message.
    private static JsonObject Describe(BreakpointState state, bool changed)
    {
        JsonObject breakpoint = (JsonObject)state.Response.DeepClone();
        string? message = state.Problem ?? state.Hits switch
        {
            0 => changed ? "Not hit" : null,
            1 => "Hit once",
            int hits => $"Hit {hits} times"
        };

        if (message is not null) { breakpoint["message"] = message; }
        return breakpoint;
    }

    // Sends a changed breakpoint event for each breakpoint whose hits have changed since they were last sent.
    private void NotifyHits()
    {
        foreach (BreakpointState state in _states.Values)
        {
            if (state.Hits == state.Reported) { continue; }
            state.Reported = state.Hits;
            Notify("breakpoint", new JsonObject
            {
                ["reason"] = "changed",
                ["breakpoint"] = Describe(state, changed: true)
            });
        }
    }

    private void Stopped(BreakpointStop stop, int? threadId = null) =>
        Stopped(stop.Reason, stop.Ids, stop.Description, stop.Hidden, threadId: threadId);

    /// <summary>
    ///  Finds the breakpoints that stop at an address: each counts a hit where its module applies and its
    ///  condition holds, logs instead of stopping when it has a log message, and stops when its hit count does.
    /// </summary>
    /// <param name="pc">The instruction address.</param>
    /// <returns>The stop, or null.</returns>
    private BreakpointStop? Hit(uint pc) => Hit(pc, Cpu);

    /// <summary>
    ///  Finds the breakpoints that stop a CPU at an address, as <see cref="Hit(uint)"/> does for the CPU with the
    ///  bus: on the SoftCard, the other CPU can finish an instruction beside it.
    /// </summary>
    /// <param name="pc">The instruction address.</param>
    /// <param name="cpu">The CPU at that address, between instructions.</param>
    /// <returns>The stop, or null.</returns>
    private BreakpointStop? Hit(uint pc, IDebugProcessor cpu)
    {
        if (_loadPoints.Length != 0 && HasBreakpointBit(pc) && _loadPoints.Contains(pc) && IsMachineCpu(cpu))
        {
            AddLoadedModules();
        }

        List<BreakpointSite> sites = SitesAt(pc);
        if (sites.Count == 0 && _systemCallBreakpoints.Count == 0) { return null; }

        // Their conditions and log messages are evaluated on that CPU.
        IDebugProcessor? triggering = _triggering;
        _triggering = cpu;
        try
        {
            return Hit(pc, cpu, sites);
        }
        finally
        {
            _triggering = triggering;
        }
    }

    // Finds the breakpoints at an address's sites that stop a CPU there.
    private BreakpointStop? Hit(uint pc, IDebugProcessor cpu, List<BreakpointSite> sites)
    {
        // Breakpoints apply to the CPU running: an address with no bank or module is the machine CPU's, and a
        // coprocessor's are in its bank, such as z80:0x0100, or in its modules. Each is met once at a boundary, so
        // not again where an interrupt taken there returns, or while the CPU idles there.
        long here = BoundaryToken(cpu, pc);
        bool machineCpu = IsMachineCpu(cpu);
        List<BreakpointState> stops = [];
        HashSet<BreakpointState> seen = [];
        int? hidden = null;
        string? description = null;
        foreach (BreakpointSite site in sites)
        {
            if (site.Bank is { } bank && !(bank.Areas.Contains(cpu.ReadArea(pc)) && bank.ReadBy(cpu, pc))) { continue; }
            if (site.Bank is null && site.Module is null && !machineCpu) { continue; }
            int? levels = null;
            if (site.Module is { } module)
            {
                if (!DebugInfo.Active(module, cpu, pc) || module.Position(cpu, pc) is not { } position)
                {
                    continue;
                }

                // Show the breakpoint's own line: the outermost level that is that line.
                levels = 0;
                for (int level = 0; level < position.Chain.Count; level++)
                {
                    if (site.Line is { } line && position.Chain[level].Is(line.Path, line.Line)) { levels = level; }
                }
            }

            if (!seen.Add(site.Breakpoint) || site.Breakpoint.MetToken == here) { continue; }
            site.Breakpoint.MetToken = here;
            if (!Triggers(site.Breakpoint, access: null, out string? error)) { continue; }
            stops.Add(site.Breakpoint);
            hidden ??= levels;
            description ??= error;
        }

        if (_systemCallBreakpoints.Count != 0 && machineCpu && Target.Processor.SystemCall(pc) is { } call)
        {
            foreach ((SystemCallSet set, int? number, BreakpointState state) in _systemCallBreakpoints)
            {
                if (set != call.Set
                    || (number is { } only && !set.Same(only, call.Number))
                    || !seen.Add(state)
                    || state.MetToken == here)
                {
                    continue;
                }

                state.MetToken = here;
                if (!Triggers(state, access: null, out string? error)) { continue; }

                stops.Add(state);
                description ??= error ?? $"{set.Title} call {call.Label} at ${Hex(pc)}.";
            }
        }

        return stops.Count == 0 ? null : new(stops[0].Kind, [.. stops.Select(state => state.Id)], hidden, description);
    }

    // Whether a bank is the own address space of a processor that takes the bus, such as z80 for the SoftCard's Z80:
    // when all its areas are in that space, so a replaced card's space is still the Z80's. A watch keeps the answer
    // from when it was made (DataWatch.Own), as the processor is among the coprocessors only while its card is
    // installed.
    private bool IsTakersSpace(DebugMemoryBank bank)
    {
        foreach (IDebugProcessor processor in Coprocessors)
        {
            if (processor is IBusTakingProcessor
                && processor.Memory is DebugMemoryBank space
                && bank.Areas.All(space.Areas.Contains))
            {
                return true;
            }
        }

        return false;
    }

    // Notes the data breakpoints a CPU's step hit: in its one bus cycle, or in each where a step runs several.
    private void WatchStep(IDebugProcessor cpu)
    {
        ReadOnlySpan<ProcessorCycle> cycles = cpu.StepCycles;
        if (cycles.IsEmpty)
        {
            Watch(cpu.LastCycle, ownCycle: null, _dataHits);
            return;
        }

        foreach (ref readonly ProcessorCycle cycle in cycles) { Watch(cycle, ownCycle: null, _dataHits); }
    }

    // Notes the data breakpoints a bus cycle hits, for when its instruction finishes. A coprocessor's cycle comes in its
    // own addresses too: a watch on its bank, such as z80:$0100, matches those, and every other watch the machine's.
    // A bank's watch goes by the byte the access reached where the bank says it (DebugMemoryBank.Reached), and otherwise
    // by the area, which the coprocessor names where its map differs from the machine CPU's (IBusTakingProcessor.AreaOf).
    private void Watch(
        in ProcessorCycle hostCycle,
        ProcessorCycle? ownCycle,
        List<(BreakpointState Breakpoint, string Description)> hits,
        IBusTakingProcessor? taker = null)
    {
        foreach (DataWatch watch in _watches)
        {
            bool own = watch.Own;
            ProcessorCycle cycle = hostCycle;
            if (own)
            {
                if (ownCycle is not { } ownAccess) { continue; }
                cycle = ownAccess;
            }

            // A bank that says where an access went is watched by its own addresses.
            Func<ushort, bool, bool, ushort?>? reaches = own ? null : watch.Bank?.Reached;
            if (reaches is not null)
            {
                bool writes = cycle.Operation is BusOperation.Write or BusOperation.IoWrite;
                if (reaches((ushort)cycle.Address, writes, taker is not null) is not { } inBank) { continue; }
                cycle = cycle with { Address = inBank };
            }

            if (!watch.Matches(cycle, out bool write) || Noted(hits, watch.Breakpoint))
            {
                continue;
            }

            // Any other bank's watch sees only the accesses the memory map sends to it; the map has not changed since, as
            // only accesses to soft switches change it.
            if (!own && reaches is null && watch.Bank is { } bank)
            {
                Enum? reachedArea = ownCycle is { } reached ? taker?.AreaOf(reached, write) : null;
                Enum area = reachedArea ?? (write ? Target.Processor.WriteArea(cycle.Address) : Target.Processor.ReadArea(cycle.Address));
                if (!bank.Areas.Contains(area)) { continue; }

                // Of banks that share an area, such as the halves of an Apple IIc's ROM, only the one that is there.
                if (reachedArea is null && !bank.IsMapped(cycle.Address)) { continue; }
            }

            int address = (int)(watch.Port && watch.Start + watch.Length <= 0x100 ? cycle.Address & 0xFF : cycle.Address);
            // A word cycle, as a 68000's, names both its bytes and the word.
            string place = Describe(watch.Port, address, length: cycle.IsWord ? 2 : 1, watch.Bank?.Name);
            string value = cycle.IsWord ? $"${cycle.Value:X4}" : $"${cycle.Value:X2}";
            string description = write ? $"Wrote {value} to {place}." : $"Read {value} from {place}.";
            hits.Add((watch.Breakpoint, description));
        }
    }

    // Whether an instruction's cycles have already hit a breakpoint. A loop rather than a lambda, as the lambda's
    // capture would be allocated for every watch at every cycle.
    private static bool Noted(List<(BreakpointState Breakpoint, string Description)> hits, BreakpointState breakpoint)
    {
        foreach ((BreakpointState noted, _) in hits)
        {
            if (noted == breakpoint) { return true; }
        }

        return false;
    }

    // Stops for the data breakpoints the instruction that just finished hit, if their conditions and hit counts say
    // to. Returns false when it stops. The CPU that ran the instruction evaluates their conditions and messages and
    // owns the stop, though the instruction may have handed the bus to the other CPU.
    private bool DataStop(IDebugProcessor cpu)
    {
        List<(BreakpointState Breakpoint, string Description)> hits =
            cpu is IBusTakingProcessor taker ? CoprocessorHits(cpu, taker) : _dataHits;

        if (hits.Count == 0) { return true; }
        List<BreakpointState> stops = [];
        string? description = null;
        _triggering = cpu;
        try
        {
            foreach ((BreakpointState state, string seen) in hits)
            {
                if (!Triggers(state, seen, out string? error)) { continue; }
                stops.Add(state);
                description ??= error ?? seen;
            }
        }
        finally
        {
            _triggering = null;
        }

        hits.Clear();
        if (stops.Count == 0) { return true; }
        Stopped("data breakpoint", [.. stops.Select(state => state.Id)], description, threadId: ThreadOf(cpu));
        _unchecked = true;
        return false;
    }

    // Stops for the data breakpoints a CPU's instruction hit, as DataStop does, at once when no CPU has any.
    private bool HitsStop(IDebugProcessor cpu) =>
        (_dataHits.Count == 0 && _coprocessorDataHits.Count == 0) || DataStop(cpu);

    // Notes the data breakpoints a Z80 T-state hits, in its own addresses or, through the card, the Apple's, for when
    // its instruction finishes. The count of finished instructions is read after the T-state's boundary has counted,
    // so a hit on an instruction's last T-state is stamped with the count after it: CoprocessorDataStop waits for the
    // next instruction to end, and that hit stops instead where the Z80's own Execute returns at the boundary
    // (instruction && cpu.IsInstructionBoundary). Moving that return, or this read, breaks it.
    private void WatchCoprocessor(IDebugProcessor processor, IBusTakingProcessor taker)
    {
        List<(BreakpointState Breakpoint, string Description)> hits = CoprocessorHits(processor, taker);
        bool first = hits.Count == 0;
        Watch(processor.LastCycle, taker.OwnLastCycle, hits, taker);
        if (!first || hits.Count == 0) { return; }
        _coprocessorHitsOf = processor;
        _coprocessorHitsAfter = taker.Instructions;
        _coprocessorHitsRestarts = taker.Restarts;
    }

    // The data breakpoints the Z80's current instruction has hit: none once a reset has started it from zero since,
    // or for another card.
    private List<(BreakpointState Breakpoint, string Description)> CoprocessorHits(IDebugProcessor processor, IBusTakingProcessor taker)
    {
        if (!ReferenceEquals(processor, _coprocessorHitsOf) || taker.Restarts != _coprocessorHitsRestarts)
        {
            _coprocessorDataHits.Clear();
        }

        return _coprocessorDataHits;
    }

    // Stops for the data breakpoints the Z80's instruction hit once it has finished, whichever CPU's steps ran its end;
    // they are dropped if a reset or the card's replacement abandoned it. Returns false when it stops.
    private bool CoprocessorDataStop()
    {
        if (_coprocessorDataHits.Count == 0) { return true; }
        if (_coprocessorHitsOf is not { } processor || processor is not IBusTakingProcessor taker || !IsCoprocessor(processor))
        {
            _coprocessorDataHits.Clear();
            return true;
        }

        return CoprocessorHits(processor, taker).Count == 0 || taker.Instructions == _coprocessorHitsAfter || DataStop(processor);
    }

    // The CPU a breakpoint's condition and message are evaluated on: the one data breakpoints are being applied for,
    // else the one with the bus.
    private IDebugProcessor? _triggering;

    private IDebugProcessor TriggeringCpu => _triggering ?? Cpu;

    /// <summary>
    ///  Applies a breakpoint's condition, hit count and log message where it is reached.
    /// </summary>
    /// <param name="state">The breakpoint.</param>
    /// <param name="access">What a data breakpoint saw, for its log message.</param>
    /// <param name="error">Why the condition could not be evaluated, which stops.</param>
    /// <returns>Whether it stops.</returns>
    private bool Triggers(BreakpointState state, string? access, out string? error)
    {
        error = null;
        if (state.Condition is { } condition)
        {
            try
            {
                state.ConditionTokens ??= ExpressionEvaluator.Tokenize(condition);
                ExpressionEvaluator evaluator = new(
                    Target,
                    TriggeringCpu,
                    _debug,
                    state.ConditionTokens,
                    locals: () => LocalsAt(TriggeringCpu));


                if (evaluator.Evaluate() == 0) { return false; }
            }
            catch (Exception exception) when (IsEvaluationError(exception))
            {
                error = $"The breakpoint condition '{condition}' failed: {exception.Message}";
                state.Hits++;
                return true;
            }
        }

        state.Hits++;
        if (state.HitTest is { } test && !test.Matches(state.Hits)) { return false; }
        if (state.LogMessage is not { } message) { return true; }
        string text = access is null ? Interpolate(message) : $"{Interpolate(message)} ({access})";
        // A source breakpoint's message links to its line; the others have no line to link to.
        JsonObject output = new JsonObject { ["category"] = "console", ["output"] = $"{text}\n" };
        if (state.Line is { } line)
        {
            output["source"] = new JsonObject { ["name"] = Path.GetFileName(line.Path), ["path"] = line.Path };
            output["line"] = line.Line;
        }

        Log(output);
        return false;
    }

    /// <summary>
    ///  Writes a logpoint's line, unless logpoints have written their limit in the last second; the lines dropped
    ///  are counted, and reported when the next second starts or the machine stops.
    /// </summary>
    private void Log(JsonObject output)
    {
        long now = Stopwatch.GetTimestamp();
        if (Stopwatch.GetElapsedTime(_logWindow, now).TotalSeconds >= 1)
        {
            ReportDropped();
            _logWindow = now;
            _logged = 0;
        }

        if (_logpointLimit != 0 && _logged >= _logpointLimit)
        {
            _dropped++;
            return;
        }

        _logged++;
        Notify("output", output);
    }

    // Reports dropped logpoint lines once their second has passed, for a running machine that logs no more.
    private void FlushLog()
    {
        if (_dropped != 0 && Stopwatch.GetElapsedTime(_logWindow).TotalSeconds >= 1) { ReportDropped(); }
    }

    // Reports the logpoint lines the limit dropped, if any.
    private void ReportDropped()
    {
        if (_dropped == 0) { return; }
        string lines = _dropped == 1 ? "1 logpoint line" : $"{_dropped} logpoint lines";
        Notify("output", new JsonObject
        {
            ["category"] = "important",
            ["output"] = $"Retrocore dropped {lines}: logpoints write at most {_logpointLimit} a second. Set "
                + "logpointLimit in the launch configuration to change it, or 0 for no limit.\n"
        });

        _dropped = 0;
    }

    /// <summary>
    ///  Fills a log message's <c>{expression}</c> placeholders, with <c>{{</c> and <c>}}</c> for braces. A value
    ///  shows as hex like <c>$1F</c>; <c>{expression,d}</c> shows decimal, <c>,x</c> bare hex, <c>,b</c> binary
    ///  and <c>,c</c> the ASCII character. <c>{sos}</c> describes the SOS call about to be made, such as
    ///  <c>OPEN ".CONSOLE"</c>, and on the Apple IIgs <c>{tool}</c> and <c>{gsos}</c> a Toolbox or GS/OS call.
    ///  On the Macintosh <c>{trap}</c> describes a trap's, such as <c>GetResource 'CODE' 1</c>, and on the Atari ST
    ///  <c>{gemdos}</c>, <c>{bios}</c>, <c>{xbios}</c>, <c>{aes}</c>, <c>{vdi}</c> and <c>{linea}</c> a TOS call.
    /// </summary>
    /// <param name="message">The log message.</param>
    /// <returns>The text.</returns>
    private string Interpolate(string message)
    {
        using ValueStringBuilder text = new(stackalloc char[256]);
        for (int index = 0; index < message.Length; index++)
        {
            char character = message[index];
            if (character is '{' or '}' && index + 1 < message.Length && message[index + 1] == character)
            {
                text.Append(character);
                index++;
                continue;
            }

            int end = character == '{' ? message.IndexOf('}', index + 1) : -1;
            if (end < 0)
            {
                text.Append(character);
                continue;
            }

            text.Append(Placeholder(message[(index + 1)..end]));
            index = end;
        }

        return text.ToString();
    }

    private string Placeholder(string placeholder)
    {
        if (CallSet(placeholder.Trim()) is { } set)
        {
            IDebugProcessor cpu = Target.Processor;
            uint pc = cpu.ProgramCounter;
            return cpu.SystemCall(pc) is { } call && call.Set == set && cpu.DescribeSystemCall(pc) is { } description
                ? description
                : $"{{{set.Id}: no {set.Title} call is made here}}";
        }

        int comma = placeholder.LastIndexOf(',');
        string format = comma < 0 ? "" : placeholder[(comma + 1)..].Trim().ToLowerInvariant();
        if (format is not ("d" or "x" or "b" or "c")) { format = ""; }
        string expression = format.Length == 0 ? placeholder : placeholder[..comma];
        try
        {
            // The CPU that reached the logpoint, as its condition uses: a Z80 logpoint's {A} is the Z80's.
            ExpressionEvaluator evaluator = new(
                Target,
                TriggeringCpu,
                _debug,
                expression,
                locals: () => LocalsAt(TriggeringCpu));

            long value = evaluator.Evaluate();
            return format switch
            {
                "d" => value.ToString(CultureInfo.InvariantCulture),
                "x" => value.ToString("X", CultureInfo.InvariantCulture),
                "b" => $"%{Convert.ToString(value, toBase: 2)}",
                "c" => ((char)(value & 0x7F)).ToString(),
                _ => $"${value:X}"
            };
        }
        catch (Exception exception) when (IsEvaluationError(exception))
        {
            return $"{{{expression.Trim()}: {exception.Message}}}";
        }
    }

    private long Evaluate(string expression, Func<IReadOnlyList<DebugLocal>>? locals = null) =>
        new ExpressionEvaluator(Target, Target.Processor, _debug, expression, locals: locals).Evaluate();

    private static bool IsEvaluationError(Exception exception) =>
        exception is FormatException or OverflowException or DivideByZeroException or ArgumentException;

    [GeneratedRegex(@"^(?:(?<kind>mem|port)|bank:(?<bank>[a-zA-Z][a-zA-Z0-9]*)):(?<start>[0-9A-F]{1,6}):(?<length>\d{1,8})$")]
    private static partial Regex DataId();

    [GeneratedRegex(@"^port\s+(.+)$", RegexOptions.IgnoreCase)]
    private static partial Regex PortExpression();

    [GeneratedRegex(@"^scanline\s+(?:(?<vbl>vbl)|(?<scanline>\d{1,3})(?::(?<column>\d{1,2}))?)$",
        RegexOptions.IgnoreCase)]
    private static partial Regex ScanlineBreakpoint();

    [GeneratedRegex(@"^(?<set>sos|tool|gsos|trap|gemdos|bios|xbios|aes|vdi|linea)(?:\s+(?<call>.+))?$",
        RegexOptions.IgnoreCase)]
    private static partial Regex SystemCallBreakpoint();

    // How many bytes a memory expression reads: a byte, a word for .w or a long for .l.
    private static int ReadLength(Match read) => read.Groups[2].Value switch { ".w" => 2, ".l" => 4, _ => 1 };

    [GeneratedRegex(@"^\[(.+)\](\.[wl])?$")]
    private static partial Regex MemoryExpression();
}
