// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The TMS 6100 Voice Synthesis Memory (<see cref="Tms6100"/>), from its data manual: five nibbles of address, the
///  least significant first, a first read that starts the access, bits out least significant first, the counter
///  advancing after each byte, and the internal chip select as a bank decoder.
/// </summary>
[TestClass]
public class Tms6100Tests
{
    private static byte[] Contents()
    {
        byte[] contents = new byte[Tms6100.Size];
        for (int i = 0; i < contents.Length; i++)
        {
            contents[i] = (byte)(i * 7 + 3);
        }

        return contents;
    }

    // Loads a 20-bit address as five nibbles, the least significant first, then starts the access.
    private static void Load(Tms6100 chip, int address)
    {
        for (int nibble = 0; nibble < 5; nibble++)
        {
            chip.LoadAddress(address >> (4 * nibble));
        }

        chip.Read().Should().BeNull("the first read after a load starts the access");
    }

    // Reads a byte, its first bit the least significant.
    private static int ReadByte(Tms6100 chip)
    {
        int value = 0;
        for (int bit = 0; bit < 8; bit++)
        {
            value |= chip.Read() == true ? 1 << bit : 0;
        }

        return value;
    }

    /// <summary>
    ///  An address loads a nibble at a time, and bytes then read out a bit at a time from it on.
    /// </summary>
    [TestMethod]
    public void ReadsFromTheLoadedAddress()
    {
        byte[] contents = Contents();
        Tms6100 chip = new(contents, bank: 0);
        Load(chip, 0x351A);
        chip.Counter.Should().Be(0x351A);
        ReadByte(chip).Should().Be(contents[0x351A]);
        ReadByte(chip).Should().Be(contents[0x351B], "the counter advances after eight bits");
        chip.Counter.Should().Be(0x351C);

        Load(chip, 0x0000);
        ReadByte(chip).Should().Be(contents[0]);
    }

    /// <summary>
    ///  The high half of the fourth nibble and the low half of the fifth are the chip select: a chip answers only in
    ///  its bank, the high half of the fifth is ignored, and reads carry the counter from one bank into the next.
    /// </summary>
    [TestMethod]
    public void TheChipSelectIsABankDecoder()
    {
        byte[] contents = Contents();
        Tms6100 first = new(contents, bank: 0);
        Tms6100 second = new(contents, bank: 1);
        Load(first, 0x43FFF);
        Load(second, 0x43FFF);
        first.Counter.Should().Be(0x3FFF, "the high half of the fifth nibble is ignored");
        first.IsSelected.Should().BeTrue();
        second.IsSelected.Should().BeFalse();
        ReadByte(first).Should().Be(contents[0x3FFF]);
        second.Read().Should().BeNull("a chip out of its bank drives nothing");
        for (int bit = 1; bit < 8; bit++)
        {
            second.Read();
        }

        first.Counter.Should().Be(0x4000);
        first.IsSelected.Should().BeFalse("the counter has carried into bank 1");
        second.IsSelected.Should().BeTrue();
        ReadByte(second).Should().Be(contents[0]);
        first.Read().Should().BeNull();
    }

    /// <summary>
    ///  Read and branch loads the address from the addressed byte and the next, the first the high byte, and needs no
    ///  first read.
    /// </summary>
    [TestMethod]
    public void ReadAndBranchLoadsTheAddressFromTheRom()
    {
        byte[] contents = Contents();
        contents[0x100] = 0x12;
        contents[0x101] = 0x34;
        Tms6100 chip = new(contents, bank: 0);
        Load(chip, 0x100);
        chip.ReadAndBranch();
        chip.Counter.Should().Be(0x1234);
        ReadByte(chip).Should().Be(contents[0x1234]);
    }

    /// <summary>
    ///  A load that follows a read starts again at the first nibble, and one only changes its own nibble.
    /// </summary>
    [TestMethod]
    public void ALoadChangesItsOwnNibble()
    {
        Tms6100 chip = new(Contents(), bank: 0);
        Load(chip, 0x1234);
        chip.LoadAddress(0xF);
        chip.Counter.Should().Be(0x123F);
        chip.Read().Should().BeNull();
        Action big = () => _ = new Tms6100(new byte[Tms6100.Size + 1], bank: 0);
        Action bank = () => _ = new Tms6100([], bank: 16);
        big.Should().Throw<ArgumentException>();
        bank.Should().Throw<ArgumentOutOfRangeException>();
    }
}
