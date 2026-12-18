// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The TMC0430 GROM as TI's documents describe its use: <i>Editor/Assembler</i> §16.5 and §24.2.1.3, the console
///  technical data's glossary, the Peripheral Expansion System Theory of Operation's §1.2.1 and the GPL Programmer's
///  Guide's Appendix L, with what they leave open taken as the class's remarks read it.
/// </summary>
[TestClass]
public class Tmc0430Tests
{
    private static byte[] Pattern()
    {
        byte[] contents = new byte[Tmc0430.Size];
        for (int i = 0; i < contents.Length; i++)
        {
            contents[i] = (byte)(i * 7 + 3);
        }

        return contents;
    }

    private static void SetAddress(Tmc0430 grom, ushort address)
    {
        grom.WriteAddress((byte)(address >> 8));
        grom.WriteAddress((byte)address);
    }

    /// <summary>
    ///  §16.5.1 and §16.5.3: write the address high byte first, then read data from it; the address advances after
    ///  each read, so a block needs no new address (GPL Programmer's Guide, Appendix L).
    /// </summary>
    [TestMethod]
    public void ReadsAdvanceFromTheAddressWritten()
    {
        byte[] contents = Pattern();
        Tmc0430 grom = new(1, contents);
        SetAddress(grom, 0x2100);
        grom.ReadData().Should().Be(contents[0x100]);
        grom.ReadData().Should().Be(contents[0x101]);
        grom.ReadData().Should().Be(contents[0x102]);
    }

    /// <summary>
    ///  §16.5.2: the address reads back high byte first and must be decremented by one; this model's read-ahead
    ///  makes it one more than the next byte's, and changes it.
    /// </summary>
    [TestMethod]
    public void TheAddressReadsBackOneMore()
    {
        byte[] contents = Pattern();
        Tmc0430 grom = new(0, contents);
        SetAddress(grom, 0x12FF);
        grom.ReadData();
        int high = grom.ReadAddress();
        int low = grom.ReadAddress();
        ((high << 8) | low).Should().Be(0x1301, "the next byte is at >1300");

        // Restored as §16.5.2 says, the reads go on where they were.
        SetAddress(grom, 0x1300);
        grom.ReadData().Should().Be(contents[0x1300]);
    }

    /// <summary>
    ///  An address write takes the byte last written to the address as its high byte, whatever was read or done
    ///  between: two writes always set the address (this model's reading of §16.5.1-16.5.2).
    /// </summary>
    [TestMethod]
    public void AnAddressWriteFollowsTheLastAddressByteWritten()
    {
        Tmc0430 grom = new(1, Pattern());
        grom.WriteAddress(0x21);
        grom.ReadAddress();
        grom.ReadAddress();
        grom.WriteData(0x55);
        grom.WriteAddress(0x00);
        grom.Address.Should().Be((ushort)0x2101, "the fetch at >2100 advanced it");
    }

    /// <summary>
    ///  GROM n answers n × >2000 to n × >2000 + >17FF (§24.2.1.3); in this model's reading, another GROM's
    ///  addresses and the 2 KB above the 6 KB are not driven, though every GROM follows the address.
    /// </summary>
    [TestMethod]
    public void OnlyTheAddressedGromDrivesData()
    {
        byte[] contents = Pattern();
        Tmc0430 grom0 = new(0, contents);
        Tmc0430 grom2 = new(2, contents);
        foreach (Tmc0430 grom in new[] { grom0, grom2 })
        {
            SetAddress(grom, 0x4005);
        }

        grom0.ReadData().Should().BeNull();
        grom2.ReadData().Should().Be(contents[5]);
        grom0.Address.Should().Be(grom2.Address);

        SetAddress(grom2, 0x4000 + Tmc0430.Size);
        grom2.ReadData().Should().BeNull("the 2 KB above the 6 KB hold nothing here");
    }

    /// <summary>
    ///  The counter has 13 bits (glossary), so in this model's reading the address wraps within the GROM's 8 KB.
    /// </summary>
    [TestMethod]
    public void TheCounterWrapsWithinTheGrom()
    {
        byte[] contents = Pattern();
        Tmc0430 grom = new(3, contents);
        SetAddress(grom, 0x7FFF);
        grom.ReadData().Should().BeNull();
        grom.ReadData().Should().Be(contents[0], ">7FFF is followed by >6000, not >8000");
        grom.Address.Should().Be((ushort)0x6002);
    }

    /// <summary>
    ///  No data can be written to a GROM (§16.5.4), but a write advances the address (Peripheral Expansion System
    ///  Theory of Operation §1.2.1); with this model's read-ahead, the next read gives >11, which the write's advance
    ///  fetched.
    /// </summary>
    [TestMethod]
    public void AWriteAdvancesButKeepsNothing()
    {
        byte[] contents = Pattern();
        Tmc0430 grom = new(0, contents);
        SetAddress(grom, 0x0010);
        grom.WriteData(0xAA);
        grom.ReadData().Should().Be(contents[0x11]);
        SetAddress(grom, 0x0010);
        grom.ReadData().Should().Be(contents[0x10]);
    }

    /// <summary>
    ///  Short contents read as 0 past their end; the number and length are checked.
    /// </summary>
    [TestMethod]
    public void ContentsAndNumberAreChecked()
    {
        Tmc0430 grom = new(7, [0x12]);
        grom.Number.Should().Be(7);
        SetAddress(grom, 0xE000);
        grom.ReadData().Should().Be((byte)0x12);
        grom.ReadData().Should().Be((byte)0);

        Action negative = () => _ = new Tmc0430(-1, []);
        Action tooHigh = () => _ = new Tmc0430(8, []);
        Action tooLong = () => _ = new Tmc0430(0, new byte[Tmc0430.Size + 1]);
        negative.Should().Throw<ArgumentOutOfRangeException>();
        tooHigh.Should().Throw<ArgumentOutOfRangeException>();
        tooLong.Should().Throw<ArgumentOutOfRangeException>();
    }
}
