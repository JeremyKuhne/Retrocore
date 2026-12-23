// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Pascal;
using System.Diagnostics;
using System.Globalization;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;

namespace Retrocore.Debug;

// The Pascal thread: the p-machine's procedures, breakpoints on p-code and steps, beside the CPU's.
//
// The run looks at the p-machine only at its interpreter's fetch of each p-code, and only once the interpreter has
// been found in memory. Frames come from the mark stack, as it was at the last fetch.
internal sealed partial class DebugSession
{
    private const int PascalThread = 3;
    private const int PascalFrameBase = 40000;
    private const int PascalReferences = 2_000_000;
    private const int PascalScopes = 4;
    private const int PascalLocalsScope = 1;
    private const int PascalGlobalsScope = 2;
    private const int PascalRegistersScope = 3;
    private const string NoPascal =
        "Only the Apple II, the Apple III and a TI-99/4A with the P-Code card run UCSD Pascal.";

    // Pascal breakpoints, such as pascal HELLO.2+$5: a segment named or numbered, a procedure, and an offset.
    private readonly List<(PascalBreakpoint Where, BreakpointState State)> _pascalBreakpoints = [];
    private PascalGoal? _pascalGoal;
    private IReadOnlyList<PascalFrame>? _pascalFrames;
    private long _pascalScanned;
    private bool _pascalAnnounced;

    // UCSD Pascal's p-machine on a machine that can run it, or null. Cached per launched target so per-instruction
    // boundary checks avoid scanning Runtimes.
    private PascalRuntime? Pascal
    {
        get
        {
            if (!ReferenceEquals(_runtimesTarget, _target)) { RefreshRuntimes(); }
            return _cachedPascalRuntime;
        }
    }

    private bool HasPascalThread => Pascal?.Active == true;

    private bool OnPascal(JsonObject args) => args.Int("threadId") == PascalThread && _target is not null && HasPascalThread;

    // Looks for the interpreter about once a second until it is found, and tells VS Code of the thread then. Once
    // something else replaces the interpreter, the thread ends, and a step on it is given up.
    private void ScanPascal()
    {
        if (Pascal is not { } pascal) { return; }
        if (!pascal.Active && Stopwatch.GetElapsedTime(_pascalScanned).TotalSeconds < 1) { return; }
        _pascalScanned = Stopwatch.GetTimestamp();
        bool known = pascal.Scan();
        if (known) { RefreshPascalSources(); }
        if (known == _pascalAnnounced) { return; }

        _pascalAnnounced = known;
        _pascalFrames = null;
        Notify("thread", new JsonObject { ["reason"] = known ? "started" : "exited", ["threadId"] = PascalThread });
        if (!known && _pascalGoal is not null)
        {
            _pascalGoal = null;
            Notify("output", new JsonObject
            {
                ["category"] = "console",
                ["output"] = $"{pascal.Name}'s interpreter is no longer in memory, so the Pascal thread's step ended.\n"
            });
        }
    }

    // Starts a launch with no Pascal thread, step or frames from the one before.
    private void ForgetPascal()
    {
        _pascalGoal = null;
        _pascalFrames = null;
        _pascalAnnounced = false;
        _pascalScanned = 0;
    }

    // Notes the p-machine's registers at each fetch, for the Pascal thread's frames.
    private void ObservePascal(ushort pc)
    {
        if (Pascal is { } pascal && pascal.AtFetch(pc)) { pascal.ObserveFetch(); }
    }

