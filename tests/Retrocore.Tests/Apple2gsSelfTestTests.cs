// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's self-test, which the ROM has: what it finds in a good machine, and what it shows of a failure.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without Apple's ROMs (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsSelfTestTests
{
    /// <summary>
    ///  The ROM's own test of the board (Apple IIgs Technical Note #95) passes: Open Apple, Option and Reset start it.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="seconds">The most of the machine's seconds it may take.</param>
    /// <remarks>
    ///  <para>
    ///   Its twelve tests are of the ROM, the RAM, the soft switches, the RAM's addressing, the speeds, the serial
    ///   ports, the clock, the battery RAM, the Apple Desktop Bus, shadowing, the interrupts and the sound chip. It
    ///   runs only with <c>RETROCORE_IIGS_SELF_TEST</c> set: the three ROMs take about a minute.
    ///  </para>
    /// </remarks>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00, 90)]
    [DataRow(Apple2gsRomVersion.Rom01, 90)]
    [DataRow(Apple2gsRomVersion.Rom03, 220)]
    public void SelfTestPasses(Apple2gsRomVersion version, int seconds)
    {
        if (Environment.GetEnvironmentVariable("RETROCORE_IIGS_SELF_TEST") is null)
        {
            Assert.Inconclusive("Set RETROCORE_IIGS_SELF_TEST to run the ROM's self-test.");
        }

        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        Start(machine);
        machine.RunUntil("System ", seconds);
        machine.Screen().Should().Contain("System Good");
    }

    /// <summary>
    ///  A ROM with a wrong byte fails test 1: the sum of its words, which should be $1234, is in the message with its low
    ///  byte first.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void WrongRomFailsWithItsSum(Apple2gsRomVersion version)
    {
        // One more in a word of the ROM's text is one more in the sum: the word is at an even address.
        byte[] rom = Apple2gsRoms.LoadOrSkip(version);
        int address = rom.AsSpan().IndexOf([.. "I/O error!".Select(letter => (byte)(letter | 0x80))]) & ~1;
        address.Should().BePositive();
        rom[address]++;
        Apple2gsMachine machine = new(version, rom, adbFirmware: Apple2gsRoms.LoadAdbFirmwareOrSkip(version));
        Start(machine);
        machine.RunUntil("System Bad: ", seconds: 30);
        machine.Run(seconds: 1);
        string[] lines = machine.Screen().Split('\n');
        lines[23].Should().Contain("System Bad:").And.Contain("01351200");

        // The codes are on the first three lines too, each time one column further right.
        lines[0].Should().StartWith("01351200");
        lines[1].Should().StartWith(" 01351200");
        lines[2].Should().StartWith("  01351200");
    }

    // Open Apple, Option and Control-Reset start the self-test.
    private static void Start(Apple2gsMachine machine)
    {
        AdbKeyboard keyboard = machine.Keyboard ?? throw new AssertFailedException("The firmware is loaded.");
        machine.RunUntil("Check startup device!");
        byte[] held = [AdbKeyboard.Command, AdbKeyboard.Option, AdbKeyboard.Control];
        foreach (byte key in held) { keyboard.SetKey(key, down: true); }
        machine.Run(seconds: 0.1);
        keyboard.SetKey(AdbKeyboard.ResetKey, down: true);
        machine.Run(seconds: 0.3);
        keyboard.SetKey(AdbKeyboard.ResetKey, down: false);
        machine.Run(seconds: 2);
        foreach (byte key in held) { keyboard.SetKey(key, down: false); }
    }
}
