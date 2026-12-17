// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  Runs a machine's CPU cycle by cycle for a <see cref="MachineDebugTarget{TStepper}"/>, following the calls
///  it makes and returns from as its kind of CPU makes them.
/// </summary>
/// <remarks>
///  <para>
///   An implementation is a struct, and a stepper for a kind of CPU takes as its type argument a struct for each
///   machine, its core, which holds the machine and reaches its CPU. Code generic over a struct is compiled for it, so
///   every call each cycle, down to the machine's own <c>StepCycle</c>, is a direct one. Code generic over the
///   machines, which are classes, would be shared by them, and would make those calls through interfaces.
///  </para>
/// </remarks>
internal interface IStepper
{
    /// <summary>
    ///  Gets the calls in progress.
    /// </summary>
    IDebugCallStack CallStack { get; }

    /// <summary>
    ///  Gets whether an instruction has started and not finished, as <see cref="IDebugProcessor.InInstruction"/>.
    /// </summary>
    bool InInstruction { get; }

    /// <summary>
    ///  Gets the CPU's cycles since power-up.
    /// </summary>
    ulong CycleCount { get; }

    /// <summary>
    ///  Gets whether the CPU is between instructions.
    /// </summary>
    bool IsInstructionBoundary { get; }

    /// <summary>
    ///  Gets whether the CPU waits between instructions for as long as something outside it decides, as
    ///  <see cref="IDebugProcessor.IsIdle"/>.
    /// </summary>
    bool IsIdle { get; }

    /// <summary>
    ///  Gets whether the CPU waits for an interrupt or power, rather than being held by a device, as
    ///  <see cref="IDebugProcessor.IsWaiting"/>.
    /// </summary>
    bool IsWaiting { get; }

    /// <summary>
    ///  Runs one cycle and follows the calls it makes and returns from.
    /// </summary>
    /// <returns>Whether the cycle fetched an opcode, which starts an instruction.</returns>
    /// <exception cref="InvalidOperationException">The CPU stopped, on a CPU that can stop.</exception>
    bool Step();

    /// <summary>
    ///  Runs cycles with no calls followed, then forgets the calls in progress, as
    ///  <see cref="IDebugTarget.RunCycles"/>.
    /// </summary>
    /// <param name="cycles">The cycles.</param>
    /// <exception cref="InvalidOperationException">The CPU stopped, on a CPU that can stop.</exception>
    void Run(int cycles);
}
