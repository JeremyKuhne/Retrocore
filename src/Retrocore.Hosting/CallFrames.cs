// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;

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
///  <para>
///   A tracker whose CPU's routines return through a register, as the 68000's do, may say that a pull of the address
///   into one holds the frame instead (<see cref="Hold"/>). No stack pointer ends or suspends it then: it returns when
///   the tracker says so, goes back on the stack when the routine puts its address there, and is lost with a frame that
///   called it, or when the call is made again from the same place. The tracker also says when an active frame returned
///   that no register holds: its routine copied the address to a register, wrote a result over it on the stack, and
///   returned through the register with the result still there.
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
    private readonly FrameIntact _intact;
    private ulong _next = 1;
    private ulong _watched;
    private FrameEnding? _ending;
    private byte? _accessiblePage;
    private ulong _version = 1;
    private ulong _prunedVersion;
    private int _prunedStackPointer;
    private int _prunedStack;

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
    /// <param name="returnBytes">The default number of bytes occupied by a return address.</param>
    /// <param name="stackMask">
    ///  The mask of a stack pointer that is not the 6502's: $FFFF for a 16-bit CPU's, or the 68000's 24 address bits.
    /// </param>
    internal CallFrames(
        bool pageStack,
        bool pointsAtLastByte,
        FrameIntact intact,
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
    ///  Gets or sets the only page reachable on the current stack, or null when the whole stack is reachable.
    /// </summary>
    internal byte? AccessiblePage
    {
        get => _accessiblePage;
        set
        {
            if (_accessiblePage != value)
            {
                _accessiblePage = value;
                _version++;
            }
        }
    }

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
    internal void Push(in DebugFrame caller, uint returnAddress, int stack, int slot, bool interrupt) =>
        Push(caller, returnAddress, stack, slot, interrupt, _returnBytes, stackedReturn: null);

    /// <summary>
    ///  Pushes a frame whose return slot has an instruction-dependent width.
    /// </summary>
    /// <param name="caller">The caller's registers at the call.</param>
    /// <param name="returnAddress">Where the frame returns.</param>
    /// <param name="stack">The stack it is on, as the machine numbers its stacks.</param>
    /// <param name="slot">Where its return address's first byte is.</param>
    /// <param name="interrupt">Whether this is an interrupt handler's frame.</param>
    /// <param name="returnBytes">The bytes occupied by this return address, not the length of the entire frame.</param>
    /// <param name="stackedReturn">The raw saved address, when supplied by the CPU's tracker.</param>
    /// <param name="wrapsPage">Whether the frame's slot uses page-local stack addressing.</param>
    /// <param name="wrappedStackPointer">The resulting pointer if the push crossed the stack-page seam.</param>
    /// <param name="returnsLinearly">Whether a return can pull linearly beyond a page-limited S.</param>
    internal void Push(
        in DebugFrame caller,
        uint returnAddress,
        int stack,
        int slot,
        bool interrupt,
        int returnBytes,
        uint? stackedReturn,
        bool wrapsPage = false,
        int? wrappedStackPointer = null,
        bool returnsLinearly = false)
    {
        for (int i = _frames.Count - 1; i >= 0; i--)
        {
            ref readonly CallFrame existing = ref CollectionsMarshal.AsSpan(_frames)[i];
            if (existing.Stack != stack) { continue; }
            if (existing.HeldIn is not null)
            {
                // A call made again from the same place, with the stack as it was, is made by a routine that is
                // running, so the one before, still held in a register, never came back.
                bool again = existing.Slot == slot && existing.Caller.ProgramCounter == caller.ProgramCounter;
                if (again) { LoseHeld(i, stack); }
            }
            else if (Overlaps(in existing, slot, returnBytes, wrapsPage))
            {
                End(i, FrameEnding.Lost);
            }
        }

        if (_frames.Count == MaximumFrames) { End(0, FrameEnding.Lost); }

        // The address's highest-addressed byte, the last to be pulled, is the slot's plus the return address's bytes
        // less one. A pointer at the lowest byte on the stack holds it up to that byte's own address; one at the free
        // byte below, up to the address below it.
        int last = wrapsPage ? CallFrame.OffsetAddress(slot, returnBytes - 1, _stackMask, wrapsPage) : slot + returnBytes - 1;
        int top = _pointsAtLastByte ? last : last - 1;
        if (!_pageStack) { top &= _stackMask; }
        _frames.Add(new(_next++, caller, returnAddress, top, stack, slot, interrupt)
        {
            ReturnBytes = returnBytes,
            StackedReturn = stackedReturn,
            WrapsPage = wrapsPage,
            ReturnsLinearly = returnsLinearly,
            WrappedStackFloor = wrappedStackPointer,
            OnWrappedStack = wrappedStackPointer is not null
        });

        _version++;
    }

    /// <summary>
    ///  Holds the frame whose return address is at the stack pointer in a register, for an instruction that pulls it
    ///  there; called before <see cref="Moved"/> follows the pull. Its routine is running, so those it called that were
    ///  still held in registers are lost.
    /// </summary>
    /// <param name="slot">Where the pull reads.</param>
    /// <param name="stack">The stack in use.</param>
    /// <param name="register">The register, as the tracker numbers them.</param>
    internal void Hold(int slot, int stack, int register)
    {
        if (On(slot, stack) is int index)
        {
            LoseHeld(index + 1, stack);
            _frames[index] = _frames[index] with { HeldIn = register };
            _version++;
        }
    }

    /// <summary>
    ///  Follows an instruction that moves a return address within the stack; called before <see cref="Moved"/> follows
    ///  its pull.
    /// </summary>
    /// <param name="slot">Where it reads the address.</param>
    /// <param name="stack">The stack in use.</param>
    /// <param name="to">Where it writes it.</param>
    internal void Relocate(int slot, int stack, int to)
    {
        if (On(slot, stack) is int index) { Place(index, to); }
    }

    /// <summary>
    ///  Puts a frame's return address back on the stack from its register. Its routine is running, so those it called
    ///  that were still held in registers are lost.
    /// </summary>
    /// <param name="index">The frame's index.</param>
    /// <param name="slot">Where its first byte is now.</param>
    internal void Release(int index, int slot)
    {
        LoseHeld(index + 1, _frames[index].Stack);
        Place(index, slot);
    }

    /// <summary>
    ///  Ends a frame, as its routine returned through a register.
    /// </summary>
    /// <param name="index">The frame's index.</param>
    /// <param name="stackPointer">The stack pointer now.</param>
    /// <param name="stack">The stack in use.</param>
    internal void ReturnAt(int index, int stackPointer, int stack) => Return(index, stackPointer, stack);

    /// <summary>
    ///  Ends a frame that was no call, but the push of an address, whose bytes an instruction, a load of the stack
    ///  pointer among them, takes off the stack;
    ///  called before <see cref="Moved"/> follows it, which would lose the frames above it.
    /// </summary>
    /// <param name="index">The frame's index.</param>
    internal void Drop(int index) => End(index, FrameEnding.Returned);

    // Ends the frames held in registers from an index on.
    private void LoseHeld(int from, int stack)
    {
        for (int i = _frames.Count - 1; i >= from; i--)
        {
            ref readonly CallFrame frame = ref CollectionsMarshal.AsSpan(_frames)[i];
            if (frame.Stack == stack && frame.HeldIn is not null) { End(i, FrameEnding.Lost); }
        }
    }

    // The frame on a stack whose return address is at an address.
    private int? On(int slot, int stack)
    {
        int index = _frames.FindLastIndex(frame => frame.Stack == stack && frame.Slot == slot && frame.HeldIn is null);
        return index < 0 ? null : index;
    }

    private void Place(int index, int slot)
    {
        slot &= _stackMask;
        int last = slot + _frames[index].ReturnBytes - 1;
        _frames[index] = _frames[index] with
        {
            HeldIn = null,
            Slot = slot,
            Top = (_pointsAtLastByte ? last : last - 1) & _stackMask
        };

        _version++;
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
                ref readonly CallFrame frame = ref CollectionsMarshal.AsSpan(_frames)[i];
                if (frame.Stack != stack || frame.HeldIn is not null) { continue; }
                if (!Holds(before, frame.Top) || Holds(after, frame.Top)) { continue; }

                Return(i, after, stack);
            }
        }

        Prune(after, stack);
    }

    /// <summary>
    ///  Follows physical stack accesses when an instruction can wrap within a page or normalize S after accessing it.
    /// </summary>
    /// <param name="before">The stack pointer before the instruction.</param>
    /// <param name="after">The stack pointer at the completed instruction boundary.</param>
    /// <param name="movement">The number of bytes popped (positive) or pushed (negative).</param>
    /// <param name="stack">The stack in use.</param>
    /// <param name="wrapsPage">Whether these accesses used page-local addressing.</param>
    /// <param name="pushesFrame">Whether pushed bytes belong to a new frame rather than restoring an old one.</param>
    internal void MovedBy(int before, int after, int movement, int stack, bool wrapsPage, bool pushesFrame)
    {
        bool crossedPage = AccessiblePage is not null && before + movement != after;
        int pullOffset = _pointsAtLastByte ? 0 : 1;
        int mask = wrapsPage ? byte.MaxValue : _stackMask;
        if (movement < 0)
        {
            Prune(before, stack);
            int first = CallFrame.OffsetAddress(before, pullOffset + movement, _stackMask, wrapsPage);
            for (int i = _frames.Count - 1; i >= 0; i--)
            {
                CallFrame frame = _frames[i];
                if (frame.Stack != stack) { continue; }

                // A linear push can normalize S without accessing the high side of the page or reusing its slots.
                bool normalized = crossedPage
                    && !wrapsPage
                    && (!IsSuspended(frame, before, stack) || CanResumeWrappedStack(frame, after, AccessiblePage));

                bool extendsWrappedSide = !crossedPage
                    && AccessiblePage is not null
                    && frame.OnWrappedStack
                    && frame.WrappedStackFloor is int floor
                    && after < floor;

                if (normalized || extendsWrappedSide)
                {
                    _frames[i] = frame.WithWrappedStackPointer(after);
                    _version++;
                }

                if (!pushesFrame)
                {
                    RestoreFrameBytes(i, after, first, movement, mask);
                }
            }
        }
        else if (movement > 0)
        {
            int first = CallFrame.OffsetAddress(before, pullOffset, _stackMask, wrapsPage);
            bool resumed = false;

            // Classify younger frames against every read before an outer return can abandon them.
            for (int i = _frames.Count - 1; i >= 0; i--)
            {
                CallFrame frame = _frames[i];
                if (frame.Stack != stack) { continue; }
                int last = frame.ReturnBytes - 1;
                if (StackSpanContains(first, movement, frame.AddressOf(last, _stackMask), mask))
                {
                    Return(i, after, stack);
                    continue;
                }

                int pulled = frame.PulledByteMask;
                for (int offset = 0; offset < last; offset++)
                {
                    if (StackSpanContains(first, movement, frame.AddressOf(offset, _stackMask), mask))
                    {
                        pulled |= 1 << offset;
                    }
                }

                bool resumes = !crossedPage
                    && !frame.OnWrappedStack
                    && !CanResumeWrappedStack(frame, before, AccessiblePage)
                    && CanResumeWrappedStack(frame, after, AccessiblePage);

                resumed |= resumes;
                bool onWrappedStack = !crossedPage && (frame.OnWrappedStack || resumes);
                if (pulled != frame.PulledByteMask || onWrappedStack != frame.OnWrappedStack)
                {
                    _frames[i] = frame with
                    {
                        PulledByteMask = pulled,
                        OnWrappedStack = onWrappedStack
                    };

                    _version++;
                }
            }

            if (resumed)
            {
                for (int i = _frames.Count - 1; i >= 0; i--)
                {
                    CallFrame frame = _frames[i];
                    if (frame.Stack == stack
                        && frame.OnWrappedStack
                        && !CanResumeWrappedStack(frame, before, AccessiblePage))
                    {
                        RestoreFrameBytes(i, after, first, movement, mask);
                    }
                }
            }
        }

        Prune(after, stack);
    }

    /// <summary>
    ///  Makes saved bytes live again when loading S puts them back on the stack, without popping a frame.
    /// </summary>
    /// <param name="before">The stack pointer before the load.</param>
    /// <param name="after">The loaded stack pointer.</param>
    /// <param name="stack">The stack in use.</param>
    /// <param name="accessiblePage">The page reachable after the load, or null for a full-width stack.</param>
    internal void Loaded(int before, int after, int stack, byte? accessiblePage)
    {
        Prune(before, stack);
        if (before != after || AccessiblePage != accessiblePage)
        {
            bool projectsFromBelow = AccessiblePage is null
                && accessiblePage is not null
                && ((before + 0x100) & _stackMask) == after;

            for (int i = 0; i < _frames.Count; i++)
            {
                CallFrame frame = _frames[i];
                if (frame.Stack != stack) { continue; }

                // Saved bytes at or below projected S are still the same number of pulls away, across the seam.
                if (projectsFromBelow
                    && after > frame.Top
                    && !IsSuspended(frame, before, stack)
                    && ReturnIsAccessible(frame, accessiblePage))
                {
                    _frames[i] = frame.WithWrappedStackPointer(after);
                    _version++;
                }
                else
                {
                    bool resumes = CanResumeWrappedStack(frame, after, accessiblePage);
                    if (resumes != frame.OnWrappedStack)
                    {
                        _frames[i] = frame with { OnWrappedStack = resumes };
                        _version++;
                    }
                }
            }
        }

        AccessiblePage = accessiblePage;
        for (int i = _frames.Count - 1; i >= 0; i--)
        {
            if (_frames[i].Stack == stack) { RestoreFrameBytes(i, after); }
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
            if (CollectionsMarshal.AsSpan(_frames)[i].Stack == stack) { End(i, FrameEnding.Lost); }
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
        if (_frames.Count == 0
            || (_prunedVersion == _version && _prunedStackPointer == stackPointer && _prunedStack == stack))
        {
            return;
        }

        bool anySuspended = false;
        for (int i = _frames.Count - 1; i >= 0; i--)
        {
            ref readonly CallFrame frame = ref CollectionsMarshal.AsSpan(_frames)[i];
            if (frame.HeldIn is not null || !IsSuspended(in frame, stackPointer, stack)) { continue; }
            if (!_intact(in frame))
            {
                End(i, FrameEnding.Lost);
            }
            else
            {
                anySuspended = true;
            }
        }

        if (!anySuspended)
        {
            _prunedVersion = _version;
            _prunedStackPointer = stackPointer;
            _prunedStack = stack;
        }
        else
        {
            _prunedVersion = 0;
        }
    }

    /// <summary>
    ///  Gets whether any active (non-suspended) frame is an interrupt handler's frame.
    /// </summary>
    /// <param name="stackPointer">The stack pointer.</param>
    /// <param name="stack">The stack in use.</param>
    /// <returns>Whether an active interrupt frame exists.</returns>
    internal bool HasActiveInterrupt(int stackPointer, int stack)
    {
        ReadOnlySpan<CallFrame> span = CollectionsMarshal.AsSpan(_frames);
        for (int i = 0; i < span.Length; i++)
        {
            ref readonly CallFrame frame = ref span[i];
            if (frame.Interrupt && !IsSuspended(in frame, stackPointer, stack)) { return true; }
        }

        return false;
    }

    /// <summary>
    ///  Gets whether a frame is suspended: on a stack not in use, or below the stack pointer after a load moved it.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <param name="stackPointer">The stack pointer.</param>
    /// <param name="stack">The stack in use.</param>
    /// <returns>Whether it is suspended.</returns>
    internal bool IsSuspended(in CallFrame frame, int stackPointer, int stack)
    {
        if (frame.Stack != stack) { return true; }
        if (frame.HeldIn is not null) { return false; }
        byte? page = ReturnPage(frame);
        bool holdsLast = page is null
            ? Holds(stackPointer, frame.Top)
            : HoldsByte(stackPointer, frame, frame.ReturnBytes - 1, page);

        return !holdsLast || !ReturnIsAccessible(frame, page);
    }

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
        ReadOnlySpan<CallFrame> span = CollectionsMarshal.AsSpan(_frames);
        for (int i = 0; i < span.Length; i++)
        {
            if (span[i].Identity == identity) { return; }
        }

        _ending = FrameEnding.Lost;
    }

    /// <summary>
    ///  Gets how the watched frame ended, or null while it is tracked.
    /// </summary>
    /// <param name="identity">The frame's identity.</param>
    /// <returns>The ending, or null.</returns>
    internal FrameEnding? Ending(ulong identity)
    {
        if (identity == _watched) { return _ending; }
        ReadOnlySpan<CallFrame> span = CollectionsMarshal.AsSpan(_frames);
        for (int i = 0; i < span.Length; i++)
        {
            if (span[i].Identity == identity) { return null; }
        }

        return FrameEnding.Lost;
    }

    // Whether a stack pointer went up, popping: a wider one that moved up less than half its range, so that a push
    // more than half the range from a frame cannot seem to pass it.
    private bool Rose(int before, int after) =>
        _pageStack ? after > before : after != before && ((after - before) & _stackMask) <= _stackMask >> 1;

    // Whether a stack pointer still holds the frame whose top is given: at or below it. A wider pointer wraps, so one
    // more than half the range below is above.
    private bool Holds(int stackPointer, int top) =>
        _pageStack ? stackPointer <= top : ((top - stackPointer) & _stackMask) <= _stackMask >> 1;

    private bool HoldsByte(int stackPointer, in CallFrame frame, int offset, byte? accessiblePage)
    {
        int address = frame.AddressOf(offset, _stackMask);
        int top = address - (_pointsAtLastByte ? 0 : 1);
        if (accessiblePage is not byte page) { return Holds(stackPointer, top & _stackMask); }
        if (address >> 8 != page || stackPointer >> 8 != page) { return false; }

        // Only S positions on the observed high side of the seam still hold the wrapped low bytes.
        if (frame.OnWrappedStack
            && frame.WrappedStackFloor is int floor
            && stackPointer >= floor
            && address <= frame.AddressOf(frame.ReturnBytes - 1, _stackMask))
        {
            top += 0x100;
        }

        return stackPointer <= top;
    }

    private static bool CanResumeWrappedStack(in CallFrame frame, int stackPointer, byte? accessiblePage) =>
        accessiblePage is byte page
            && frame.WrappedStackFloor is int floor
            && (floor >> 8) == page
            && stackPointer >= floor;

    private void RestoreFrameBytes(int index, int stackPointer, int first = 0, int movement = 0, int mask = 0)
    {
        CallFrame frame = _frames[index];
        if (frame.PulledByteMask == 0 || IsSuspended(frame, stackPointer, frame.Stack)) { return; }
        byte? page = ReturnPage(frame);
        int pulled = frame.PulledByteMask;
        for (int offset = 0; offset < frame.ReturnBytes; offset++)
        {
            if (frame.OwnsByte(offset)
                || !ReturnByteIsAccessible(frame, offset, page)
                || !HoldsByte(stackPointer, frame, offset, page))
            {
                continue;
            }

            int address = frame.AddressOf(offset, _stackMask);
            // A push restores what it wrote; resuming by a pull excludes the bytes it just read.
            bool touched = StackSpanContains(first, Math.Abs(movement), address, mask);
            if ((movement < 0 && !touched) || (movement > 0 && touched)) { continue; }
            if (!OwnedByAnotherFrame(index, address, frame.Stack))
            {
                pulled &= ~(1 << offset);
            }
        }

        if (pulled != frame.PulledByteMask)
        {
            _frames[index] = frame with { PulledByteMask = pulled };
            _version++;
        }
    }

    private bool OwnedByAnotherFrame(int index, int address, int stack)
    {
        ReadOnlySpan<CallFrame> span = CollectionsMarshal.AsSpan(_frames);
        for (int i = span.Length - 1; i >= 0; i--)
        {
            ref readonly CallFrame other = ref span[i];
            if (i != index && other.Stack == stack && Overlaps(in other, address, returnBytes: 1, wrapsPage: false))
            {
                return true;
            }
        }

        return false;
    }

    private byte? ReturnPage(in CallFrame frame)
    {
        if (AccessiblePage is not byte page || !frame.ReturnsLinearly) { return AccessiblePage; }
        int first = frame.AddressOf(0, _stackMask);
        int last = frame.AddressOf(frame.ReturnBytes - 1, _stackMask);
        int start = (first - (_pointsAtLastByte ? 0 : 1)) & _stackMask;

        // A linear return can reach past the page only if its starting S is on that page.
        return (last >> 8) != page && (start >> 8) == page ? null : page;
    }

    private bool ReturnIsAccessible(in CallFrame frame, byte? accessiblePage)
    {
        if (accessiblePage is null && !frame.WrapsPage) { return true; }
        for (int offset = 0; offset < frame.ReturnBytes; offset++)
        {
            if (frame.OwnsByte(offset) && !ReturnByteIsAccessible(frame, offset, accessiblePage)) { return false; }
        }

        return true;
    }

    private bool ReturnByteIsAccessible(in CallFrame frame, int offset, byte? accessiblePage)
    {
        if (accessiblePage is byte page) { return (frame.AddressOf(offset, _stackMask) >> 8) == page; }
        if (!frame.WrapsPage) { return true; }

        // A byte saved across the page seam can be in reach of linear S, but on the wrong side of the final byte.
        int last = frame.ReturnBytes - 1;
        int lastAddress = frame.AddressOf(last, _stackMask);
        return frame.AddressOf(offset, _stackMask) == ((lastAddress - last + offset) & _stackMask);
    }

    private static bool StackSpanContains(int first, int count, int address, int mask) =>
        (address & ~mask) == (first & ~mask) && ((address - first) & mask) < count;

    // Whether two return addresses, by their first bytes, share a byte, so that pushing one overwrote the other.
    private bool Overlaps(in CallFrame frame, int slot, int returnBytes, bool wrapsPage)
    {
        int mask = _pageStack ? 0xFF : _stackMask;
        if (frame.PulledByteMask != 0 || frame.WrapsPage || wrapsPage)
        {
            int first = CallFrame.OffsetAddress(slot, 0, mask, wrapsPage);
            int spanMask = wrapsPage ? byte.MaxValue : mask;
            for (int i = 0; i < frame.ReturnBytes; i++)
            {
                if (frame.OwnsByte(i) && StackSpanContains(first, returnBytes, frame.AddressOf(i, mask), spanMask))
                {
                    return true;
                }
            }

            return false;
        }

        int apart = (frame.Slot - slot) & mask;
        return apart < returnBytes || apart > mask - frame.ReturnBytes + 1;
    }

    private void Return(int index, int stackPointer, int stack)
    {
        // A return abandons younger frames on that stack which are not on it after it, or are held in a register.
        for (int inner = _frames.Count - 1; inner > index; inner--)
        {
            ref readonly CallFrame frame = ref CollectionsMarshal.AsSpan(_frames)[inner];
            if (frame.Stack == stack && (frame.HeldIn is not null || IsSuspended(in frame, stackPointer, stack)))
            {
                End(inner, FrameEnding.Lost);
            }
        }

        End(index, FrameEnding.Returned);
    }

    private void End(int index, FrameEnding ending)
    {
        if (CollectionsMarshal.AsSpan(_frames)[index].Identity == _watched) { _ending ??= ending; }
        int stack = _frames[index].Stack;
        _frames.RemoveAt(index);
        _version++;

        // The calls it made that are held in registers are now next, and nothing else would end them.
        while (ending == FrameEnding.Lost
            && index < _frames.Count
            && _frames[index].Stack == stack
            && _frames[index].HeldIn is not null)
        {
            End(index, FrameEnding.Lost);
        }
    }
}
