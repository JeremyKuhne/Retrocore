// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Roland;

public sealed partial class RolandReverb
{
    /// <summary>
    ///  A delay line.
    /// </summary>
    private sealed class Line
    {
        private readonly float[] _memory = new float[MemoryLength];
        private int _next;

        /// <summary>
        ///  Forgets every sample.
        /// </summary>
        public void Clear() => Array.Clear(_memory);

        /// <summary>
        ///  Adds a sample.
        /// </summary>
        /// <param name="level">The sample.</param>
        public void Write(float level)
        {
            // What can't be heard any more is dropped, as tiny numbers are slow.
            _memory[_next] = Math.Abs(level) < 1e-9f ? 0 : level;
            _next = (_next + 1) & (MemoryLength - 1);
        }

        /// <summary>
        ///  Reads an earlier sample.
        /// </summary>
        /// <param name="delay">How many samples ago it was added, where 1 is the last one.</param>
        /// <returns>The sample.</returns>
        public float Read(int delay) => _memory[(_next - delay) & (MemoryLength - 1)];
    }
}
