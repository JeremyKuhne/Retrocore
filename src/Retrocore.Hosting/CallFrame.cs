// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A call or interrupt in progress.
/// </summary>
/// <param name="Identity">Its identity, unique for the session's life.</param>
/// <param name="Caller">The caller's registers at the call.</param>
/// <param name="Return">Where it returns.</param>
/// <param name="Top">
///  The highest stack pointer at which its return address's last byte to be pulled is still on the stack: one that
///  rises past it has popped the address.
/// </param>
/// <param name="Stack">The stack it is on.</param>
/// <param name="Slot">Where its return address's first byte is.</param>
/// <param name="Interrupt">
///  Whether an interrupt pushed it, or the 6502's <c>BRK</c>, which stacks as one; other software interrupts count as
///  calls.
/// </param>
internal readonly record struct CallFrame(
    ulong Identity,
    DebugFrame Caller,
    uint Return,
    int Top,
    int Stack,
    int Slot,
    bool Interrupt)
{
    /// <summary>
    ///  Gets or initializes the number of bytes occupied by the saved return address.
    /// </summary>
    internal int ReturnBytes { get; init; }

    /// <summary>
    ///  Gets or initializes the raw saved address for trackers that distinguish it from the return destination.
    /// </summary>
    internal uint? StackedReturn { get; init; }

    /// <summary>
    ///  Gets or initializes whether this slot was laid out with page-local stack addressing.
    /// </summary>
    internal bool WrapsPage { get; init; }

    /// <summary>
    ///  Gets or initializes whether a return can pull linearly beyond a page-limited S.
    /// </summary>
    internal bool ReturnsLinearly { get; init; }

    /// <summary>
    ///  Gets or initializes the lowest known resumable S on the high side of the stack-page seam.
    /// </summary>
    internal int? WrappedStackFloor { get; init; }

    /// <summary>
    ///  Gets or initializes whether S is currently on the wrapped side of this frame.
    /// </summary>
    internal bool OnWrappedStack { get; init; }

    /// <summary>
    ///  Records an observed wrapped S without forgetting deeper positions.
    /// </summary>
    /// <param name="stackPointer">The wrapped stack pointer.</param>
    /// <returns>The frame on the wrapped stack.</returns>
    internal CallFrame WithWrappedStackPointer(int stackPointer) => this with
    {
        WrappedStackFloor = Math.Min(WrappedStackFloor ?? stackPointer, stackPointer),
        OnWrappedStack = true
    };

    /// <summary>
    ///  Gets or initializes the mask of return bytes that have actually been pulled, by offset from the slot.
    /// </summary>
    internal int PulledByteMask { get; init; }

    /// <summary>
    ///  Gets or initializes the register its routine pulled its return address into, as the CPU's tracker numbers them,
    ///  or null while the address is on the stack.
    /// </summary>
    internal int? HeldIn { get; init; }

    /// <summary>
    ///  Gets whether the frame still owns a byte of its saved return address.
    /// </summary>
    /// <param name="offset">The byte offset from the slot.</param>
    /// <returns>Whether that byte is still part of the frame.</returns>
    internal bool OwnsByte(int offset) => (PulledByteMask & (1 << offset)) == 0;

    /// <summary>
    ///  Gets a saved byte's physical address using the geometry of the original push.
    /// </summary>
    /// <param name="offset">The byte offset from the slot.</param>
    /// <param name="stackMask">The mask of a linear stack address.</param>
    /// <returns>The physical address.</returns>
    internal int AddressOf(int offset, int stackMask) => OffsetAddress(Slot, offset, stackMask, WrapsPage);

    /// <summary>
    ///  Advances a physical stack address with either page-local or full-width wrapping.
    /// </summary>
    /// <param name="address">The starting address.</param>
    /// <param name="offset">The signed offset within the stack.</param>
    /// <param name="stackMask">The mask when the stack does not wrap within the page.</param>
    /// <param name="wrapsPage">Whether the high byte stays fixed.</param>
    /// <returns>The physical address.</returns>
    internal static int OffsetAddress(int address, int offset, int stackMask, bool wrapsPage) =>
        wrapsPage ? (address & ~0xFF) | ((address + offset) & 0xFF) : (address + offset) & stackMask;
}
