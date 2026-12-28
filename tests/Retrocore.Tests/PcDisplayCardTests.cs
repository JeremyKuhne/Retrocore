// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Pc;

namespace Retrocore.Tests;

/// <summary>
///  The PC's display cards run on demand: how often something looks at one must not change what it does.
/// </summary>
[TestClass]
public class PcDisplayCardTests
{
    private const int Steps = 600;

    /// <summary>
    ///  A CGA that catches up on every clock matches one that is seldom looked at.
    /// </summary>
    /// <param name="mode">The mode control register.</param>
    /// <param name="monitor">The monitor.</param>
    [TestMethod]
    [DataRow((byte)0x29, CgaMonitor.Rgb)]
    [DataRow((byte)0x28, CgaMonitor.Television)]
    [DataRow((byte)0x2A, CgaMonitor.Composite)]
    [DataRow((byte)0x1A, CgaMonitor.Composite)]
    public void CgaIsTheSameHoweverOftenItIsLookedAt(byte mode, CgaMonitor monitor)
    {
        ReadOnlySpan<byte> registers = [0, 1, 2, 3, 9, 10, 10, 11, 11, 12, 13, 13, 14, 15, 15];
        Compare(
            () => new Cga(Characters()) { Monitor = monitor },
            card =>
            {
                CgaTests.SetTextTiming(card);
                card.WritePort(0x3D8, mode);
            },
            card => _ = card.Crtc,
            Cga.MemoryAddress,
            status: 0x3DA,
            registers,
            static (card, register, data) =>
            {
                switch (data & 3)
                {
                    case 0: card.WritePort(0x3D9, (byte)(data >> 2)); break;
                    case 1: card.WritePort(0x3D8, (byte)((data >> 2) | 0x08)); break;
                    default: WriteIndexed(card, 0x3D4, register, data); break;
                }
            });
    }

    /// <summary>
    ///  An MDA that catches up on every clock matches one that is seldom looked at.
    /// </summary>
    [TestMethod]
    public void MdaIsTheSameHoweverOftenItIsLookedAt()
    {
        ReadOnlySpan<byte> registers = [0, 1, 2, 3, 9, 10, 10, 11, 11, 12, 13, 13, 14, 15, 15];
        Compare(
            () => new Mda(Characters()),
            card =>
            {
                ReadOnlySpan<byte> timing = [0x61, 0x50, 0x52, 0x0F, 0x19, 0x06, 0x19, 0x19, 0x02, 0x0D, 0x0B, 0x0C];
                for (int register = 0; register < timing.Length; register++)
                {
                    WriteIndexed(card, 0x3B4, register, timing[register]);
                }

                card.WritePort(0x3B8, 0x29);
            },
            card => _ = card.Crtc,
            Mda.MemoryAddress,
            status: 0x3BA,
            registers,
            static (card, register, data) =>
            {
                if ((data & 7) == 0) { card.WritePort(0x3B8, (byte)((data >> 2) | 0x01)); }
                else { WriteIndexed(card, 0x3B4, register, data); }
            });
    }

    /// <summary>
    ///  An EGA that catches up on every clock matches one that is seldom looked at.
    /// </summary>
    /// <param name="mode">The BIOS's mode.</param>
    [TestMethod]
    [DataRow("03*")]
    [DataRow("0D")]
    [DataRow("10")]
    public void EgaIsTheSameHoweverOftenItIsLookedAt(string mode) => Compare(
        () => new Ega(new byte[PcRoms.EgaBiosSize]),
        card => EgaTests.SetMode(card, mode),
        card => _ = card.Crtc,
        mode == "03*" ? 0xB8000u : 0xA0000u,
        status: 0x3DA,
        PlanarRegisters,
        ChangePlanar);

    /// <summary>
    ///  A VGA that catches up on every clock matches one that is seldom looked at.
    /// </summary>
    /// <param name="mode">The BIOS's mode.</param>
    [TestMethod]
    [DataRow("03+")]
    [DataRow("12")]
    [DataRow("13")]
    public void VgaIsTheSameHoweverOftenItIsLookedAt(string mode) => Compare(
        () => new Vga(new byte[PcRoms.VgaBiosSize]),
        card =>
        {
            card.WritePort(0x46E8, 8);
            VgaTests.SetMode(card, mode);
            card.WritePort(0x3C8, 0);
            for (int color = 0; color < 256 * 3; color++) { card.WritePort(0x3C9, (byte)(color * 37)); }
        },
        card => _ = card.Crtc,
        mode == "03+" ? 0xB8000u : 0xA0000u,
        status: 0x3DA,
        PlanarRegisters,
        ChangePlanar);

