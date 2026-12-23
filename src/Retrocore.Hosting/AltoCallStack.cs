// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;

namespace Retrocore.Hosting;

/// <summary>
///  Tracks the calls of the Alto's emulated instructions, which leave nothing on a stack: <c>JSR</c>, <c>JSRII</c>,
///  <c>JSRIS</c> and the interrupts.
/// </summary>
/// <remarks>
///  <para>
///   A call puts its return address in AC3 (Alto Hardware Manual, section 3.1), and the routine jumps there, or a few
///   words past it when words for it follow the call. A BCPL procedure returns a word past it, where the call keeps
///   the number of its arguments, and the runtime's <c>GETFRAME</c> past the frame's size (Alto Operating System
///   Reference Manual, section 4.8). An interrupt keeps the interrupted address in memory, and <c>BRI</c> goes back to
///   it.
///  </para>
///  <para>
///   So a frame ends when a jump lands on its return address, or up to <see cref="InlineWords"/> words past it, with
///   the caller's AC2, which has its stack frame in BCPL. Failing that, AC3 may still have the return address, as when
///   BCPL's <c>Dvec</c> returns having moved the stack frame; and failing both, a landing there ends the innermost
///   call, as when a routine in assembly returns with AC2 changed. A direct <c>JMP</c>, in page 0 or relative, counts
///   as one within its routine, and ends none. The calls made within one that returns were abandoned, and are lost
///   with it.
///  </para>
///  <para>
///   Two uses of <c>JSR</c> in BCPL's code are no calls, as Bravo and the Executive show. One steps over a string or a
///   table to get its address, or is a <c>JSR .+1</c> to get its own: it is a <c>JSR</c> ahead to a <c>MOV 3 0</c> or
///   <c>MOV 3 1</c>, or over exactly a string to anything but the <c>STA 3 1,2</c> that begins a procedure. The other
///   goes through a vector in page 0 to a routine of the runtime's that goes on somewhere else in the procedure, for a
///   switch or a jump too far for <c>JMP</c>, or returns from the procedure. The first is no frame here, and the
///   second's ends as the routine jumps, with AC2 as it was, to somewhere nearer the call than the routine.
///  </para>
///  <para>
///   An interrupt is a frame when it comes to a handler that <c>INTVEC</c> (words 501B-517B) points to: the microcode
///   goes back to the program when no channel that waits is active (Alto Hardware Manual, section 3.2). <c>EIR</c>
///   takes one that waited while interrupts were off itself, before the instruction after it. An interrupt's frame
///   ends when a <c>BRI</c> goes to the address it interrupted, and not at the <c>BRI</c> of a handler that hands the
///   interrupt to another, as the operating system's does, or that takes the next interrupt.
///  </para>
///  <para>
///   Bravo's runtime is in the control RAM, behind opcodes of the 60000B-77777B group that the ROM leaves to it, so
///   one of that group that goes on elsewhere counts as a jump. One that goes on at itself was interrupted, as
///   <c>BLT</c> can be, and is none.
///  </para>
///  <para>
///   That is this model's reading: the manuals describe the instructions and BCPL's convention, not one for every
///   program. A BCPL <c>goto</c> through a variable is a <c>JSR</c> too, and stays as a frame until the procedure
///   returns; so does a <c>JSR</c> to something else than those over a table, or over a string that is empty, of one
///   character, or begins with a character below 10B. A program in assembly can break it more. A routine that is the
///   next word gets no frame, nor one ahead of a call that is relative or through AC3 when it begins with <c>MOV 3
///   0</c> or <c>MOV 3 1</c>, or has what looks like a string before it. One called through page 0 loses its frame at
///   an indirect or indexed jump to somewhere nearer the call, and one that returns by a direct <c>JMP</c> keeps it. A
///   call made again from the same place with the same AC2 counts as one that never came back the time before, as when
///   a program replaces another in memory, so recursion that leaves AC2 alone has only its last level's frame.
///  </para>
///  <para>
///   Nothing is on a stack, so no frame is ever suspended.
///  </para>
/// </remarks>
internal sealed class AltoCallStack : IDebugCallStack
{
    /// <summary>
    ///  The words past a call's return address that a jump may land and still return from it.
    /// </summary>
    internal const int InlineWords = 4;

    private const ushort EnableInterrupts = 0x6201;
    private const ushort BranchAndReturn = 0x6202;
    private const int SavedProgramCounter = 0x140;
    private const int InterruptVector = 0x141;
    private const int InterruptChannels = 15;
    private const int CallThroughPageZero = 0x0C;
    private const int RelativeCall = 0x09;
    private const int IndexedCall = 0x0B;
    private const ushort MoveReturnToAC0 = 0xE200;
    private const ushort MoveReturnToAC1 = 0xEA00;
    private const ushort SaveReturnInFrame = 0x5A01;

