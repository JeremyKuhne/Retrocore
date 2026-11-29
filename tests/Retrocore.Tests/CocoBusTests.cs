// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Coco;

namespace Retrocore.Tests;

/// <summary>
///  RAM-size wrapping through the CoCo bus, independent of BASIC or ROM fixtures.
/// </summary>
[TestClass]
public class CocoBusTests
{
    /// <summary>
    ///  Physical reads preserve unsigned modulo wrapping at every supported RAM size, including negative addresses.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="kilobytes">Its supported RAM size.</param>
    [TestMethod]
    [DataRow(CocoModel.Coco1, 4)]
    [DataRow(CocoModel.Coco1, 16)]
    [DataRow(CocoModel.Coco1, 32)]
    [DataRow(CocoModel.Coco1, 64)]
    [DataRow(CocoModel.Coco2, 16)]
    [DataRow(CocoModel.Coco2, 64)]
    [DataRow(CocoModel.Coco3, 128)]
    [DataRow(CocoModel.Coco3, 512)]
    public void PhysicalReadsWrapAtEverySupportedRamSize(CocoModel model, int kilobytes)
    {
        CocoRoms roms = model == CocoModel.Coco3
            ? CocoRoms.ForCoco3(new byte[CocoRoms.Coco3Size])
            : CocoRoms.ForCoco12(new byte[CocoRoms.BasicSize], []);

        CocoMachine machine = new(new() { Model = model, RamKilobytes = kilobytes }, roms);
        CocoBus bus = machine.Bus;
        int size = kilobytes * 1024;
        bus.Ram[0] = 0x12;
        bus.Ram[1] = 0x34;
        bus.Ram[size - 1] = 0x56;
        int[] addresses = [0, 1, size - 1, size, size + 1, (3 * size) - 1, -1, -size, int.MinValue, int.MaxValue];
        foreach (int address in addresses)
        {
            int expected = (int)((uint)address % (uint)size);
            bus.PhysicalRead(address).Should().Be(bus.Ram[expected], $"physical address {address} wraps at {size}");
        }
    }

    /// <summary>
    ///  Both MMU tasks wrap every 8 KB block's endpoints for reads, peeks and writes, including ROM blocks in RAM mode.
    /// </summary>
    /// <param name="kilobytes">The CoCo 3 RAM size.</param>
    [TestMethod]
    [DataRow(128)]
    [DataRow(512)]
    public void Coco3MmuReadWriteWrapsEveryBlockInBothTasks(int kilobytes)
    {
        CocoMachine machine = new(
            new() { Model = CocoModel.Coco3, RamKilobytes = kilobytes },
            CocoRoms.ForCoco3(new byte[CocoRoms.Coco3Size]));

        CocoBus bus = machine.Bus;
        bus.Write(0xFFDF, 0);
        bus.Write(0xFF90, 0x40);
        for (byte task = 0; task < 2; task++)
        {
            bus.Write(0xFF91, task);
            for (byte block = 0; block < 64; block++)
            {
                bus.Write((ushort)(0xFFA0 + (task * 8)), block);
                int first = block * 8192 % (kilobytes * 1024);
                int last = first + 8191;
                bus.Ram[first] = 0x12;
                bus.Ram[last] = 0x34;
                bus.Read(0).Should().Be(0x12);
                bus.Peek(0x1FFF).Should().Be(0x34);
                bus.Write(0, 0x56);
                bus.Write(0x1FFF, 0x78);
                bus.Ram[first].Should().Be(0x56);
                bus.Ram[last].Should().Be(0x78);
            }
        }
    }

    /// <summary>
    ///  The fixed vector page keeps block $3F's wrapped RAM, but I/O and the ROM's CPU vectors remain outside RAM.
    /// </summary>
    /// <param name="kilobytes">The CoCo 3 RAM size.</param>
    [TestMethod]
    [DataRow(128)]
    [DataRow(512)]
    public void Coco3ConstantVectorPageWrapsWithoutReplacingRomVectors(int kilobytes)
    {
        byte[] rom = new byte[CocoRoms.Coco3Size];
        rom[^1] = 0xD7;
        CocoMachine machine = new(new() { Model = CocoModel.Coco3, RamKilobytes = kilobytes }, CocoRoms.ForCoco3(rom));
        CocoBus bus = machine.Bus;
        bus.Write(0xFFDF, 0);
        bus.Write(0xFFA7, 0);
        bus.Write(0xFF90, 0x48);
        int fixedPageLast = (kilobytes * 1024) - 257;
        bus.Ram[fixedPageLast] = 0x12;
        bus.Read(0xFEFF).Should().Be(0x12);
        bus.Write(0xFEFF, 0x34);
        bus.Ram[fixedPageLast].Should().Be(0x34);
        bus.Peek(0xFEFF).Should().Be(0x34);
        bus.Write(0xFFFF, 0);
        bus.Read(0xFFFF).Should().Be(0xD7);
        bus.Peek(0xFFFF).Should().Be(0xD7);

        bus.Write(0xFF90, 0x40);
        bus.Ram[0x1EFF] = 0x56;
        bus.Read(0xFEFF).Should().Be(0x56);
        bus.Write(0xFEFF, 0x78);
        bus.Ram[0x1EFF].Should().Be(0x78);
        bus.Ram[fixedPageLast].Should().Be(0x34);
    }
}
