// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What a front panel's spring-return switch does when pushed one way.
/// </summary>
internal enum PanelSwitchAction
{
    /// <summary>
    ///  Nothing, on this machine: the switch is drawn for the panel's looks.
    /// </summary>
    None,

    /// <summary>
    ///  RUN: the CPU goes on.
    /// </summary>
    Run,

    /// <summary>
    ///  STOP: the CPU stops at its next opcode fetch.
    /// </summary>
    Stop,

    /// <summary>
    ///  SINGLE STEP: one machine cycle.
    /// </summary>
    SingleStep,

    /// <summary>
    ///  EXAMINE: shows the byte at the switches' address.
    /// </summary>
    Examine,

    /// <summary>
    ///  EXAMINE NEXT: shows the byte after it.
    /// </summary>
    ExamineNext,

    /// <summary>
    ///  DEPOSIT: writes the low switches at the address shown.
    /// </summary>
    Deposit,

    /// <summary>
    ///  DEPOSIT NEXT: writes them at the address after it.
    /// </summary>
    DepositNext,

    /// <summary>
    ///  RESET: the CPU goes to address 0, and the boards reset.
    /// </summary>
    Reset,

    /// <summary>
    ///  EXTERNAL CLEAR: only the interface boards reset.
    /// </summary>
    ExternalClear
}