    // A string's first character is this or more; a jump through a register, such as JMP 0,3, has less in that byte.
    private const int FirstCharacter = 8;

    private readonly AltoMachine _machine;
    private readonly List<AltoCallFrame> _frames = [];
    private ulong _next = 1;
    private ulong _watched;
    private FrameEnding? _ending;
    private AltoTransfer _transfer;
    private DebugFrame _caller;
    private ushort _from;
    private int _boots;

    /// <summary>
    ///  Creates the tracker.
    /// </summary>
    /// <param name="machine">The machine, between boots.</param>
    internal AltoCallStack(AltoMachine machine)
    {
        _machine = machine;
        _boots = machine.Boots;
    }

    /// <inheritdoc/>
    public ulong Next => _next;

    /// <inheritdoc/>
    public ulong? Innermost => _frames.Count == 0 ? null : _frames[^1].Identity;

    /// <summary>
    ///  Notes the instruction about to run, or the interrupt taken in its place.
    /// </summary>
    /// <param name="interrupt">Whether an interrupt is taken.</param>
    internal void Starts(bool interrupt)
    {
        ushort instruction = _machine.Memory.Bank(0)[AltoDebugTarget.NextWordOf(_machine)];
        _transfer = interrupt
            ? AltoTransfer.Interrupt
            : (instruction >> 11, instruction >> 8, instruction) switch
            {
                (_, _, BranchAndReturn) => AltoTransfer.InterruptReturn,
                (_, _, EnableInterrupts) => AltoTransfer.InterruptsOn,
                (0, not (0 or 1), _) => AltoTransfer.Jump,
                (_, >= 0x60 and < 0x80 and not (0x69 or 0x6A), _) => AltoTransfer.Special,
                (1, _, _) or (_, 0x69 or 0x6A, _) => AltoTransfer.Call,
                _ => AltoTransfer.None
            };

        _from = AltoDebugTarget.NextWordOf(_machine);
        if (_transfer is AltoTransfer.Call or AltoTransfer.Interrupt or AltoTransfer.InterruptsOn)
        {
            _caller = AltoDebugTarget.FrameOf(_machine);
        }
    }

    /// <summary>
    ///  Follows what that did, as the emulator comes to the next instruction.
    /// </summary>
    internal void Arrives()
    {
        if (_machine.Boots != _boots)
        {
            Reset();
            return;
        }

        AltoTransfer transfer = _transfer;
        _transfer = AltoTransfer.None;
        if (transfer == AltoTransfer.None) { return; }
        ushort now = AltoDebugTarget.NextWordOf(_machine);
        switch (transfer)
        {
            case AltoTransfer.Interrupt when IsHandler(now):
                Push(_from, now, interrupt: true);
                break;
            case AltoTransfer.Call when StepsOverData(now):
                break;
            case AltoTransfer.Call:
                Push((ushort)(_from + 1), now, interrupt: false);
                break;
            case AltoTransfer.InterruptsOn when now != _from + 1 && IsHandler(now):
                // The program goes on after the EIR, which leaves the accumulators alone.
                _from++;
                _caller.ProgramCounter = (uint)_from * 2;
                _caller[0] = _from;
                Push(_from, now, interrupt: true);
                break;
            case AltoTransfer.InterruptReturn:
                ReturnFromInterrupt(now);
                break;
            case AltoTransfer.Special when (ushort)(now - _from) <= 2:
                break;
            case AltoTransfer.Jump or AltoTransfer.Special:
                Land(now, stack: _machine.Engine.R[1], link: _machine.Engine.R[0]);
                break;
        }
    }

    /// <inheritdoc/>
    public void Reset()
    {
        for (int index = _frames.Count - 1; index >= 0; index--) { End(index, FrameEnding.Lost); }
        _transfer = AltoTransfer.None;
        _boots = _machine.Boots;
    }

    /// <inheritdoc/>
    public DebugFrame[] Frames(in DebugFrame current)
    {
        DebugFrame[] frames = new DebugFrame[_frames.Count + 1];
        frames[0] = current;
        for (int index = 0; index < _frames.Count; index++) { frames[index + 1] = _frames[^(index + 1)].Caller; }
        return frames;
    }

    /// <inheritdoc/>
    public bool IsSuspended(int index) => false;

    /// <inheritdoc/>
    public bool IsSuspended(int index, int stackPointer) => false;

    /// <inheritdoc/>
    public bool InInterrupt() => _frames.Exists(frame => frame.Interrupt);

