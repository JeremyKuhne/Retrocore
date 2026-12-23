// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Isa;
using Retrocore.Machines;
using System.Buffers;
using System.Numerics;

namespace Retrocore.Assembler;

/// <summary>
///  Follows one routine's code in a flat 16-bit address space to find which of its caller's registers and flags it
///  keeps, from instruction effects and the summaries of the routines it calls.
/// </summary>
/// <remarks>
///  <para>
///   Each register and flag holds, at each instruction, its value at entry, a value an instruction surely
///   changed, or an unknown one, as after a call the analysis could not follow. Pushes save values on a model of
///   the stack and pulls restore them; a store of a register to a fixed address and a load from it do the same.
///   So does a copy from one register to another, where the effects lines give one. A call takes the callee's
///   summary, and so does a branch, jump or fall-through to the start of a routine with a contract, a tail call,
///   which then returns.
///  </para>
///  <para>
///   A path the analysis cannot follow, such as an indirect jump, a return through pushed data, a change of the
///   stack pointer, or a repeat with unknown iteration count, ends there, and the summary says it is incomplete.
///  </para>
/// </remarks>
internal sealed class AnalysisRoutineEngine
{
    // Slots: registers by bit, then flags at FlagSlot plus their bit.
    private const int FlagSlot = 32;
    private const int SlotCount = AnalysisRoutineState.SlotCount;

    // A slot's value: >= 0, the entry value of that slot; from -2 down to ChangedLimit, surely changed by the
    // instruction at -(value + 2), and ChangedSomewhere where paths changed it at different places; below
    // ChangedLimit, unknown since the instruction at -(value + 2 + UnknownOffset), as after a call.
    private const int ChangedSomewhere = -1;
    private const int ChangedLimit = -0x10001;
    private const int UnknownOffset = 0x10000;
    private const int UnknownSomewhere = int.MinValue;

    private const int MaximumSteps = 200_000;

    // The most unknown bits an instruction is run for every value of, and the most bytes of memory it may read.
    private const int MaximumUnknownBits = 12;
    private const int MaximumReads = 4;

    private readonly InstructionSet _set;
    private readonly byte[] _memory;
    private readonly bool[] _defined;
    private readonly bool[]? _foreignCode;
    private readonly Func<ushort, AnalysisRoutineSummary?> _callee;
    private readonly Func<ushort, AnalysisRoutineSummary?> _routineAt;
    private readonly uint _leaves;
    private readonly uint _stackRegisters;
    private readonly int _flagsRegister;
    private readonly int _programCounter;
    private readonly bool _bigEndian;
    private readonly byte _allFlags;
    private readonly AnalysisEvaluator? _evaluator;
    private readonly int[] _registers;
    private readonly int[] _first;
    private readonly int[] _varying;
    private readonly int[] _widths;
    private readonly MemoryMap? _map;
    private readonly bool[]? _data;
    private readonly bool[]? _patched;
    private readonly bool[] _fixedForms;
    private readonly int[] _spans;
    private readonly int _directPage;
    private readonly Func<ushort, int> _knownByte;
    private AnalysisRoutineState? _evaluating;
    private bool? _hasWritableDefinedBytes;

    /// <summary>
    ///  Creates an engine over a 64 KiB image.
    /// </summary>
    /// <param name="set">The instruction set, whose description has effects.</param>
    /// <param name="memory">The image, 65,536 bytes.</param>
    /// <param name="defined">Which of its bytes the source assembles.</param>
    /// <param name="callee">
    ///  The summary of what a call to an address does, documented or analyzed, or null when it is not known, so
    ///  the call makes everything unknown.
    /// </param>
    /// <param name="routineAt">
    ///  The summary of the routine with a contract that starts at an address, or null; a branch, jump or
    ///  fall-through there is a tail call.
    /// </param>
    /// <param name="evaluator">
    ///  Runs an instruction whose inputs are known on the CPU's core, for the values it leaves; null to follow no
    ///  constants but those the effects lines give.
    /// </param>
    /// <param name="map">
    ///  What kind of memory each address is in the state the program runs in, or null when it is not known: then a
    ///  store and a load at a fixed address keep where a value came from, but no bits of it.
    /// </param>
    /// <param name="data">
    ///  Which bytes of the image the source assembles as data; only those of ROM read as constants. Null for none.
    /// </param>
    /// <param name="patched">
    ///  Which bytes of the image a store may change, as code that patches another's operand or opcode does; the
    ///  analysis does not follow code with such a byte. Null for none.
    /// </param>
    /// <param name="foreignCode">Which bytes belong to instructions for another CPU; null for none.</param>
    internal AnalysisRoutineEngine(
        InstructionSet set,
        byte[] memory,
        bool[] defined,
        Func<ushort, AnalysisRoutineSummary?> callee,
        Func<ushort, AnalysisRoutineSummary?> routineAt,
        AnalysisEvaluator? evaluator = null,
        MemoryMap? map = null,
        bool[]? data = null,
        bool[]? patched = null,
        bool[]? foreignCode = null)
    {
        _data = data;
        _patched = patched;
        _foreignCode = foreignCode;
        _fixedForms = FixedForms(set.Description);
        _spans = Spans(set.Description);
        _evaluator = evaluator;
        _map = map;
        _knownByte = KnownByte;
        _directPage = Bit(set.Description, "DP");
        _registers = new int[set.Description.EffectRegisters.Count];
        _first = new int[_registers.Length];
        _varying = new int[_registers.Length];

        // Each slot's bits: a register's width, 8 for a part the registers line lacks, and 1 for a flag.
        _widths = new int[SlotCount];
        for (int bit = 0; bit < set.Description.EffectRegisters.Count; bit++)
        {
            _widths[bit] = (int)((1L << set.EffectRegisterWidth(bit)) - 1);
        }

        for (int bit = 0; bit < 8; bit++) { _widths[FlagSlot + bit] = 1; }
        _set = set;
        _memory = memory;
        _defined = defined;
        _callee = callee;
        _routineAt = routineAt;
        IsaDescription description = set.Description;
        _flagsRegister = description.Flags.Count == 0 ? -1 : Bit(description, description.Flags[0].Register);
        _programCounter = Bit(description, "PC");
        _bigEndian = set.Endianness == Endianness.Big;
        foreach (IsaFlag flag in description.Flags) { _allFlags |= (byte)(1 << flag.Bit); }
        for (int bit = 0; bit < description.EffectRegisters.Count; bit++)
        {
            bool leaf = description.RegisterMask(description.EffectRegisters[bit]) == 1u << bit;
            if (leaf && bit != _flagsRegister && bit != _programCounter) { _leaves |= 1u << bit; }
        }

        _stackRegisters = StackRegisters(set);
    }

    /// <summary>
    ///  Gets the registers the engine follows, as bits: those without parts, but PC and the flags register, whose
    ///  flags it follows one by one.
    /// </summary>
    internal uint Registers => _leaves;

    /// <summary>
    ///  Gets the flags the engine follows, as bits of the flags register.
    /// </summary>
    internal byte Flags => _allFlags;

    /// <summary>
    ///  Gets the stack pointers calls and returns use, as bits.
    /// </summary>
    /// <param name="set">The instruction set.</param>
    /// <returns>The registers.</returns>
    internal static uint StackRegisters(InstructionSet set)
    {
        uint stacks = 0;
        for (int encoding = 0; encoding < set.Encodings.Count; encoding++)
        {
            if (set.Effects(encoding).StackRegister is int stack and >= 0
                && set.Flow(encoding) is InstructionFlow.Return or InstructionFlow.Call)
            {
                stacks |= 1u << stack;
            }
        }

        return stacks;
    }

