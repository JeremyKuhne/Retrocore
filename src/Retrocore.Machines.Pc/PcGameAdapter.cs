// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Pc;

/// <summary>
///  IBM's Game Control Adapter: two joysticks of two buttons each at port <c>201h</c>.
/// </summary>
/// <remarks>
///  <para>
///   From "IBM Game Control Adapter" and its diagram in the <i>IBM Options and Adapters Technical Reference</i>, volume
///   2 (April 1984). A write of anything fires the four one-shots of an NE558. Each one's bit reads 1 for 24.2 µs, and
///   0.011 µs more for each ohm of its potentiometer's 0 to 100 kilohms. Bits 0 to 3 are the first joystick's X and Y
///   and the second's; bits 4 to 7 are the first's two buttons and the second's, 0 while pressed.
///  </para>
///  <para>
///   With no joystick there, a one-shot's capacitor has nothing to charge it, so its bit stays 1 until one is plugged
///   in. A one-shot doesn't start again before its time is over. IBM's manual doesn't say so: this is a reading of the
///   PC AT's BIOS, which waits for all four to end after it times one.
///  </para>
/// </remarks>
public sealed class PcGameAdapter : IPcCard
{
    private const int Port = 0x201;
    private const int AxisCount = 4;

    // The channel's clock is 105/22 MHz.
    private const double ClocksPerMicrosecond = 105.0 / 22.0;
    private const double ShortestMicroseconds = 24.2;
    private const double PotentiometerMicroseconds = 0.011 * 100_000;

    private readonly PcJoystick?[] _sticks = new PcJoystick?[2];

    // The clocks that each axis's capacitor has charged for since the one-shots were fired.
    private readonly int[] _charged = new int[AxisCount];

    // The outputs that are high, a bit to an axis.
    private int _outputs;
    private int _connectedAxes;

    /// <summary>
    ///  Gets or sets the callback when a joystick or one-shot changes.
    /// </summary>
    internal Action? Wake { get; set; }

    /// <summary>
    ///  Gets whether a connected axis is still charging.
    /// </summary>
    internal bool IsActive => (_outputs & _connectedAxes) != 0;

    /// <summary>
    ///  Plugs in or moves a joystick.
    /// </summary>
    /// <param name="stick">0 for the first joystick, 1 for the second.</param>
    /// <param name="x">The horizontal position, from 0 (left) to 1 (right).</param>
    /// <param name="y">The vertical position, from 0 (up) to 1 (down).</param>
    /// <param name="button1">Whether the first button is pressed.</param>
    /// <param name="button2">Whether the second button is pressed.</param>
    public void Set(int stick, float x, float y, bool button1, bool button2)
    {
        _sticks[stick] = new(PulseOf(x), PulseOf(y), button1, button2);
        _connectedAxes |= 3 << (stick * 2);
        Wake?.Invoke();
    }

    /// <summary>
    ///  Unplugs a joystick.
    /// </summary>
    /// <param name="stick">0 for the first joystick, 1 for the second.</param>
    public void Unplug(int stick)
    {
        _sticks[stick] = null;
        _connectedAxes &= ~(3 << (stick * 2));
        Wake?.Invoke();
    }

    /// <inheritdoc/>
    public bool IsReady => true;

    /// <inheritdoc/>
    public PcMemoryArea AreaAt(uint address) => PcMemoryArea.Empty;

    /// <inheritdoc/>
    public void SelectMemory(uint address, byte? value)
    {
    }

    /// <inheritdoc/>
    public byte ReadMemory(uint address) => 0xFF;

    /// <inheritdoc/>
    public byte PeekMemory(uint address) => 0xFF;

    /// <inheritdoc/>
    public void WriteMemory(uint address, byte value)
    {
    }

    /// <inheritdoc/>
    public bool HasPort(int port) => (port & 0x3FF) == Port;

    /// <inheritdoc/>
    public byte ReadPort(int port)
    {
        int value = 0xF0 | _outputs;
        for (int index = 0; index < _sticks.Length; index++)
        {
            if (_sticks[index] is not { } stick) { continue; }
            if (stick.Button1) { value &= ~(0x10 << (index * 2)); }
            if (stick.Button2) { value &= ~(0x20 << (index * 2)); }
        }

        return (byte)value;
    }

    /// <inheritdoc/>
    public void WritePort(int port, byte value)
    {
        for (int axis = 0; axis < AxisCount; axis++)
        {
            if ((_outputs & (1 << axis)) == 0) { _charged[axis] = 0; }
        }

        _outputs = (1 << AxisCount) - 1;
        Wake?.Invoke();
    }

    /// <inheritdoc/>
    public void Clock()
    {
        if ((_outputs & _connectedAxes) == 0) { return; }
        for (int axis = 0; axis < AxisCount; axis++)
        {
            if ((_outputs & (1 << axis)) == 0 || _sticks[axis / 2] is not { } stick) { continue; }
            if (++_charged[axis] >= ((axis & 1) == 0 ? stick.X : stick.Y)) { _outputs &= ~(1 << axis); }
        }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The card doesn't have the channel's RESET DRV line.
    ///  </para>
    /// </remarks>
    public void Reset()
    {
    }

    // The first clock at which the pulse is over.
    private static int PulseOf(float position) => (int)Math.Ceiling(
        (ShortestMicroseconds + (Math.Clamp(position, 0, 1) * PotentiometerMicroseconds)) * ClocksPerMicrosecond);
}
