// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Vic20;

namespace Retrocore.Tests;

/// <summary>
///  The user port's RS-232 interface, by its lines and with the kernals' own device 2 on the VIC-20, 64 and 128.
/// </summary>
[TestClass]
public class UserPortRs232Tests
{
    // A hundred cycles a bit at 1,200 baud.
    private const double Clock = 120_000;
    private const int Bit = 100;

    /// <summary>
    ///  A character the computer sends bit by bit reaches the host, and one without a stop bit is counted instead.
    /// </summary>
    [TestMethod]
    public void TakesTheCharactersSent()
    {
        UserPortRs232 port = new(Clock);
        Put(port, 0xA5);
        Put(port, 0x00);
        port.Device.Held.ToArray().Should().Equal(0xA5, 0x00);

        // A dip shorter than half a bit isn't a start bit.
        Hold(port, level: false, Bit / 4);
        Hold(port, level: true, Bit * 12);
        port.Device.Held.Length.Should().Be(2);
        port.FramingErrors.Should().Be(0);

        // A held line is one character without its stop bit, however long.
        Hold(port, level: false, Bit * 40);
        Hold(port, level: true, Bit * 2);
        port.FramingErrors.Should().Be(1);
        Put(port, 0x42);
        port.Device.Held.ToArray().Should().Equal(0xA5, 0x00, 0x42);
    }

    /// <summary>
    ///  Characters to the computer follow one another: a start bit, eight bits from the lowest, and a stop bit.
    /// </summary>
    [TestMethod]
    public void SendsCharactersOneAfterAnother()
    {
        UserPortRs232 port = new(Clock);
        port.Send([0x01, 0x80]);
        port.Pending.Should().Be(2);
        bool level = true;
        List<bool> bits = [];
        for (int cycle = 0; cycle < 22 * Bit; cycle++)
        {
            bool before = level;
            bool changed = port.Tick(sentData: true);
            level = port.ReceivedData;
            changed.Should().Be(level != before);
            if (cycle % Bit == Bit / 2) { bits.Add(level); }
        }

        string.Concat(bits.Select(static bit => bit ? '1' : '0')).Should().Be("0100000001" + "0000000011" + "11");
        port.Pending.Should().Be(0);

        // Clear leaves the character that is on the line.
        port.Send("AB"u8);
        port.Tick(sentData: true);
        port.Clear();
        port.Pending.Should().Be(0);
        port.ReceivedData.Should().BeFalse();
    }

    /// <summary>
    ///  Port B has the other end's lines: DSR and DCD on, RI off, and CTS as RTS.
    /// </summary>
    [TestMethod]
    public void HasTheControlLines()
    {
        UserPortRs232 port = new(Clock);
        port.PortB(0xFF).Should().Be(0xF7);
        port.PortB(0xFD).Should().Be(0xB7);
        port.Send([0]);
        port.Tick(sentData: true);
        port.PortB(0xFF).Should().Be(0xF6);
    }

    /// <summary>
    ///  The other end's rate is 50 to 19,200 baud.
    /// </summary>
    [TestMethod]
    public void RefusesOtherRates()
    {
        UserPortRs232 port = new(Clock) { BaudRate = 50 };
        port.BaudRate = 19_200;
        port.Invoking(static p => p.BaudRate = 49).Should().Throw<ArgumentOutOfRangeException>();
        port.Invoking(static p => p.BaudRate = 19_201).Should().Throw<ArgumentOutOfRangeException>();
        port.BaudRate.Should().Be(19_200);

        C64Machine machine = C64MachineTests.Machine();
        machine.Rs232.Should().BeNull();
        machine.AddRs232();
        UserPortRs232 connected = Connected(machine.Rs232);
        connected.BaudRate.Should().Be(1200);
        machine.Devices.Should().Contain(connected.Device);
        machine.Invoking(static m => m.AddRs232()).Should().Throw<InvalidOperationException>();
    }

    /// <summary>
    ///  A BASIC program prints to device 2 and reads what comes back, with the kernal's 3-line and x-line handshakes,
    ///  full and half duplex.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="baudRate">The rate.</param>
    /// <param name="control">The kernal's control register, whose low digit is the rate.</param>
    /// <param name="command">Its command register: 1 for x-line, 16 for half duplex.</param>
    [TestMethod]
    [DataRow("vic20", 300, 6, 0)]
    [DataRow("vic20", 1200, 8, 0)]
    [DataRow("vic20", 1200, 8, 1)]
    [DataRow("c64", 300, 6, 0)]
    [DataRow("c64", 1200, 8, 0)]
    [DataRow("c64", 1200, 8, 1)]
    [DataRow("c64", 1200, 8, 17)]
    [DataRow("c64-pal", 1200, 8, 0)]
    [DataRow("c128", 300, 6, 0)]
    [DataRow("c128", 1200, 8, 0)]
    [DataRow("c128", 1200, 8, 17)]
    public void BasicSendsAndReceives(string machine, int baudRate, int control, int command)
    {
        (UserPortRs232 port, Action<string> type, Action<ulong> run, Func<string[]> screen) = Start(machine, baudRate);
        type($"10 OPEN2,2,0,CHR$({control})+CHR$({command})\r20 PRINT#2,\"HELLO\"\r");
        type("30 GET#2,A$:IFA$=\"\"THEN30\r40 R$=R$+A$:IFA$<>\"!\"THEN30\r50 PRINT\"GOT \"R$\rRUN\r");

        // The 128's OPEN leaves carry set when it finds DSR, which BASIC takes for an error, with the file open.
        if (machine == "c128" && (command & 1) != 0) { type("GOTO20\r"); }
        run(2_000_000);
        port.Device.Held.ToArray().Should().Equal("HELLO\r"u8.ToArray());

        // The kernal never sets the byte that says it waits for a start bit until it has taken a character, so it takes
        // the first one's start bit as data and gets it wrong. A 0 comes out as 0, which GET# reads as an empty string.
        port.Send("\0WORLD!"u8);
        run(2_000_000);
        screen().Should().Contain(static line => line.TrimEnd() == "GOT WORLD!");
        port.FramingErrors.Should().Be(0);
    }