    /// <summary>
    ///  Gets or sets what is told of each direct call an analysis follows: the call's address, its target and the
    ///  state there, which the observer must copy to keep.
    /// </summary>
    internal Action<ushort, ushort, AnalysisRoutineState>? CallObserver { get; set; }

    /// <summary>
    ///  Gets or sets what stops an analysis, checked every few thousand steps, as a long routine's may take a while.
    /// </summary>
    internal CancellationToken Cancellation { get; set; }

    /// <summary>
    ///  Analyzes the routine that starts at an address.
    /// </summary>
    /// <param name="entry">The routine's start.</param>
    /// <param name="own">
    ///  Other addresses of the same routine, its <c>Entry:</c> labels, which are no tail calls.
    /// </param>
    /// <param name="caller">
    ///  The state at a call to the routine, whose known bits of registers and flags the routine starts with, as a
    ///  caller's constant in A; null to start with nothing known.
    /// </param>
    /// <returns>The summary.</returns>
    internal AnalysisRoutineSummary Analyze(ushort entry, IReadOnlySet<ushort>? own = null, AnalysisRoutineState? caller = null)
    {
        Dictionary<ushort, AnalysisRoutineState> states = [];
        Queue<ushort> work = new();
        AnalysisRoutineState start = new();
        for (int slot = 0; slot < SlotCount; slot++)
        {
            // Each value is still its entry value, so what keeps it is kept; a caller's known bits come with it, but
            // not a stack pointer's, which the call itself moves.
            AnalysisValue value = AnalysisValue.Of(slot);
            bool stack = slot < FlagSlot && (_stackRegisters & (1u << slot)) != 0;
            AnalysisValue given = stack ? value : caller?.Slots[slot] ?? value;
            start.Slots[slot] = value.WithBits(given.Known & _widths[slot], given.Bits);
        }

        states[entry] = start;
        work.Enqueue(entry);
        AnalysisRoutineState? exit = null;
        string? incomplete = null;
        ushort incompleteAt = 0;
        bool changesCallerStack = false;
        bool unboundedStackEffect = false;
        bool breaks = false;
        int steps = 0;
        HashSet<ushort>? indexedWriteTargets = null;

        // Each conditional instruction's outcomes over every visit: bit 0 not taken, bit 1 taken.
        Dictionary<ushort, int> outcomes = [];

        while (work.TryDequeue(out ushort pc))
        {
            if ((steps & 0xFFF) == 0) { Cancellation.ThrowIfCancellationRequested(); }
            if (++steps > MaximumSteps)
            {
                Stop("the routine is too long to follow", pc);
                break;
            }

            AnalysisRoutineState state = states[pc].Copy();
            if (!TryDecode(pc, out DisassembledInstruction instruction, out bool needsMode))
            {
                if (needsMode)
                {
                    Stop("an instruction's size depends on unavailable CPU mode", pc, unboundedStack: true);
                }
                else
                {
                    Stop(_foreignCode?[pc] == true
                        ? "it enters code for another CPU" : "it runs into bytes the source does not assemble", pc);
                }

                continue;
            }

            // Code a store changes is not the code assembled: neither its effects nor where it goes are known.
            if (Patched(pc, instruction.Size))
            {
                Stop("it runs code that a store changes", pc);
                continue;
            }

            Step(state, instruction, pc);
        }

        // An unfollowed path can also change the caller's code unless every assembled byte is read-only.
        bool mayChangeCode = IsM6800Family(_set) && incomplete is not null && HasWritableDefinedBytes();
        return Summarize(exit, incomplete, incompleteAt, changesCallerStack) with
        {
            UnboundedStackEffect = unboundedStackEffect,
            Breaks = breaks,
            Conditions = outcomes,
            Visited = new HashSet<ushort>(states.Keys),
            IndexedWriteTargets = indexedWriteTargets is null ? [] : indexedWriteTargets,
            MayChangeCode = mayChangeCode
        };

        void Step(AnalysisRoutineState state, DisassembledInstruction instruction, ushort pc)
        {
            DisassemblyFlow flow = instruction.Flow;
            InstructionEffects effects = instruction.Effects;
            if (!effects.IsKnown)
            {
                Stop("its instruction effects are unavailable", pc, unboundedStack: effects.DependsOnPostbyte || flow == DisassemblyFlow.Repeat);
                return;
            }

            if (effects.BytesPushed(state: default) is null || effects.BytesPulled(state: default) is null)
            {
                breaks |= flow == DisassemblyFlow.Break;
                Stop("its stack count depends on unavailable CPU mode or operand information", pc, unboundedStack: true);
                return;
            }

            if (!HasFlatAddressModel || instruction.Form.IsBankQualified)
            {
                Stop("it uses addressing outside the flat 16-bit routine model", pc, unboundedStack: true);
                return;
            }

            if (flow == DisassemblyFlow.Repeat)
            {
                // Even a read-only repeat leaves an unexamined continuation that may write the stack.
                Stop("it repeats with no known iteration count", pc, unboundedStack: true);
                return;
            }

            if (IsM6800Family(_set) && instruction.InstructionName is "SWI" or "WAI")
            {
                breaks |= instruction.InstructionName == "SWI";
                Stop("it resumes through an interrupt handler the analysis cannot follow", pc);
                return;
            }

            if (IndexedWriteMayChangeCode(state, instruction, ref indexedWriteTargets))
            {
                Stop("an indexed store may change assembled bytes", pc);
                return;
            }

            ushort next = (ushort)(pc + instruction.Size);
            switch (flow)
            {
                case DisassemblyFlow.Call:
                    Call(state, instruction, pc, next);
                    return;
                case DisassemblyFlow.Return:
                    if (state.StackLost) { Stop("it changes the stack pointer", pc, stack: true); }
                    else if (HasFrames(state)) { Stop("it returns through data it pushed", pc, stack: true); }
                    else if (((effects.RegistersWritten | effects.RegistersMayWrite) & _leaves & ~_stackRegisters) != 0)
                    {
                        Stop("it restores registers from an interrupt frame", pc);
                    }
                    else { Return(state); }
                    return;
                case DisassemblyFlow.Jump or DisassemblyFlow.ConditionalBranch:
                    if ((ushort?)instruction.DirectTarget is not { } target)
                    {
                        Stop("it jumps where the analysis cannot see", pc);
                        return;
                    }

                    if (flow == DisassemblyFlow.Jump)
                    {
                        Follow(target, state, pc);
                        return;
                    }

                    // A branch whose flags are known goes one way; each way taken tells of the flags.
                    bool? taken = Decide(state, effects, pc);
                    if (taken != false) { Follow(target, Refined(state.Copy(), effects, taken: true), pc); }
                    if (taken != true) { Follow(next, Refined(state, effects, taken: false), pc); }
                    return;
                case DisassemblyFlow.IndirectJump:
                    Stop("it jumps indirectly", pc);
                    return;
                case DisassemblyFlow.Break or DisassemblyFlow.Stop:
                    // A break or stop ends the path without returning. A break may come back, as an Apple III SOS
                    // call does, so it is noted.
                    breaks |= flow == DisassemblyFlow.Break;
                    return;
            }

            // A conditional return returns, and falls through when not taken.
            if (effects.MayPull != 0 && effects.Pulled == 0 && effects.MayPush == 0)
            {
                bool? returns = Decide(state, effects, pc);
                if (returns != false && (state.StackLost || HasFrames(state)))
                {
                    Stop("it returns through data it pushed", pc, stack: true);
                }
                else if (returns != false)
                {
                    Return(Refined(state.Copy(), effects, taken: true));
                }

                if (returns == true) { return; }
                state = Refined(state, effects, taken: false);
                Follow(next, state, pc);
                return;
            }

            switch (Effects(state, instruction, effects, pc))
            {
                case AnalysisRoutineOutcome.Next:
                    Follow(next, state, pc);
                    break;
                case AnalysisRoutineOutcome.Returned:
                    Return(state);
                    break;
                case AnalysisRoutineOutcome.PulledReturnAddress:
                    Stop("it pulls data its caller pushed, as its return address", pc, stack: true);
                    break;
                case AnalysisRoutineOutcome.Lost:
                    Stop("it changes the stack pointer", pc, stack: true);
                    break;
                case AnalysisRoutineOutcome.PulledOtherBytes:
                    Stop("it pulls other bytes than it pushed", pc, stack: true);
                    break;
                case AnalysisRoutineOutcome.Jumped:
                    Stop("it jumps indirectly", pc);
                    break;
                case AnalysisRoutineOutcome.WroteStack:
                    Stop("it writes into the stack, where its return address and what it pushed are", pc, stack: true);
                    break;
                default:
                    Stop("it returns through data it pushed", pc, stack: true);
                    break;
            }
        }

        void Call(AnalysisRoutineState state, DisassembledInstruction instruction, ushort pc, ushort next)
        {
            // A conditional call not taken goes on; one that may be taken joins both ways at the next instruction.
            InstructionEffects effects = instruction.Effects;
            if (effects.ConditionFlags != 0)
            {
                bool? taken = Decide(state, effects, pc);
                if (taken != true) { Follow(next, Refined(state.Copy(), effects, taken: false), pc); }
                if (taken == false) { return; }
                state = Refined(state, effects, taken: true);
            }

            ushort? target = (ushort?)instruction.DirectTarget;
            if (target is { } observed) { CallObserver?.Invoke(pc, observed, state); }
            AnalysisRoutineSummary? callee = target is { } address ? _callee(address) : null;
            // An unbounded effect can reach beyond even a frameless wrapper.
            if (callee is { ChangesCallerStack: true })
            {
                Stop(
                    $"it calls ${target:X4}, which changes the stack under its return address",
                    pc,
                    stack: state.StackLost || HasFrames(state),
                    unboundedStack: callee.UnboundedStackEffect);

                return;
            }

            if (IsM6800Family(_set)
                && (callee is null || callee.MayChangeCode)
                && HasWritableDefinedBytes())
            {
                string named = target is { } called ? $"${called:X4}" : "a routine it cannot see";
                Stop($"it calls {named}, which may change assembled bytes", pc);
                return;
            }

            // A callee that may write through a pointer may write through an address in this routine's stack it is
            // given, as after TSX; one the analysis cannot see may do anything.
            AnalysisRoutineSummary? seen = callee is { Incomplete: not null, Documented: false } ? null : callee;
            if (state.StackAddresses != 0 && seen is not { WritesThroughPointers: false })
            {
                string named = target is { } called ? $"${called:X4}" : "a routine it cannot see";
                Stop($"it calls {named} with an address in its stack, which may be written through", pc, stack: true);
                return;
            }

            // A callee followed only in part keeps nothing for certain; a documented one keeps what it says.
            if (seen is null) { Unknown(state, pc); }
            else { Apply(state, seen, pc); }
            if (callee is null || callee.Returns || callee.Incomplete is not null) { Follow(next, state, pc); }
        }

        // Whether a conditional instruction is taken, from the flags known, noted for the summary.
        bool? Decide(AnalysisRoutineState state, InstructionEffects effects, ushort pc)
        {
            KnownFlags(state, out byte known, out byte values);
            bool? taken = effects.Taken(known, values);
            int outcome = taken switch
            {
                true => 2,
                false => 1,
                _ => 3
            };

            outcomes[pc] = (outcomes.TryGetValue(pc, out int seen) ? seen : 0) | outcome;
            return taken;
        }

        // Anything about the stack the analysis cannot follow is a stack the callers cannot trust.
        void Stop(string reason, ushort at, bool stack = false, bool unboundedStack = false)
        {
            unboundedStackEffect |= unboundedStack;
            changesCallerStack |= stack || unboundedStack;
            if (incomplete is null)
            {
                incomplete = reason;
                incompleteAt = at;
            }
        }

        void Return(AnalysisRoutineState state) => exit = exit is null ? state.Copy() : Join(exit, state);

        void Follow(ushort target, AnalysisRoutineState state, ushort from)
        {
            // A loop may wait for an interrupt to change memory, so values in memory do not go round one.
            if (target <= from) { StripMemory(state); }

            // Reaching the start of another routine with a contract is a tail call: its contract applies, then it
            // returns. With data on the stack the contract cannot stand for the code, which is followed instead.
            bool clear = !state.StackLost && !HasFrames(state);
            if (target != entry && own?.Contains(target) != true && clear && _routineAt(target) is { } tail)
            {
                if (tail.ChangesCallerStack)
                {
                    Stop(
                        $"it goes on into ${target:X4}, which changes the stack under its return address",
                        from,
                        stack: true,
                        unboundedStack: tail.UnboundedStackEffect);

                    return;
                }

                if (IsM6800Family(_set) && tail.MayChangeCode && HasWritableDefinedBytes())
                {
                    Stop($"it goes on into ${target:X4}, which may change assembled bytes", from);
                    return;
                }

                if (state.StackAddresses != 0 && tail.WritesThroughPointers)
                {
                    Stop($"it goes on into ${target:X4} with an address in its stack, which may be written through", from, stack: true);
                    return;
                }

                Apply(state, tail, from);
                if (tail.Returns || tail.Incomplete is not null) { Return(state); }
                return;
            }

            if (!states.TryGetValue(target, out AnalysisRoutineState? known))
            {
                states[target] = state;
                work.Enqueue(target);
                return;
            }

            AnalysisRoutineState joined = Join(known, state);
            if (!joined.SameAs(known))
            {
                states[target] = joined;
                work.Enqueue(target);
            }
        }
    }

