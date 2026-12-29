// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.V30;

/// <summary>
///  A transfer the execution unit asks the bus unit for.
/// </summary>
internal struct V30Request
{
    /// <summary>
    ///  What it is for.
    /// </summary>
    internal I8086BusCycle Cycle;

    /// <summary>
    ///  The segment register it uses, as S4 and S3 report it.
    /// </summary>
    internal I8086Segment Segment;

    /// <summary>
    ///  Whether it moves a word.
    /// </summary>
    internal bool IsWord;

    /// <summary>
    ///  The segment, or zero for a port, a vector or an acknowledge.
    /// </summary>
    internal ushort Base;

    /// <summary>
    ///  The offset or port.
    /// </summary>
    internal ushort Offset;

    /// <summary>
    ///  Gets whether it is a write.
    /// </summary>
    internal readonly bool IsWrite => Cycle is I8086BusCycle.MemoryWrite or I8086BusCycle.IoWrite;
}
