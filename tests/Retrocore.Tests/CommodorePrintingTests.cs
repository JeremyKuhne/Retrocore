// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Printers;
using Retrocore.Machines.Commodore.Vic20;

namespace Retrocore.Tests;

/// <summary>
///  What the VIC-20's, the 64's and the 128's own BASIC and kernal print on a printer on the serial bus.
/// </summary>
[TestClass]
public class CommodorePrintingTests
{
    private const string Program =
        "10 OPEN4,4:FORI=1TO3:PRINT#4,\"LINE\"I:NEXT:CLOSE4\r20 OPEN7,4,7:PRINT#7,\"small\":CLOSE7\rRUN\r";

    private const string Listing = "OPEN4,4:CMD4:LIST\rPRINT#4:CLOSE4\r";

    /// <summary>
    ///  A program prints to secondary address 0, as without one, and to 7, whose small letters are the ones typed
    ///  without SHIFT, and CMD and LIST list it.
    /// </summary>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow("vic20")]
    [DataRow("c64")]
    [DataRow("c64-pal")]
    [DataRow("c128")]
    public void BasicPrints(string machine)
    {
        CommodorePrinter printer = new Mps801Printer(Mps801Model.Mps801) { IsInstant = true };
        Action<string> type = Start(machine, printer);
        type(Program.ToUpperInvariant());
        type(Listing);
        Page(printer).Lines[..4].Should().Equal("LINE 1 ", "LINE 2 ", "LINE 3 ", "small");
        string listed = string.Join('\n', Page(printer).Lines[4..]);
        listed.Should().Contain("10 OPEN4,4:FORI=1TO3:PRINT#4,\"LINE\"I:NEXT:CLOSE4");
        listed.Should().Contain("20 OPEN7,4,7:PRINT#7,\"SMALL\":CLOSE7");
        listed.Should().EndWith("READY.");
    }

    /// <summary>
    ///  With a disk drive on the bus too, the drive's status comes from it and goes to the printer.
    /// </summary>
    [TestMethod]
    public void SharesTheBusWithADrive()
    {
        Mps802Printer printer = new() { IsInstant = true };
        C64Machine machine = C64MachineTests.Machine();
        machine.AddPrinter(printer);
        machine.AddDisk(C64DiskTests.DriveRoms());
        machine.Devices.Should().HaveCount(3).And.Contain(printer.Device);
        C64MachineTests.RunToReady(machine);
        C64MachineTests.Type(machine, "10 OPEN15,8,15:INPUT#15,A,B$:OPEN4,4:PRINT#4,A;B$:CLOSE4:CLOSE15\rRUN\r");
        machine.Run(4_000_000);
        Page(printer, 80).Lines.Should().Equal(" 73 CBM DOS V2.6 1541");

        // The printer goes on without the drive.
        machine.RemoveDisk(8).Should().BeTrue();
        C64MachineTests.Type(machine, "OPEN4,4:PRINT#4,\"ALONE\":CLOSE4\r");
        machine.Run(1_000_000);
        Page(printer, 80).Lines[1].Should().Be("ALONE");
        Invoking(() => machine.AddPrinter(new Mps802Printer())).Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  Device 5 answers to its own number only, and a computer that prints more than the buffer holds waits for the
    ///  printer.
    /// </summary>
    [TestMethod]
    public void WaitsForAPrinterThatIsDeviceFive()
    {
        Mps801Printer printer = new(Mps801Model.Mps803);
        C64Machine machine = C64MachineTests.Machine();
        machine.AddPrinter(printer, address: 5);
        C64MachineTests.RunToReady(machine);
        C64MachineTests.Type(machine, "OPEN4,4,0:PRINT#4,\"NO\"\r");
        machine.Run(1_000_000);
        machine.ReadTextScreen().Should().Contain(line => line.Contains("?DEVICE NOT PRESENT"));
        C64MachineTests.Type(machine, "NEW\r10 OPEN5,5:FORI=1TO30:PRINT#5,\"NUMBER\"I:NEXT:PRINT\"DONE\"\rRUN\r");
        ulong cycles = 0;
        while (!machine.ReadTextScreen().Any(line => line.StartsWith("DONE", StringComparison.Ordinal)))
        {
            machine.Run(20_000);
            cycles += 20_000;
            cycles.Should().BeLessThan(20_000_000);
        }

        // Each line takes 0.4 seconds, the paper's quarter of a second among it, and the buffer holds nine.
        cycles.Should().BeInRange(5_000_000, 9_000_000);
        machine.Run(6_000_000);
        Page(printer).Lines.Should().Equal(Enumerable.Range(1, 30).Select(number => $"NUMBER {number} "));
    }

    private static CommodorePage Page(CommodorePrinter printer, int dotsPerInch = 60) =>
        new(printer.LoadedSheets[0] ?? throw new AssertFailedException("Nothing was printed."), dotsPerInch);

    private static Action Invoking(Action action) => action;

    // Starts a machine at BASIC's prompt, and gets what types lines and lets them run.
    private static Action<string> Start(string name, CommodorePrinter printer)
    {
        switch (name)
        {
            case "vic20":
                Vic20Machine vic = Vic20MachineTests.Machine();
                vic.AddPrinter(printer);
                Vic20MachineTests.RunToReady(vic);
                return text =>
                {
                    Vic20MachineTests.Type(vic, text);
                    vic.Run(1_000_000);
                };

            case "c128":
                C128Machine machine = C128MachineTests.Machine();
                machine.AddPrinter(printer);
                machine.RunUntil(static m => m.Cycles % 10_000 == 0 && C128MachineTests.Ready(m), 5_000_000);
                return text => TypeInTens(machine, text);
            default:
                C64Machine sixtyFour = C64MachineTests.Machine(name == "c64" ? VicIIModel.Mos6567R8 : VicIIModel.Mos6569);
                sixtyFour.AddPrinter(printer);
                C64MachineTests.RunToReady(sixtyFour);
                return text =>
                {
                    C64MachineTests.Type(sixtyFour, text);
                    sixtyFour.Run(1_000_000);
                };
        }
    }

    // The 128's key buffer holds ten.
    private static void TypeInTens(C128Machine machine, string text)
    {
        foreach (char[] keys in text.Chunk(10))
        {
            C128MachineTests.Type(machine, new(keys));
            machine.RunUntil(static m => m.Bus.Ram[0xD0] == 0, 5_000_000).Should().BeTrue();
        }

        machine.Run(1_000_000);
    }
}
