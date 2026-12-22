// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.M740;

/// <summary>
///  What a 740-series processor sees of its chip: memory and registers, and the interrupts that wait.
/// </summary>
public interface IM740Bus : IBus<ushort, byte>
{
    /// <summary>
    ///  Gets whether an enabled interrupt waits. The processor looks at the start of each instruction, and takes it if
    ///  its interrupt disable flag is clear.
    /// </summary>
    bool InterruptPending { get; }

    /// <summary>
    ///  Takes the waiting interrupt of the highest priority, clearing its request.
    /// </summary>
    /// <returns>The address of its vector.</returns>
    ushort AcknowledgeInterrupt();
}