    // Whether some store may change one of an instruction's bytes.
    private bool Patched(ushort pc, int size)
    {
        for (int offset = 0; _patched is not null && offset < size; offset++)
        {
            if (_patched[(ushort)(pc + offset)]) { return true; }
        }

        return false;
    }

    private bool IndexedWriteMayChangeCode(
        AnalysisRoutineState state,
        DisassembledInstruction instruction,
        ref HashSet<ushort>? targets)
    {
        int width = IndexedWriteWidth(instruction);
        if (width == 0) { return false; }
        int index = Bit(_set.Description, "X");
        AnalysisValue value = state.Slots[index];
        if (value.IsConstant(0xFFFF))
        {
            for (int offset = 0; offset < width; offset++)
            {
                ushort address = (ushort)(value.Bits + (ushort)instruction.Operand + offset);
                (targets ??= []).Add(address);
                if (_defined[address] && _map?[address] != MemoryKind.Rom) { return true; }
            }

            return false;
        }

        return HasWritableDefinedBytes();
    }

    /// <summary>
    ///  Gets the width of an MC6800 or MC6801 indexed write, or zero for another instruction.
    /// </summary>
    /// <param name="instruction">The decoded instruction.</param>
    /// <returns>The number of bytes written.</returns>
    internal int IndexedWriteWidth(DisassembledInstruction instruction)
    {
        if (!IsM6800Family(_set)
            || !instruction.Form.IsRegisterRelative
            || _set.EncodingAccess(instruction.EncodingId) is not (MemoryAccess.Write or MemoryAccess.ReadWrite))
        {
            return 0;
        }

        return instruction.InstructionName is "STS" or "STX" or "STD" ? 2 : 1;
    }

