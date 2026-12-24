// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;

namespace Retrocore.Tests;

/// <summary>
///  The Apple IIgs's serial ports through Apple's firmware.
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
    ///  Applesoft prints on an ImageWriter II at port 1, in a color and a quality that the program picks.
    /// </summary>
    [TestMethod]
    public void ApplesoftPrintsOnAnImageWriter()
    {
        Apple2gsMachine machine = Applesoft(Apple2gsRomVersion.Rom01);
        ImageWriter printer = new((long)Math.Round(Apple2gsClock.Rate.Hertz), ImageWriterModel.ImageWriter2);
        machine.ConnectPrinter(printer);
        machine.Type("10 PR#1:PRINT CHR$(27)\"M\"CHR$(27)\"K4ORANGE\":PR#0\rRUN\r");
        machine.Run(seconds: 2);
        PrintedText[] text = [.. printer.LoadedSheets[0]?.Text ?? []];
        string.Concat(text.Select(mark => mark.Character)).Should().Be("ORANGE");
        text.Should().AllSatisfy(mark => mark.Ink.Should().Be(PrinterInk.Yellow | PrinterInk.Magenta));
        machine.Bus.MegaII.PrinterPort.Device.Held.IsEmpty.Should().BeTrue("the printer has what the port sent");
    }
}
