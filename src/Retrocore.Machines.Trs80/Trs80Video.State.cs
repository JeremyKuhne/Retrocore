// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Trs80;

public sealed partial class Trs80Video
{
    /// <summary>
    ///  The video's registers and beam position.
    /// </summary>
    internal struct State
    {
        /// <summary>
        ///  The cycle within the frame.
        /// </summary>
        public int CycleInFrame;

        /// <summary>
        ///  The frames completed.
        /// </summary>
        public ulong Frames;

        /// <summary>
        ///  Whether the CPU's accesses show as snow.
        /// </summary>
        public bool Snow;

        /// <summary>
        ///  Whether 32-character mode is on.
        /// </summary>
        public bool WideCharacters;
    }
}
