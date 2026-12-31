// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  What the Apple IIgs's keyboard microcontroller does, in every cycle of the 65C816, against traces of when it ran
///  beside the 65C816 cycle by cycle.
/// </summary>
[TestClass]
public class Apple2gsAdbTraceTests
{
    /// <summary>
    ///  Boots the ROM, and types, presses Control-Reset and moves the mouse meanwhile.
    /// </summary>
    /// <param name="version">The ROM.</param>
    /// <param name="expected">The hash of the trace.</param>
    [TestMethod]
    [Timeout(300_000)]
    [DataRow(Apple2gsRomVersion.Rom01, 11378982908497079427UL)]
    [DataRow(Apple2gsRomVersion.Rom03, 9881721576750079546UL)]
    public void BootsAsTraced(Apple2gsRomVersion version, ulong expected)
    {
        Apple2gsMachine machine = Apple2gsRoms.LoadMachineOrSkip(version);
        Trace(machine, cycles: 20_000_000, between: 40_000, touchesRegisters: false).Should().Be(expected);
    }

    /// <summary>
    ///  Uses the registers the microcontroller shares with the 65C816 at random, with random commands.
    /// </summary>
    /// <param name="version">The ROM whose microcontroller it is.</param>
    /// <param name="expected">The hash of the trace.</param>
    [TestMethod]
    [Timeout(300_000)]
    [DataRow(Apple2gsRomVersion.Rom01, 17056172596906142689UL)]
    [DataRow(Apple2gsRomVersion.Rom03, 2689272463886881980UL)]
    public void RegistersAreAsTraced(Apple2gsRomVersion version, ulong expected)
    {
        // The 65C816 jumps to itself.
        byte[] rom = new byte[version == Apple2gsRomVersion.Rom03 ? 0x4_0000 : 0x2_0000];
        ReadOnlySpan<byte> program = [0x4C, 0x00, 0xFF];
        program.CopyTo(rom.AsSpan(rom.Length - 0x100));
        rom[^3] = 0xFF;
        Apple2gsMachine machine = new(version, rom, adbFirmware: Apple2gsRoms.LoadAdbFirmware(version));
        Trace(machine, cycles: 20_000_000, between: 15_000, touchesRegisters: true).Should().Be(expected);
    }

    private static ulong Trace(Apple2gsMachine machine, int cycles, int between, bool touchesRegisters)
    {
        MegaII megaII = machine.Bus.MegaII;
        AdbGlu glu = megaII.Adb;
        AdbKeyboard keyboard = machine.Keyboard ?? throw new InvalidOperationException("The firmware is loaded.");
        AdbMouse mouse = machine.Mouse ?? throw new InvalidOperationException("The firmware is loaded.");
        Random random = new(65816);
        List<byte> down = [];
        ulong hash = 14695981039346656037;
        ulong last = 0;
        int next = 2_000_000;
        int taken = 0;
        int resets = 0;
        int sent = 0;
        for (int cycle = 0; cycle < cycles; cycle++)
        {
            machine.StepCycle();
            ulong state = glu.Peek(0xC000)
                | ((ulong)glu.Peek(0xC010) << 8)
                | ((ulong)glu.Peek(0xC024) << 16)
                | ((ulong)glu.Peek(0xC025) << 24)
                | ((ulong)glu.Peek(0xC026) << 32)
                | ((ulong)glu.Peek(0xC027) << 40)
                | (megaII.OpenApple ? 1UL << 48 : 0)
                | (megaII.Option ? 1UL << 49 : 0)
                | (machine.IsHeldInReset ? 1UL << 50 : 0)
                | (glu.InterruptRequest ? 1UL << 51 : 0);

            if (state != last)
            {
                if (((state ^ last) & (1UL << 50)) != 0) { resets++; }
                if (((state ^ last) & 0xFF_FFFF_FFFF) != 0) { sent++; }
                last = state;
                hash = Add(Add(hash, (ulong)cycle), state);
            }

            // The microcontroller runs ahead only while nothing is held down or waits to be typed, so in three quarters of
            // the time things are let go, and what it gives is taken as a program would.
            bool quiet = (cycle / 500_000) % 4 != 0;
            if (quiet && cycle >= taken)
            {
                taken = cycle + random.Next(1, 20_000);
                if (glu.KeyWaiting) { megaII.Write(0xC010, 0); }
                else if (glu.DataFull) { _ = megaII.Read(0xC026); }
                else if (glu.MouseFull) { _ = megaII.Read(0xC024); }
            }

            if (cycle < next) { continue; }
            next = cycle + (random.Next(8) == 0 ? random.Next(1, 20) : random.Next(1, between));

            if (quiet)
            {
                foreach (byte held in down) { keyboard.SetKey(held, down: false); }
                down.Clear();
                mouse.Button = false;
            }

            int what = random.Next(touchesRegisters ? 24 : 6);
            switch (what)
            {
                case 0 or 16 or 19:
                    if (((IKeyboard)machine).Pending == 0) { machine.QueueKey((byte)random.Next(0x80)); }
                    break;
                case 1 or 2:
                    if (down.Count != 0 && random.Next(3) != 0)
                    {
                        keyboard.SetKey(down[^1], down: false);
                        down.RemoveAt(down.Count - 1);
                        break;
                    }

                    byte key = random.Next(6) switch
                    {
                        0 => AdbKeyboard.Control,
                        1 => AdbKeyboard.ResetKey,
                        2 => AdbKeyboard.Command,
                        3 => AdbKeyboard.Option,
                        _ => (byte)random.Next(0x30)
                    };

                    keyboard.SetKey(key, down: true);
                    down.Add(key);
                    break;
                case 3 or 17 or 18 or 20:
                    mouse.Move(random.Next(-100, 100), random.Next(-100, 100));
                    break;
                case 4:
                    mouse.Button = !mouse.Button;
                    break;
                case 5:
                    mouse.Stop();
                    break;
                case 6 or 7:
                    // Any command can turn off what the rest would test, so most of the time only a few are given: to
                    // reset the microcontroller or the machine, to flush the keys, and to read.
                    ReadOnlySpan<byte> harmless = [0x01, 0x02, 0x03, 0x0A, 0x0B, 0x0D, 0x10];
                    bool any = cycle / 2_000_000 % 4 == 3;
                    megaII.Write(0xC026, any ? (byte)random.Next(0x100) : harmless[random.Next(harmless.Length)]);
                    break;
                case 8:
                    megaII.Write(0xC027, (byte)random.Next(0x100));
                    break;
                case 9 or 21:
                    megaII.Write(0xC010, 0);
                    break;
                default:
                    hash = Add(hash, megaII.Read((ushort)(random.Next(3) == 0 ? 0xC010 : random.Next(0xC024, 0xC028))));
                    break;
            }
        }

        sent.Should().BeGreaterThan(20);
        if (touchesRegisters) { resets.Should().BeGreaterThan(2); }
        return Add(hash, (ulong)((resets * 100_000) + sent));
    }

    private static ulong Add(ulong hash, ulong value) => (hash ^ value) * 1099511628211;
}
