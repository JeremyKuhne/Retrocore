// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Trs80;

namespace Retrocore.Tests;

/// <summary>
///  The Model III family bus's page table reads and writes exactly what decoding the memory map does, at every address,
///  in every map, paging and boot ROM state of every model and RAM size.
/// </summary>
[TestClass]
public sealed class Trs80Model3PageTableTests
{
    /// <summary>
    ///  Every read through the page table returns what the decoded read returns.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="kilobytes">The RAM.</param>
    /// <param name="level1">Whether the Model III runs Level I's 4K ROM.</param>
    [TestMethod]
    [DynamicData(nameof(Configurations))]
    public void ReadsMatchTheDecodedMap(Trs80Model3Variant variant, int kilobytes, bool level1)
    {
        Trs80Model3Bus bus = Create(variant, kilobytes, level1);
        Span<byte> ram = bus.Ram;
        for (int i = 0; i < ram.Length; i++) { ram[i] = Mix(i); }

        foreach ((byte memory, bool boot) in States(variant))
        {
            SetState(bus, variant, memory, boot);
            for (int address = 0; address <= 0xFFFF; address++)
            {
                byte expected = bus.DecodedRead((ushort)address);
                if (bus.Read((ushort)address) != expected)
                {
                    Assert.Fail($"${address:X4} with port $84 = ${memory:X2}, boot ROM {boot}: expected ${expected:X2}.");
                }
            }
        }
    }

    /// <summary>
    ///  Every write through the page table changes RAM and video exactly as the decoded write does.
    /// </summary>
    /// <param name="variant">The model.</param>
    /// <param name="kilobytes">The RAM.</param>
    /// <param name="level1">Whether the Model III runs Level I's 4K ROM.</param>
    [TestMethod]
    [DynamicData(nameof(Configurations))]
    public void WritesMatchTheDecodedMap(Trs80Model3Variant variant, int kilobytes, bool level1)
    {
        Trs80Model3Bus paged = Create(variant, kilobytes, level1);
        Trs80Model3Bus decoded = Create(variant, kilobytes, level1);
        int state = 0;
        foreach ((byte memory, bool boot) in States(variant))
        {
            SetState(paged, variant, memory, boot);
            SetState(decoded, variant, memory, boot);
            state++;
            for (int address = 0; address <= 0xFFFF; address++)
            {
                byte value = Mix(address * 31 + state);
                paged.Write((ushort)address, value);
                decoded.DecodedWrite((ushort)address, value);
            }

            if (!paged.Ram.SequenceEqual(decoded.Ram))
            {
                Assert.Fail($"RAM differs after writes with port $84 = ${memory:X2}, boot ROM {boot}.");
            }

            for (int offset = 0; offset < 0x800; offset++)
            {
                paged.Video.Read(offset).Should().Be(decoded.Video.Read(offset), $"video ${offset:X3}");
            }

            paged.Printer.Held.SequenceEqual(decoded.Printer.Held).Should().BeTrue("the printer takes the same bytes");
        }

        paged.Printer.Written.Should().Be(decoded.Printer.Written);
        paged.Printer.Held.Length.Should().BeGreaterThan(0, "maps 0 and 1 send $37E8 and $37E9 to the printer");
    }

    /// <summary>
    ///  Gets each model, RAM size and ROM.
    /// </summary>
    public static IEnumerable<object[]> Configurations =>
    [
        [Trs80Model3Variant.Model3, 16, false],
        [Trs80Model3Variant.Model3, 32, false],
        [Trs80Model3Variant.Model3, 48, false],
        [Trs80Model3Variant.Model3, 48, true],
        [Trs80Model3Variant.Model4, 64, false],
        [Trs80Model3Variant.Model4, 128, false],
        [Trs80Model3Variant.Model4P, 64, false],
        [Trs80Model3Variant.Model4P, 128, false],
    ];

    // Every map (bits 0-1), paging (bits 4-6) and video page (bit 7) of port $84, and the 4P's boot ROM in and out.
    private static IEnumerable<(byte Memory, bool Boot)> States(Trs80Model3Variant variant)
    {
        foreach (bool boot in variant == Trs80Model3Variant.Model4P ? [true, false] : new[] { true })
        {
            for (int map = 0; map < 4; map++)
            {
                for (int paging = 0; paging < 8; paging++)
                {
                    for (int page = 0; page < 2; page++)
                    {
                        yield return ((byte)(map | (paging << 4) | (page << 7)), boot);
                    }
                }
            }
        }
    }

    private static void SetState(Trs80Model3Bus bus, Trs80Model3Variant variant, byte memory, bool boot)
    {
        bus.Out(0x84, memory);
        if (variant == Trs80Model3Variant.Model4P) { bus.Out(0x9C, boot ? (byte)1 : (byte)0); }
    }

    // A bus with a ROM of distinct bytes, the 4K one for Level I and the 4P's boot ROM.
    private static Trs80Model3Bus Create(Trs80Model3Variant variant, int kilobytes, bool level1)
    {
        int size = level1 || variant == Trs80Model3Variant.Model4P ? Trs80Model3Roms.BootSize : Trs80Model3Roms.SystemSize;
        byte[] rom = new byte[size];
        for (int i = 0; i < size; i++) { rom[i] = Mix(~i); }
        return new(
            new Trs80Model3Configuration
            {
                Variant = variant,
                RamKilobytes = kilobytes,
                Rom = level1 ? Trs80Rom.Level1 : Trs80Rom.Level2
            },
            new Trs80Model3Roms(rom, new byte[Trs80Model3Roms.CharacterGeneratorSize]));
    }

    // A byte that differs between locations a page, half or bank apart.
    private static byte Mix(int value) => (byte)(value ^ (value >> 8) ^ ((value >> 15) * 0x5B) ^ ((value >> 16) * 0x2D));
}
