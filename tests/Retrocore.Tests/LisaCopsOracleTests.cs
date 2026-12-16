// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Cop400;
using Retrocore.Machines.Lisa;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa's COPs against MAME: from power-up, on the I/O board's wiring and with nothing running on the 68000, both
///  must run the same instructions as MAME's Lisa 2, until the 68000 first gives the I/O board's COP a command.
/// </summary>
/// <remarks>
///  <para>
///   MAME traces both COPs as <see cref="LisaMameTraces"/> describes. The test is inconclusive without MAME or the ROM
///   set.
///  </para>
///  <para>
///   The I/O board's COP polls the keyboard VIA's port A with <c>INL</c> at $202 and tests bit 3 at $204, which returns
///   while no command waits; MAME's comparison stops after the first test that doesn't, and ours stops at the same
///   visit to $204, counting them. On the way the firmware sees the power button held, turns the power on (at 75 ms),
///   and sees the button released at 100 ms; G3 reads 0 for the 5 ms after power-on either way, as the button is still
///   held, so the comparison doesn't check that hold. The keyboard's COP waits at $0AE for the keyboard line, which
///   stays high through the wait until MAME's I/O board's COP has a command, so its comparison stops there, before
///   MAME's first $0B0.
///  </para>
/// </remarks>
[TestClass]
public class LisaCopsOracleTests
{
    // SKMBZ 3 on a command's bit, and the instruction it skips to, past the RET, when the bit is clear.
    private const ushort CommandTest = 0x204;
    private const ushort Command = 0x206;

    // The keyboard COP's wait for the keyboard line: SKGBZ 0, and the JP past the wait.
    private const ushort KeyboardLineWait = 0x0AE;
    private const ushort KeyboardLineLow = 0x0B0;

    /// <summary>
    ///  From power-up to the first command, through power-on.
    /// </summary>
    [TestMethod]
    [TestCategory("Conformance")]
    public void PowerOnMatchesMame()
    {
        byte[] rom = LisaMameTraces.LoadRomOrSkip();
        (List<ushort> mameIo, List<ushort> mameKeyboard, _) = LisaMameTraces.RunMame(seconds: 3);
        mameIo = LisaMameTraces.CutBefore(mameIo, CommandTest, Command);
        mameKeyboard = LisaMameTraces.CutBefore(mameKeyboard, KeyboardLineWait, KeyboardLineLow);
        int polls = mameIo.Count(address => address == CommandTest);
        polls.Should().BeGreaterThan(1, "the COP polls before the 68000 sends a command");

        LisaBus bus = new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, rom, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        List<ushort> io = [];
        List<ushort> keyboard = [];
        ulong powerOn = 0;
        for (ulong clock = 1; polls > 0 && clock < 50_000_000; clock++)
        {
            // A clock runs at most one COP cycle; note what each COP is about to run before it does.
            ulong cycles = bus.Cops.Cycles;
            int? ioAddress = Next(bus.Cops.IoCop);
            int? keyboardAddress = Next(bus.Cops.KeyboardCop);
            bus.RunTo(clock);
            if (bus.Cops.Cycles == cycles) { continue; }
            if (ioAddress is int a)
            {
                io.Add((ushort)a);
                if (a == CommandTest) { polls--; }
            }

            if (keyboardAddress is int k) { keyboard.Add((ushort)k); }
            if (powerOn == 0 && bus.Cops.PowerOn) { powerOn = clock; }
        }

        // MAME's keyboard trace ends on the wait at $0AE; ours, which never gets past it, may stop anywhere in it.
        keyboard.Should().NotContain(KeyboardLineLow, "the keyboard line stays high until a command");
        keyboard = keyboard[..(keyboard.LastIndexOf(KeyboardLineWait) + 1)];

        polls.Should().Be(0, "ours polls as often");
        powerOn.Should().BeInRange(1, LisaCops.PowerButtonClocks - 1, "the held button turns the power on");
        bus.Cops.PowerButtonPressed.Should().BeFalse();
        LisaMameTraces.ShouldMatch(LisaMameTraces.Collapse(mameIo), LisaMameTraces.Collapse(io));
        LisaMameTraces.ShouldMatch(LisaMameTraces.Collapse(mameKeyboard), LisaMameTraces.Collapse(keyboard));

        static int? Next<TPins>(Cop421Processor<TPins> cop)
            where TPins : ICop421Pins
        {
            return cop.IsInstructionBoundary && !cop.Skipping ? cop.ProgramCounter : null;
        }
    }
}