    /// <summary>
    ///  Gets whether an instruction set is the MC6800's or the MC6801's, which share a description.
    /// </summary>
    /// <param name="set">The instruction set.</param>
    /// <returns>Whether it is one of the two.</returns>
    internal static bool IsM6800Family(InstructionSet set) => ReferenceEquals(set.Description, M6800Isa.Description);

    private bool HasWritableDefinedBytes()
    {
        if (_hasWritableDefinedBytes is not { } found)
        {
            found = false;
            for (int address = 0; address < _defined.Length; address++)
            {
                if (_defined[address] && _map?[(ushort)address] != MemoryKind.Rom)
                {
                    found = true;
                    break;
                }
            }

            _hasWritableDefinedBytes = found;
        }

        return found;
    }

    /// <summary>
    ///  Gets the bytes a store may write, from its operand alone: a fixed address and the byte after it (or
    ///  the three after it, for the HD6309's STQ), as STA Patch+1 may patch an operand's two bytes, or every byte an index can reach
    ///  from a base, as STA Patch,Y, within the zero page for a zero-page form. Empty where the operand does not
    ///  say, as for a pointer, a base register, as the Z80's [IX+d], or the 6809's direct page, which DP decides.
    ///  Also empty outside the flat 16-bit address model or for a bank-qualified operand.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <returns>The first address, how many bytes, and whether they wrap within the zero page.</returns>
    internal (int First, int Count, bool ZeroPage) StoredBytes(DisassembledInstruction instruction)
    {
        int span = _spans[instruction.Form.Id];
        if (!HasFlatAddressModel
            || instruction.Form.IsBankQualified
            || span == 0
            || (_directPage >= 0 && instruction.Effects.Reads(_directPage)))
        {
            return (0, 0, false);
        }

        // The HD6309's STQ writes four bytes at a fixed address.
        if (span == 2 && _set.EncodingAccess(instruction.EncodingId) == MemoryAccess.Write)
        {
            span = Math.Max(span, Width(instruction.Effects.RegistersRead & _leaves));
        }

        return ((ushort)instruction.Operand, span, instruction.Form.Size == 1 && span > 2);
    }

    // How many bytes each memory form's store may write from its operand: 2 for a fixed address (the byte and the
    // one after; StoredBytes counts a wider store's), one more than an index register reaches for {},X, and 0 where a register forms the base.
    private static int[] Spans(IsaDescription description)
    {
        int[] spans = new int[description.Forms.Count];
        foreach (OperandForm form in description.Forms)
        {
            if (form.Role != OperandRole.Memory
                || form.FieldCount < 1
                || form.HasPostbyte
                || form.IsRegisterRelative
                || form.Patterns.Count == 0)
            {
                continue;
            }

            string pattern = AddressPattern(form);
            int open = pattern.IndexOf('[', StringComparison.Ordinal);
            int close = pattern.IndexOf(']', StringComparison.Ordinal);
            string address = (open >= 0 && close > open ? pattern[(open + 1)..close] : pattern).Trim();
            if (address == "{}")
            {
                spans[form.Id] = 2;
                continue;
            }

            string index = address.StartsWith("{},", StringComparison.Ordinal) ? address[3..].Trim() : "";
            IsaRegister? register = description.Registers.FirstOrDefault(candidate => candidate.Name == index);
            if (register is not null) { spans[form.Id] = Math.Min((1 << register.Bits) + 1, 0x10000); }
        }

        return spans;
    }

    // How many bytes registers without parts hold in all.
    private int Width(uint registers)
    {
        int width = 0;
        for (int bit = 0; bit < 32; bit++)
        {
            if ((registers & (1u << bit)) == 0) { continue; }
            int bits = BitOperations.PopCount((uint)_widths[bit]);
            width += (bits + InstructionEncoding.BitsPerByte - 1) / InstructionEncoding.BitsPerByte;
        }

        return width;
    }

    // The pattern without what is before the address: an immediate, as in the HD6309's OIM #{},{}, or a bit's number,
    // as in the 740's SEB {},{}.
    private static string AddressPattern(OperandForm form)
    {
        string pattern = form.Patterns[0];
        return form.AddressField == 0 ? pattern : pattern[(pattern.IndexOf(',', StringComparison.Ordinal) + 1)..];
    }

    /// <summary>
    ///  Gets the fixed address an instruction names in the flat routine model, or -1 if addressing requires
    ///  register or bank state, including the 6809's direct page.
    /// </summary>
    /// <param name="instruction">The instruction.</param>
    /// <returns>The address, or -1.</returns>
    internal int StaticAddress(DisassembledInstruction instruction) =>
        HasFlatAddressModel
            && _fixedForms[instruction.Form.Id]
            && (_directPage < 0 || !instruction.Effects.Reads(_directPage))
                ? (ushort)instruction.Operand : -1;

    private bool HasFlatAddressModel => _set.AddressBits == 16 && _set.PcWrapBits == 16;

    // The stack pointers: those calls and returns use, and any with data pushed on it, as the 6809's U.
    private uint StackPointers(AnalysisRoutineState state)
    {
        uint stacks = _stackRegisters;
        foreach ((int pointer, _) in state.Stacks) { stacks |= 1u << pointer; }
        return stacks;
    }

    // The address an instruction reads or writes with no index or pointer: its operand, or on the 6809 a direct
    // page offset with DP known; -1 for any other.
    private int FixedAddress(AnalysisRoutineState state, DisassembledInstruction instruction, InstructionEffects effects)
    {
        if (!_fixedForms[instruction.Form.Id]) { return -1; }
        if (_directPage < 0 || !effects.Reads(_directPage)) { return (ushort)instruction.Operand; }
        AnalysisValue page = state.Slots[_directPage];
        return page.IsConstant(0xFF) ? ((page.Bits & 0xFF) << 8) | ((ushort)instruction.Operand & 0xFF) : -1;
    }

    // The forms whose memory operand is a fixed address: a memory form whose address is the operand alone, as the
    // 6502's {} or the Z80's [{}],A, not one formed with a register, as {},X or [IX{}].
    private static bool[] FixedForms(IsaDescription description)
    {
        bool[] forms = new bool[description.Forms.Count];
        foreach (OperandForm form in description.Forms)
        {
            if (form.Role != OperandRole.Memory
                || !form.HasAddressOperand
                || form.IsBankQualified
                || form.IsIndexed
                || form.IsRegisterRelative
                || form.Patterns.Count == 0)
            {
                continue;
            }

            string pattern = AddressPattern(form);
            int open = pattern.IndexOf('[', StringComparison.Ordinal);
            int close = pattern.IndexOf(']', StringComparison.Ordinal);
            string address = open >= 0 && close > open ? pattern[(open + 1)..close] : pattern;
            forms[form.Id] = address.Trim() == "{}";
        }

        return forms;
    }

    private static void StripMemory(AnalysisRoutineState state)
    {
        int count = state.Memory.Count;
        if (count == 0) { return; }
        int[]? rented = count > 64 ? ArrayPool<int>.Shared.Rent(count) : null;
        Span<int> addresses = rented is not null ? rented.AsSpan(0, count) : stackalloc int[64];
        int changedCount = 0;
        foreach ((int address, AnalysisValue value) in state.Memory)
        {
            if (value.Known != 0) { addresses[changedCount++] = address; }
        }

        for (int index = 0; index < changedCount; index++)
        {
            int address = addresses[index];
            state.Memory[address] = state.Memory[address].WithoutBits;
        }

        if (rented is not null) { ArrayPool<int>.Shared.Return(rented); }
    }

