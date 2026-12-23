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
///   (GPL Programmer's Guide §4.2). <c>FETCH</c> steps the address past the byte it reads, so the return address is
///   read from the stack when it is asked for. <c>PARSE</c> has the console ROM evaluate an expression, whose parts
///   may be GPL's to evaluate; it stores its operand's address with the first bit set, and the console ROM goes back
///   to the instruction after it once the expression ends, at a <c>CONT</c> or <c>RTNB</c>. <c>SWGR</c> is a call to
///   another set of GROMs, whose <c>RTGR</c> takes the set off the stack and goes back.
///  </para>
///  <para>
///   The stack is looked at where the interpreter fetches an instruction, so what the console ROM puts there and takes
///   off within one instruction is no call. Nor is <c>EXEC</c>, which GPL doesn't come back from: the statements that
///   are GPL's run with no frame for it.
///  </para>
///  <para>
///   A frame ends when an instruction goes back through it, and those above it then are lost. The stack pointer is also
///   a byte that GPL changes as any other: a routine that lowers it, to drop its return address or to look at an outer
///   one, may put it back, so the frames above it are suspended until it comes back, a call is made below them, or
///   their address on the stack changes.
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
    private const byte ParseOpcode = 0x0E;

    // The first opcode of formats 1 and 6 (§3.2), which change the stack pointer as any byte in memory. Those below
    // are taken to change it as the console ROM does, though a MOVE can write it too; so does SWGR, one of format 1's.
    private const byte FirstWithOperands = 0x80;
    private const byte SwitchGromOpcode = 0xF8;
    private const byte SwitchGromMask = 0xFC;

    // What PARSE's address on the stack has added.
    private const ushort ParseMark = 0x8000;

    private readonly List<GplCallFrame> _calls = [];
    private readonly Func<ushort, byte> _peek;
    private ulong _next = 1;
    private ulong _watched;
    private FrameEnding? _ending;
    private int _stackPointer;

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
        _stackPointer = after.StackPointer;
        bool wentBack = after.StackPointer < before.StackPointer && opcode < FirstWithOperands;
        for (int index = _calls.Count - 1; index >= 0; index--)
        {
            GplCallFrame call = _calls[index];
            if (call.Slot <= after.StackPointer)
            {
                if (call.Suspended is null) { continue; }
                if (call.Suspended != Word(call.Slot)) { End(index, FrameEnding.Lost); }
                else { _calls[index] = call with { Suspended = null }; }
            }
            else if (wentBack)
            {
                bool returned = Return(call) == after.ProgramCounter
                    || (opcode is ReturnOpcode or ReturnWithConditionOpcode && call.Slot == before.StackPointer);

                End(index, returned ? FrameEnding.Returned : FrameEnding.Lost);
            }
            else if (call.Suspended is null)
            {
                _calls[index] = call with { Suspended = Word(call.Slot) };
            }
            else if (call.Suspended != Word(call.Slot))
            {
                End(index, FrameEnding.Lost);
            }
        }

        int slot = before.StackPointer + 2;
        bool pushes = opcode < FirstWithOperands || (opcode & SwitchGromMask) == SwitchGromOpcode;
        if (after.StackPointer < slot || !pushes) { return; }
        ushort stored = Word(slot);
        bool parse = opcode == ParseOpcode && stored == (ushort)(before.ProgramCounter + 1 + ParseMark);
        if (!parse && stored - (int)before.ProgramCounter is < 1 or > LongestInstruction) { return; }
        for (int index = _calls.Count - 1; index >= 0 && _calls[index].Slot >= slot; index--)
        {
            End(index, FrameEnding.Lost);
        }

        if (_calls.Count == CallFrames.MaximumFrames) { End(0, FrameEnding.Lost); }
        _calls.Add(new(_next++, before, slot, parse));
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
    public bool IsSuspended(int index) => IsSuspended(index, _stackPointer);

    /// <inheritdoc/>
    public bool IsSuspended(int index, int stackPointer) =>
        index >= 1 && index <= _calls.Count && _calls[^index].Slot > stackPointer;

    /// <inheritdoc/>
    public bool InInterrupt() => false;

    /// <inheritdoc/>
    public bool IsInterrupted(int index) => false;

    /// <inheritdoc/>
    public int Depth() => _calls.Count;

    /// <inheritdoc/>
    public (uint Address, int StackPointer)? ReturnTarget() =>
        _calls.Count == 0 ? null : (Return(_calls[^1]), _calls[^1].Caller.StackPointer);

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

    // Where a call goes back to: PARSE, past its operand.
    private ushort Return(in GplCallFrame call) => call.Parse
        ? (ushort)(call.Caller.ProgramCounter + 2)
        : Word(call.Slot);

    private ushort Word(int address) => (ushort)((_peek((ushort)address) << 8) | _peek((ushort)(address + 1)));
}
