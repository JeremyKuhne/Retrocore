// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  <see cref="AltoMemory"/> against the <i>Alto Hardware Manual</i>'s section 2.3 (extended memory) and appendix B.
/// </summary>
[TestClass]
public class AltoMemoryTests
{
    /// <summary>
    ///  A task's normal references go to the bank in its register's bits 12-13, its extended ones to bits 14-15.
    /// </summary>
    [TestMethod]
    public void BankRegistersChooseTheBanks()
    {
        AltoMemory memory = new(extended: true);

        // Task 4 (KSEC): normal bank 2, extended bank 3.
        memory.Write(0, 0xFFE4, extended: false, 0xFFFB);
        memory.Write(4, 0x1234, extended: false, 0x1111);
        memory.Write(4, 0x1234, extended: true, 0x2222);
        memory.Write(0, 0x1234, extended: false, 0x3333);

        memory.Bank(2)[0x1234].Should().Be(0x1111);
        memory.Bank(3)[0x1234].Should().Be(0x2222);
        memory.Bank(0)[0x1234].Should().Be(0x3333);
        memory.Read(4, 0x1234, extended: false).Should().Be(0x1111);
        memory.Read(4, 0x1234, extended: true).Should().Be(0x2222);
        memory.GetBankRegister(4).Should().Be(0b1011);
        memory.Read(7, 0xFFE4, extended: true).Should().Be(0b1011, "bits 0-11 are undefined and read 0");
    }

    /// <summary>
    ///  The I/O page isn't mapped: 177740B is the emulator's bank register whatever the referencing task's bank.
    /// </summary>
    [TestMethod]
    public void TheIoPageIsInEveryBank()
    {
        AltoMemory memory = new(extended: true);
        ushort device = 0;
        memory.MapIo(0xFE1C, () => 0x0055, value => device = value);
        memory.Write(5, 0xFFE5, extended: false, 0b0101);

        memory.Write(5, 0xFFE0, extended: true, 0b0110);
        memory.GetBankRegister(0).Should().Be(0b0110);
        memory.Read(5, 0xFE1C, extended: false).Should().Be(0x0055);
        memory.Write(5, 0xFE1C, extended: true, 0x0077);
        device.Should().Be(0x0077);
        memory.Bank(1)[0xFE1C].Should().Be(0, "the store went to the device, not to bank 1");
    }

    /// <summary>
    ///  Booting clears the bank registers, so every task uses bank 0.
    /// </summary>
    [TestMethod]
    public void BootClearsTheBankRegisters()
    {
        AltoMemory memory = new(extended: true);
        for (int task = 0; task < 16; task++)
        {
            memory.Write(0, (ushort)(0xFFE0 + task), extended: false, 0xF);
        }

        memory.Boot();
        for (int task = 0; task < 16; task++)
        {
            memory.GetBankRegister(task).Should().Be(0);
        }

        memory.Write(9, 0x0100, extended: true, 0x4444);
        memory.Bank(0)[0x0100].Should().Be(0x4444);
    }

    /// <summary>
    ///  Without the extended memory option there is one bank and no bank registers.
    /// </summary>
    [TestMethod]
    public void OneBankWithoutTheOption()
    {
        AltoMemory memory = new(extended: false);
        memory.BankCount.Should().Be(1);
        memory.Write(0, 0xFFE0, extended: false, 0xF);
        memory.Read(0, 0xFFE0, extended: false).Should().Be(0xFFFF, "no device answers there");
        memory.Write(0, 0x0200, extended: true, 0x1234);
        memory.Read(0, 0x0200, extended: false).Should().Be(0x1234);
    }

    /// <summary>
    ///  MEAR reports the most recent reference to true memory while no error has occurred, MESR reads no error, and
    ///  MECR reads back, set to all ones by booting (section 5.5).
    /// </summary>
    [TestMethod]
    public void ErrorRegisters()
    {
        AltoMemory memory = new(extended: true);
        memory.Read(0, AltoMemory.ErrorControl, extended: false).Should().Be(0xFFFF, "booting disables the interrupts");
        memory.StartReference(0x0321);
        memory.Read(0, AltoMemory.ErrorAddress, extended: false).Should().Be(0x0321);
        memory.Read(0, AltoMemory.ErrorStatus, extended: false).Should().Be(0xFFFF, "MESR is low true: no error");
        memory.Write(0, AltoMemory.ErrorControl, extended: false, 0x000E);
        memory.Read(0, AltoMemory.ErrorControl, extended: false).Should().Be(0x000E);
        memory.Boot();
        memory.Read(0, AltoMemory.ErrorControl, extended: false).Should().Be(0xFFFF);
    }

    /// <summary>
    ///  The machine starts MEAR's reference with the first of the two words the processor reads as MAR is loaded, the
    ///  address and then the address XOR 1; references to the I/O page leave it.
    /// </summary>
    [TestMethod]
    public void TheMachineStartsReferencesForMear()
    {
        AltoMachine alto = new();
        alto.ReadMemory(0, 0x0321, extended: false);
        alto.ReadMemory(0, 0x0320, extended: false);
        alto.ReadMemory(0, AltoMemory.ErrorControl, extended: false);
        alto.ReadMemory(0, AltoMemory.ErrorAddress, extended: false).Should().Be(0x0321);
        alto.ReadMemory(0, 0x0400, extended: false);
        alto.ReadMemory(0, 0x0401, extended: false);
        alto.Memory.Read(0, AltoMemory.ErrorAddress, extended: false).Should().Be(0x0400);
    }

    /// <summary>
    ///  An I/O address no device answers reads ones and ignores stores; the memory's own registers can't be mapped.
    /// </summary>
    [TestMethod]
    public void UnansweredIoAddresses()
    {
        AltoMemory memory = new(extended: true);
        memory.Write(0, 0xFE40, extended: false, 0x1234);
        memory.Read(0, 0xFFF0, extended: false).Should().Be(0xFFFF, "the bank registers end at 177757B");
        memory.MapIo(0xFFF0, () => 0x0042, write: null);
        memory.Read(0, 0xFFF0, extended: false).Should().Be(0x0042);
        memory.Read(0, 0xFE40, extended: false).Should().Be(0xFFFF);
        memory.Bank(0)[0xFE40].Should().Be(0);

        Action mapError = () => memory.MapIo(AltoMemory.ErrorStatus, read: null, write: null);
        mapError.Should().Throw<ArgumentOutOfRangeException>();
        Action mapBank = () => memory.MapIo(0xFFE3, read: null, write: null);
        mapBank.Should().Throw<ArgumentOutOfRangeException>();
        Action mapMemory = () => memory.MapIo(0x1000, read: null, write: null);
        mapMemory.Should().Throw<ArgumentOutOfRangeException>();
    }
}
