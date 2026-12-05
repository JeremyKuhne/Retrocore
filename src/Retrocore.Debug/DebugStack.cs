// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  Compares stack-pointer moves with a tracked call's stack position.
/// </summary>
internal static class DebugStack
{
    /// <summary>
    ///  Gets whether the move restores part or all of the space pushed below a tracked call.
    /// </summary>
    /// <param name="before">The pointer before the move.</param>
    /// <param name="after">The pointer after the move.</param>
    /// <param name="call">The pointer just after the call or interrupt stacked its frame.</param>
    /// <param name="mask">The stack-pointer wrap mask.</param>
    /// <returns>Whether the move goes toward the tracked frame without going past it.</returns>
    internal static bool MovesToward(int before, int after, int call, int mask)
    {
        int previous = (call - before) & mask;
        int current = (call - after) & mask;
        return previous <= mask / 2 && current < previous;
    }

    /// <summary>
    ///  Gets whether the move allocates more space below a tracked frame without crossing the half-range boundary.
    /// </summary>
    /// <param name="before">The pointer before the move.</param>
    /// <param name="after">The pointer after the move.</param>
    /// <param name="call">The pointer just after the call or interrupt stacked its frame.</param>
    /// <param name="mask">The stack-pointer wrap mask.</param>
    /// <returns>Whether the move goes farther below the frame.</returns>
    internal static bool Allocates(int before, int after, int call, int mask)
    {
        int previous = (call - before) & mask;
        int current = (call - after) & mask;
        return current > previous && current <= mask / 2;
    }
}
