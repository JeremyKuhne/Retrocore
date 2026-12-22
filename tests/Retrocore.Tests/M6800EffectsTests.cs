// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;
using Retrocore.Isa;
using Retrocore.Perf;

namespace Retrocore.Tests;

/// <summary>
///  The MC6800's instruction effects checked against execution.
/// </summary>
[TestClass]
public class M6800EffectsTests
{
    /// <summary>
    ///  Every encoding has effects; unlisted registers and flags stay unchanged, and constant flags hold.
    /// </summary>
    /// <param name="model">The member of the family.</param>
    [TestMethod]
    [DataRow(M6800Model.Mc6800)]
    [DataRow(M6800Model.Mc6801)]
    [DataRow(M6800Model.Hd6301V1)]
    public void EffectsMatchExecution(M6800Model model)
    {
        InstructionSet set = model switch
        {
            M6800Model.Mc6801 => M6800Isa.M6801InstructionSet,
            M6800Model.Hd6301V1 => M6800Isa.HD6301InstructionSet,
            _ => M6800Isa.InstructionSet
        };

        set.HasEffects.Should().BeTrue();
        Random random = new(6800);
        byte[] memory = new byte[65536];
        random.NextBytes(memory);
        M6800Processor<RamBus> cpu = new(new RamBus(memory), model);
        M6800Snapshot baseline = cpu.CaptureState();
        List<string> failures = [];

        for (int index = 0; index < set.Encodings.Count; index++)
        {
            IsaEncoding encoding = set.GetEncoding(index);
            InstructionEffects effects = set.Effects(index);
            string label = $"{set.MnemonicName(encoding.Mnemonic)} ${encoding.OpcodeByte(0):X2}";
            if (!effects.IsKnown)
            {
                failures.Add($"{label}: no effects");
                continue;
            }

            if (set.GetForm(encoding.Form).IsIndexed
                && (effects.RegistersRead & set.Description.RegisterMask("X")) == 0)
            {
                failures.Add($"{label}: X is not read");
            }

            for (int iteration = 0; iteration < 128; iteration++)
            {
                cpu.RestoreState(baseline);
                M6800Registers before = new()
                {
                    PC = 0x1000,
                    A = (byte)random.Next(256),
                    B = (byte)random.Next(256),
                    X = (ushort)random.Next(65536),
                    S = (ushort)random.Next(65536),
                    CC = (byte)(random.Next(64) | 0xC0)
                };

                memory[0x1000] = encoding.OpcodeByte(0);
                memory[0x1001] = (byte)random.Next(256);
                memory[0x1002] = (byte)random.Next(256);
                cpu.Registers = before;
                cpu.StepInstruction();
                M6800Registers after = cpu.Registers;
                CheckRegister("A", before.A, after.A);
                CheckRegister("B", before.B, after.B);
                CheckRegister("X", before.X, after.X);
                CheckRegister("S", before.S, after.S);
                byte changed = (byte)(before.CC ^ after.CC);
                if ((changed & ~(effects.FlagsWritten | effects.FlagsMayWrite)) != 0
                    || (after.CC & effects.FlagsSet) != effects.FlagsSet
                    || (after.CC & effects.FlagsCleared) != 0)
                {
                    failures.Add($"{label}: CC ${before.CC:X2} -> ${after.CC:X2}, effects {effects}");
                    break;
                }

                void CheckRegister(string name, int oldValue, int newValue)
                {
                    if (oldValue != newValue && !effects.ChangesAny(set.Description.RegisterMask(name)))
                    {
                        failures.Add($"{label}: {name} changed but is not written");
                    }
                }
            }
        }

        string.Join(Environment.NewLine, failures).Should().BeEmpty();
    }
}
