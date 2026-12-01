// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Coco;
using Retrocore.Machines.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  The machines that end their PIAs' C2 pulses lazily give them their cycle count, and see a pulse end in the next
///  cycle.
/// </summary>
[TestClass]
public class PiaPulseMachineTests
{
    /// <summary>
    ///  On the PET, a pulse on PIA 2's CA2 pulls the IEEE-488 bus's NDAC low for the access's cycle and releases it
    ///  in the next, before the disk units step.
    /// </summary>
    [TestMethod]
    public void PetNdacPulseEndsOnTheBusNextCycle()
    {
        PetMachine machine = PetMachineTests.Machine();
        machine.Bus.Write(0xE821, 0x2C);
        machine.Bus.Ieee.High(Ieee488Lines.Ndac).Should().BeTrue();

        machine.Bus.Read(0xE820);
        machine.Bus.Ieee.High(Ieee488Lines.Ndac).Should().BeFalse("the read starts the pulse");

        machine.StepCycle();
        machine.Bus.Ieee.High(Ieee488Lines.Ndac).Should().BeTrue("the pulse lasts one cycle");
    }

    /// <summary>
    ///  On the Color Computer, a pulse on PIA 1's CA2 stops the cassette motor for the access's cycle only.
    /// </summary>
    [TestMethod]
    public void CocoMotorPulseEndsNextCycle()
    {
        CocoMachine machine = new(new(), CocoRoms.ForCoco12(new byte[CocoRoms.BasicSize], []));
        machine.Bus.Write(0xFF21, 0x2C);
        machine.Bus.CassetteMotor.Should().BeTrue();

        machine.Bus.Read(0xFF20);
        machine.Bus.CassetteMotor.Should().BeFalse("the read starts the pulse");

        machine.StepCycle();
        machine.Bus.CassetteMotor.Should().BeTrue("the pulse lasts one cycle");
    }
}