    // A byte of memory the analysis knows, for the core: a ROM's byte the source assembles as data, or a RAM byte a
    // store left whole; -1 for any other.
    private int KnownByte(ushort address)
    {
        MemoryKind kind = _map?[address] ?? MemoryKind.None;
        if (kind == MemoryKind.Rom) { return _defined[address] && _data?[address] == true ? _memory[address] : -1; }
        if (kind != MemoryKind.Ram || _evaluating is null) { return -1; }
        return _evaluating.Memory.TryGetValue(address, out AnalysisValue cell) && cell.IsConstant(0xFF) ? cell.Bits & 0xFF : -1;
    }

    // The flags whose values are known, and those values, as bits of the flags register.
    private static void KnownFlags(AnalysisRoutineState state, out byte known, out byte values)
    {
        known = 0;
        values = 0;
        for (int bit = 0; bit < 8; bit++)
        {
            AnalysisValue flag = state.Slots[FlagSlot + bit];
            if ((flag.Known & 1) == 0) { continue; }
            known |= (byte)(1 << bit);
            if ((flag.Bits & 1) != 0) { values |= (byte)(1 << bit); }
        }
    }

    // A state with what an outcome tells of the condition's flags: BEQ taken means zero is set. The flags keep
    // where their values came from.
    private static AnalysisRoutineState Refined(AnalysisRoutineState state, InstructionEffects effects, bool taken)
    {
        if (effects.ConditionFlags == 0) { return state; }
        KnownFlags(state, out byte known, out byte values);
        effects.Implied(taken, known, values, out byte implied, out byte impliedValues);
        for (int bit = 0; bit < 8; bit++)
        {
            if ((implied & (1 << bit)) == 0) { continue; }
            int slot = FlagSlot + bit;
            state.Slots[slot] = state.Slots[slot].WithBits(1, (impliedValues >> bit) & 1);
        }

        return state;
    }

    private static bool HasFrames(AnalysisRoutineState state)
    {
        foreach (List<AnalysisRoutineFrame> frames in state.Stacks.Values)
        {
            if (frames.Count != 0) { return true; }
        }

        return false;
    }

    /// <summary>
    ///  Decodes the instruction the image holds at an address.
    /// </summary>
    /// <param name="pc">The address.</param>
    /// <param name="instruction">Receives the instruction.</param>
    /// <returns>Whether the bytes there are an instruction the source assembles.</returns>
    internal bool TryDecode(ushort pc, out DisassembledInstruction instruction) =>
        TryDecode(pc, out instruction, out _);

    private bool TryDecode(ushort pc, out DisassembledInstruction instruction, out bool needsMode)
    {
        Span<byte> bytes = stackalloc byte[8];
        int count = 0;
        for (; count < bytes.Length && _defined[(ushort)(pc + count)] && _foreignCode?[(ushort)(pc + count)] != true; count++)
        {
            bytes[count] = _memory[(ushort)(pc + count)];
        }

        bool decoded = Disassembler.TryDecode(bytes[..count], pc, _set, out instruction);
        needsMode = !decoded && Disassembler.NeedsDecodeMode(bytes[..count], _set);
        return decoded;
    }

    // An instruction that does not call, return or jump: its pushes and pulls, stores and loads at fixed addresses,
    // copies, and other writes.
    private AnalysisRoutineOutcome Effects(
        AnalysisRoutineState state,
        DisassembledInstruction instruction,
        InstructionEffects effects,
        ushort pc)
    {
        int stack = effects.StackRegister;
        uint stackBit = stack >= 0 ? 1u << stack : 0;
        uint written = (effects.RegistersWritten | effects.RegistersMayWrite) & _leaves;
        byte writtenFlags = (byte)(effects.FlagsWritten | effects.FlagsMayWrite);
        AnalysisRoutineOutcome outcome = AnalysisRoutineOutcome.Next;

        // The program counter written other than by a pull, as by the 6809's TFR X,PC, is a jump.
        uint pcBit = _programCounter >= 0 ? 1u << _programCounter : 0;
        if (((effects.RegistersWritten | effects.RegistersMayWrite) & pcBit) != 0 && (effects.Pulled | effects.MayPull) == 0)
        {
            return AnalysisRoutineOutcome.Jumped;
        }

        // Whether what the instruction works out may be an address in a stack, before it changes the registers.
        bool reachesStack = (effects.RegistersRead & (StackPointers(state) | state.StackAddresses)) != 0;

        // The bits the core leaves known, from the bits of what the instruction reads that are known.
        bool evaluated = Evaluate(state, instruction, effects, pc, out int flagsKnown, out int flagsBits);

        // The values the instruction leaves in registers it writes, where they are known: copies, loads and pulls.
        Span<AnalysisValue> results = stackalloc AnalysisValue[FlagSlot];
        uint resultsMask = 0;
        for (int index = 0; index < effects.CopyCount; index++)
        {
            effects.GetCopy(index, out int destination, out int source);
            if ((_leaves & (1u << destination)) != 0 && (_leaves & (1u << source)) != 0)
            {
                results[destination] = state.Slots[source];
                resultsMask |= 1u << destination;
            }
        }

        MemoryAccess access = _set.EncodingAccess(instruction.EncodingId);
        OperandForm form = instruction.Form;
        int address = FixedAddress(state, instruction, effects);
        bool direct = address >= 0;
        uint readLeaves = effects.RegistersRead & _leaves & ~(_directPage >= 0 ? 1u << _directPage : 0);
        bool writes = access is MemoryAccess.Write or MemoryAccess.ReadWrite;
        if (access == MemoryAccess.Read
            && direct
            && readLeaves == 0
            && OneBit(written & ~stackBit) is int loaded and >= 0
            && _widths[loaded] == 0xFF)
        {
            // A load from a fixed address gets what a store left there, where it is RAM or the map is not known;
            // anything else there is a new value.
            bool kept = _map is null || _map[(ushort)address] == MemoryKind.Ram;
            results[loaded] = kept && state.Memory.TryGetValue(address, out AnalysisValue value)
                ? value
                : AnalysisValue.Of(Changed(pc));

            resultsMask |= 1u << loaded;
        }

        if (effects.Pushed != 0)
        {
            List<AnalysisRoutineUnit> units = Units(state, effects.RegistersRead & ~stackBit, effects.FlagsRead);
            Frames(state, stack).Add(new AnalysisRoutineFrame(effects.Pushed, units, effects.DependsOnPostbyte));
        }

        if (effects.Pulled != 0)
        {
            outcome = Pull(state, effects, stack, results, ref resultsMask, ref writtenFlags);
            if (outcome is not (AnalysisRoutineOutcome.Next or AnalysisRoutineOutcome.Returned)) { return outcome; }
        }

        // A write to memory: a store of a register to a fixed address keeps its bytes there; another write there is
        // a new value in each byte it writes; a write through a pointer or an index may land on any, whose values
        // become unknown; and one through a stack pointer, or an address worked out from one, may land anywhere in
        // the stack, under what was pushed as well, on the return address.
        if (writes)
        {
            if (!direct && reachesStack) { return AnalysisRoutineOutcome.WroteStack; }
            if (!direct) { state.WroteThroughPointer = true; }

            int width = Width(readLeaves);
            for (int offset = 0; direct && offset < Math.Max(width, 1); offset++)
            {
                int at = (address + offset) & 0xFFFF;
                MemoryKind kind = _map?[(ushort)at] ?? MemoryKind.Ram;
                if (kind != MemoryKind.Ram)
                {
                    // ROM keeps its bytes, and a device or nothing may not give back what was written.
                    state.Memory.Remove(at);
                }
                else if (access == MemoryAccess.Write && OneBit(readLeaves) is int stored and >= 0 && width <= 2)
                {
                    // A 16-bit register's bytes go in the CPU's order. Without the machine's memory map a fixed
                    // address may be I/O, as the BBC's keyboard scan writes a VIA register and tests it, so memory then
                    // keeps where the value came from but no bits of it.
                    AnalysisValue value = state.Slots[stored];
                    int shift = width == 1 ? 0 : (offset == 0) == _bigEndian ? 8 : 0;
                    AnalysisValue part = width == 1 ? value : AnalysisValue.Of(Changed(pc));
                    int known = (value.Known >> shift) & 0xFF;
                    state.Memory[at] = _map is null ? part.WithoutBits : part.WithBits(known, value.Bits >> shift);
                }
                else
                {
                    state.Memory[at] = AnalysisValue.Of(Changed(pc));
                }
            }

            if (!direct) { Forget(state, pc); }
        }

        // A stack pointer changed other than by a push or pull, as by TXS, loses the stack.
        if ((effects.Pushed | effects.Pulled) != 0) { written &= ~stackBit; }
        if ((written & _stackRegisters) != 0) { state.StackLost = true; }
        foreach ((int pointer, List<AnalysisRoutineFrame> frames) in state.Stacks)
        {
            if (frames.Count != 0 && (written & (1u << pointer)) != 0) { state.StackLost = true; }
        }

        for (int bit = 0; bit < 32; bit++)
        {
            if ((written & (1u << bit)) == 0) { continue; }
            AnalysisValue value = (resultsMask & (1u << bit)) != 0 ? results[bit] : AnalysisValue.Of(Changed(pc));
            int width = _widths[bit];
            int known = value.Known & width, bits = value.Bits;
            if (evaluated)
            {
                // What the core leaves known adds to what a copy or a pull carried.
                int found = width & ~_varying[bit];
                bits = (bits & known) | (_first[bit] & found & ~known);
                known |= found;
            }

            state.Slots[bit] = value.WithBits(known, bits);
        }

        // An address worked out from a stack pointer stays one through arithmetic and copies, as TSX then INX or
        // ADD HL,SP; a register loaded from memory holds data, but a pointer the load steps keeps what it held.
        bool pulls = (effects.Pulled | effects.MayPull) != 0;
        bool computes = !pulls && (access == MemoryAccess.Address || instruction.Form.Role != OperandRole.Memory);
        uint carried = computes ? written : written & effects.RegistersRead & state.StackAddresses;
        uint addresses = (state.StackAddresses & ~written) | (reachesStack ? carried : 0);
        state.StackAddresses = addresses & ~StackPointers(state);

        // A flag the instruction sets or clears, or the core leaves known, is a constant.
        for (int bit = 0; bit < 8; bit++)
        {
            byte mask = (byte)(1 << bit);
            if ((writtenFlags & mask) == 0) { continue; }
            AnalysisValue flag = AnalysisValue.Of(Changed(pc));
            if (evaluated && (flagsKnown & mask) != 0) { flag = flag.WithBits(1, (flagsBits >> bit) & 1); }
            else if ((effects.FlagsSet & mask) != 0) { flag = flag.WithBits(1, 1); }
            else if ((effects.FlagsCleared & mask) != 0) { flag = flag.WithBits(1, 0); }
            state.Slots[FlagSlot + bit] = flag;
        }

        return outcome == AnalysisRoutineOutcome.Returned && state.StackLost ? AnalysisRoutineOutcome.Lost : outcome;
    }

