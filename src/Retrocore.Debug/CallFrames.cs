// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  The calls and interrupts a CPU's tracker has seen begin and not yet end, and how each ended: the contract every
///  tracker keeps.
/// </summary>
/// <remarks>
///  <para>
///   A frame is pushed by a call, a software interrupt or an interrupt, and is identified for the session's life. Its
///   base is the stack pointer just after the push, and its top the stack pointer once its return address is popped. It
///   ends in one of four ways, each observed rather than inferred, which <see cref="FrameEnding"/> reports as returned
///   or lost. It returned when instructions that do not load the stack pointer move it up to at or above the top, from
///   at or below the base or, once pulls have left it pulled, from below the top, popping the return address, as a
///   return, pulls or an adjustment do (a 16-bit pointer moves up by less than half its range, so a push never seems
///   to). When it returns, the calls made within it that are still tracked on its stack, suspended by a load that left
///   them, were abandoned, as a longjmp out of them does, and are lost with it. Pulls that stop short of the top, as a
///   6502 handler's PLA of the P an interrupt stacked under its return address, leave it pulled, and active, until the
///   stack pointer reaches the top or a load on its stack moves it; back down at the base it is active as any frame is.
///   It was overwritten when, while suspended, its return address is no longer where the push put it; replaced when
///   another call or interrupt pushes its return address in the same place; forgotten by a reset, a run that follows no
///   calls, a 6502 stack page that wraps, or more frames than the tracker keeps. All but returning lose the frame.
///  </para>
///  <para>
///   Loading the stack pointer ends nothing: it may switch stacks, allocate or free locals, or restore a saved pointer,
///   and nothing at the load tells which. A frame whose base is below the stack pointer, and that pulls have not left
///   with the stack pointer below its top, or on a stack not in use, is suspended: still tracked, and active again once
///   the stack pointer comes back to its base. A load or a push from above that leaves the stack pointer between base
///   and top does not make it active, as nothing was pulled from it.
///  </para>
///  <para>
///   An active frame is on the stack, where no push reaches it unless pulls have left it pulled, so a change to its
///   return address is its routine rewriting where it returns, as one that skips inline data does, or pushing over a
///   part it pulled; the frame still ends when that address is popped.
///   Only a suspended frame's stack can be reused, so only its return address changing loses it.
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
    private readonly Func<CallFrame, bool> _intact;
    private ulong _next = 1;
    private int _pulled;
    private ulong _watched;
    private FrameEnding? _ending;

    /// <summary>
    ///  Creates the frames of a CPU.
    /// </summary>
    /// <param name="pageStack">
    ///  Whether the stack pointer is the 6502's eight bits within a page, compared as is, rather than a 16-bit pointer
    ///  that wraps, compared within half its range.
    /// </param>
    /// <param name="intact">Whether a frame's return address is still where its push put it.</param>
    internal CallFrames(bool pageStack, Func<CallFrame, bool> intact)
    {
        _pageStack = pageStack;
        _intact = intact;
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
    /// <param name="stackBase">The stack pointer just after the push.</param>
    /// <param name="top">The stack pointer once its return address is popped, as its return leaves it.</param>
    /// <param name="stack">The stack it is on, as the machine numbers its stacks.</param>
    /// <param name="slot">Where its return address is.</param>
    /// <param name="interrupt">
    ///  Whether an interrupt pushed it, or the 6502's <c>BRK</c>, which stacks as one; other software interrupts count
    ///  as calls.
    /// </param>
    internal void Push(
        in DebugFrame caller,
        ushort returnAddress,
        int stackBase,
        int top,
        int stack,
        int slot,
        bool interrupt)
    {
        for (int i = _frames.Count - 1; i >= 0; i--)
        {
            if (_frames[i].Stack == stack && _frames[i].Slot == slot) { End(i, FrameEnding.Lost); }
        }

        if (_frames.Count == MaximumFrames) { End(0, FrameEnding.Lost); }
        _frames.Add(new(_next++, caller, returnAddress, stackBase, top, stack, slot, interrupt));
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
        if (!load && Rose(before, after))
        {
            for (int i = _frames.Count - 1; i >= 0; i--)
            {
                CallFrame frame = _frames[i];
                if (frame.Stack != stack || !Holds(before, frame) || Holds(after, frame.Base)) { continue; }

                // Short of the top, pulls have not yet popped the whole return address.
                if (Holds(after, frame.Top - 1))
                {
                    if (!frame.Pulled)
                    {
                        _frames[i] = frame with { Pulled = true };
                        _pulled++;
                    }

                    continue;
                }

                // A call ends after every call made within it, so those of its stack still tracked, suspended by a load
                // that left them, were abandoned, as a longjmp out of them does.
                for (int inner = _frames.Count - 1; inner > i; inner--)
                {
                    if (_frames[inner].Stack == stack && !Holds(after, _frames[inner]))
                    {
                        End(inner, FrameEnding.Lost);
                    }
                }

                End(i, FrameEnding.Returned);
            }
        }
        else if (_pulled != 0 && after != before)
        {
            // Back at the base, or a load that moves it: what was pulled is pushed again, or the pointer no longer
            // follows pulls. A load that leaves it where it was, as TSX then TXS, changes nothing.
            for (int i = _frames.Count - 1; i >= 0; i--)
            {
                CallFrame frame = _frames[i];
                if (frame.Pulled && frame.Stack == stack && (load || Holds(after, frame.Base)))
                {
                    _frames[i] = frame with { Pulled = false };
                    _pulled--;
                }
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
        frame.Stack != stack || !Holds(stackPointer, frame);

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

    // Whether a stack pointer went up, popping: a 16-bit one that moved up less than half its range, so that a push
    // more than half the range from a frame cannot seem to pass it.
    private bool Rose(int before, int after) =>
        _pageStack ? after > before : after != before && ((after - before) & 0xFFFF) < 0x8000;

    // Whether a stack pointer holds a frame: at or below its base, or below its top once pulls have taken it there.
    private bool Holds(int stackPointer, in CallFrame frame) =>
        Holds(stackPointer, frame.Base) || (frame.Pulled && Holds(stackPointer, frame.Top - 1));

    // Whether a stack pointer is at or below a pointer. A 16-bit pointer wraps, so one more than half the range below
    // is above.
    private bool Holds(int stackPointer, int pointer) =>
        _pageStack ? stackPointer <= pointer : ((pointer - stackPointer) & 0xFFFF) < 0x8000;

    private void End(int index, FrameEnding ending)
    {
        if (_frames[index].Identity == _watched) { _ending ??= ending; }
        if (_frames[index].Pulled) { _pulled--; }
        _frames.RemoveAt(index);
    }
}
