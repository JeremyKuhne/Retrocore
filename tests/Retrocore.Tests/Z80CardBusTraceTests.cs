// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  The SoftCard's Z80 reads and writes the Apple's bus as it did before its bus translated through a page table and
///  called the Apple's bus directly: a hash of every T-state's access, pinned from the bus that asked the card.
/// </summary>
/// <remarks>
///  <para>
///   The Z80 reads a byte of every page of its space in turn, its I/O page and the ROM and language card's banks
///   included, and copies each to RAM, for a hundred thousand Apple cycles, with the card's translation on and off.
///  </para>
/// </remarks>
[TestClass]
public sealed class Z80CardBusTraceTests
{
    private static readonly string s_inputs = Path.Join(AppContext.BaseDirectory, "Inputs");

    // At Z80 $0000: a byte from each page in turn, the high byte stepping by 1 and the low by 7, copied to
    // $2000-$2FFF.
    private static readonly byte[] s_reader =
    [
        0x21, 0x00, 0x00,       // ld hl,$0000
        0x11, 0x00, 0x20,       // ld de,$2000
        0x7E,                   // ld a,[hl]
        0x12,                   // ld [de],a
        0x13,                   // inc de
        0x7C,                   // ld a,h
        0xC6, 0x01,             // add a,1
        0x67,                   // ld h,a
        0x7D,                   // ld a,l
        0xC6, 0x07,             // add a,7
        0x6F,                   // ld l,a
        0x7A,                   // ld a,d
        0xE6, 0x2F,             // and $2F
        0xF6, 0x20,             // or $20
        0x57,                   // ld d,a
        0xC3, 0x06, 0x00        // jp $0006
    ];

    // At $0300: switch to the Z80 and spin.
    private static readonly byte[] s_switcher =
    [
        0x8D, 0x00, 0xC4,       // sta $C400
        0x4C, 0x03, 0x03        // jmp $0303
    ];

    /// <summary>
    ///  Each T-state's access, and the RAM the copies reach, are those of the bus that asked the card.
    /// </summary>
    /// <param name="translates">Whether the card translates the Z80's addresses.</param>
    /// <param name="expected">The hash the old bus gave.</param>
    [TestMethod]
    [DataRow(true, 13633123989073876542UL)]
    [DataRow(false, 13558820557785945566UL)]
    public void AccessesAreUnchanged(bool translates, ulong expected)
    {
        Apple2Machine machine = new(Apple2Model.IIPlus, SdkModules.BuildRoms(Apple2Model.IIPlus, s_inputs));
        machine.Run(1_000_000);
        SoftCard card = machine.Bus.InstallSoftCard(slot: 4);
        card.Translates = translates;

        // With translation off the Z80's $0000 is the Apple's.
        ushort code = translates ? (ushort)0x1000 : (ushort)0x0000;
        ushort switcher = translates ? (ushort)0x0300 : (ushort)0x0800;
        byte[] switcherCode = [.. s_switcher];
        switcherCode[5] = (byte)(switcher >> 8);
        Load(machine, code, s_reader);
        Load(machine, switcher, switcherCode);
        while (!machine.Processor.IsInstructionBoundary) { machine.StepCycle(); }
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = switcher };

        ulong hash = 0xCBF2_9CE4_8422_2325;
        for (int cycle = 0; cycle < 100_000; cycle++)
        {
            machine.StepCycle();
            ProcessorCycle access = card.Processor.LastCycle;
            hash = Mix(hash, ((uint)access.Operation << 24) | ((uint)access.Address << 8) | access.Value);
        }

        card.OwnsBus.Should().BeTrue("the Z80 keeps the bus");
        ushort copies = translates ? (ushort)0x3000 : (ushort)0x2000;
        for (int offset = 0; offset < 0x1000; offset++)
        {
            hash = Mix(hash, machine.Bus.Peek((ushort)(copies + offset)));
        }

        hash.Should().Be(expected);
    }

    private static ulong Mix(ulong hash, uint value) => (hash ^ value) * 0x0000_0100_0000_01B3;

    private static void Load(Apple2Machine machine, ushort address, byte[] bytes)
    {
        for (int index = 0; index < bytes.Length; index++)
        {
            machine.Bus.SetRam(auxiliary: false, (ushort)(address + index), bytes[index]);
        }
    }
}