    /// <summary>
    ///  Checks the p-machine at its fetch of a p-code: a step's end, or a Pascal breakpoint.
    /// </summary>
    /// <param name="pc">The instruction's address.</param>
    /// <returns>Whether the run stopped.</returns>
    private bool PascalStops(ushort pc)
    {
        if ((_pascalBreakpoints.Count == 0 && _pascalGoal is null) || Pascal is not { } pascal) { return false; }
        if (_pascalGoal is { Step: PascalStep.Pause } pause && Target.CycleCount >= pause.Deadline)
        {
            Stopped("pause", description: "The p-machine ran no p-code.", threadId: PascalThread);
            return true;
        }

        if (!pascal.AtFetch(pc) || pascal.ObserveFetch() is not { } top) { return false; }
        if (_pascalGoal is { } goal)
        {
            // MSCWs are made below their callers', so a higher MP is a caller.
            bool done = goal.Step switch
            {
                PascalStep.Over => top.Mark.Address > goal.Mark || (top.Mark.Address == goal.Mark && goal.LeftLine(top)),
                PascalStep.Into => top.Mark.Address != goal.Mark || goal.LeftLine(top),
                PascalStep.Out => top.Mark.Address > goal.Mark,
                _ => true
            };

            if (done)
            {
                Stopped(goal.Step == PascalStep.Pause ? "pause" : "step", threadId: PascalThread);
                return true;
            }
        }

        List<BreakpointState> stops = [];
        string? description = null;
        foreach ((PascalBreakpoint where, BreakpointState state) in _pascalBreakpoints)
        {
            if (!where.Matches(top, pascal) || !Triggers(state, access: null, out string? error)) { continue; }
            stops.Add(state);
            description ??= error ?? $"{pascal.Describe(top)}+${top.Offset:X4}";
        }

        if (stops.Count == 0) { return false; }
        Stopped(stops[0].Kind, [.. stops.Select(state => state.Id)], description, threadId: PascalThread);
        return true;
    }

    // A step by line where the procedure's listing is known, unless the Disassembly view steps by instruction; by
    // p-code otherwise.
    private void StepPascal(PascalStep step, bool instruction = false)
    {
        ushort mark = Pascal?.Mark?.Address ?? 0;
        (PascalListing Listing, PascalListingLine Line, string? Path)? place =
            instruction || step is PascalStep.Pause or PascalStep.Out || PascalFrames() is not [PascalFrame top, ..] ? null : PascalPlace(top);

        int start = 0;
        if (place is { } at && Pascal is { } pascal)
        {
            start = at.Listing.SegmentName(at.Line.Segment) is { } named
                ? pascal.FirstPcode(PascalListing.CodeName(named), at.Line)
                : at.Line.Offset;
        }

        _pascalGoal = new PascalGoal(
            step,
            mark,
            Target.CycleCount + 2_000_000,
            place?.Listing,
            place?.Line,
            start,
            place is null ? (ushort)0 : PascalFrames()[0].Environment);

        if (step == PascalStep.Pause) { return; }
        Continue();
    }

    // A Pascal breakpoint, pascal HELLO.2 or pascal 1.2+$12, stops before the p-code at that offset of the procedure.
    private void BindPascal(BreakpointState state, Match match)
    {
        string segment = match.Groups["segment"].Value;
        int procedure = int.Parse(match.Groups["procedure"].Value, CultureInfo.InvariantCulture);
        string offsetText = match.Groups["offset"].Success ? match.Groups["offset"].Value : "0";
        int offset = offsetText.StartsWith('$')
            ? int.Parse(offsetText.AsSpan(1), NumberStyles.HexNumber, CultureInfo.InvariantCulture)
            : int.Parse(offsetText, CultureInfo.InvariantCulture);

        bool numbered = int.TryParse(segment, NumberStyles.None, CultureInfo.InvariantCulture, out int number);
        PascalBreakpoint where = new(numbered ? null : segment, numbered ? number : null, procedure, offset);

        if (_target is null)
        {
            state.Problem ??= "Binds when the machine launches.";
        }
        else if (Pascal is not { } pascal)
        {
            state.Problem ??= NoPascal;
        }
        else if (numbered && !pascal.NumbersSegments)
        {
            state.Problem ??= $"{pascal.Name} numbers a program's segments its own way: "
                + $"name the segment, as in pascal FILER.{procedure}.";
        }

        if (state.Problem is null) { _pascalBreakpoints.Add((where, state)); }
        state.Location = $"pascal {segment}.{procedure}{(offset == 0 ? "" : $"+${offset:X4}")} (p-code)";
        state.Response = new JsonObject { ["id"] = state.Id, ["verified"] = state.Problem is null };
    }

    private IReadOnlyList<PascalFrame> PascalFrames() => _pascalFrames ??= Pascal?.Frames() ?? [];

