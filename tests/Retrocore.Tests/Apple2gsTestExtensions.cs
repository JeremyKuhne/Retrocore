// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2gs;

namespace Retrocore.Tests;

/// <summary>
///  What the tests of a running Apple IIgs share: time, typing and its text screen.
/// </summary>
internal static class Apple2gsTestExtensions
{
    /// <summary>
    ///  Runs the machine for some time.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="seconds">The seconds.</param>
    public static void Run(this Apple2gsMachine machine, double seconds)
    {
        ulong end = machine.Bus.Clock.Now + (ulong)(seconds * 157_500_000 / 11);
        while (machine.Bus.Clock.Now < end) { machine.StepCycle(); }
    }

    /// <summary>
    ///  Runs until the text screen shows something.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="text">The text.</param>
    /// <param name="seconds">The most time to run for.</param>
    public static void RunUntil(this Apple2gsMachine machine, string text, int seconds = 10)
    {
        for (int i = 0; i < seconds * 10 && !machine.Screen().Contains(text); i++) { machine.Run(seconds: 0.1); }
        machine.Screen().Should().Contain(text);
    }

    /// <summary>
    ///  Types text.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="text">The text.</param>
    public static void Type(this Apple2gsMachine machine, string text)
    {
        foreach (char key in text) { machine.QueueKey((byte)key); }
    }

    /// <summary>
    ///  Gives the 40-column text page, its rows in order.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The rows, each ending with a line feed.</returns>
    public static string Screen(this Apple2gsMachine machine)
    {
        const int Columns = 40;
        const int Rows = 24;
        char[] text = new char[Rows * (Columns + 1)];
        for (int row = 0; row < Rows; row++)
        {
            int address = 0x400 + ((row & 7) * 0x80) + ((row >> 3) * Columns);
            int start = row * (Columns + 1);
            for (int column = 0; column < Columns; column++)
            {
                text[start + column] = (char)(machine.Bus.MegaII.Ram[address + column] & 0x7F);
            }

            text[start + Columns] = '\n';
        }

        return new(text);
    }
}
