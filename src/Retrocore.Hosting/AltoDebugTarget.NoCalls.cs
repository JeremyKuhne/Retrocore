// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

internal sealed partial class AltoDebugTarget
{
    /// <summary>
    ///  The calls in progress on a CPU whose calls the debugger doesn't follow: none, and only the current frame.
    /// </summary>
    private sealed class NoCalls : IDebugCallStack
    {
        /// <summary>
        ///  The one instance, which holds nothing.
        /// </summary>
        internal static readonly NoCalls Instance = new();

        /// <inheritdoc/>
        public ulong Next => 0;

        /// <inheritdoc/>
        public ulong? Innermost => null;

        /// <inheritdoc/>
        public void Reset()
        {
        }

        /// <inheritdoc/>
        public DebugFrame[] Frames(in DebugFrame current) => [current];

        /// <inheritdoc/>
        public bool IsSuspended(int index) => false;

        /// <inheritdoc/>
        public bool IsSuspended(int index, int stackPointer) => false;

        /// <inheritdoc/>
        public bool InInterrupt() => false;

        /// <inheritdoc/>
        public int Depth() => 0;

        /// <inheritdoc/>
        public (uint Address, int StackPointer)? ReturnTarget() => null;

        /// <inheritdoc/>
        public bool TrackedSince(ulong identity) => false;

        /// <inheritdoc/>
        public void Watch(ulong identity)
        {
        }

        /// <inheritdoc/>
        public FrameEnding? Ending(ulong identity) => null;
    }
}
