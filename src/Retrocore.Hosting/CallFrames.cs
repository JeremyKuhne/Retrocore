// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The calls and interrupts a CPU's tracker has seen begin and not yet end, and how each ended: the contract every
///  tracker keeps.
/// </summary>
/// <remarks>
///  <para>
///   A frame is pushed by a call, a software interrupt or an interrupt, and is identified for the session's life. Its
///   top is the highest stack pointer at which its return address's last byte to be pulled is still on the stack, which
///   may lie above other bytes the push stacked, as a 6502 interrupt's P. It ends in one of four ways, each observed
///   rather than inferred, which <see cref="FrameEnding"/> reports as returned or lost. It returned when an instruction
///   that does not load the stack pointer moves it up from at or below the top to above it, popping the return
///   address's last byte, as a return, a pull or an adjustment does (a wider pointer than the 6502's moves up by less
///   than half its range, so a push never seems to); a pull of the bytes stacked below the return address, as a
///   handler's pull of P that pushes it back, ends nothing. The calls made within it that are still tracked on its
///   stack, suspended by a load that left them, were abandoned, as a longjmp out of them does, and are lost with it. It
///   was overwritten when, while suspended, its return address is no longer where the push put it; replaced when
///   another call or interrupt pushes its return address over the same place; forgotten by a reset, a run that follows
///   no calls, a 6502 stack page that wraps, or more frames than the tracker keeps. All but returning lose the frame.
///  </para>
///  <para>
///   Loading the stack pointer ends nothing: it may switch stacks, allocate or free locals, or restore a saved pointer,
///   and nothing at the load tells which. A frame whose top is below the stack pointer, or on a stack not in use, is
///   suspended: still tracked, and active again once the stack pointer comes back to it.
///  </para>
///  <para>
///   An active frame is on the stack, where no push reaches it unless its routine pulled the address's first byte, so a
///   change to its return address is its routine rewriting where it returns, as one that skips inline data does, or
///   pushes a byte in place of the one it pulled; the frame still ends when that address is popped. Only a suspended
///   frame's stack can be reused, so only its return address changing loses it, checked as of the instruction that
///   changed it.
///  </para>
/// </remarks>
internal sealed class CallFrames
{
    /// <summary>
    ///  The most frames kept; a deeper recursion forgets the oldest.
    /// </summary>
    internal const int MaximumFrames = 4096;

    private readonly List<CallFrame> _frames = [];
    private readonly bool _pageStack;
    private readonly bool _pointsAtLastByte;
    private readonly int _returnBytes;
    private readonly int _stackMask;
    private readonly Func<CallFrame, bool> _intact;
    private ulong _next = 1;
    private ulong _watched;
    private FrameEnding? _ending;

    /// <summary>
    ///  Creates the frames of a CPU.
    /// </summary>
    /// <param name="pageStack">
    ///  Whether the stack pointer is the 6502's eight bits within a page, compared as is, rather than a wider pointer
    ///  that wraps, 16 bits or the 68000's 24, compared within half its range.
    /// </param>
    /// <param name="pointsAtLastByte">
    ///  Whether the stack pointer points at the last byte pushed, the lowest on the stack, as the Z80's, 8080's and
    ///  6809's do, rather than the free byte below it, as the 6502's and 6800's do.
    /// </param>
    /// <param name="intact">Whether a frame's return address is still where its push put it.</param>
    /// <param name="returnBytes">The bytes of a return address: two, or the 68000's four.</param>
    /// <param name="stackMask">
    ///  The mask of a stack pointer that is not the 6502's: $FFFF for a 16-bit CPU's, or the 68000's 24 address bits.
    /// </param>
    internal CallFrames(
        bool pageStack,
        bool pointsAtLastByte,
        Func<CallFrame, bool> intact,
        int returnBytes = 2,
        int stackMask = 0xFFFF)
    {
        _pageStack = pageStack;
        _pointsAtLastByte = pointsAtLastByte;
        _intact = intact;
        _returnBytes = returnBytes;
        _stackMask = stackMask;
    }

    /// <summary>
    ///  Gets the frames, oldest first.
    /// </summary>
    internal IReadOnlyList<CallFrame> All => _frames;

    /// <summary>
    ///  Gets the identity the next frame will have, so a step can tell the frames it begins from the ones before it.
    /// </summary>
    internal ulong Next => _next;

    /// <summary>
    ///  Gets the innermost frame's identity, or null when there is none.
    /// </summary>
    internal ulong? Innermost => _frames.Count == 0 ? null : _frames[^1].Identity;

    /// <summary>
    ///  Pushes a frame.
    /// </summary>
    /// <param name="caller">The caller's registers at the call.</param>
    /// <param name="returnAddress">Where the frame returns.</param>
    /// <param name="stack">The stack it is on, as the machine numbers its stacks.</param>
    /// <param name="slot">
    ///  Where its return address's first byte is: an address, or for the 6502 an offset in the stack page, which may
    ///  pass the page's end only on a stack that wrapped.
    /// </param>
    /// <param name="interrupt">
    ///  Whether an interrupt pushed it, or the 6502's <c>BRK</c>, which stacks as one; other software interrupts count
    ///  as calls.
    /// </param>
    internal void Push(in DebugFrame caller, uint returnAddress, int stack, int slot, bool interrupt)
    {
        for (int i = _frames.Count - 1; i >= 0; i--)
        {
            if (_frames[i].Stack == stack && Overlaps(_frames[i].Slot, slot)) { End(i, FrameEnding.Lost); }
        }

        if (_frames.Count == MaximumFrames) { End(0, FrameEnding.Lost); }

        // The address's highest-addressed byte, the last to be pulled, is the slot's plus the return address's bytes
        // less one. A pointer at the lowest byte on the stack holds it up to that byte's own address; one at the free
        // byte below, up to the address below it.
        int last = slot + _returnBytes - 1;
        int top = _pointsAtLastByte ? last : last - 1;
        if (!_pageStack) { top &= _stackMask; }
        _frames.Add(new(_next++, caller, returnAddress, top, stack, slot, interrupt));
    }

