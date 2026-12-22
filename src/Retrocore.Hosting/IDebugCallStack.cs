// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The calls and interrupts in progress, as a CPU's call tracker follows them, to the contract
///  <see cref="CallFrames"/> states.
/// </summary>
internal interface IDebugCallStack
{
    /// <summary>
    ///  Gets the identity the next frame will have: frames a step begins have this or a later one.
    /// </summary>
    ulong Next { get; }

    /// <summary>
    ///  Gets the innermost frame's identity, suspended or not, or null when no call is tracked.
    /// </summary>
    ulong? Innermost { get; }

    /// <summary>
    ///  Forgets every call.
    /// </summary>
    void Reset();

    /// <summary>
    ///  Gets the frames: the current registers, then each caller's at its call, innermost first.
    /// </summary>
    /// <param name="current">The current registers.</param>
    /// <returns>The frames.</returns>
    DebugFrame[] Frames(in DebugFrame current);

    /// <summary>
    ///  Gets whether a caller's frame is suspended: its stack is not the one in use, or a load moved the stack pointer
    ///  so that its return address's last byte to be pulled is off the stack. It stays tracked, and is active again
    ///  once the stack pointer comes back.
    /// </summary>
    /// <param name="index">The frame's place in <see cref="Frames"/>, from 1.</param>
    /// <returns>Whether it is.</returns>
    /// <remarks>
    ///  <para>
    ///   This judges by the stack pointer after the last instruction followed. The stack trace uses it when the CPU is
    ///   partway through an instruction, and <see cref="IsSuspended(int, int)"/> with the shown stack pointer
    ///   otherwise.
    ///  </para>
    /// </remarks>
    bool IsSuspended(int index);

    /// <summary>
    ///  Gets whether a caller's frame is suspended with a given stack pointer, the one the stack trace shows.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   No request writes the stack pointer while stopped today: every path that sets it, such as a BASIC run, also
    ///   forgets the calls. This keeps the mark right if one does.
    ///  </para>
    /// </remarks>
    /// <param name="index">The frame's place in <see cref="Frames"/>, from 1.</param>
    /// <param name="stackPointer">The stack pointer now, as <see cref="DebugFrame.StackPointer"/> holds it.</param>
    /// <returns>Whether it is.</returns>
    bool IsSuspended(int index, int stackPointer);

    /// <summary>
    ///  Gets whether the CPU is in an interrupt's handler: whether an active frame is one an interrupt's response
    ///  pushed, or the 6502's BRK, which goes to the IRQ handler. Other software interrupts (the 6800's and 6809's
    ///  SWI, a program's RST) count as calls, as <see cref="CallFrames"/> pushes them.
    /// </summary>
    /// <returns>Whether it is.</returns>
    /// <remarks>
    ///  <para>
    ///   A suspended frame does not count: its stack was left, as code that resets the stack pointer leaves an
    ///   interrupt's frame it will not return through. A handler that switches to a stack of its own suspends its frame
    ///   too, as the Apple III's SOS does in <c>IRQ_RCVR</c> for an interrupt from a program's own stack, so this says
    ///   false inside it.
    ///  </para>
    /// </remarks>
    bool InInterrupt();

    /// <summary>
    ///  Gets whether a caller's frame was left by an interrupt rather than a call it made, as <see cref="InInterrupt"/>
    ///  counts them.
    /// </summary>
    /// <param name="index">The frame's place in <see cref="Frames"/>, from 1.</param>
    /// <returns>Whether it was.</returns>
    bool IsInterrupted(int index);

    /// <summary>
    ///  Gets how many calls are in progress, suspended ones among them.
    /// </summary>
    /// <returns>The depth.</returns>
    int Depth();

    /// <summary>
    ///  Gets where the innermost call returns: the address and the stack pointer it returns with.
    /// </summary>
    /// <returns>The target, or null when no call is tracked.</returns>
    (uint Address, int StackPointer)? ReturnTarget();

    /// <summary>
    ///  Gets whether any frame begun since an identity is still in progress.
    /// </summary>
    /// <param name="identity">The first identity to count, as <see cref="Next"/> was.</param>
    /// <returns>Whether one is.</returns>
    bool TrackedSince(ulong identity);

    /// <summary>
    ///  Starts watching a frame for how it ends, as step out does its caller's.
    /// </summary>
    /// <param name="identity">The frame's identity.</param>
    void Watch(ulong identity);

    /// <summary>
    ///  Gets how a frame ended, or null while it is in progress.
    /// </summary>
    /// <param name="identity">
    ///  The frame's identity; a frame not watched that is no longer tracked reads as lost.
    /// </param>
    /// <returns>The ending, or null.</returns>
    FrameEnding? Ending(ulong identity);
}
