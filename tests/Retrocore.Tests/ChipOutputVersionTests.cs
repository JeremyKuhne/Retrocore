// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore;

namespace Retrocore.Tests;

/// <summary>
///  The port chips' <c>OutputVersion</c>, which machines read to skip carrying unchanged outputs to other devices:
///  driven through random register accesses, clocks, pin changes and resets, no output may change without the count.
/// </summary>
/// <remarks>
///  <para>
///   A bump left out of any path these reach makes the matching test fail, naming the operation that moved an output
///   unseen.
///  </para>
/// </remarks>
[TestClass]
public class ChipOutputVersionTests
{
    private const int Operations = 200_000;

    /// <summary>
    ///  No VIA output, PB7's timer output included, changes without its count.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void ViaOutputsNeverChangeUnseen(int seed)
    {
        Random random = new(seed);
        Via6522 via = new();
        Run(random, () => via.OutputVersion, () => ViaOutputs(via), operation =>
        {
            byte register = (byte)random.Next(16);
            byte value = Value(random, register == 11);
            switch (operation)
            {
                case < 30: via.Write(register, value); return $"write {register} = ${value:X2}";
                case < 40: via.Read(register); return $"read {register}";
                case < 80: via.Tick(); return "tick";
                case < 84: via.CA1 = !via.CA1; return "CA1";
                case < 87: via.CA2 = !via.CA2; return "CA2";
                case < 93: via.CB1 = !via.CB1; return "CB1";
                case < 96: via.CB2 = !via.CB2; return "CB2";
                case < 98: via.PortAInput = value; return "port A input";
                case < 100: via.PortBInput = value; return "port B input";
                default: via.Reset(); return "reset";
            }
        });
    }

    /// <summary>
    ///  No PIA output changes without its count.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    [DataRow(3)]
    public void PiaOutputsNeverChangeUnseen(int seed)
    {
        Random random = new(seed);
        Pia6821 pia = new();
        Run(random, () => pia.OutputVersion, () => (pia.PortAOutput, pia.PortBOutput, pia.CA2Output, pia.CB2Output), operation =>
        {
            int register = random.Next(4);
            byte value = (byte)random.Next(256);
            switch (operation)
            {
                case < 40: pia.Write(register, value); return $"write {register} = ${value:X2}";
                case < 52: pia.Read(register); return $"read {register}";
                case < 60: _ = pia.Tick(); return "tick";
                case < 72: pia.CA1 = !pia.CA1; return "CA1";
                case < 80: pia.CA2 = !pia.CA2; return "CA2";
                case < 90: pia.CB1 = !pia.CB1; return "CB1";
                case < 95: pia.CB2 = !pia.CB2; return "CB2";
                case < 97: pia.PortAInput = value; return "port A input";
                case < 100: pia.PortBInput = value; return "port B input";
                default: pia.Reset(); return "reset";
            }
        });
    }

    /// <summary>
    ///  No CIA output, the timers' PB6 and PB7 and the shift register's CNT and SP included, changes without its
    ///  count.
    /// </summary>
    /// <param name="revision">The chip.</param>
    /// <param name="seed">The random sequence.</param>
    [TestMethod]
    [DataRow(Cia6526Revision.Mos6526, 1)]
    [DataRow(Cia6526Revision.Mos6526, 2)]
    [DataRow(Cia6526Revision.Mos8521, 3)]
    public void CiaOutputsNeverChangeUnseen(Cia6526Revision revision, int seed)
    {
        Random random = new(seed);
        Cia6526 cia = new(revision);
        Run(random, () => cia.OutputVersion, () => (cia.PortAOutput, cia.PortBOutput, cia.CntOutput, cia.SerialDataOutput), operation =>
        {
            byte register = (byte)random.Next(16);

            // Short timers, so they run out and their outputs move often.
            byte value = register is 4 or 6 ? (byte)random.Next(8) : register is 5 or 7 ? (byte)0 : (byte)random.Next(256);
            switch (operation)
            {
                case < 25: cia.Write(register, value); return $"write {register} = ${value:X2}";
                case < 35: cia.Read(register); return $"read {register}";
                case < 85: cia.Tick(); return "tick";
                case < 87: cia.TodTick(); return "TOD";
                case < 91: cia.Cnt = !cia.Cnt; return "CNT";
                case < 93: cia.SerialDataInput = !cia.SerialDataInput; return "SP";
                case < 95: cia.Flag = !cia.Flag; return "FLAG";
                case < 97: cia.PortAInput = (byte)random.Next(256); return "port A input";
                case < 100: cia.PortBInput = (byte)random.Next(256); return "port B input";
                default: cia.Reset(); return "reset";
            }
        });
    }

