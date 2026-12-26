// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines;
using Retrocore.Machines.Atari;
using Retrocore.Machines.Devices;

namespace Retrocore.Tests;

/// <summary>
///  The 850 Interface Module's printer port: what the OS's printer handler sends it, and the serial bus's commands.
/// </summary>
[TestClass]
public class AtariPrinterTests
{
    private static string Printed(AtariMachine machine) => Encoding.Latin1.GetString(machine.Bus.PrinterPort.Device.Held);

    /// <summary>
    ///  BASIC's LPRINT and LIST print lines that end in a carriage return, the blanks after them dropped, however
    ///  many frames a line takes; an empty line after another end of line is a blank, and inverse video stays.
    /// </summary>
    /// <param name="model">The model, for its OS's printer handler.</param>
    [TestMethod]
    [DataRow(AtariModel.Atari800)]
    [DataRow(AtariModel.Atari800XL)]
    public void BasicPrints(AtariModel model)
    {
        AtariMachine machine = model == AtariModel.Atari800
            ? AtariMachineTests.Machine(basic: 'C')
            : AtariXlTests.Machine(model);

        AtariMachineTests.RunToReady(machine);
        string line = string.Concat(Enumerable.Repeat("1234567890", 5));
        AtariMachineTests.Type(machine, $"10 LPRINT \"{line}\":LPRINT :LPRINT CHR$(193)\r");
        AtariMachineTests.Type(machine, "RUN\r");
        machine.RunFor(TimeSpan.FromSeconds(3));
        Printed(machine).Should().Be($"{line}\r \r\u00C1\r");

        AtariMachineTests.Type(machine, "LIST \"P:\"\r");
        machine.RunFor(TimeSpan.FromSeconds(3));
        Printed(machine).Should().EndWith($"\u00C1\r10 LPRINT \"{line}\":LPRINT :LPRINT CHR$(193)\r");
    }

    /// <summary>
    ///  The port takes 40-character lines and gives its status, whose first byte tells of a refused command once.
    /// </summary>
    [TestMethod]
    public void CommandsAnswer()
    {
        AtariMachine machine = AtariMachineTests.Machine();
        IAtariSioDevice port = machine.Bus.PrinterPort;
        port.DeviceId.Should().Be(0x40);
        port.Accept((byte)'W', 'N').Should().Be(40);
        port.Accept((byte)'W', 0).Should().Be(40);
        port.Accept((byte)'S', 0).Should().Be(0);
        port.Execute((byte)'S', 0, [], 0).Data.Should().Equal(0x80, 0, 30, 0);
        port.Accept((byte)'W', 'S').Should().BeNull("sideways lines aren't 40 characters");
        port.Execute((byte)'S', 0, [], 0).Data[0].Should().Be(0x81);
        port.Execute((byte)'S', 0, [], 0).Data[0].Should().Be(0x80);
        port.Accept((byte)'R', 0).Should().BeNull();

        // A line without an end stays open, its blanks with it.
        byte[] frame = [.. Encoding.ASCII.GetBytes("AB".PadRight(40))];
        port.Execute((byte)'W', 'N', frame, 0).Success.Should().BeTrue();
        Printed(machine).Should().Be("AB".PadRight(40));
        port.Execute((byte)'S', 0, [], 0).Data.Should().Equal(0x80, (byte)'N', 30, 0);
    }

    /// <summary>
    ///  An unconnected printer port still releases its acknowledge line at the next machine cycle.
    /// </summary>
    [TestMethod]
    public void AcknowledgeEndsWithoutAConnectedPrinter()
    {
        AtariMachine machine = new(new AtariRoms(new byte[AtariRoms.Size]), AtariModel.Atari800);
        ParallelPort port = machine.Bus.PrinterPort.Port;
        port.Strobe((byte)'A');
        port.Lines.Should().Be(PrinterLines.Selected | PrinterLines.Acknowledge);

        machine.Run(1);

        port.Lines.Should().Be(PrinterLines.Selected);
    }

    /// <summary>
    ///  A printer that doesn't take a line within 30 seconds makes BASIC's error 139, the 850's NAK.
    /// </summary>
    [TestMethod]
    public void StuckPrinterMakesError139()
    {
        AtariMachine machine = AtariMachineTests.Machine(basic: 'C');
        machine.Bus.PrinterPort.Port.Connect(new SlowPrinter(long.MaxValue));
        AtariMachineTests.RunToReady(machine);
        AtariMachineTests.Type(machine, "LPRINT \"AB\"\r");
        AtariMachineTests.RunUntil(machine, line => line.Contains("ERROR-   1"), seconds: 120)
            .Should().ContainMatch("*ERROR-   139*");
    }
}
