// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Tests;

/// <summary>
///  The Commodore serial bus: each line low while any connected device pulls it low.
/// </summary>
[TestClass]
public class SerialBusTests
{
    /// <summary>
    ///  A line stays low until the last device pulling it lets go, and a device that leaves releases its lines and
    ///  changes nothing after.
    /// </summary>
    [TestMethod]
    public void LinesAreLowWhileAnyDevicePullsThem()
    {
        SerialBus bus = new();
        SerialPort computer = bus.Attach();
        SerialPort drive = bus.Attach();
        bus.Low.Should().Be(SerialLines.None);

        computer.Pull(SerialLines.Atn, low: true);
        drive.Pull(SerialLines.Data, low: true);
        computer.Pull(SerialLines.Data, low: true);
        bus.Low.Should().Be(SerialLines.Atn | SerialLines.Data);
        bus.High(SerialLines.Clock).Should().BeTrue();

        computer.Pull(SerialLines.Data, low: false);
        bus.Low.Should().Be(SerialLines.Atn | SerialLines.Data, "the drive still holds DATA");

        bus.Detach(drive);
        bus.Low.Should().Be(SerialLines.Atn, "the drive let go of DATA as it left");
        drive.Pull(SerialLines.Clock, low: true);
        bus.Low.Should().Be(SerialLines.Atn, "a device off the bus pulls nothing");
        bus.Detach(drive);
        bus.Low.Should().Be(SerialLines.Atn);

        SerialPort loose = new();
        loose.Pull(SerialLines.Clock, low: true);
        bus.Detach(loose);
        bus.Low.Should().Be(SerialLines.Atn, "a port that was never attached changes nothing");
    }

    /// <summary>
    ///  Over random attaches, detaches and line changes, the bus reads as the lines of the attached ports combined.
    /// </summary>
    [TestMethod]
    public void LowCombinesTheAttachedPorts()
    {
        SerialBus bus = new();
        List<SerialPort> attached = [];
        List<SerialPort> detached = [];
        Random random = new(1541);
        for (int step = 0; step < 200_000; step++)
        {
            int action = random.Next(100);
            if (action < 5 || attached.Count == 0)
            {
                attached.Add(bus.Attach());
            }
            else if (action < 10)
            {
                SerialPort port = attached[random.Next(attached.Count)];
                bus.Detach(port);
                attached.Remove(port);
                detached.Add(port);
            }
            else if (action < 15 && detached.Count > 0)
            {
                detached[random.Next(detached.Count)].Low = (SerialLines)random.Next(16);
            }
            else if (action < 55)
            {
                attached[random.Next(attached.Count)].Low = (SerialLines)random.Next(16);
            }
            else
            {
                attached[random.Next(attached.Count)].Pull((SerialLines)(1 << random.Next(4)), random.Next(2) == 0);
            }

            SerialLines expected = SerialLines.None;
            foreach (SerialPort port in attached) { expected |= port.Low; }
            if (bus.Low != expected)
            {
                bus.Low.Should().Be(expected, $"step {step}");
            }
        }
    }
}
