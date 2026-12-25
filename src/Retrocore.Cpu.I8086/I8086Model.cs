// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I8086;

/// <summary>
///  Which of the two processors runs. They have the same execution unit and differ in the bus and the queue.
/// </summary>
public enum I8086Model : byte
{
    /// <summary>
    ///  The 8088: an 8-bit bus, so a word always takes two bus cycles, and a four-byte instruction queue.
    /// </summary>
    I8088,

    /// <summary>
    ///  The 8086: a 16-bit bus, which moves a word at an even address in one cycle, and a six-byte instruction queue.
    /// </summary>
    I8086
}
