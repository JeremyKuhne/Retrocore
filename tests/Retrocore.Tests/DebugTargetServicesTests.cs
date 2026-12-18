// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple2;

namespace Retrocore.Tests;

/// <summary>
///  A machine's services read what its target says: <see cref="IDebugTarget.Input"/> types through the target's
///  keyboard, and the SoftCard's Z80 view shares its machine's.
/// </summary>
[TestClass]
public sealed class DebugTargetServicesTests
{
    /// <summary>
    ///  The Apple IIe's input service types into its keyboard and reports what the target reports.
    /// </summary>
    [TestMethod]
    public void InputTypesThroughTheTarget()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        IInputService input = ((IDebugTarget)target).Input;
        input.Should().BeSameAs(((IDebugTarget)target).Input, "the service is made once");
        input.MaximumKey.Should().Be(target.MaximumKey);
        input.TypingPace.Should().Be(target.TypingPace);
        input.SupportsGuestInput.Should().Be(target.SupportsGuestInput);

        input.Key('A').Should().BeTrue();
        machine.Bus.Peek(0xC000).Should().Be(0xC1, "the key is waiting, with its strobe set");
        input.PendingKeys.Should().Be(1, "the one key is waiting");
    }

    /// <summary>
    ///  The SoftCard's Z80 view types through its machine's keyboard.
    /// </summary>
    [TestMethod]
    public void SoftCardSharesTheMachinesInput()
    {
        Apple2Machine machine = Apple2();
        using Apple2DebugTarget target = new(machine, Apple2Model.IIeEnhanced);
        machine.Bus.InstallSoftCard(slot: 4);
        SoftCardDebugTarget softCard = target.SoftCard ?? throw new AssertFailedException("No SoftCard view.");
        ((IDebugTarget)softCard).Input.Should().BeSameAs(((IDebugTarget)target).Input);
        ((IDebugTarget)softCard).Input.Key('Z').Should().BeTrue();
        machine.Bus.Peek(0xC000).Should().Be(0xDA, "the key reaches the Apple's keyboard");
    }

    // An Apple IIe with blank ROMs.
    private static Apple2Machine Apple2() =>
        new(Apple2Model.IIeEnhanced, new Apple2Roms(new byte[0x4000], new byte[0x1000]));
}
