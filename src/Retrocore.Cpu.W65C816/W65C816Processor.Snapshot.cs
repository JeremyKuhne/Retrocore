// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    /// <summary>
    ///  A by-value copy of the processor's execution state, excluding the bus.
    /// </summary>
    internal readonly struct Snapshot
    {
        private readonly ExecutionState _state;
        private readonly bool _captured;

        /// <summary>
        ///  Copies the CPU's state between calls to <see cref="StepCycle"/>.
        /// </summary>
        /// <param name="processor">The processor to capture.</param>
        internal Snapshot(W65C816Processor<TBus> processor)
        {
            _state = processor._state;
            _captured = true;
        }

        /// <summary>
        ///  Replaces execution state without replaying bus accesses that already started.
        /// </summary>
        /// <param name="snapshot">A previously captured snapshot.</param>
        /// <param name="processor">The processor to restore.</param>
        internal static void Restore(in Snapshot snapshot, W65C816Processor<TBus> processor)
        {
            if (!snapshot._captured)
            {
                throw new ArgumentException("A captured W65C816 state is required.", nameof(snapshot));
            }

            processor._state = snapshot._state;
        }
    }
}