    // Runs an instruction on the core for every value of the bits it reads that are not known, its reads of
    // memory among them, at most MaximumUnknownBits in all; a bit it writes that comes out the same every time is
    // known. _first and _varying receive the registers' values from the first run and the bits that varied; the
    // flags' come out as known and bits. Instructions that push or pull are not run, and nothing is learned when
    // every bit written varies, which the first few runs usually show.
    private bool Evaluate(
        AnalysisRoutineState state,
        DisassembledInstruction instruction,
        InstructionEffects effects,
        ushort pc,
        out int flagsKnown,
        out int flagsBits)
    {
        flagsKnown = 0;
        flagsBits = 0;
        if (_evaluator is null || (effects.Pushed | effects.Pulled | effects.MayPush | effects.MayPull) != 0)
        {
            return false;
        }

        // The unknown bits read: (slot, bit) pairs, registers by bit and flags at FlagSlot.
        Span<(int Slot, int Bit)> unknown = stackalloc (int, int)[MaximumUnknownBits];
        int unknownCount = 0;
        uint read = effects.RegistersRead;
        int baseFlags = 0;
        for (int slot = 0; slot < SlotCount; slot++)
        {
            bool register = slot < FlagSlot;
            if (register && slot >= _registers.Length) { continue; }
            AnalysisValue value = state.Slots[slot];
            int width = _widths[slot];
            bool needed = register ? (read & (1u << slot)) != 0 : (effects.FlagsRead & (1 << (slot - FlagSlot))) != 0;
            if (register) { _registers[slot] = value.Bits & width; }
            else if ((value.Bits & 1) != 0) { baseFlags |= 1 << (slot - FlagSlot); }
            if (!needed) { continue; }
            if (register && (_leaves & (1u << slot)) == 0) { return false; }
            int missing = width & ~value.Known;
            for (int bit = 0; missing != 0; bit++, missing >>= 1)
            {
                if ((missing & 1) == 0) { continue; }
                if (unknownCount == MaximumUnknownBits) { return false; }
                unknown[unknownCount++] = (slot, bit);
            }
        }

        // The instruction's bytes and the one after them, which the 6502 reads ahead after a one-byte instruction;
        // a byte a store may change is not as assembled, and the code that holds one is not followed at all.
        Span<byte> bytes = stackalloc byte[8];
        int count = 0;
        for (; count < instruction.Size; count++)
        {
            if (_patched?[(ushort)(pc + count)] == true) { return false; }
            bytes[count] = _memory[(ushort)(pc + count)];
        }

        ushort after = (ushort)(pc + count);
        if (_defined[after] && _patched?[after] != true) { bytes[count++] = _memory[after]; }
        bytes = bytes[..count];

        // The first run, with every unknown bit and memory byte 0, says how many bytes of memory it reads.
        Span<byte> reads = stackalloc byte[MaximumReads];
        reads.Clear();
        _registers.CopyTo(_first, 0);
        int firstFlags = baseFlags;
        uint writtenRegisters = (effects.RegistersWritten | effects.RegistersMayWrite) & _leaves;
        _evaluating = state;
        // An instruction that goes back to itself, as the Z80's LDIR until BC is 0, is more than the one step run.
        bool first = _evaluator.TryRun(
            pc,
            bytes,
            _first,
            ref firstFlags,
            reads,
            out int readCount,
            out ushort next,
            read,
            writtenRegisters,
            _knownByte);

        if (!first || next != (ushort)(pc + instruction.Size))
        {
            return false;
        }

        int total = unknownCount + (readCount * 8);
        if (total > MaximumUnknownBits) { return false; }
        int writtenFlags = effects.FlagsWritten | effects.FlagsMayWrite;

        // Flags the effects lines set or clear are known without running; the runs stop once the others all vary.
        int sought = writtenFlags & ~(effects.FlagsSet | effects.FlagsCleared | effects.FlagsHidden);
        Array.Clear(_varying);
        int varyingFlags = 0;
        int combinations = 1 << total;
        Span<int> registers = stackalloc int[_registers.Length];

        // All ones and two alternations first, as they show most bits varying, then every combination.
        for (int run = 0; run < combinations + 3; run++)
        {
            if (total == 0) { break; }
            int assignment = run switch
            {
                0 => combinations - 1,
                1 => 0x5555 & (combinations - 1),
                2 => 0xAAAA & (combinations - 1),
                _ => run - 3
            };

            _registers.CopyTo(registers);
            int flags = baseFlags;
            for (int index = 0; index < unknownCount; index++)
            {
                if ((assignment & (1 << index)) == 0) { continue; }
                (int slot, int bit) = unknown[index];
                if (slot < FlagSlot) { registers[slot] |= 1 << bit; }
                else { flags |= 1 << (slot - FlagSlot); }
            }

            for (int index = 0; index < readCount; index++)
            {
                reads[index] = (byte)(assignment >> (unknownCount + (index * 8)));
            }

            bool ran = _evaluator.TryRun(
                pc,
                bytes,
                registers,
                ref flags,
                reads[..readCount],
                out int again,
                out ushort onward,
                read,
                writtenRegisters,
                _knownByte);

            if (!ran || again != readCount || onward != (ushort)(pc + instruction.Size)) { return false; }

            bool all = true;
            for (int bit = 0; bit < registers.Length; bit++)
            {
                if ((writtenRegisters & (1u << bit)) == 0) { continue; }
                _varying[bit] |= (registers[bit] ^ _first[bit]) & _widths[bit];
                all &= _varying[bit] == _widths[bit];
            }

            varyingFlags |= (flags ^ firstFlags) & writtenFlags;
            all &= (varyingFlags | (~sought & 0xFF)) == 0xFF;
            if (all) { return false; }
        }

        // What is written from hidden state took the core's value of that state, not the program's.
        for (int bit = 0; bit < registers.Length; bit++)
        {
            if ((effects.RegistersHidden & (1u << bit)) != 0) { _varying[bit] = _widths[bit]; }
        }

        flagsKnown = writtenFlags & ~varyingFlags & ~effects.FlagsHidden;
        flagsBits = firstFlags & flagsKnown;
        return true;
    }

