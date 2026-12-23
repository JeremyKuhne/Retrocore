// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.AtariST;

namespace Retrocore.Tests;

/// <summary>
///  The Atari ST's memory controller: its banks at several configurations, as the specification has the ROM size them,
///  and its registers.
/// </summary>
[TestClass]
public class StMemoryControllerTests
{
    private const uint Configuration = 0xFF_8001;
    private const uint Megabytes2 = 0x20_0000;

    /// <summary>
    ///  Configured as two banks of 2 MB, a bank of 512 KB repeats every <c>$400</c> bytes (specification, section 2.2).
    /// </summary>
    [TestMethod]
    public void SmallerBankRepeats()
    {
        StBus bus = StBoard.Create();
        bus.WriteByte(Configuration, 0x0A);
        bus.WriteWord(0x1008, 0x1234);
        bus.ReadWord(0x1408).Should().Be(0x1234);
        bus.ReadWord(0x1208).Should().Be(0);
        bus.WriteWord(Megabytes2 + 0x1008, 0x5678);
        bus.ReadWord(Megabytes2 + 0x1408).Should().Be(0x5678);
        bus.ReadWord(0x1008).Should().Be(0x1234, "the banks are apart");
    }

    /// <summary>
    ///  On the STE a bank of 512 KB configured as 2 MB repeats every 512 KB, as TOS 1.06 looks for it.
    /// </summary>
    [TestMethod]
    public void SmallerSteBankRepeats()
    {
        StBus bus = StBoard.CreateSte();
        bus.WriteByte(Configuration, 0x0A);
        bus.WriteWord(0x1008, 0x1234);
        bus.ReadWord(0x8_1008).Should().Be(0x1234);
        bus.ReadWord(0x1408).Should().Be(0);
        bus.WriteWord(Megabytes2 + 0x1008, 0x5678);
        bus.ReadWord(Megabytes2 + 0x18_1008).Should().Be(0x5678);
        bus.ReadWord(0x1008).Should().Be(0x1234, "the banks are apart");
        bus.WriteByte(Configuration, 0x05);
        bus.ReadWord(0x8_1008).Should().Be(0x5678);
    }

    /// <summary>
    ///  Configured as they are, two banks of 512 KB are 1 MB of memory from 0, and above it nothing drives the bus,
    ///  though no bus error comes.
    /// </summary>
    [TestMethod]
    public void BanksFollowEachOther()
    {
        StBus bus = StBoard.Create();
        bus.WriteByte(Configuration, 0x05);
        bus.ReadByte(Configuration).Should().Be(0x05);
        for (uint address = 0x1000; address < 0x10_0000; address += 0x4_0000)
        {
            bus.WriteWord(address, (int)(address >> 8));
        }

        for (uint address = 0x1000; address < 0x10_0000; address += 0x4_0000)
        {
            bus.ReadWord(address).Should().Be((int)(address >> 8));
            ((bus.MemoryController.Ram[(int)address] << 8) | bus.MemoryController.Ram[(int)address + 1])
                .Should().Be((int)(address >> 8));
        }

        bus.ReadWord(0x10_1000).Should().Be(0xFFFF);
    }

    /// <summary>
    ///  A bank configured smaller than it is ends where it is configured to, and the next starts there.
    /// </summary>
    [TestMethod]
    public void LargerBankIsCutShort()
    {
        StBus bus = StBoard.Create();
        bus.WriteByte(Configuration, 0x00);
        bus.WriteWord(0x1_FFFE, 0x1111);
        bus.WriteWord(0x2_0000, 0x2222);
        bus.ReadWord(0x1_FFFE).Should().Be(0x1111);
        bus.ReadWord(0x2_0000).Should().Be(0x2222);
        bus.ReadWord(0x4_0000).Should().Be(0xFFFF);
    }

    /// <summary>
    ///  A machine with one bank has nothing in the other, at each size of the first.
    /// </summary>
    /// <param name="size">The size of memory.</param>
    /// <param name="configuration">Its configuration.</param>
    [TestMethod]
    [DataRow(0x8_0000, 0x04)]
    [DataRow(0x20_0000, 0x08)]
    public void SecondBankCanBeEmpty(int size, int configuration)
    {
        StBus bus = StBoard.Create(ramSize: size);
        bus.WriteByte(Configuration, configuration);
        uint top = (uint)size;
        bus.WriteWord(top - 2, 0x4321);
        bus.ReadWord(top - 2).Should().Be(0x4321);
        bus.WriteWord(top, 0x1234);
        bus.ReadWord(top).Should().Be(0xFFFF);
        bus.TryPoke(top, 1).Should().BeFalse();
        bus.TryPoke(top - 1, 0x99).Should().BeTrue();
        bus.Peek(top - 1).Should().Be(0x99);
    }

    /// <summary>
    ///  The address registers hold 22 bits, and their unused bits read as 0.
    /// </summary>
    [TestMethod]
    public void AddressRegistersHold22Bits()
    {
        StBus bus = StBoard.Create();
        bus.WriteByte(0xFF_8201, 0xFF);
        bus.WriteByte(0xFF_8203, 0x80);
        bus.MemoryController.VideoBase.Should().Be(0x3F_8000);
        bus.ReadByte(0xFF_8201).Should().Be(0x3F);
        bus.ReadByte(0xFF_8203).Should().Be(0x80);

        bus.WriteByte(0xFF_8609, 0xFF);
        bus.WriteByte(0xFF_860B, 0x12);
        bus.WriteByte(0xFF_860D, 0x35);
        bus.MemoryController.DmaAddress.Should().Be(0x3F_1234);
        (bus.ReadByte(0xFF_8609), bus.ReadByte(0xFF_860B), bus.ReadByte(0xFF_860D)).Should().Be((0x3F, 0x12, 0x34));

        bus.WriteByte(Configuration, 0x05);
        bus.Reset();
        bus.ReadByte(Configuration).Should().Be(0x05, "TOS's warm start needs memory as it was");
        bus.MemoryController.VideoBase.Should().Be(0);
        bus.MemoryController.DmaAddress.Should().Be(0);
    }

    /// <summary>
    ///  Memory of a size no ST has is refused.
    /// </summary>
    [TestMethod]
    public void OtherSizesAreRefused()
    {
        Action create = () => StBoard.Create(ramSize: 0x18_0000);
        create.Should().Throw<ArgumentOutOfRangeException>();
    }
}
