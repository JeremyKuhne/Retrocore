// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using Retrocore.Cpu.Z80;
using Retrocore.Hosting;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Trs80;

namespace Retrocore.Debug;

/// <summary>
///  Prepares a <c>level2</c> project's SYSTEM tape skip for the machine it boots on.
/// </summary>
internal static class Trs80TapeSkip
{
    private const string Level2Revision12 = "3CD3824D2AC2743750D2179951ED812794302B885CCB4F98AA2579B352C4B00E";
    private const string Level2Revision13 = "5515D95D7C19058400A2E91C6930BB557035DB5CE093BD96FD017F795C346776";

    // The Model III's 14K ROM, with ROM C's revision C or B, but for $37E8-$37E9, where the bus reads the printer.
    private const string Model3RomC = "BC3AC221A3DC41A043B75C2336997AEDEC3235750BC407EA8B773B3B7061737A";
    private const string Model3RomB = "D025C7BEE1C3422B8294D7F4764E88B98EA8A6AC6BBA3C5FC96D98D47046EB56";
    private const int Model3Printer = 0x37E8;

    // Below here is the ROM's own RAM: the loader's stack, which a load here would overwrite as it ran, and the vectors
    // and work bytes it reads, such as the Model III's tape reader, which would change how it loads.
    private const int FirstProgramAddress = 0x4300;

    /// <summary>
    ///  Verifies a Model I's ROM, its tape and where the program goes before boot runs the tape.
    /// </summary>
    /// <param name="target">The project machine, with the tape in its deck.</param>
    /// <param name="name">The name typed at SYSTEM's prompt.</param>
    /// <param name="start">Where the program's bytes load.</param>
    /// <param name="program">The program's bytes.</param>
    /// <param name="entry">The tape's entry address.</param>
    /// <returns>A prepared transfer if supported, otherwise null.</returns>
    internal static ITapeSkip? Prepare(Trs80DebugTarget target, string name, int start, byte[] program, int entry)
    {
        Trs80Machine machine = target.Machine;
        Trs80Bus bus = machine.Bus;
        return Prepare(
            machine.Processor, bus, machine.Cassette, model3: false, address => bus.Area(address) == Trs80MemoryArea.Ram,
            RomHash(bus.Peek, Trs80SdkModules.Level2Size, hole: null), [Level2Revision12, Level2Revision13], name, start, program, entry);
    }

    /// <summary>
    ///  Verifies a Model III's ROM, its tape and where the program goes before boot runs the tape.
    /// </summary>
    /// <inheritdoc cref="Prepare(Trs80DebugTarget, string, int, byte[], int)"/>
    internal static ITapeSkip? Prepare(Trs80Model3DebugTarget target, string name, int start, byte[] program, int entry)
    {
        Trs80Model3Machine machine = target.Machine;
        Trs80Model3Bus bus = machine.Bus;
        if (machine.Cassette is not { } deck || bus.Fast) { return null; }
        return Prepare(
            machine.Processor, bus, deck, model3: true, address => bus.Area(address) == Trs80Model3MemoryArea.Ram,
            RomHash(bus.Peek, Trs80SdkModules.Model3Size, hole: Model3Printer), [Model3RomC, Model3RomB], name, start, program, entry);
    }

    private static Trs80TapeTransfer<TBus>? Prepare<TBus>(
        Z80Processor<TBus> cpu, TBus bus, Trs80CassetteDrive deck, bool model3, Func<ushort, bool> ram,
        string rom, string[] roms, string name, int start, byte[] program, int entry)
        where TBus : IBus<ushort, byte>, IPortBus<ushort, byte>
    {
        if (deck.Tape is not { IsDirty: false } tape
            || deck.Activity != Machines.Devices.DeviceActivity.Idle
            || !SystemTape.IsName(name)
            || program.Length == 0
            || start < FirstProgramAddress
            || start + program.Length > 0x10000
            || !Enumerable.Range(start, program.Length).All(address => ram((ushort)address))
            || !roms.Contains(rom)
            || !tape.Bytes.SequenceEqual(SystemTape.Write(name, start, program, entry)))
        {
            return null;
        }

        // The loader reads the name only as far as it was typed, then goes on to the blocks.
        int nameStart = 0;
        while (tape.Bytes[nameStart] == 0) { nameStart++; }
        nameStart += 2;
        (_, IReadOnlyList<(int Address, byte[] Bytes)> blocks, _) = SystemTape.Read([.. tape.Bytes]);
        return new(cpu, bus, deck, tape, model3, blocks, nameStart + name.Length);
    }

    // The SHA-256 of the ROM from $0000, leaving out the two bytes at the hole, if it has one.
    private static string RomHash(Func<ushort, byte> peek, int size, int? hole)
    {
        List<byte> bytes = [];
        for (int address = 0; address < size; address++)
        {
            if (address != hole && address != hole + 1) { bytes.Add(peek((ushort)address)); }
        }

        return Convert.ToHexString(SHA256.HashData([.. bytes]));
    }
}