    private static ReadOnlySpan<byte> PlanarRegisters => [0, 1, 2, 4, 5, 8, 8, 10, 11, 12, 13, 13, 14, 15, 15, 17, 17, 17, 24];

    private static void ChangePlanar(IPcCard card, int register, byte data)
    {
        switch (data & 7)
        {
            case 0: card.WritePort(0x3C2, (byte)((card is Ega ? 0x23 : 0x63) ^ ((data >> 1) & 4))); break;
            case 1: WriteIndexed(card, 0x3C4, 1, (byte)(data >> 3)); break;
            case 2:
                // The panning, with the palette left on.
                card.ReadPort(0x3DA);
                card.WritePort(0x3C0, 0x33);
                card.WritePort(0x3C0, (byte)(data >> 4));
                break;
            default: WriteIndexed(card, 0x3D4, register, data); break;
        }
    }

    // Runs two of a card through the same changes, looking at one of them on every clock. A mistake that both make, such
    // as a wrong wait, is for the clock traces to find.
    private static void Compare<T>(
        Func<T> create,
        Action<T> setMode,
        Action<T> look,
        uint memory,
        int status,
        ReadOnlySpan<byte> registers,
        Action<IPcCard, int, byte> change) where T : class, IPcCard, IVideoSource
    {
        T often = create();
        T seldom = create();
        setMode(often);
        setMode(seldom);
        Random random = new(0x5150);
        Fill();
        for (int step = 0; step < Steps; step++)
        {
            Advance(random.Next(16) == 0 ? random.Next(40_000) : random.Next(300));
            byte data = (byte)random.Next(256);
            switch (random.Next(4))
            {
                case 0:
                    int register = registers[random.Next(registers.Length)];
                    change(often, register, data);
                    change(seldom, register, data);
                    break;
                case 1:
                    Assert.AreEqual(often.ReadPort(status), seldom.ReadPort(status), $"The status at step {step}.");
                    break;
                default:
                    uint address = memory + (uint)random.Next(0x8000);
                    often.SelectMemory(address, data);
                    seldom.SelectMemory(address, data);
                    Advance(random.Next(30));
                    often.WriteMemory(address, data);
                    seldom.WriteMemory(address, data);
                    break;
            }

            if (step % 50 == 49)
            {
                // What the beam has passed keeps the old memory, until the next frame.
                Advance(random.Next(4_000));
                Fill();
                Picture(step, scanned: true);
                Picture(step, scanned: false);
                Assert.AreEqual(often.CyclesPerFrame, seldom.CyclesPerFrame, $"The frame's clocks at step {step}.");

                // The changes would leave no picture in the end.
                setMode(often);
                setMode(seldom);
            }
        }

        void Fill()
        {
            for (uint offset = 0; offset < 0x8000; offset++)
            {
                byte value = (byte)random.Next(256);
                often.WriteMemory(memory + offset, value);
                seldom.WriteMemory(memory + offset, value);
            }
        }

        void Advance(int clocks)
        {
            for (int clock = 0; clock < clocks; clock++)
            {
                often.Clock();
                seldom.Clock();
                look(often);
                if (often.IsReady != seldom.IsReady || often.InterruptRequests != seldom.InterruptRequests)
                {
                    Assert.Fail("The card's lines differ.");
                }
            }
        }

        void Picture(int step, bool scanned)
        {
            Assert.AreEqual((often.Width, often.Height), (seldom.Width, seldom.Height), $"The size at step {step}.");
            byte[] expected = new byte[often.Width * often.Height * 4];
            byte[] actual = new byte[expected.Length];
            often.Render(expected, scanned);
            seldom.Render(actual, scanned);
            Assert.IsTrue(expected.AsSpan().SequenceEqual(actual), $"The picture at step {step}, scanned: {scanned}.");
        }
    }

    private static byte[] Characters()
    {
        byte[] characters = new byte[PcRoms.CharacterSize];
        new Random(6845).NextBytes(characters);
        return characters;
    }

    private static void WriteIndexed(IPcCard card, int port, int register, byte value)
    {
        card.WritePort(port, (byte)register);
        card.WritePort(port + 1, value);
    }
}