    /// <inheritdoc/>
    public bool IsInterrupted(int index) => index >= 1 && index <= _frames.Count && _frames[^index].Interrupt;

    /// <inheritdoc/>
    public int Depth() => _frames.Count;

    /// <inheritdoc/>
    public (uint Address, int StackPointer)? ReturnTarget() =>
        _frames.Count == 0 ? null : ((uint)_frames[^1].Return * 2, 0);

    /// <inheritdoc/>
    public bool TrackedSince(ulong identity) => _frames.Count > 0 && _frames[^1].Identity >= identity;

    /// <inheritdoc/>
    public void Watch(ulong identity)
    {
        _watched = identity;
        _ending = null;
    }

    /// <inheritdoc/>
    public FrameEnding? Ending(ulong identity)
    {
        if (_frames.Exists(frame => frame.Identity == identity)) { return null; }
        return identity == _watched ? _ending ?? FrameEnding.Lost : FrameEnding.Lost;
    }

    private void Push(ushort returnAddress, ushort entry, bool interrupt)
    {
        ushort stack = (ushort)_caller[3];
        int again = _frames.FindIndex(frame =>
            frame.Return == returnAddress && frame.Base == stack && frame.Interrupt == interrupt);

        if (again >= 0) { Cut(again, FrameEnding.Lost); }
        if (_frames.Count == CallFrames.MaximumFrames) { End(0, FrameEnding.Lost); }
        bool vector = !interrupt && _machine.Memory.Bank(0)[_from] >> 8 == CallThroughPageZero;
        _frames.Add(new(_next++, _caller, returnAddress, stack, interrupt, vector ? entry : null));
    }

    // Ends the call that a jump returns from, if any.
    private void Land(ushort address, ushort stack, ushort link)
    {
        int returns = _frames.FindLastIndex(frame => Returns(frame) && frame.Base == stack);
        if (returns < 0) { returns = _frames.FindLastIndex(frame => Returns(frame) && frame.Return == link); }
        if (returns < 0 && _frames.Count != 0)
        {
            AltoCallFrame innermost = _frames[^1];
            bool goesOn = innermost.Vectored is { } entry
                && innermost.Base == stack
                && Math.Abs(address - innermost.Return) < Math.Abs(address - entry);

            if (goesOn || Returns(innermost)) { returns = _frames.Count - 1; }
        }

        if (returns >= 0) { Cut(returns, FrameEnding.Returned); }

        bool Returns(AltoCallFrame frame) =>
            (ushort)(address - frame.Return) <= (frame.Interrupt ? 0 : InlineWords);
    }

    // Ends the interrupt that a BRI returns from, or only the calls within it when the BRI comes to another handler.
    private void ReturnFromInterrupt(ushort address)
    {
        bool another = IsHandler(address);
        ushort interrupted = another ? _machine.Memory.Bank(0)[SavedProgramCounter] : address;
        int index = _frames.FindLastIndex(frame => frame.Interrupt && frame.Return == interrupted);
        if (index < 0) { return; }
        if (!another)
        {
            Cut(index, FrameEnding.Returned);
            return;
        }

        for (int inner = _frames.Count - 1; inner > index; inner--) { End(inner, FrameEnding.Lost); }
    }

    // Whether an address is that of an interrupt channel's handler (section 3.2).
    private bool IsHandler(ushort address) =>
        _machine.Memory.Bank(0).Slice(InterruptVector, InterruptChannels).Contains(address);

    // Whether a call only steps over the data after it: a JSR ahead, relative or through AC3 when that is too far.
    private bool StepsOverData(ushort to)
    {
        Span<ushort> memory = _machine.Memory.Bank(0);
        int data = _from + 1;
        int words = to - data;
        if (words < 0 || memory[_from] >> 8 is not (RelativeCall or IndexedCall)) { return false; }
        if (words == 0 || memory[to] is MoveReturnToAC0 or MoveReturnToAC1) { return true; }

        // A string's first byte is its length. A single word may be a jump to where the call goes on.
        return words > 1
            && words == ((memory[data] >> 8) / 2) + 1
            && (memory[data] & 0xFF) >= FirstCharacter
            && memory[to] != SaveReturnInFrame;
    }

    // Ends a frame, and as lost the ones within it.
    private void Cut(int index, FrameEnding ending)
    {
        for (int inner = _frames.Count - 1; inner > index; inner--) { End(inner, FrameEnding.Lost); }
        End(index, ending);
    }

    private void End(int index, FrameEnding ending)
    {
        if (_frames[index].Identity == _watched) { _ending = ending; }
        _frames.RemoveAt(index);
    }
}