    /// <summary>
    ///  No 6530 output, PB7's timer interrupt included, changes without its count.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    public void MiotOutputsNeverChangeUnseen(int seed)
    {
        Random random = new(seed);
        Miot6530 miot = new();
        Run(random, () => miot.OutputVersion, () => (miot.PortAOutput, miot.PortBOutput, false, false), operation =>
        {
            int address = random.Next(16);

            // Short timers, so they run out often.
            byte value = (address & 0x04) != 0 ? (byte)random.Next(4) : (byte)random.Next(256);
            switch (operation)
            {
                case < 30: miot.Write(address, value); return $"write {address} = ${value:X2}";
                case < 45: miot.Read(address); return $"read {address}";
                case < 95: miot.Tick(); return "tick";
                case < 97: miot.PortAInput = value; return "port A input";
                case < 100: miot.PortBInput = value; return "port B input";
                default: miot.Reset(); return "reset";
            }
        });
    }

    /// <summary>
    ///  No 6532 output changes without its count.
    /// </summary>
    /// <param name="seed">The random sequence.</param>
    [TestMethod]
    [DataRow(1)]
    [DataRow(2)]
    public void RiotOutputsNeverChangeUnseen(int seed)
    {
        Random random = new(seed);
        Riot6532 riot = new();
        Run(random, () => riot.OutputVersion, () => (riot.PortAOutput, riot.PortBOutput, false, false), operation =>
        {
            int address = random.Next(32);
            byte value = (address & 0x04) != 0 ? (byte)random.Next(4) : (byte)random.Next(256);
            switch (operation)
            {
                case < 30: riot.Write(address, value); return $"write {address} = ${value:X2}";
                case < 45: riot.Read(address); return $"read {address}";
                case < 92: riot.Tick(); return "tick";
                case < 96: riot.SetPortA(value); return "port A pins";
                case < 100: riot.PortBInput = value; return "port B input";
                default: riot.Reset(); return "reset";
            }
        });
    }

    /// <summary>
    ///  The Commodore keyboard's matrix never changes without its version, which the VIC-20 reads to skip reading the
    ///  rows again: keys pressed and released at random, and every key released at once.
    /// </summary>
    [TestMethod]
    public void KeyboardMatrixNeverChangesUnseen()
    {
        Random random = new(1);
        CommodoreKeyboard keyboard = new(cpuHertz: 1_000_000);
        CommodoreKey[] keys = Enum.GetValues<CommodoreKey>();
        Run(random, () => (uint)keyboard.Version, () => Matrix(keyboard), operation =>
        {
            if (operation < 100)
            {
                CommodoreKey key = keys[random.Next(keys.Length)];
                bool pressed = random.Next(2) == 0;
                keyboard.Set(key, pressed);
                return $"{key} {(pressed ? "down" : "up")}";
            }

            keyboard.Clear();
            return "clear";
        });
    }

    // The rows for each column alone, which together are the whole matrix.
    private static ulong Matrix(CommodoreKeyboard keyboard)
    {
        ulong matrix = 0;
        for (int column = 0; column < 8; column++)
        {
            matrix = (matrix << 8) | keyboard.ReadRows((byte)~(1 << column));
        }

        return matrix;
    }

    // Everything the VIA drives: port B's driven pins come from its output register or, with ACR7, timer 1's PB7.
    private static (byte, byte, byte, bool, bool, bool) ViaOutputs(Via6522 via) =>
        (via.PortAOutput, via.PortBOutput, (byte)(via.PortB & via.Peek(2)), via.CA2Output, via.CB2Output, via.CB1Output);

    // Mostly short values, so timers run out and generated shift clocks run within a few cycles; the auxiliary
    // control register sometimes gets PB7's timer output and each shift mode.
    private static byte Value(Random random, bool auxiliaryControl) => auxiliaryControl
        ? (byte)random.Next(256)
        : random.Next(4) == 0 ? (byte)random.Next(256) : (byte)random.Next(4);

    private static void Run<T>(Random random, Func<uint> version, Func<T> outputs, Func<int, string> operate)
        where T : IEquatable<T>
    {
        uint seen = version();
        T driven = outputs();
        int moves = 0;
        for (int i = 0; i < Operations; i++)
        {
            // One operation in a thousand is a reset.
            int operation = random.Next(1000) == 0 ? 100 : random.Next(100);
            string done = operate(operation);
            T now = outputs();
            if (!now.Equals(driven))
            {
                moves++;
                version().Should().NotBe(seen, $"operation {i}, {done}, moved the outputs from {driven} to {now}");
            }

            seen = version();
            driven = now;
        }

        moves.Should().BeGreaterThan(Operations / 100, "the outputs should move often enough to test the count");
    }
}