    private JsonObject PascalStackTrace()
    {
        List<JsonNode?> frames = [];
        IReadOnlyList<PascalFrame> stack = PascalFrames();
        if (stack.Count == 0 || Pascal is not { } pascal)
        {
            frames.Add(new JsonObject
            {
                ["id"] = PascalFrameBase, ["name"] = "Pascal: not running", ["line"] = 0, ["column"] = 0
            });
        }
        else
        {
            for (int index = 0; index < stack.Count; index++)
            {
                PascalFrame frame = stack[index];
                string name = pascal.Describe(frame)
                    + (frame.InMemory ? $"+${frame.Offset:X4}" : " (its segment is not in memory)");

                (PascalListing Listing, PascalListingLine Line, string? Path)? place = PascalPlace(frame);
                if (place?.Listing.ProcedureName(place.Value.Line.Segment, frame.Procedure) is { } procedure)
                {
                    name = $"{procedure} ({name})";
                }

                if (index == 0 && pascal.Instruction(frame) is { } instruction) { name += $": {instruction}"; }
                if (place is { Path: null } unsourced) { name += $" (line {unsourced.Line.Line})"; }
                JsonObject entry = new()
                {
                    ["id"] = PascalFrameBase + index,
                    ["name"] = name,
                    ["line"] = place is { Path: not null } sourced ? sourced.Line.Line : 0,
                    ["column"] = place is { Path: not null } ? 1 : 0,
                    ["presentationHint"] = index == 0 ? "normal" : "subtle"
                };

                if (place is { Path: { } path })
                {
                    entry["source"] = new JsonObject { ["name"] = Path.GetFileName(path), ["path"] = path };
                }

                frames.Add(entry);
            }
        }

        return new JsonObject { ["stackFrames"] = frames.ToJsonArray(), ["totalFrames"] = frames.Count };
    }

    private JsonObject PascalScopesOf(int frameId)
    {
        int index = frameId - PascalFrameBase;
        IReadOnlyList<PascalFrame> stack = PascalFrames();
        List<JsonNode?> scopes = [];
        if ((uint)index < (uint)stack.Count)
        {
            int reference = PascalReferences + (index * PascalScopes);
            scopes.Add(Scope("Locals", reference + PascalLocalsScope, stack[index].Words));
            if (Globals(stack[index]) is { } globals)
            {
                scopes.Add(Scope("Globals", reference + PascalGlobalsScope, globals.Words));
            }

            if (index == 0 && Pascal?.NamedRegisters is { Count: > 0 } registers)
            {
                scopes.Add(Scope("P-machine", reference + PascalRegistersScope, registers.Count));
            }
        }

        return new JsonObject { ["scopes"] = scopes.ToJsonArray() };

        static JsonObject Scope(string name, int reference, int count) => new()
        {
            ["name"] = name,
            ["variablesReference"] = reference,
            ["namedVariables"] = count,
            ["expensive"] = false
        };
    }

    private JsonObject PascalVariablesOf(int reference)
    {
        int index = (reference - PascalReferences) / PascalScopes;
        int scope = (reference - PascalReferences) % PascalScopes;
        IReadOnlyList<PascalFrame> stack = PascalFrames();
        List<JsonNode?> variables = [];
        if ((uint)index < (uint)stack.Count && Pascal is { } pascal)
        {
            if (scope == PascalRegistersScope)
            {
                foreach ((string name, PascalPointer pointer) in pascal.NamedRegisters)
                {
                    variables.Add(new JsonObject
                    {
                        ["name"] = name,
                        ["value"] = pascal.Format(pointer),
                        ["variablesReference"] = 0,
                        ["memoryReference"] = PascalReference(pointer)
                    });
                }
            }
            else if ((scope == PascalLocalsScope ? stack[index] : Globals(stack[index])) is { } frame)
            {
                // The listing names what it declares; the words it does not cover keep their numbers.
                IReadOnlyList<PascalVariable> named = PascalNames(frame, scope == PascalGlobalsScope ? stack[index] : null);
                foreach (PascalVariable variable in named.Where(variable => variable.IsArgument || variable.Word <= frame.Words))
                {
                    PascalPointer at = PascalVariableAt(pascal, frame, variable);
                    variables.Add(new JsonObject
                    {
                        ["name"] = variable.Name,
                        ["value"] = PascalValue(pascal, at, variable),
                        ["type"] = variable.Type,
                        ["variablesReference"] = 0,
                        ["memoryReference"] = PascalReference(at)
                    });
                }

                for (int number = 1; number <= Math.Min(frame.Words, 512); number++)
                {
                    if (named.Any(variable => number >= frame.NumberOf(variable)
                        && number < frame.NumberOf(variable) + Math.Max(variable.Words, 1)))
                    {
                        continue;
                    }

                    PascalPointer at = frame.Local(number);
                    ushort value = pascal.Word(at);
                    variables.Add(new JsonObject
                    {
                        ["name"] = number.ToString(CultureInfo.InvariantCulture),
                        ["value"] = $"{(short)value} (${value:X4})",
                        ["variablesReference"] = 0,
                        ["memoryReference"] = PascalReference(at)
                    });
                }
            }
        }

        return new JsonObject { ["variables"] = variables.ToJsonArray() };
    }

