// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Tracks the words in progress on a Jupiter Ace, from FORTH's return stack, which is the Z80's.
/// </summary>
/// <remarks>
///  <para>
///   The ROM's <c>Next</c> leaves on the stack the place where a list goes on while a word of it runs. If that word is
///   a list too, or machine code that runs one, the place stays there until the word ends: by the list's <c>;</c> or
///   <c>EXIT</c>, or in machine code. So a word is a call when the next cell to run is not after it and the place is
///   still on the stack, and the call ends when the place is off the stack and is the next cell to run.
///  </para>
///  <para>
///   The return stack also has what <c>&gt;R</c> and <c>DO</c> put there, and a word may take its own return place off
///   to look at or change it, and run other words before it puts it back. So a call whose place is off
///   the stack is suspended and stays, until a list ends that was called before it. <c>QUIT</c> and an error empty the
///   stack, which shows as FORTH takes the next line.
///  </para>
/// </remarks>
/// <param name="peek">Reads a byte without side effects.</param>
internal sealed class JupiterAceForthCallStack(Func<uint, byte> peek) : IDebugCallStack
{
    private readonly List<JupiterAceForthCall> _calls = [];
    private ulong _next = 1;
    private ulong _watched;
    private FrameEnding? _ending;
    private int _stackPointer;

    /// <inheritdoc/>
    public ulong Next => _next;

    /// <inheritdoc/>
    public ulong? Innermost => _calls.Count == 0 ? null : _calls[^1].Identity;

    /// <summary>
    ///  Records what a word of a list did, at the next one that runs.
    /// </summary>
    /// <param name="before">The registers as it started.</param>
    /// <param name="after">The registers now.</param>
    /// <param name="size">The bytes it took in its list, with its operands.</param>
    /// <param name="exits">Whether it is the end of a list, <c>;</c> or <c>EXIT</c>.</param>
    internal void Complete(in DebugFrame before, in DebugFrame after, int size, bool exits)
    {
        int stackPointer = after.StackPointer;
        _stackPointer = stackPointer;
        int popped = before.StackPointer;
        int program = (int)after.ProgramCounter;
        if (exits)
        {
            // The word may have moved its place on the stack, to leave a number under it, or changed it, to go on
            // elsewhere. If neither fits, the calls whose places are off the stack are gone.
            if (EndFrom(call => call.Place == program, FrameEnding.Returned)) { return; }
            if (EndFrom(call => call.Slot == popped, FrameEnding.Returned)) { return; }
            while (_calls.Count != 0 && _calls[^1].Slot < stackPointer) { End(_calls.Count - 1, FrameEnding.Lost); }
            return;
        }

        if (EndFrom(call => call.Place == program && call.Slot < stackPointer, FrameEnding.Returned)) { return; }
        int slot = before.StackPointer - 2;
        if (stackPointer > slot) { return; }
        ushort place = Word(slot);
        if (place != (ushort)(before.ProgramCounter + 2) && place != (ushort)(before.ProgramCounter + size)) { return; }
        if (after.ProgramCounter == place) { return; }

        // The same call again, whose word had gone on elsewhere.
        EndFrom(call => call.Place == place && call.Slot == slot, FrameEnding.Lost);
        if (_calls.Count == CallFrames.MaximumFrames) { End(0, FrameEnding.Lost); }
        _calls.Add(new(_next++, before, slot, place));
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
        index >= 1 && index <= _calls.Count && _calls[^index].Slot < stackPointer;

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

    // Ends the last call that fits, and those that it made, which are lost.
    private bool EndFrom(Predicate<JupiterAceForthCall> fits, FrameEnding ending)
    {
        int found = _calls.FindLastIndex(fits);
        if (found < 0) { return false; }
        for (int index = _calls.Count - 1; index > found; index--) { End(index, FrameEnding.Lost); }
        End(found, ending);
        return true;
    }

    private void End(int index, FrameEnding ending)
    {
        if (_calls[index].Identity == _watched) { _ending = ending; }
        _calls.RemoveAt(index);
    }

    private ushort Word(int address) => (ushort)(peek((ushort)address) | (peek((ushort)(address + 1)) << 8));
}
