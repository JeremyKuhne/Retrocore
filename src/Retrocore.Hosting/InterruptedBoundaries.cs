// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The instruction boundaries that a processor running beside the machine's took interrupts at. The return to one comes
///  back to a boundary already reached, which <see cref="IBesideProcessor.Boundaries"/> does not count again.
/// </summary>
internal sealed class InterruptedBoundaries
{
    // At most this many are kept; deeper nesting is forgotten from the outside.
    private const int Kept = 16;

    // PC and the stack pointer, innermost last.
    private readonly List<(ushort ProgramCounter, ushort StackPointer)> _interrupted = [];

    /// <summary>
    ///  Notes an interrupt taken at a boundary.
    /// </summary>
    /// <param name="programCounter">The address of the instruction it came before.</param>
    /// <param name="stackPointer">The stack pointer there.</param>
    internal void Took(ushort programCounter, ushort stackPointer)
    {
        if (_interrupted.Count == Kept) { _interrupted.RemoveAt(0); }
        _interrupted.Add((programCounter, stackPointer));
    }

    /// <summary>
    ///  Gets whether the boundary the processor is at is one an interrupt was taken at, which its return has come back
    ///  to, and forgets it. An interrupt is also forgotten once the stack has moved above it, or is back at it somewhere
    ///  else: its handler went on elsewhere, as one that rewrites its return address does.
    /// </summary>
    /// <param name="programCounter">The address of the instruction it is at.</param>
    /// <param name="stackPointer">The stack pointer.</param>
    /// <returns>Whether it is.</returns>
    internal bool Returned(ushort programCounter, ushort stackPointer)
    {
        while (_interrupted.Count != 0
            && (_interrupted[^1].StackPointer < stackPointer
                || (_interrupted[^1].StackPointer == stackPointer && _interrupted[^1].ProgramCounter != programCounter)))
        {
            _interrupted.RemoveAt(_interrupted.Count - 1);
        }

        if (_interrupted.Count == 0 || _interrupted[^1] != (programCounter, stackPointer)) { return false; }
        _interrupted.RemoveAt(_interrupted.Count - 1);
        return true;
    }

    /// <summary>
    ///  Forgets them all, after a reset.
    /// </summary>
    internal void Clear() => _interrupted.Clear();
}
