// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  The opcode and prefixes actually fetched for one Z80 instruction or interrupt response.
/// </summary>
internal struct Z80InstructionFetch
{
    /// <summary>
    ///  Gets whether the instruction has an opcode after any index prefixes.
    /// </summary>
    internal bool HasOpcode { get; private set; }

    /// <summary>
    ///  Gets the opcode after any index prefixes.
    /// </summary>
    internal byte Opcode { get; private set; }

    /// <summary>
    ///  Gets the last index prefix before the opcode, or zero when none was fetched.
    /// </summary>
    internal byte IndexPrefix { get; private set; }

    /// <summary>
    ///  Gets the opcode following an ED prefix, if fetched.
    /// </summary>
    internal byte? ExtendedOpcode { get; private set; }

    /// <summary>
    ///  Gets the number of memory-fetched bytes through the opcode, including index prefixes.
    /// </summary>
    internal int MemoryBytes { get; private set; }

    /// <summary>
    ///  Gets whether an interrupting device supplied the instruction's first byte in mode 0.
    /// </summary>
    internal bool Supplied { get; private set; }

    /// <summary>
    ///  Records a completed opcode-fetch cycle, ignoring interrupt responses that execute no opcode.
    /// </summary>
    /// <param name="cycle">The fetched cycle.</param>
    /// <param name="interrupt">Whether an interrupt response is in progress.</param>
    /// <param name="mode">The interrupt mode at the start of the response.</param>
    internal void Observe(in ProcessorCycle cycle, bool interrupt, byte mode)
    {
        bool supplied = interrupt && mode == 0 && cycle.Operation == BusOperation.InterruptAcknowledge;
        if (!supplied && (cycle.Operation != BusOperation.Read || (interrupt && !Supplied))) { return; }
        Supplied |= supplied;

        if (!HasOpcode)
        {
            if (!supplied) { MemoryBytes++; }
            if (cycle.Value is 0xDD or 0xFD)
            {
                IndexPrefix = cycle.Value;
                return;
            }

            Opcode = cycle.Value;
            HasOpcode = true;
        }
        else if (Opcode == 0xED && ExtendedOpcode is null)
        {
            ExtendedOpcode = cycle.Value;
        }
    }
}