    // Where a Pascal pointer is, for the memory view: in the bank its p-machine names, in memory as the CPU maps it, or
    // nowhere the view has.
    private string? PascalReference(PascalPointer pointer)
    {
        if (Pascal?.TryGetBank(pointer, out string? bank) != true) { return null; }
        if (bank is not null && Target.Banks.FirstOrDefault(candidate => candidate.Name == bank) is { } named)
        {
            return Reference(named, pointer.Address);
        }

        return pointer.Bank == 0 ? Reference(bank: null, pointer.Address) : null;
    }

    // A variable's value as its declared type shows it: an integer, a character, a boolean, a string, or words.
    private static string PascalValue(PascalRuntime pascal, PascalPointer at, PascalVariable variable)
    {
        string type = variable.Type.ToUpperInvariant().Replace(" ", "", StringComparison.Ordinal);
        ushort word = pascal.Word(at);
        int size = variable.ValueWords;
        if (PascalListing.IsOrdinal(variable.Type))
        {
            return ((short)word).ToString(CultureInfo.InvariantCulture);
        }

        if (type == "BOOLEAN") { return (word & 1) != 0 ? "TRUE" : "FALSE"; }
        if (type == "CHAR")
        {
            char character = (char)(word & 0x7F);
            return character is >= ' ' and < (char)0x7F ? $"'{character}' ({word & 0xFF})" : $"CHR({word & 0xFF})";
        }

        if (type.StartsWith("STRING", StringComparison.Ordinal) && size > 0)
        {
            int length = Math.Min(pascal.Memory.Read(at.Address, at.Bank), (size * 2) - 1);
            char[] text = new char[length];
            for (int index = 0; index < length; index++)
            {
                char character = (char)(pascal.Memory.Read((ushort)(at.Address + 1 + index), at.Bank) & 0x7F);
                text[index] = character is >= ' ' and < (char)0x7F ? character : '?';
            }

            return $"'{new string(text).Replace("'", "''", StringComparison.Ordinal)}'";
        }

        int words = Math.Clamp(size, 1, 4);
        return string.Join(' ', Enumerable.Range(0, words).Select(index => $"${pascal.Word(at.Plus(index * 2)):X4}"));
    }

    // Where a variable is: its word in the frame, or for a VAR parameter the address that word holds, in the frame's
    // banks on the Apple III.
    private static PascalPointer PascalVariableAt(PascalRuntime? pascal, PascalFrame frame, PascalVariable variable)
    {
        PascalPointer slot = frame.Local(frame.NumberOf(variable));
        return variable.Reference && pascal is not null ? new PascalPointer(pascal.Word(slot), slot.Bank) : slot;
    }

    // A variable a Pascal frame's listing names, and where it is: in the frame, or in the program's globals.
    private (PascalVariable Variable, PascalPointer At)? PascalVariableNamed(int frameId, string name)
    {
        IReadOnlyList<PascalFrame> stack = PascalFrames();
        int index = frameId - PascalFrameBase;
        if ((uint)index >= (uint)stack.Count) { return null; }

        PascalFrame user = stack[index];
        foreach ((PascalFrame? frame, PascalFrame? of) in ((PascalFrame?, PascalFrame?)[])[(user, null), (Globals(user), user)])
        {
            if (frame is not null
                && PascalNames(frame, of).FirstOrDefault(variable => string.Equals(variable.Name, name, StringComparison.OrdinalIgnoreCase)) is { } variable)
            {
                return (variable, PascalVariableAt(Pascal, frame, variable));
            }
        }

        return null;
    }

    // The frame whose locals are a frame's globals.
    private PascalFrame? Globals(PascalFrame frame) => Pascal?.Globals(frame, PascalFrames());

    [GeneratedRegex(@"^pascal\s+(?<segment>[A-Za-z_][A-Za-z0-9_]*|\d+)\.(?<procedure>\d+)(?:\s*\+\s*(?<offset>\$[0-9A-Fa-f]+|\d+))?$", RegexOptions.IgnoreCase)]
    private static partial Regex PascalBreakpointName();
}