    // A pull restores the values a push saved when it takes back exactly that push's bytes into as many registers;
    // anything else is changed. A pull that loads PC from the return address, as PULS A,PC does, returns.
    private AnalysisRoutineOutcome Pull(
        AnalysisRoutineState state,
        InstructionEffects effects,
        int stack,
        Span<AnalysisValue> results,
        ref uint resultsMask,
        ref byte writtenFlags)
    {
        if (state.StackLost) { return AnalysisRoutineOutcome.Lost; }
        List<AnalysisRoutineFrame> frames = Frames(state, stack);
        bool loadsPc = _programCounter >= 0 && (effects.RegistersWritten & (1u << _programCounter)) != 0;

        // The program counter pulled from another stack than calls use, as the 6809's PULU PC, is a jump.
        if (loadsPc && (_stackRegisters & (1u << stack)) == 0) { return AnalysisRoutineOutcome.Jumped; }
        int bytes = effects.Pulled - (loadsPc ? 2 : 0);
        AnalysisRoutineOutcome outcome = loadsPc ? AnalysisRoutineOutcome.Returned : AnalysisRoutineOutcome.Next;
        if (bytes == 0)
        {
            return outcome == AnalysisRoutineOutcome.Returned && frames.Count != 0 ? AnalysisRoutineOutcome.ReturnedThroughData : outcome;
        }

        if (frames.Count == 0) { return AnalysisRoutineOutcome.PulledReturnAddress; }
        uint written = effects.RegistersWritten & _leaves & ~(1u << stack);
        List<AnalysisRoutineUnit> targets = Units(state, written, effects.FlagsWritten);
        AnalysisRoutineFrame top = frames[^1];

        // A pull of other bytes than the last push saved leaves the stack where the model cannot follow it.
        if (top.Bytes != bytes) { return AnalysisRoutineOutcome.PulledOtherBytes; }
        frames.RemoveAt(frames.Count - 1);
        // Pushes and pulls of one register or pair each pair up in register order, high part first; a list, as the
        // 6809's, stacks in its own order, so only a pull of the same list restores it.
        bool matches = top.Units.Count == targets.Count;
        bool listed = top.Listed || effects.DependsOnPostbyte;
        for (int index = 0; matches && listed && index < targets.Count; index++)
        {
            matches = top.Units[index].Flags == targets[index].Flags && top.Units[index].Slot == targets[index].Slot;
        }

        for (int index = 0; index < targets.Count; index++)
        {
            AnalysisRoutineUnit target = targets[index];
            AnalysisRoutineUnit? source = matches ? top.Units[index] : null;
            if (target.Flags)
            {
                if (source is not { Flags: true } savedFlags) { continue; }
                for (int bit = 0; bit < 8; bit++) { state.Slots[FlagSlot + bit] = savedFlags.Values[bit]; }
                writtenFlags = 0;
            }
            else if (source is { Flags: false } saved && _widths[saved.Slot] == _widths[target.Slot])
            {
                results[target.Slot] = saved.Values[0];
                resultsMask |= 1u << target.Slot;
            }
        }

        return outcome == AnalysisRoutineOutcome.Returned && frames.Count != 0 ? AnalysisRoutineOutcome.ReturnedThroughData : outcome;
    }

    // The values of some registers, in bit order, and of the flags as one, when the flags register is among them.
    private List<AnalysisRoutineUnit> Units(AnalysisRoutineState state, uint registers, byte flags)
    {
        List<AnalysisRoutineUnit> units = [];
        for (int bit = 0; bit < 32; bit++)
        {
            // The flags register is saved as its flags, which are what a pull of it restores.
            if (bit == _flagsRegister && flags == _allFlags)
            {
                units.Add(new AnalysisRoutineUnit(Flags: true, bit, state.Slots[FlagSlot..SlotCount]));
            }
            else if ((registers & (1u << bit)) != 0)
            {
                units.Add(new AnalysisRoutineUnit(Flags: false, bit, [state.Slots[bit]]));
            }
        }

        return units;
    }

    private static List<AnalysisRoutineFrame> Frames(AnalysisRoutineState state, int stack)
    {
        if (!state.Stacks.TryGetValue(stack, out List<AnalysisRoutineFrame>? frames))
        {
            frames = [];
            state.Stacks[stack] = frames;
        }

        return frames;
    }

    // A callee's summary: what it keeps keeps its value, what it surely changes is changed at the call, the rest is
    // unknown; what was stored in memory may have been overwritten.
    private void Apply(AnalysisRoutineState state, AnalysisRoutineSummary summary, ushort at)
    {
        for (int bit = 0; bit < 32; bit++)
        {
            uint mask = 1u << bit;
            if ((_leaves & mask) == 0 || (summary.KeptRegisters & mask) != 0) { continue; }
            state.Slots[bit] = AnalysisValue.Of((summary.UnknownRegisters & mask) != 0 ? Unknown(at) : Changed(at));
        }

        for (int bit = 0; bit < 8; bit++)
        {
            byte mask = (byte)(1 << bit);
            if ((summary.KeptFlags & mask) != 0) { continue; }
            state.Slots[FlagSlot + bit] = AnalysisValue.Of((summary.UnknownFlags & mask) != 0 ? Unknown(at) : Changed(at));
        }

        // A register the callee leaves holding an address in its stack holds one in the caller's; with a stack address
        // in hand, any register the callee changes may hold one worked out from it, as INX on the X a TSX gave.
        uint changed = _leaves & ~summary.KeptRegisters;
        uint passed = state.StackAddresses != 0 ? changed : 0;
        state.StackAddresses = (state.StackAddresses & summary.KeptRegisters) | passed | summary.StackAddresses;
        state.WroteThroughPointer |= summary.WritesThroughPointers;
        Forget(state, at);
    }