    /// <summary>
    ///  Follows an instruction's or a response's move of the stack pointer, ending the frames it popped.
    /// </summary>
    /// <param name="before">The stack pointer before.</param>
    /// <param name="after">The stack pointer after.</param>
    /// <param name="stack">The stack in use.</param>
    /// <param name="load">Whether it loaded the stack pointer, which pops nothing.</param>
    internal void Moved(int before, int after, int stack, bool load)
    {
        // A frame suspended before a push, whose return address changed, was overwritten while suspended, even when the
        // push that wrote its last byte to be pulled brought the stack pointer back to it. One that stays suspended is
        // pruned below.
        if (after != before && !Rose(before, after)) { Prune(before, stack); }
        if (!load && Rose(before, after))
        {
            for (int i = _frames.Count - 1; i >= 0; i--)
            {
                CallFrame frame = _frames[i];
                if (frame.Stack != stack || !Holds(before, frame.Top) || Holds(after, frame.Top)) { continue; }

                // A call ends after every call made within it, so those of its stack still tracked, suspended by a load
                // that left them, were abandoned, as a longjmp out of them does.
                for (int inner = _frames.Count - 1; inner > i; inner--)
                {
                    if (_frames[inner].Stack == stack && !Holds(after, _frames[inner].Top))
                    {
                        End(inner, FrameEnding.Lost);
                    }
                }

                End(i, FrameEnding.Returned);
            }
        }

        Prune(after, stack);
    }

    /// <summary>
    ///  Forgets every frame on a stack, as when it wraps.
    /// </summary>
    /// <param name="stack">The stack.</param>
    internal void Forget(int stack)
    {
        for (int i = _frames.Count - 1; i >= 0; i--)
        {
            if (_frames[i].Stack == stack) { End(i, FrameEnding.Lost); }
        }
    }

    /// <summary>
    ///  Forgets every frame.
    /// </summary>
    internal void Reset()
    {
        for (int i = _frames.Count - 1; i >= 0; i--) { End(i, FrameEnding.Lost); }
    }

    /// <summary>
    ///  Ends the suspended frames whose return address is no longer where their push put it.
    /// </summary>
    /// <param name="stackPointer">The stack pointer.</param>
    /// <param name="stack">The stack in use.</param>
    internal void Prune(int stackPointer, int stack)
    {
        for (int i = _frames.Count - 1; i >= 0; i--)
        {
            if (IsSuspended(_frames[i], stackPointer, stack) && !_intact(_frames[i])) { End(i, FrameEnding.Lost); }
        }
    }

    /// <summary>
    ///  Gets whether a frame is suspended: on a stack not in use, or below the stack pointer after a load moved it.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <param name="stackPointer">The stack pointer.</param>
    /// <param name="stack">The stack in use.</param>
    /// <returns>Whether it is suspended.</returns>
    internal bool IsSuspended(in CallFrame frame, int stackPointer, int stack) =>
        frame.Stack != stack || !Holds(stackPointer, frame.Top);

    /// <summary>
    ///  Gets whether any frame begun since an identity is still tracked.
    /// </summary>
    /// <param name="identity">The first identity to count.</param>
    /// <returns>Whether one is.</returns>
    internal bool TrackedSince(ulong identity) => _frames.Count != 0 && _frames[^1].Identity >= identity;

    /// <summary>
    ///  Starts watching a frame for how it ends.
    /// </summary>
    /// <param name="identity">The frame's identity.</param>
    internal void Watch(ulong identity)
    {
        _watched = identity;
        _ending = null;
        foreach (CallFrame frame in _frames)
        {
            if (frame.Identity == identity) { return; }
        }

        _ending = FrameEnding.Lost;
    }

    /// <summary>
    ///  Gets how the watched frame ended, or null while it is tracked.
    /// </summary>
    /// <param name="identity">The frame's identity.</param>
    /// <returns>The ending, or null.</returns>
    internal FrameEnding? Ending(ulong identity) =>
        identity == _watched ? _ending : _frames.Exists(frame => frame.Identity == identity) ? null : FrameEnding.Lost;

    // Whether a stack pointer went up, popping: a wider one that moved up less than half its range, so that a push
    // more than half the range from a frame cannot seem to pass it.
    private bool Rose(int before, int after) =>
        _pageStack ? after > before : after != before && ((after - before) & _stackMask) <= _stackMask >> 1;

    // Whether a stack pointer still holds the frame whose top is given: at or below it. A wider pointer wraps, so one
    // more than half the range below is above.
    private bool Holds(int stackPointer, int top) =>
        _pageStack ? stackPointer <= top : ((top - stackPointer) & _stackMask) <= _stackMask >> 1;

    // Whether two return addresses, by their first bytes, share a byte, so that pushing one overwrote the other.
    private bool Overlaps(int slot, int other)
    {
        int mask = _pageStack ? 0xFF : _stackMask;
        int apart = (slot - other) & mask;
        return apart < _returnBytes || apart > mask - _returnBytes + 1;
    }

    private void End(int index, FrameEnding ending)
    {
        if (_frames[index].Identity == _watched) { _ending ??= ending; }
        _frames.RemoveAt(index);
    }
}
