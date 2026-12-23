// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.S100;

namespace Retrocore.Hosting;

/// <summary>
///  The front panel of an Altair 8800 or an IMSAI 8080 as the hosts show it.
/// </summary>
/// <param name="layout">
///  The layout, whose lights are A0-A15, D0-D7, the status byte's bits 0-7, INTE, WAIT, HLDA, and then the machine's own.
/// </param>
/// <param name="panel">The machine's panel.</param>
/// <param name="lights">Reads the lights both machines have.</param>
/// <param name="between">
///  Whether the CPU has finished an instruction and not started the next. Its status byte then reads 0, where the CPU
///  card's latch keeps the last cycle's until the next one's.
/// </param>
/// <param name="others">Reads the machine's own lights, the first in bit 0.</param>
/// <param name="reset">RESET.</param>
/// <param name="externalClear">EXTERNAL CLEAR.</param>
internal sealed class S100MachinePanel(
    PanelLayout layout,
    S100FrontPanel panel,
    Func<S100PanelLights> lights,
    Func<bool> between,
    Func<ulong> others,
    Action reset,
    Action externalClear) : MachinePanel(layout)
{
    /// <summary>
    ///  The names of the lights both machines have, in <see cref="Lit"/>'s order.
    /// </summary>
    internal static readonly string[] CommonLights =
    [
        .. Enumerable.Range(0, 16).Select(bit => $"A{bit}"),
        .. Enumerable.Range(0, 8).Select(bit => $"D{bit}"),
        "INTA", "WO", "STACK", "HLTA", "OUT", "M1", "INP", "MEMR",
        "INTE", "WAIT", "HLDA"
    ];

    /// <inheritdoc/>
    protected override ulong Lit
    {
        get
        {
            S100PanelLights now = lights();
            return now.Address
                | (ulong)now.Data << 16
                | (ulong)now.Status << 24
                | (now.InterruptsEnabled ? 1UL << 32 : 0)
                | (now.Wait ? 1UL << 33 : 0)
                | (now.Hold ? 1UL << 34 : 0)
                | others() << 35;
        }
    }

    /// <inheritdoc/>
    protected override bool IsSteady => !between();

    /// <inheritdoc/>
    internal override int Switches
    {
        get => panel.Switches;
        set => panel.Switches = (ushort)value;
    }

    /// <inheritdoc/>
    protected override void Act(PanelSwitchAction action)
    {
        switch (action)
        {
            case PanelSwitchAction.Run:
                panel.Run();
                break;
            case PanelSwitchAction.Stop:
                panel.Stop();
                break;
            case PanelSwitchAction.SingleStep:
                panel.SingleStep();
                break;
            case PanelSwitchAction.Examine:
                panel.Examine();
                break;
            case PanelSwitchAction.ExamineNext:
                panel.ExamineNext();
                break;
            case PanelSwitchAction.Deposit:
                panel.Deposit();
                break;
            case PanelSwitchAction.DepositNext:
                panel.DepositNext();
                break;
            case PanelSwitchAction.Reset:
                reset();
                break;
            case PanelSwitchAction.ExternalClear:
                externalClear();
                break;
        }
    }
}
