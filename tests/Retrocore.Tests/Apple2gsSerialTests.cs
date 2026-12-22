// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's serial ports through Apple's firmware, and the ROM's self-test.
/// </summary>
/// <remarks>
///  <para>
///   The tests are inconclusive without Apple's ROMs (<see cref="Apple2gsRoms"/>).
///  </para>
/// </remarks>
[TestClass]
public class Apple2gsSerialTests
{
    // Starts Applesoft as a person does without a disk: Control-Reset at "Check startup device!".
    private static Apple2gsMachine Applesoft(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = new(version, Apple2gsRoms.LoadOrSkip(version));
        machine.RunUntil("Check startup device!");
        machine.Reset();
        machine.RunUntil("\n]");
        return machine;
    }

    private static string Sent(SccSerialPort port) =>
        Encoding.ASCII.GetString([.. port.Device.Held.ToArray().Select(value => (byte)(value & 0x7F))]);

    /// <summary>
    ///  <c>PR#1</c> prints on port 1, at 9600 bits a second, and <c>IN#2</c> takes what comes in at port 2 as typed.
    /// </summary>
    /// <param name="version">The ROM.</param>
    [TestMethod]
    [DataRow(Apple2gsRomVersion.Rom00)]
    [DataRow(Apple2gsRomVersion.Rom01)]
    [DataRow(Apple2gsRomVersion.Rom03)]
    public void ApplesoftPrintsAndReadsThroughThePorts(Apple2gsRomVersion version)
    {
        Apple2gsMachine machine = Applesoft(version);
        SccSerialPort printer = machine.Bus.MegaII.PrinterPort;
        machine.Type("PR#1\rPRINT 355/113\rPR#0\r");
        machine.Run(seconds: 1);
        Sent(printer).Should().Contain("PRINT 355/113\r\n3.14159292\r\n");

        // Ten bits a character, in the periods of the 14.31818 MHz clock.
        printer.CyclesPerCharacter.Should().BeInRange(14_900, 14_930);

        SccSerialPort modem = machine.Bus.MegaII.ModemPort;
        machine.Type("IN#2\r");
        machine.Run(seconds: 1);
        modem.Sender.Send("PRINT 22/7\r"u8);
        machine.RunUntil("3.14285714");
        Sent(modem).Should().BeEmpty();
    }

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
        machine.RunUntil("System ", seconds);
        machine.Screen().Should().Contain("System Good");
    }
}
