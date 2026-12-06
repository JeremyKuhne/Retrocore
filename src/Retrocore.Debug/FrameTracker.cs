// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  A CPU's call tracker over <see cref="CallFrames"/>: the CPU's own tracker says what each instruction pushed and
///  whether it loaded the stack pointer, and this keeps the frames to the contract that type states.
/// </summary>
internal abstract class FrameTracker : IDebugCallStack
{
    /// <summary>
    ///  Creates the tracker.
    /// </summary>
    /// <param name="pageStack">Whether the stack pointer is the 6502's eight bits within a page.</param>
    protected FrameTracker(bool pageStack) => Calls = new(pageStack, Intact);

    /// <summary>
    ///  Gets the frames.
    /// </summary>
    protected CallFrames Calls { get; }

    /// <summary>
    ///  Gets or sets the stack pointer after the last instruction followed, or -1 before any.
    /// </summary>
    protected int StackPointer { get; set; } = -1;

    /// <summary>
    ///  Gets the stack in use, as the machine numbers its stacks; 0 for a CPU with one.
    /// </summary>
    protected virtual int CurrentStack => 0;

    /// <inheritdoc/>
    public ulong Next => Calls.Next;

    /// <inheritdoc/>
    public ulong? Innermost
    {
        get
        {
            Calls.Prune();
            return Calls.Innermost;
        }
    }

    /// <inheritdoc/>
    public virtual void Reset()
    {
        Calls.Reset();
        StackPointer = -1;
    }

    /// <inheritdoc/>
    public DebugFrame[] Frames(in DebugFrame current)
    {
        Calls.Prune();
        IReadOnlyList<CallFrame> all = Calls.All;
        DebugFrame[] frames = new DebugFrame[all.Count + 1];
        frames[0] = current;
        for (int i = 0; i < all.Count; i++) { frames[i + 1] = all[all.Count - i - 1].Caller; }
        return frames;
    }

    /// <inheritdoc/>
    public bool IsSuspended(int index)
    {
        IReadOnlyList<CallFrame> all = Calls.All;
        if (index < 1 || index > all.Count || StackPointer < 0) { return false; }
        return Calls.IsSuspended(all[all.Count - index], StackPointer, CurrentStack);
    }

    /// <inheritdoc/>
    public int Depth()
    {
        Calls.Prune();
        return Calls.All.Count;
    }

    /// <inheritdoc/>
    public (ushort Address, int StackPointer)? ReturnTarget()
    {
        Calls.Prune();
        return Calls.All.Count == 0 ? null : (Calls.All[^1].Return, Calls.All[^1].Caller.StackPointer);
    }

    /// <inheritdoc/>
    public bool TrackedSince(ulong identity)
    {
        Calls.Prune();
        return Calls.TrackedSince(identity);
    }

    /// <inheritdoc/>
    public void Watch(ulong identity) => Calls.Watch(identity);

    /// <inheritdoc/>
    public FrameEnding? Ending(ulong identity)
    {
        Calls.Prune();
        return Calls.Ending(identity);
    }

    /// <summary>
    ///  Gets whether a frame's return address is still where its push put it, read without side effects.
    /// </summary>
    /// <param name="frame">The frame.</param>
    /// <returns>Whether it is.</returns>
    protected abstract bool Intact(CallFrame frame);
}
