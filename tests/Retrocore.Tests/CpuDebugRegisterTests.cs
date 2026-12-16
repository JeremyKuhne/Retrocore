// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I8080;
using Retrocore.Cpu.Z80;

namespace Retrocore.Tests;

/// <summary>
///  The Z80 and 8080 debugger register-name and range contracts.
/// </summary>
[TestClass]
public class CpuDebugRegisterTests
{
    /// <summary>
    ///  Unknown names return false regardless of the value.
    /// </summary>
    /// <param name="z80">Whether to use the Z80 rather than the 8080.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void UnknownRegisterRejectsAnyValueWithoutChangingState(bool z80)
    {
        ICpuDebugView view = Create(z80);
        view.TrySetRegister("PC", 0x1234);
        foreach (string name in (string[])["", "X", "foo", "AF''", "PSWX"])
        {
            foreach (uint value in (uint[])[0, 256, 65536, int.MaxValue, uint.MaxValue])
            {
                view.TrySetRegister(name, value).Should().BeFalse();
            }
        }

        view.ProgramCounter.Should().Be(0x1234);
    }

    /// <summary>
    ///  All recognized names accept their range in either case and reject out-of-range values without mutation.
    /// </summary>
    /// <param name="z80">Whether to use the Z80 rather than the 8080.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void KnownRegistersKeepTheirRangesAndCaseInsensitiveNames(bool z80)
    {
        ICpuDebugView view = Create(z80);
        string[] bytes = z80 ? ["A", "F", "B", "C", "D", "E", "H", "L", "I", "R"] : ["A", "F", "B", "C", "D", "E", "H", "L"];
        string[] words = z80
            ? ["AF", "BC", "DE", "HL", "IX", "IY", "SP", "PC", "AF'", "BC'", "DE'", "HL'"]
            : ["BC", "DE", "HL", "PSW", "SP", "PC"];

        foreach (string name in bytes.Concat(words))
        {
            uint maximum = name.Length == 1 ? byte.MaxValue : (uint)ushort.MaxValue;
            view.TrySetRegister(name.ToLowerInvariant(), 0).Should().BeTrue();
            view.TrySetRegister(name, maximum).Should().BeTrue();
            view.TryGetRegister(name.ToLowerInvariant(), out uint actual).Should().BeTrue();
            // The 8080 fixes reserved flag bits in F and PSW.
            if (z80 || name is not ("F" or "PSW")) { actual.Should().Be(maximum); }
            foreach (uint value in (uint[])[maximum + 1, uint.MaxValue])
            {
                Action set = () => view.TrySetRegister(name.ToLowerInvariant(), value);
                set.Should().Throw<ArgumentOutOfRangeException>();
                view.TryGetRegister(name, out uint unchanged).Should().BeTrue();
                unchanged.Should().Be(actual);
            }
        }
    }

    private static ICpuDebugView Create(bool z80) => z80
        ? new Z80Processor<Z80TestBus>(new())
        : new I8080Processor<Z80TestBus>(new());
}
