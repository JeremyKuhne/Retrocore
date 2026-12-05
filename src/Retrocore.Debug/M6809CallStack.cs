// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  Tracks a 6809's calls on the S stack: <c>JSR</c>, <c>BSR</c>, <c>LBSR</c>, the three <c>SWI</c>s and interrupts.
/// </summary>
/// <remarks>
///  <para>
///   A call is an instruction that lowers S by two and leaves its return address there, big-endian. An interrupt or
///   <c>SWI</c> stacks the whole register set, twelve bytes with PC on top of the rest, or FIRQ three bytes, CC and
///   PC. A caller is hidden if its return address is overwritten, and its stack bounds remain until S unwinds past it.
///   Loading or transferring S starts a new stack unless it restores space pushed below a tracked frame.
///  </para>
/// </remarks>
internal sealed class M6809CallStack : IDebugCallStack
{
    private const int MaximumCalls = 256;

    // The frame's S and PC entries, in the instruction set's register order A B D X Y U S DP CC PC.
    private const int RegisterS = 6;
    private const int RegisterPc = 9;

    private readonly IDebugMemory _memory;
    private readonly List<(DebugFrame Caller, ushort Return, int Stack, int Base, bool Interrupt, bool Visible, ulong Identity)> _calls = [];
    private ulong _nextIdentity;
    private int _stack = -1;
    private int _visibleCalls;
    private int _stackBases;
    private Dictionary<ushort, ushort>? _savedStackBases;

    /// <summary>
    ///  Creates the stack over a machine's memory.
    /// </summary>
    /// <param name="memory">The memory.</param>
    internal M6809CallStack(IDebugMemory memory) => _memory = memory;

    /// <inheritdoc/>
    public ulong ResetCount { get; private set; }

    /// <inheritdoc/>
    public void Reset()
    {
        ResetCount++;
        _calls.Clear();
        _stack = -1;
        _visibleCalls = 0;
        _stackBases = 0;
        _savedStackBases?.Clear();
    }

    /// <summary>
    ///  Records what an instruction, or an interrupt's entry, did to the stack.
    /// </summary>
    /// <param name="before">The registers before.</param>
    /// <param name="after">The registers after.</param>
    /// <param name="opcode">The opcode fetched for the instruction.</param>
    /// <param name="next">The fetched postbyte for stack and indexed-address instructions.</param>
    /// <param name="interrupt">
    ///  Whether an interrupt response ran in place of the instruction at the program counter.
    /// </param>
    /// <param name="waiting">Whether the response began while SYNC or CWAI was waiting.</param>
    /// <param name="memoryCycle">The final memory cycle of a word load or store, when observed.</param>
    internal void Complete(
        in DebugFrame before, in DebugFrame after, byte opcode, byte next, bool interrupt = false, bool waiting = false,
        ProcessorCycle? memoryCycle = null)
    {
        _stack = after.StackPointer;
        ushort pc = before.ProgramCounter;

        int lowered = (before.StackPointer - after.StackPointer) & 0xFFFF;
        bool entireFrame = lowered == 12 && (interrupt
            || opcode is 0x3C or 0x3F
            || opcode is 0x10 or 0x11 && next == 0x3F);

        if (entireFrame) { TrackSavedBases(before, after, 0xFF, push: true, system: true); }
        bool loadsStack = !interrupt && before.StackPointer != after.StackPointer && LoadsStack(before, after, opcode, next);
        bool transferAllocation = loadsStack && TransferAllocates(before.StackPointer, after.StackPointer, opcode, next);
        TrackStackBases(before, after, interrupt ? (byte)0 : opcode, next, memoryCycle);
        if (!interrupt && opcode == 0x3B)
        {
            int pulled = (after.StackPointer - before.StackPointer) & 0xFFFF;
            if (pulled is 3 or 12)
            {
                TrackSavedBases(before, after, pulled == 12 ? (byte)0xFF : (byte)0x81, push: false, system: true);
            }
        }

        if (loadsStack)
        {
            if (!Restores(before.StackPointer, after.StackPointer) && !transferAllocation)
            {
                Reset();
                _stack = after.StackPointer;
            }

            Prune();
            return;
        }

        switch (lowered)
        {
            case 0 when interrupt && waiting:
                // CWAI stacked the entire frame before the interrupt; SYNC's response stacks it on entry.
                ushort prestacked = Word(after.StackPointer + 10);
                if (prestacked == pc)
                {
                    DebugFrame caller = before;
                    caller.ProgramCounter = (ushort)(pc - 2);
                    caller.StackPointer = (before.StackPointer + 12) & 0xFFFF;
                    caller[RegisterS] = (ushort)caller.StackPointer;
                    caller[RegisterPc] = caller.ProgramCounter;
                    Push(caller, prestacked, after.StackPointer + 10, after.StackPointer, interrupt: true);
                }

                break;
            case 2 when CallLength(pc) is int length && length != 0:
                ushort stored = Word(after.StackPointer);
                if (stored == (ushort)(pc + length))
                {
                    Push(before, stored, after.StackPointer, after.StackPointer, interrupt: false);
                }

                break;
            case 12:
                // PC sits above CC, A, B, DP, X, Y and U.
                ushort entire = Word(after.StackPointer + 10);
                bool software = CallLength(pc) is int swi && swi != 0 && entire == (ushort)(pc + swi);
                if (software || entire == pc)
                {
                    Push(before, entire, after.StackPointer + 10, after.StackPointer, interrupt: !software);
                }

                break;
            case 3:
                ushort fast = Word(after.StackPointer + 1);
                if (fast == pc) { Push(before, fast, after.StackPointer + 1, after.StackPointer, interrupt: true); }
                break;
        }

        Prune();
    }

