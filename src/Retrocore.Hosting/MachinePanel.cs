// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Numerics;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A machine's front panel as the hosts show it: its layout, how bright each light is, and its switches.
/// </summary>
/// <remarks>
///  <para>
///   A panel's lights are on the machine's buses, so while a program runs each flickers far faster than the eye
///   follows, and what shows is the part of the time that it is on. The machine's target takes a sample of all the
///   lights every <see cref="SampleCycles"/> CPU cycles, and <see cref="Levels"/> gives each light's share of the
///   samples since it was last asked.
///  </para>
/// </remarks>
internal abstract class MachinePanel
{
    /// <summary>
    ///  The CPU cycles from one sample of the lights to the next: a prime number, so that a program's loop seldom keeps
    ///  step with the samples, and enough that taking them costs nothing beside running the cycles.
    /// </summary>
    internal const int SampleCycles = 499;

    private readonly int[] _lit;
    private readonly byte[] _levels;
    private int _samples;
    private int _untilSample = SampleCycles;

    /// <summary>
    ///  Creates a panel.
    /// </summary>
    /// <param name="layout">The layout, of at most 64 lights.</param>
    protected MachinePanel(PanelLayout layout)
    {
        Layout = layout;
        _lit = new int[layout.Lights.Count];
        _levels = new byte[layout.Lights.Count];
    }

    /// <summary>
    ///  Gets the layout.
    /// </summary>
    internal PanelLayout Layout { get; }

    /// <summary>
    ///  Gets the lights that are on now, the layout's first in bit 0.
    /// </summary>
    protected abstract ulong Lit { get; }

    /// <summary>
    ///  Gets whether <see cref="Lit"/> is what the lights show now, rather than in between two of the CPU's machine
    ///  cycles. A sample due then is left out: taken a cycle late, it could fall into step with a program's loop.
    /// </summary>
    protected abstract bool IsSteady { get; }

    /// <summary>
    ///  Gets or sets the switches that stay where they are put, by <see cref="PanelSwitch.Bit"/>; a set bit is one up.
    /// </summary>
    internal abstract int Switches { get; set; }

    /// <summary>
    ///  Carries out a spring-return switch's action.
    /// </summary>
    /// <param name="action">The action.</param>
    protected abstract void Act(PanelSwitchAction action);

    /// <summary>
    ///  Finds a switch by its id.
    /// </summary>
    /// <param name="id">The id.</param>
    /// <returns>The switch.</returns>
    /// <exception cref="ArgumentException">There is no such switch.</exception>
    internal PanelSwitch Find(string id)
    {
        foreach (PanelSwitch item in Layout.Switches)
        {
            if (item.Id == id) { return item; }
        }

        throw new ArgumentException($"The {Layout.Name}'s panel has no switch {id}.");
    }

    /// <summary>
    ///  Puts a switch up or down, or pushes a spring-return one that way.
    /// </summary>
    /// <param name="item">The switch.</param>
    /// <param name="up">Whether it goes up.</param>
    internal void Press(PanelSwitch item, bool up)
    {
        if (item.Bit is { } bit)
        {
            Switches = up ? Switches | (1 << bit) : Switches & ~(1 << bit);
        }
        else
        {
            Act(item.Action(up));
        }
    }

    /// <summary>
    ///  Gets how many of the cycles about to run come before the next sample.
    /// </summary>
    /// <param name="cycles">The cycles about to run.</param>
    /// <returns>The cycles to run before calling <see cref="Ran"/>.</returns>
    internal int Batch(int cycles) => Math.Min(cycles, _untilSample);

    /// <summary>
    ///  Counts cycles that ran, and samples the lights when it is time.
    /// </summary>
    /// <param name="cycles">The cycles, no more than <see cref="Batch"/> gave.</param>
    internal void Ran(int cycles)
    {
        _untilSample -= cycles;
        if (_untilSample > 0) { return; }
        _untilSample = SampleCycles;
        if (!IsSteady) { return; }
        _samples++;
        for (ulong lit = Lit; lit != 0; lit &= lit - 1) { _lit[BitOperations.TrailingZeroCount(lit)]++; }
    }

    /// <summary>
    ///  Gets each light's brightness, from 0 to 255, in the layout's order: the share of the time it was on since the
    ///  last call while the machine runs, or whether it is on while it is stopped.
    /// </summary>
    /// <param name="running">Whether the machine runs.</param>
    /// <returns>The levels, which the next call overwrites.</returns>
    internal ReadOnlySpan<byte> Levels(bool running)
    {
        if (!running)
        {
            ulong lit = Lit;
            for (int light = 0; light < _levels.Length; light++)
            {
                _levels[light] = (lit >> light & 1) != 0 ? byte.MaxValue : (byte)0;
            }
        }
        else if (_samples != 0)
        {
            for (int light = 0; light < _levels.Length; light++)
            {
                _levels[light] = (byte)((long)_lit[light] * 255 / _samples);
            }
        }

        Array.Clear(_lit);
        _samples = 0;
        return _levels;
    }

    /// <summary>
    ///  Gets the <c>panel</c> part of a frame: <c>lights</c>, each one's level in the layout's order, and
    ///  <c>switches</c>, the value of those that stay where they are put.
    /// </summary>
    /// <param name="running">Whether the machine runs.</param>
    /// <returns>A new object.</returns>
    internal JsonObject State(bool running)
    {
        JsonNode?[] lights = new JsonNode?[_levels.Length];
        ReadOnlySpan<byte> levels = Levels(running);
        for (int light = 0; light < lights.Length; light++) { lights[light] = levels[light]; }
        return new() { ["lights"] = new JsonArray(lights), ["switches"] = Switches };
    }
}