    /// <summary>
    ///  A launch's <c>userPort</c> connects the interface at its <c>serialBaud</c>, and the Machine view has it.
    /// </summary>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow("vic20")]
    [DataRow("c64")]
    [DataRow("c128")]
    public void LaunchesConnectIt(string machine)
    {
        Row([]).Value.Should().Be("empty");
        HardwareRow row = Row(new() { ["userPort"] = "rs232" });
        row.Value.Should().Be("RS-232 interface, 1200 baud");
        row.Devices.Should().Equal("rs232");
        Row(new() { ["userPort"] = "rs232", ["serialBaud"] = 300 }).Value.Should().Be("RS-232 interface, 300 baud");
        Refused(new() { ["userPort"] = "modem" }, "userPort must be none or rs232.");
        Refused(new() { ["userPort"] = "rs232", ["serialBaud"] = 20 }, "serialBaud must be 50 to 19200.");

        HardwareRow Row(JsonObject args)
        {
            args["controllers"] = false;
            IEnumerable<HardwareRow> rows = machine switch
            {
                "vic20" => Vic20DebugTarget.Launch(args).Hardware(),
                "c64" => C64DebugTarget.Launch(args).Hardware(),
                _ => C128DebugTarget.Launch(args).Hardware()
            };

            return rows.Single(static row => row.Id == "userPort");
        }

        void Refused(JsonObject args, string message) =>
            FluentActions.Invoking(() => Row(args)).Should().Throw<ArgumentException>().WithMessage(message);
    }

    /// <summary>
    ///  The start lists offer the interface, and its speed only with it.
    /// </summary>
    /// <param name="machine">The machine.</param>
    [TestMethod]
    [DataRow("vic20")]
    [DataRow("c64")]
    [DataRow("c128")]
    public void TheSpeedIsOfferedWithTheInterface(string machine)
    {
        CatalogMachine entry = MachineCatalog.Machines.Single(candidate => candidate.Id == machine);
        MachineChoice port = entry.Choices.Single(static choice => choice.Option == "userPort");
        MachineChoice speed = entry.Choices.Single(static choice => choice.Option == "serialBaud");
        JsonObject plain = MachineCatalog.Configuration(entry);
        MachineCatalog.IsShown(speed, plain).Should().BeFalse();
        JsonObject connected = MachineCatalog.WithSetting(plain, port, "rs232");
        MachineCatalog.IsShown(speed, connected).Should().BeTrue();
        connected = MachineCatalog.WithSetting(connected, speed, 300);
        JsonNode.DeepEquals(MachineCatalog.WithSetting(connected, port, "none"), plain).Should().BeTrue();
    }

    // Starts a machine at BASIC's prompt with the interface, and gets what types, runs and reads it.
    private static (UserPortRs232 Port, Action<string> Type, Action<ulong> Run, Func<string[]> Screen) Start(string name, int baudRate)
    {
        switch (name)
        {
            case "vic20":
                Vic20Machine vic = Vic20MachineTests.Machine();
                vic.AddRs232(baudRate);
                Vic20MachineTests.RunToReady(vic);
                return (Connected(vic.Rs232), text => Vic20MachineTests.Type(vic, text), cycles => vic.Run(cycles), () => vic.ReadTextScreen());

            case "c128":
                C128Machine machine = C128MachineTests.Machine();
                machine.AddRs232(baudRate);
                machine.RunUntil(static m => m.Cycles % 10_000 == 0 && C128MachineTests.Ready(m), 5_000_000);
                return (Connected(machine.Rs232), TypeInTens, cycles => machine.Run(cycles), () => machine.ReadTextScreen());

                // The 128's key buffer holds ten.
                void TypeInTens(string text)
                {
                    foreach (char[] keys in text.Chunk(10))
                    {
                        C128MachineTests.Type(machine, new(keys));
                        machine.RunUntil(static m => m.Bus.Ram[0xD0] == 0, 5_000_000).Should().BeTrue();
                    }
                }

            default:
                C64Machine sixtyFour = C64MachineTests.Machine(name == "c64" ? VicIIModel.Mos6567R8 : VicIIModel.Mos6569);
                sixtyFour.AddRs232(baudRate);
                C64MachineTests.RunToReady(sixtyFour);
                return (
                    Connected(sixtyFour.Rs232),
                    text => C64MachineTests.Type(sixtyFour, text),
                    cycles => sixtyFour.Run(cycles),
                    () => sixtyFour.ReadTextScreen());
        }
    }

    private static UserPortRs232 Connected(UserPortRs232? port) => port ?? throw new AssertFailedException("No interface.");

    private static void Put(UserPortRs232 port, byte value)
    {
        Hold(port, level: false, Bit);
        for (int bit = 0; bit < 8; bit++) { Hold(port, (value >> bit & 1) != 0, Bit); }
        Hold(port, level: true, Bit);
    }

    private static void Hold(UserPortRs232 port, bool level, int cycles)
    {
        for (int cycle = 0; cycle < cycles; cycle++) { port.Tick(level); }
    }
}