    /// <inheritdoc/>
    public DebugFrame[] Frames(in DebugFrame current)
    {
        Prune();
        DebugFrame[] frames = new DebugFrame[_visibleCalls + 1];
        frames[0] = current;
        int next = 1;
        for (int i = _calls.Count - 1; i >= 0; i--)
        {
            if (_calls[i].Visible) { frames[next++] = _calls[i].Caller; }
        }

        return frames;
    }

    /// <inheritdoc/>
    public int Depth()
    {
        Prune();
        return _visibleCalls;
    }

    /// <inheritdoc/>
    public (ushort Address, int StackPointer)? ReturnTarget() =>
        TrackedReturnTarget() is { } target ? (target.Address, target.StackPointer) : null;

    /// <inheritdoc/>
    public (ushort Address, int StackPointer, ulong Identity)? TrackedReturnTarget()
    {
        Prune();
        for (int i = _calls.Count - 1; i >= 0; i--)
        {
            if (_calls[i].Visible) { return (_calls[i].Return, _calls[i].Caller.StackPointer, _calls[i].Identity); }
        }

        return null;
    }

    /// <inheritdoc/>
    public bool HasReturnTarget(ulong identity)
    {
        Prune();
        foreach (var call in _calls)
        {
            if (call.Identity == identity) { return true; }
        }

        return false;
    }

    /// <summary>
    ///  Gets a call instruction's length and target.
    /// </summary>
    /// <param name="memory">The memory.</param>
    /// <param name="address">The instruction's address.</param>
    /// <param name="directPage">DP, for <c>JSR</c> direct.</param>
    /// <returns>
    ///  The target and length, the target 0 for <c>JSR</c> indexed, whose target depends on the registers, and the
    ///  vector's address for an <c>SWI</c>; or null when the instruction is not a call.
    /// </returns>
    internal static (ushort Target, int Length)? CallAt(IDebugMemory memory, ushort address, byte directPage)
    {
        byte opcode = memory.Peek(address);
        byte first = memory.Peek((ushort)(address + 1));
        byte second = memory.Peek((ushort)(address + 2));
        return opcode switch
        {
            0xBD => ((ushort)((first << 8) | second), 3),
            0x9D => ((ushort)((directPage << 8) | first), 2),
            0xAD => (0, 1 + IndexedSize(first)),
            0x8D => ((ushort)(address + 2 + (sbyte)first), 2),
            0x17 => ((ushort)(address + 3 + (short)((first << 8) | second)), 3),
            0x3F => (0xFFFA, 1),
            0x10 when first == 0x3F => (0xFFF4, 2),
            0x11 when first == 0x3F => (0xFFF2, 2),
            _ => null
        };
    }

    // The bytes an indexed postbyte and its offset take.
    private static int IndexedSize(byte postbyte)
    {
        if ((postbyte & 0x80) == 0) { return 1; }
        return (postbyte & 0x0F) switch
        {
            8 or 12 => 2,
            9 or 13 => 3,
            15 => 3,
            _ => 1
        };
    }

    private int? CallLength(ushort pc) => CallAt(_memory, pc, directPage: 0)?.Length;

    private static bool DirectIndexed(byte postbyte) =>
        (postbyte & 0x80) == 0 || ((postbyte & 0x10) == 0 && (postbyte & 0x0F) is not (0x0C or 0x0D or 0x0F));

    private bool StackDerived(int register) =>
        register == RegisterS || (_stackBases & (1 << register)) != 0;

    private bool TransferFromStack(int register) =>
        register is >= 1 and <= 4 && StackDerived(register + 2);

