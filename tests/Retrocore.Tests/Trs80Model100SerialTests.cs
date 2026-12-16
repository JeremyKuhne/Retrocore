// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Trs80Model100;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  The Model 100's printer and RS-232 port, driven by its own ROM's BASIC.
/// </summary>
/// <remarks>
///  <para>
///   The ROMs are the user's, so the tests are inconclusive without them (<see cref="Trs80Model100RomTests"/>).
///   Printing, sending and receiving run on both the Model 100's and the Tandy 102's; MAME 0.264's <c>trsm100</c> sends the
///   same bytes to its null modem as <see cref="ComSends"/> expects.
///  </para>
/// </remarks>
[TestClass]
public sealed class Trs80Model100SerialTests
{
    private static readonly string[] s_roms = ["m100.bin", "t102.bin"];

    /// <summary>
    ///  LPRINT puts each character on the 81C55's port A and strobes it, so the printer takes the line, which ends with
    ///  a carriage return alone.
    /// </summary>
    [TestMethod]
    public void LprintPrints()
    {
        foreach (string rom in s_roms)
        {
            Trs80Model100Machine machine = Trs80Model100RomTests.Boot(rom);
            Trs80Model100RomTests.Type(machine, "\rlprint \"HELLO, PRINTER\"\r");
            machine.RunSeconds(2);
            Text(machine.Bus.Printer.Held).Should().Be("HELLO, PRINTER\r", "{0} prints the line", rom);
        }
    }

    /// <summary>
    ///  PRINT # to COM: sends through the UART at the rate and format the name gives, to the serial port's output.
    /// </summary>
    [TestMethod]
    public void ComSends()
    {
        foreach (string rom in s_roms)
        {
            Trs80Model100Machine machine = Trs80Model100RomTests.Boot(rom);
            Trs80Model100RomTests.Type(machine, "\ropen \"com:88n1e\" for output as 1:print #1,\"HELLO, LINE\":close\r");
            machine.RunSeconds(2);
            Text(machine.Bus.Serial.Device.Held).Should().Be("HELLO, LINE\r\n", "{0} sends the line", rom);
            machine.Bus.Printer.Held.Length.Should().Be(0);
        }
    }

    /// <summary>
    ///  Characters sent from the host arrive through RST 6.5 and the ROM's queue, for LINE INPUT #, which reads the
    ///  character after the carriage return to see whether it is a line feed, so the host sends both.
    /// </summary>
    [TestMethod]
    public void ComReceives()
    {
        foreach (string rom in s_roms)
        {
            Trs80Model100Machine machine = Trs80Model100RomTests.Boot(rom);
            const string Program = "\ropen \"com:88n1e\" for input as 1:line input #1,a$:print \"[\";a$;\"]\":close\r";
            Trs80Model100RomTests.Type(machine, Program);
            machine.RunSeconds(1);
            machine.Bus.Serial.Sender.Send("FROM THE HOST\r\n"u8);
            machine.RunSeconds(2);
            machine.ScreenText().Should().Contain("[FROM THE HOST]", "{0} receives the line", rom);
        }
    }

    /// <summary>
    ///  A long send to a program slower than the line loses nothing: the ROM's queue sends XOFF as it fills, and the
    ///  host waits for its XON.
    /// </summary>
    [TestMethod]
    public void ComReceivesALongSendWithXonXoff()
    {
        Trs80Model100Machine machine = Trs80Model100RomTests.Boot("m100.bin");
        const string Open = "\ropen \"com:98n1e\" for input as 1:";
        const string Loop = "for i=1 to 300:b$=input$(1,1):for j=1 to 30:next:n=n+asc(b$):next:print \"sum\";n:close\r";
        Trs80Model100RomTests.Type(machine, Open + Loop);
        machine.RunSeconds(1);
        byte[] data = new byte[300];
        for (int index = 0; index < data.Length; index++) { data[index] = (byte)('A' + index % 26); }
        machine.Bus.Serial.Sender.Send(data);
        machine.RunSeconds(30);
        int sum = data.Sum(value => value);
        machine.ScreenText().Should().Contain($"sum {sum}");
        machine.Bus.Serial.Device.Held.ToArray().Should().Contain(0x13, "the ROM's queue filled and sent XOFF");
    }

    private static string Text(ReadOnlySpan<byte> bytes) => Encoding.ASCII.GetString(bytes);
}
