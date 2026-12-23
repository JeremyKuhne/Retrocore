// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Two Altos on one cable, hosts 1 and 2, each with its own copy of a pack, whose cycles go by together.
/// </summary>
internal sealed class AltoTestPair
{
    // The machines take turns, about a scan line's cycles at a time.
    private const int TurnCycles = 250;

    /// <summary>
    ///  Boots the two from copies of a pack.
    /// </summary>
    /// <param name="image">The pack's image.</param>
    /// <param name="first">Host 1's model; host 2 is an Alto II.</param>
    internal AltoTestPair(byte[] image, AltoModel first = AltoModel.AltoII)
    {
        First = Start(image, host: 1, first);
        Second = Start(image, host: 2, AltoModel.AltoII);
    }

    /// <summary>
    ///  Gets the cable.
    /// </summary>
    internal AltoTestEther Ether { get; } = new();

    /// <summary>
    ///  Gets host 1.
    /// </summary>
    internal AltoMachine First { get; }

    /// <summary>
    ///  Gets host 2.
    /// </summary>
    internal AltoMachine Second { get; }

    /// <summary>
    ///  Runs both.
    /// </summary>
    /// <param name="cycles">The cycles each runs.</param>
    internal void RunFor(int cycles)
    {
        for (int i = 0; i < cycles; i += TurnCycles)
        {
            AltoDisplayTests.RunFor(First, TurnCycles);
            AltoDisplayTests.RunFor(Second, TurnCycles);
        }
    }

    /// <summary>
    ///  Runs both until something is so, a million cycles at a time.
    /// </summary>
    /// <param name="condition">What to wait for.</param>
    /// <param name="millions">The most cycles, in millions.</param>
    /// <returns>Whether it came to be.</returns>
    internal bool WaitFor(Func<bool> condition, int millions = 100)
    {
        for (int i = 0; i < millions && !condition(); i++)
        {
            RunFor(1_000_000);
        }

        return condition();
    }

    /// <summary>
    ///  Types on one of them while both run.
    /// </summary>
    /// <param name="alto">The machine.</param>
    /// <param name="text">The text.</param>
    internal void Type(AltoMachine alto, string text)
    {
        foreach (char character in text)
        {
            alto.Keyboard.Type(character).Should().BeTrue();
            while (alto.Keyboard.Pending != 0)
            {
                RunFor(1_000);
            }

            RunFor(AltoKeyboard.TypingCycles);
        }
    }

    private AltoMachine Start(byte[] image, int host, AltoModel model)
    {
        AltoMachine alto = new(controlStore: AltoControlStoreConfiguration.OneKRam, hostAddress: host, model: model);
        Ether.Connect(alto);
        alto.Disk.Drives[0].Insert(DiabloPack.FromImage(image), "pack", DiabloPackCodec.Name);
        alto.Boot();
        return alto;
    }
}