    private void SetStackBase(int register, bool derived)
    {
        if (register is < 3 or > 5) { return; }
        int bit = 1 << register;
        _stackBases = derived ? _stackBases | bit : _stackBases & ~bit;
    }

    /// <summary>
    ///  Gets the register transferred by a memory word load or store, if it can hold a stack base.
    /// </summary>
    /// <param name="opcode">The first opcode byte.</param>
    /// <param name="next">The next opcode byte when prefixed.</param>
    /// <returns>The frame register index, or zero when no tracked register is transferred.</returns>
    internal static int MemoryRegister(byte opcode, byte next) => (opcode == 0x11 ? next : opcode) switch
    {
        0x10 when next is 0x9E or 0xAE or 0xBE or 0x9F or 0xAF or 0xBF => 4,
        0x9E or 0xAE or 0xBE or 0x9F or 0xAF or 0xBF => 3,
        0xDE or 0xEE or 0xFE or 0xDF or 0xEF or 0xFF => 5,
        _ => 0
    };

    private static int LoadedRegister(byte opcode, byte next) => (opcode == 0x11 ? next : opcode) switch
    {
        0x10 when next is 0x8E or 0x9E or 0xAE or 0xBE => 4,
        0x8E or 0x9E or 0xAE or 0xBE => 3,
        0xCE or 0xDE or 0xEE or 0xFE => 5,
        _ => 0
    };

    private void TrackStackBases(
        in DebugFrame before, in DebugFrame after, byte opcode, byte next, ProcessorCycle? memoryCycle)
    {
        bool indexed = opcode is 0x30 or 0x31 or 0x33 && DirectIndexed(next) && StackDerived(3 + ((next >> 5) & 3));
        bool source = opcode is 0x1E or 0x1F && TransferFromStack(next >> 4);
        bool destination = opcode == 0x1E && TransferFromStack(next & 0x0F);
        bool userStack = opcode is 0x36 or 0x37 && StackDerived(5);
        byte operation = opcode is 0x10 or 0x11 ? next : opcode;
        bool indexedOperation = operation is >= 0x30 and <= 0x33
            or >= 0x60 and <= 0x6F
            or >= 0xA0 and <= 0xAF
            or >= 0xE0 and <= 0xEF;

        int loaded = LoadedRegister(opcode, next);
        if (opcode is 0x34 or 0x36) { TrackSavedBases(before, after, next, push: true, system: opcode == 0x34); }
        for (int register = 3; register <= 5; register++)
        {
            int change = (after[register] - before[register]) & 0xFFFF;
            bool autoIndex = indexedOperation && register != loaded && change is 1 or 2 or 0xFFFE or 0xFFFF;
            if (change != 0 && !autoIndex && !(register == 3 && opcode == 0x3A))
            {
                SetStackBase(register, derived: false);
            }
        }

        switch (opcode)
        {
            case 0x30: SetStackBase(3, indexed); break;
            case 0x31: SetStackBase(4, indexed); break;
            case 0x33: SetStackBase(5, indexed); break;
            case 0x1F: SetStackBase((next & 0x0F) + 2, source); break;
            case 0x1E:
                SetStackBase((next & 0x0F) + 2, source);
                SetStackBase((next >> 4) + 2, destination);
                break;
        }

        if (userStack) { SetStackBase(5, derived: true); }
        if (opcode is 0x35 or 0x37) { TrackSavedBases(before, after, next, push: false, system: opcode == 0x35); }
        if (memoryCycle is { } cycle) { TrackMemoryBase(after, opcode, next, cycle); }
    }

    private void TrackMemoryBase(in DebugFrame after, byte opcode, byte next, ProcessorCycle cycle)
    {
        int register = MemoryRegister(opcode, next);
        byte operation = opcode is 0x10 or 0x11 ? next : opcode;
        bool store = (operation & 0x0F) == 0x0F;
        if (register == 0 || cycle.Operation != (store ? BusOperation.Write : BusOperation.Read)) { return; }
        ushort slot = (ushort)(cycle.Address - 1);
        if (store)
        {
            _savedStackBases?.Remove(slot);
            if (StackDerived(register) && Word(slot) == after[register])
            {
                (_savedStackBases ??= [])[slot] = after[register];
            }
        }
        else if (_savedStackBases is { } saved
            && saved.TryGetValue(slot, out ushort value)
            && after[register] == value)
        {
            SetStackBase(register, derived: true);
        }
    }

