// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Tracks GPL's calls, from the subroutine stack the console ROM's interpreter keeps in the scratchpad.
/// </summary>
/// <remarks>
///  <para>
///   The byte at <c>&gt;8373</c> is the low byte of the stack's address, and the stack grows up: <c>CALL</c> adds 2
///   to it and stores the GROM address after the instruction there, and <c>RTN</c> and <c>RTNC</c> go back to it
///   (GPL Programmer's Guide §4.2). <c>PARSE</c> and others that have the console ROM run more GPL keep their return
///   address there the same way, so any instruction that leaves such an address made a call. <c>FETCH</c> steps the
///   address past the byte it reads, so the return address is read from the stack when it is asked for.
///  </para>
///  <para>
///   The stack is looked at where the interpreter fetches an instruction, so what the console ROM puts there and takes
///   off within one instruction is no call. A frame ends once the stack is below its address: returned from, when the
///   instruction was a return or GPL went on at the address, and else abandoned, as code that drops an address to
///   return to an outer caller does.
///  </para>
/// </remarks>
internal sealed class GplCallStack : IDebugCallStack
{
    /// <summary>
    ///  GPL's longest instruction, a <c>MOVE</c>.
    /// </summary>
    internal const int LongestInstruction = 13;

    private const byte ReturnOpcode = 0x00;
    private const byte ReturnWithConditionOpcode = 0x01;

    // Each call's identity, its caller's registers at the call, and where its return address is.
    private readonly List<(ulong Identity, DebugFrame Caller, int Slot)> _calls = [];
    private readonly Func<ushort, byte> _peek;
    private ulong _next = 1;
    private ulong _watched;
    private FrameEnding? _ending;

    /// <summary>
    ///  Creates the tracker over the processor's memory, which has the stack.
    /// </summary>
    /// <param name="peek">Reads a byte without side effects.</param>
    internal GplCallStack(Func<ushort, byte> peek) => _peek = peek;

    /// <inheritdoc/>
    public ulong Next => _next;

    /// <inheritdoc/>
    public ulong? Innermost => _calls.Count == 0 ? null : _calls[^1].Identity;

    /// <summary>
    ///  Records what an instruction did, at the interpreter's fetch of the next.
    /// </summary>
    /// <param name="before">The registers at its own fetch.</param>
    /// <param name="after">The registers now.</param>
    /// <param name="opcode">Its opcode.</param>
    internal void Complete(in DebugFrame before, in DebugFrame after, byte opcode)
    {
        int last = _calls.Count - 1;
        while (last >= 0 && _calls[last].Slot > after.StackPointer)
        {
            // The outermost of the calls that end is the one returned from.
            bool outermost = last == 0 || _calls[last - 1].Slot <= after.StackPointer;
            bool returned = outermost
                && (opcode is ReturnOpcode or ReturnWithConditionOpcode
                    || Word(_calls[last].Slot) == after.ProgramCounter);

            End(last--, returned ? FrameEnding.Returned : FrameEnding.Lost);
        }

        int slot = before.StackPointer + 2;
        if (after.StackPointer < slot) { return; }
        int past = Word(slot) - (int)before.ProgramCounter;
        if (past is < 1 or > LongestInstruction) { return; }
        if (_calls.Count == CallFrames.MaximumFrames) { End(0, FrameEnding.Lost); }
        _calls.Add((_next++, before, slot));
    }

    /// <inheritdoc/>
    public void Reset()
    {
        for (int index = _calls.Count - 1; index >= 0; index--) { End(index, FrameEnding.Lost); }
    }

    /// <inheritdoc/>
    public DebugFrame[] Frames(in DebugFrame current)
    {
        DebugFrame[] frames = new DebugFrame[_calls.Count + 1];
        frames[0] = current;
        for (int index = 0; index < _calls.Count; index++) { frames[index + 1] = _calls[^(index + 1)].Caller; }
        return frames;
    }

    /// <inheritdoc/>
    public bool IsSuspended(int index) => false;

    /// <inheritdoc/>
    public bool IsSuspended(int index, int stackPointer) => false;

    /// <inheritdoc/>
    public bool InInterrupt() => false;

    /// <inheritdoc/>
    public bool IsInterrupted(int index) => false;

    /// <inheritdoc/>
    public int Depth() => _calls.Count;

    /// <inheritdoc/>
    public (uint Address, int StackPointer)? ReturnTarget() =>
        _calls.Count == 0 ? null : (Word(_calls[^1].Slot), _calls[^1].Caller.StackPointer);

    /// <inheritdoc/>
    public bool TrackedSince(ulong identity) => _calls.Count > 0 && _calls[^1].Identity >= identity;

    /// <inheritdoc/>
    public void Watch(ulong identity)
    {
        _watched = identity;
        _ending = null;
    }

    /// <inheritdoc/>
    public FrameEnding? Ending(ulong identity)
    {
        if (_calls.Exists(call => call.Identity == identity)) { return null; }
        return identity == _watched ? _ending ?? FrameEnding.Lost : FrameEnding.Lost;
    }

    private void End(int index, FrameEnding ending)
    {
        if (_calls[index].Identity == _watched) { _ending = ending; }
        _calls.RemoveAt(index);
    }

    private ushort Word(int address) => (ushort)((_peek((ushort)address) << 8) | _peek((ushort)(address + 1)));
}
