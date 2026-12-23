// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Where the Alto I as a machine differs from the Alto II: its memory and I/O page, and the refresh task's wakeup.
///  <see cref="AltoContraltoBootTests"/> boots it.
/// </summary>
[TestClass]
public class AltoIMachineTests
{
    /// <summary>
    ///  It has 64K words, and an address in the I/O page that nothing answers reads 0, the Alto II's bank and memory
    ///  error registers included.
    /// </summary>
    [TestMethod]
    public void UnusedAddressesReadZero()
    {
        AltoMachine alto = new(model: AltoModel.AltoI);
        alto.Memory.BankCount.Should().Be(1);
        ushort[] undriven = [AltoMemory.ErrorAddress, AltoMemory.ErrorStatus, AltoMemory.BankRegisters, 0xFFFE];
        foreach (ushort address in undriven)
        {
            alto.Memory.Read(AltoTasks.Emulator, address, extended: false).Should().Be(0);
        }

        ushort keys = alto.Memory.Read(AltoTasks.Emulator, AltoKeyboard.Address, extended: false);
        keys.Should().Be(0xFFFF, "no key is down");
        alto.Memory.MapIo(AltoMemory.ErrorAddress, () => 0x1234, write: null);
        alto.Memory.Read(AltoTasks.Emulator, AltoMemory.ErrorAddress, extended: false).Should().Be(0x1234);
        AltoMachine two = new();
        two.Memory.Read(AltoTasks.Emulator, 0xFFFE, extended: false).Should().Be(0xFFFF);
    }

    /// <summary>
    ///  The refresh task runs once a line, though its microcode never blocks: its refresh cycle ends the wakeup.
    /// </summary>
    [TestMethod]
    public void RefreshEndsItsWakeup()
    {
        AltoMachine alto = new(model: AltoModel.AltoI);
        int wakeups = 0;
        int refreshes = 0;
        for (int cycle = 0; cycle < 1_000_000; cycle++)
        {
            AltoMicroinstruction instruction = alto.Engine.Instruction;
            alto.Step();
            wakeups += alto.Display.RefreshPulse ? 1 : 0;
            if (!alto.Engine.Suspended && instruction is { Function1: AltoFunction1.LoadMar, RSelect: 0x1F })
            {
                refreshes++;
            }
        }

        wakeups.Should().BeGreaterThan(4000);
        refreshes.Should().BeCloseTo(wakeups, 1);
    }

    /// <summary>
    ///  The Alto II's options are refused.
    /// </summary>
    [TestMethod]
    public void RefusesTheAltoIIsOptions()
    {
        Action extended = () => _ = new AltoMachine(extendedMemory: true, model: AltoModel.AltoI);
        extended.Should().Throw<ArgumentException>().WithMessage("*64K*");
        Action rom1 = () => _ = new AltoMachine(
            controlStore: AltoControlStoreConfiguration.TwoKRom, model: AltoModel.AltoI);

        rom1.Should().Throw<ArgumentException>().WithMessage("*1K of ROM*");
    }
}