    // A call the analysis cannot see makes every register, flag and stored value unknown.
    private void Unknown(AnalysisRoutineState state, ushort at) => Apply(state, s_unknown, at);

    private static readonly AnalysisRoutineSummary s_unknown = new()
    {
        UnknownRegisters = uint.MaxValue,
        UnknownFlags = 0xFF,
        WritesThroughPointers = true
    };

    private static void Forget(AnalysisRoutineState state, ushort at)
    {
        int count = state.Memory.Count;
        if (count == 0) { return; }
        int[]? rented = count > 64 ? ArrayPool<int>.Shared.Rent(count) : null;
        Span<int> addresses = rented is not null ? rented.AsSpan(0, count) : stackalloc int[64];
        int written = 0;
        foreach (int address in state.Memory.Keys)
        {
            addresses[written++] = address;
        }

        AnalysisValue unknown = AnalysisValue.Of(Unknown(at));
        for (int index = 0; index < written; index++)
        {
            int address = addresses[index];
            state.Memory[address] = JoinValue(state.Memory[address], unknown);
        }

        if (rented is not null) { ArrayPool<int>.Shared.Return(rented); }
    }

    private AnalysisRoutineSummary Summarize(
        AnalysisRoutineState? exit,
        string? incomplete,
        ushort incompleteAt,
        bool changesCallerStack)
    {
        uint kept = 0, unknown = 0;
        byte keptFlags = 0, unknownFlags = 0;
        Dictionary<int, ushort> changedAt = [];
        for (int slot = 0; slot < SlotCount; slot++)
        {
            bool register = slot < FlagSlot;
            bool followed = register ? (_leaves & (1u << slot)) != 0 : (_allFlags & (1 << (slot - FlagSlot))) != 0;
            if (!followed) { continue; }

            // With no return followed, nothing is known; a stack pointer is back where it was at every return.
            int value = exit is null ? UnknownSomewhere : exit.Slots[slot].Origin;
            if (register && exit is not null && (_stackRegisters & (1u << slot)) != 0) { value = slot; }
            if (value == slot)
            {
                if (register) { kept |= 1u << slot; }
                else { keptFlags |= (byte)(1 << (slot - FlagSlot)); }
            }
            else if (value < ChangedLimit)
            {
                if (register) { unknown |= 1u << slot; }
                else { unknownFlags |= (byte)(1 << (slot - FlagSlot)); }
            }
            else if (value <= -2)
            {
                changedAt[slot] = (ushort)(-(value + 2));
            }
        }

        return new()
        {
            KeptRegisters = kept,
            KeptFlags = keptFlags,
            UnknownRegisters = unknown,
            UnknownFlags = unknownFlags,
            ChangedAt = changedAt,
            Returns = exit is not null,
            Incomplete = incomplete,
            IncompleteAt = incompleteAt,
            ChangesCallerStack = changesCallerStack,
            StackAddresses = exit is null ? 0 : exit.StackAddresses & ~kept,
            WritesThroughPointers = exit?.WroteThroughPointer == true
        };
    }

    private static int Changed(ushort at) => -(at + 2);

    private static int Unknown(ushort at) => -(at + 2) - UnknownOffset;

    private static int OneBit(uint mask) =>
        mask != 0 && (mask & (mask - 1)) == 0 ? System.Numerics.BitOperations.TrailingZeroCount(mask) : -1;

    private static int Bit(IsaDescription description, string name) => OneBit(description.RegisterMask(name));

    // Two paths' values of one slot: the same value; else surely changed if either path changed it, keeping where;
    // else unknown if either is; else, two different entry values, changed.
    private static AnalysisValue JoinValue(AnalysisValue first, AnalysisValue second) =>
        first.Join(second, JoinOrigin(first.Origin, second.Origin));

    private static int JoinOrigin(int first, int second)
    {
        if (first == second) { return first; }
        bool changedFirst = first is <= ChangedSomewhere and >= ChangedLimit;
        bool changedSecond = second is <= ChangedSomewhere and >= ChangedLimit;
        if (changedFirst && changedSecond) { return first == ChangedSomewhere ? second : first; }
        if (changedFirst) { return first; }
        if (changedSecond) { return second; }
        if (first >= 0 && second >= 0) { return ChangedSomewhere; }
        if (first < ChangedLimit && second < ChangedLimit) { return Math.Max(first, second); }
        return first < ChangedLimit ? first : second;
    }

    private static AnalysisRoutineState Join(AnalysisRoutineState first, AnalysisRoutineState second)
    {
        AnalysisRoutineState joined = first.Copy();
        for (int slot = 0; slot < SlotCount; slot++)
        {
            joined.Slots[slot] = JoinValue(first.Slots[slot], second.Slots[slot]);
        }

        // A value stored on one path only is a new value on the other.
        foreach (int address in first.Memory.Keys)
        {
            joined.Memory[address] = second.Memory.TryGetValue(address, out AnalysisValue theirs)
                ? JoinValue(first.Memory[address], theirs)
                : JoinValue(first.Memory[address], AnalysisValue.Of(ChangedSomewhere));
        }

        foreach ((int address, AnalysisValue value) in second.Memory)
        {
            if (!first.Memory.ContainsKey(address))
            {
                joined.Memory[address] = JoinValue(value, AnalysisValue.Of(ChangedSomewhere));
            }
        }

        joined.StackLost |= second.StackLost;
        joined.StackAddresses |= second.StackAddresses;
        joined.WroteThroughPointer |= second.WroteThroughPointer;

        // A stack with frames on one path only differs too, whichever path arrived first.
        foreach ((int stack, List<AnalysisRoutineFrame> frames) in first.Stacks)
        {
            if (frames.Count != 0 && !second.Stacks.ContainsKey(stack)) { joined.StackLost = true; }
        }

        foreach ((int stack, List<AnalysisRoutineFrame> frames) in second.Stacks)
        {
            List<AnalysisRoutineFrame> mine = Frames(joined, stack);
            if (mine.Count != frames.Count)
            {
                joined.StackLost = true;
                continue;
            }

            for (int index = 0; index < frames.Count; index++)
            {
                if (mine[index].Bytes != frames[index].Bytes || mine[index].Units.Count != frames[index].Units.Count)
                {
                    joined.StackLost = true;
                    continue;
                }

                List<AnalysisRoutineUnit> units = [];
                for (int unit = 0; unit < frames[index].Units.Count; unit++)
                {
                    AnalysisRoutineUnit left = mine[index].Units[unit];
                    AnalysisRoutineUnit right = frames[index].Units[unit];
                    AnalysisValue[] values = new AnalysisValue[left.Values.Length];
                    for (int value = 0; value < values.Length; value++)
                    {
                        AnalysisValue theirs = value < right.Values.Length ? right.Values[value] : AnalysisValue.Of(ChangedSomewhere);
                        values[value] = JoinValue(left.Values[value], theirs);
                    }

                    units.Add(left with { Values = values });
                }

                mine[index] = mine[index] with { Units = units, Listed = mine[index].Listed || frames[index].Listed };
            }
        }

        return joined;
    }
}
