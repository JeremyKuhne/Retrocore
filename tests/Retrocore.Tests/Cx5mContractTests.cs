// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Msx;

namespace Retrocore.Tests;

/// <summary>
///  The routines of the CX5M's FM unit keep what their <c>Keeps:</c> comments say, while its program is used.
/// </summary>
[TestClass]
public sealed class Cx5mContractTests
{
    private static readonly MsxKey[] s_keys =
    [
        MsxKey.F1, MsxKey.F2, MsxKey.F3, MsxKey.F4, MsxKey.F5, MsxKey.Up, MsxKey.Down, MsxKey.Left, MsxKey.Right,
        MsxKey.Up, MsxKey.Down, MsxKey.Left, MsxKey.Right, MsxKey.Space, MsxKey.Select, MsxKey.Return, MsxKey.Home,
        MsxKey.Insert, MsxKey.Delete, MsxKey.Stop, MsxKey.Shift, MsxKey.D1, MsxKey.D5, MsxKey.Backspace, MsxKey.Tab
    ];

    /// <summary>
    ///  With keys of both keyboards pressed at random and MIDI coming in, no call of a routine changes what it says it
    ///  keeps.
    /// </summary>
    /// <param name="seed">The random numbers' seed.</param>
    /// <param name="seconds">How long the machine runs, in its own time.</param>
    [TestMethod]
    [DataRow(1, 30)]
    public void RoutinesKeepWhatTheySay(int seed, int seconds)
    {
        string inputs = Path.Join(AppContext.BaseDirectory, "Inputs", "Msx");
        using MsxDebugTarget target = MsxDebugTarget.Launch(new()
        {
            ["model"] = "cx5m",
            ["roms"] = "sdk",
            ["sdkRoms"] = inputs,
            ["controllers"] = false,
            ["sound"] = "off"
        });

        DebugInfo debug = new();
        target.AddSdkModules(debug, inputs);
        IDebugModule unit = debug.Modules[1];
        DocumentationResolver resolver = new(unit.Documentation, [unit.Documentation]);
        Dictionary<uint, DebugContract> all = DebugContracts.Build(
            resolver,
            target.ContractModel,
            target.Registers,
            name => unit.TryResolve(name, out long value) ? value : null);

        HashSet<uint> called = [];
        DebugContracts contracts = new(
            address =>
            {
                if (!all.TryGetValue(address, out DebugContract? contract)
                    || target.Machine.Bus.AreaAt((ushort)address) != MsxMemoryArea.FmRom)
                {
                    return null;
                }

                called.Add(address);
                return contract;
            },
            checkChanges: false,
            target.Registers,
            target.UsedRegisters);

        target.Boot(6);
        MsxMachine machine = target.Machine;
        foreach (char character in "call music\r") { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        Random random = new(seed);
        MsxFmUnit fm = machine.Bus.FmUnit ?? throw new AssertFailedException("There is no unit.");
        MsxMusicKeyboard music = fm.Keyboard;
        HashSet<string> broken = [];
        ulong start = target.CycleCount;
        ulong next = start + (5UL * MsxTiming.ClockHertz);
        ulong end = start + ((ulong)seconds * MsxTiming.ClockHertz);
        MsxKey? held = null;
        while (target.CycleCount < end)
        {
            if (target.CycleCount >= next)
            {
                next += MsxTiming.ClockHertz / 12;
                if (held is { } key)
                {
                    machine.Bus.Keyboard.SetKey(key, down: false);
                    held = null;
                }
                else
                {
                    int choice = random.Next(10);
                    if (choice < 6)
                    {
                        held = s_keys[random.Next(s_keys.Length)];
                        machine.Bus.Keyboard.SetKey(held.Value, down: true);
                    }
                    else if (choice < 9)
                    {
                        music.SetKey(random.Next(MsxMusicKeyboard.Keys), down: random.Next(2) == 0);
                    }
                    else
                    {
                        fm.MidiSender.Send([(byte)(0x80 + (random.Next(7) << 4)), (byte)random.Next(128), (byte)random.Next(128)]);
                    }
                }
            }

            (uint, int)? call = target.CallAt(target.ProgramCounter);
            if (contracts.Observes(target.StackPointer, call is not null))
            {
                foreach (string message in contracts.Observe(target.Frame, call, address => target.Peek(address)))
                {
                    broken.Add(message[..message.IndexOf(':')]);
                }
            }

            do { machine.StepCycle(); } while (!machine.Processor.IsInstructionBoundary);
        }

        called.Should().HaveCountGreaterThan(100, "the program uses most of the driver and its own routines");
        broken.Should().BeEmpty();
    }
}
