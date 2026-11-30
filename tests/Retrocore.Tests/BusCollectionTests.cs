// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Altair;
using Retrocore.Machines.Apple3;
using Retrocore.Machines.Trs80Model100;

namespace Retrocore.Tests;

/// <summary>
///  What buses lend of their memory and inputs: a machine's ROM is its own, and an input changes through its setter.
/// </summary>
[TestClass]
public class BusCollectionTests
{
    /// <summary>
    ///  The Model 100's ROMs are copies of those they're given, so changing the array afterwards changes neither them nor
    ///  what the machine reads; an option ROM left out is empty.
    /// </summary>
    [TestMethod]
    public void Model100RomIsTheMachinesOwn()
    {
        byte[] rom = new byte[Trs80Model100Roms.RomSize];
        rom[0] = 0x12;
        byte[] option = [0x56];
        Trs80Model100Roms roms = new(rom, option);
        Trs80Model100Machine machine = new(new Trs80Model100Configuration(), roms);
        rom[0] = 0x34;

        machine.Bus.Read(0).Should().Be(0x12);
        roms.Main.Span[0].Should().Be(0x12);
        roms.Option.Length.Should().Be(1);
        new Trs80Model100Roms(rom).Option.IsEmpty.Should().BeTrue();
    }

    /// <summary>
    ///  The Altair's PROMs are copies of those they're given, and one left out is empty.
    /// </summary>
    [TestMethod]
    public void AltairPromsAreCopies()
    {
        byte[] dbl = new byte[AltairRoms.PromSize];
        dbl[0] = 0x12;
        AltairRoms roms = new() { Dbl = dbl };
        dbl[0] = 0x34;

        roms.Dbl.Span[0].Should().Be(0x12);
        roms.Mbl.IsEmpty.Should().BeTrue();

        // An empty PROM is one left out, and a PROM of another size is refused.
        new AltairRoms { Dbl = Array.Empty<byte>() }.Should().Be(new AltairRoms());
        Action wrongSize = () => _ = new AltairRoms { Mbl = new byte[100] };
        wrongSize.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  The Apple III's joysticks start centered, and move one axis at a time through <c>SetJoystick</c>.
    /// </summary>
    [TestMethod]
    public void Apple3JoysticksMoveThroughTheirSetter()
    {
        Apple3Bus bus = new(new Apple3Roms(new byte[0x1000], new byte[256]));
        bus.Joysticks.ToArray().Should().Equal(127, 127, 127, 127);

        bus.SetJoystick(1, 200);
        bus.SetJoystick(3, 0);
        bus.Joysticks.ToArray().Should().Equal(127, 200, 127, 0);

        Action below = () => bus.SetJoystick(-1, 0);
        Action above = () => bus.SetJoystick(4, 0);
        below.Should().Throw<ArgumentOutOfRangeException>();
        above.Should().Throw<ArgumentOutOfRangeException>();
    }
}