    private void TrackSavedBases(in DebugFrame before, in DebugFrame after, byte mask, bool push, bool system)
    {
        if (!push && _savedStackBases is null) { return; }
        int address = system
            ? push ? after.StackPointer : before.StackPointer
            : push ? after[5] : before[5];

        // Stack masks lay out CC, A, B and DP before X, Y, U (or S on U's stack), and PC.
        int start = address;
        for (int bit = 0; bit < 4; bit++)
        {
            if ((mask & (1 << bit)) != 0) { address++; }
        }

        for (int bit = 4; bit <= 6; bit++)
        {
            if ((mask & (1 << bit)) == 0) { continue; }
            int register = bit == 6 && !system ? RegisterS : bit - 1;
            ushort slot = (ushort)address;
            if (push && StackDerived(register))
            {
                (_savedStackBases ??= [])[slot] = before[register];
            }
            else if (!push
                && _savedStackBases is { } saved
                && saved.TryGetValue(slot, out ushort value)
                && after[register] == value)
            {
                SetStackBase(register, derived: true);
            }

            address += 2;
        }

        if (!push && _savedStackBases is { } restored)
        {
            if ((mask & 0x80) != 0) { address += 2; }
            for (int offset = start; offset < address; offset++) { restored.Remove((ushort)offset); }
        }
    }

    private bool LoadsStack(in DebugFrame before, in DebugFrame after, byte opcode, byte next)
    {
        int register = 3 + ((next >> 5) & 3);
        bool savedBase = _calls.Count != 0
            && DebugStack.MovesToward(before.StackPointer, before[register], _calls[0].Base, 0xFFFF);

        bool sRelative = DirectIndexed(next) && (StackDerived(register) || before[register] == before.StackPointer || savedBase);
        bool allocation = sRelative && ((before.StackPointer - after.StackPointer) & 0xFFFF) <= 0x7FFF;

        return opcode == 0x10 && next is 0xCE or 0xDE or 0xEE or 0xFE
            || opcode == 0x1F && (next & 0x0F) == 4
            || opcode == 0x1E && ((next & 0x0F) == 4 || (next >> 4) == 4)
            || opcode == 0x37 && (next & 0x40) != 0
            || opcode == 0x32 && !allocation;
    }

    private bool Restores(int before, int after)
    {
        for (int index = _calls.Count - 1; index >= 0; index--)
        {
            var call = _calls[index];
            if (!DebugStack.MovesToward(before, after, call.Base, 0xFFFF)
                || (call.Visible && Word(call.Stack) != call.Return))
            {
                continue;
            }

            if (index != _calls.Count - 1)
            {
                for (int removed = _calls.Count - 1; removed > index; removed--)
                {
                    if (_calls[removed].Visible) { _visibleCalls--; }
                    _calls.RemoveAt(removed);
                }

                ResetCount++;
            }

            return true;
        }

        return false;
    }

    private bool TransferAllocates(int before, int after, byte opcode, byte next)
    {
        int source = next >> 4;
        int destination = next & 0x0F;
        bool fromStack = opcode == 0x1F && destination == 4 && TransferFromStack(source)
            || opcode == 0x1E && (destination == 4 && TransferFromStack(source)
                || source == 4 && TransferFromStack(destination));

        if (!fromStack || _calls.Count == 0) { return false; }
        var call = _calls[^1];
        return DebugStack.Allocates(before, after, call.Base, 0xFFFF)
            && (!call.Visible || Word(call.Stack) == call.Return);
    }

    private void Push(in DebugFrame caller, ushort returnAddress, int stack, int stackBase, bool interrupt)
    {
        if (_calls.Count == MaximumCalls)
        {
            ResetCount++;
            if (_calls[0].Visible) { _visibleCalls--; }
            _calls.RemoveAt(0);
        }

        _calls.Add((caller, returnAddress, stack, stackBase, interrupt, true, _nextIdentity++));
        _visibleCalls++;
    }

    private void Prune()
    {
        for (int i = _calls.Count - 1; i >= 0; i--)
        {
            var call = _calls[i];

            // A stack pointer above the call's slot has unwound past it; one far below is another stack.
            bool unwound = _stack >= 0 && ((call.Stack - _stack) & 0xFFFF) > 0x8000;
            if (unwound)
            {
                if (call.Visible) { _visibleCalls--; }
                _calls.RemoveAt(i);
            }
            else if (call.Visible && Word(call.Stack) != call.Return)
            {
                // Hide a rewritten caller, retaining its stack bounds until that frame unwinds.
                call.Visible = false;
                _calls[i] = call;
                _visibleCalls--;
            }
        }
    }

    // The 6809 stores words high byte first.
    private ushort Word(int address) =>
        (ushort)((_memory.Peek((ushort)address) << 8) | _memory.Peek((ushort)(address + 1)));
}
