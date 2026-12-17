// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  An Alto processor's surroundings for tests: 64K words of memory, wakeups the test sets, and a device whose
///  task-specific functions are recorded and answered by delegates.
/// </summary>
internal sealed class AltoTestHost : IAltoEngineHost
{
    /// <summary>
    ///  Gets the memory, one bank of 64K words.
    /// </summary>
    public ushort[] Memory { get; } = new ushort[0x10000];

    /// <summary>
    ///  Gets the memory reads: task, address and whether extended.
    /// </summary>
    public List<(int Task, ushort Address, bool Extended)> Reads { get; } = [];

    /// <summary>
    ///  Gets the memory writes: task, address, whether extended, and the value.
    /// </summary>
    public List<(int Task, ushort Address, bool Extended, ushort Value)> Writes { get; } = [];

    /// <summary>
    ///  Gets the task-specific functions carried out, with the bus.
    /// </summary>
    public List<(AltoTaskFunctions Functions, ushort Bus)> Executed { get; } = [];

    /// <summary>
    ///  Gets or sets the device's bus sources.
    /// </summary>
    public Func<AltoTaskFunctions, ushort>? TaskBus { get; set; }

    /// <summary>
    ///  Gets or sets the device's NEXT modifiers.
    /// </summary>
    public Func<AltoTaskFunctions, ushort, int>? TaskNext { get; set; }

    /// <summary>
    ///  Gets or sets what the device does with functions, after they are recorded.
    /// </summary>
    public Action<AltoTaskFunctions, ushort>? TaskExecute { get; set; }

    /// <inheritdoc/>
    public ushort WakeupRequests { get; set; }

    /// <inheritdoc/>
    public int MouseBits { get; set; }

    /// <inheritdoc/>
    public ushort ReadMemory(int task, ushort address, bool extended)
    {
        Reads.Add((task, address, extended));
        return Memory[address];
    }

    /// <inheritdoc/>
    public void WriteMemory(int task, ushort address, bool extended, ushort value)
    {
        Writes.Add((task, address, extended, value));
        Memory[address] = value;
    }

    /// <inheritdoc/>
    public ushort ReadTaskBus(in AltoTaskFunctions functions) => TaskBus?.Invoke(functions) ?? 0xFFFF;

    /// <inheritdoc/>
    public int TaskNextModifier(in AltoTaskFunctions functions, ushort bus) => TaskNext?.Invoke(functions, bus) ?? 0;

    /// <inheritdoc/>
    public void ExecuteTaskFunctions(in AltoTaskFunctions functions, ushort bus)
    {
        Executed.Add((functions, bus));
        TaskExecute?.Invoke(functions, bus);
    }
}
