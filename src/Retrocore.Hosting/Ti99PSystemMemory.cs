// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Ti99;
using Retrocore.Pascal;

namespace Retrocore.Hosting;

/// <summary>
///  The memory the P-Code card's interpreter sees. It runs p-code from any of four address spaces, each of which is a
///  bank here: the processor's (<see cref="Cpu"/>), which also has the stack and the heap, the video processor's RAM
///  (<see cref="Video"/>), the card's GROMs (<see cref="CardGrom"/>) and the console's (<see cref="ConsoleGrom"/>).
/// </summary>
/// <param name="machine">The machine.</param>
/// <param name="card">The card.</param>
internal sealed class Ti99PSystemMemory(Ti99Machine machine, Ti99PcodeCard card) : IPascalMemory
{
    /// <summary>
    ///  The processor's memory.
    /// </summary>
    internal const byte Cpu = 0;

    /// <summary>
    ///  The video processor's RAM.
    /// </summary>
    internal const byte Video = 1;

    /// <summary>
    ///  The card's GROMs.
    /// </summary>
    internal const byte CardGrom = 2;

    /// <summary>
    ///  The console's GROMs and a cartridge's.
    /// </summary>
    internal const byte ConsoleGrom = 3;

    /// <inheritdoc/>
    public byte Read(ushort address, byte bank) => bank switch
    {
        Video => machine.Console.Bus.Video.Memory[address % Tms9918.VideoMemorySize],
        CardGrom => Grom(card.Groms, address),
        ConsoleGrom => Grom(machine.Console.Bus.Groms, address),
        _ => machine.Console.Bus.Peek(address)
    };

    private static byte Grom(IReadOnlyList<Tmc0430> groms, ushort address)
    {
        int offset = address % Tmc0430.Space;
        for (int index = 0; index < groms.Count; index++)
        {
            if (groms[index].Number == address / Tmc0430.Space && offset < groms[index].Contents.Length)
            {
                return groms[index].Contents[offset];
            }
        }

        return 0;
    }
}
