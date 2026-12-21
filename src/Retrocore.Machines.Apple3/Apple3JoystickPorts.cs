// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Apple3;

/// <summary>
///  The Apple III's two joystick ports: each one's X and Y inputs, read through the 9708 A/D converter at
///  <c>$C058-$C05F</c> and <c>$C066</c>, and its pushbutton and switch at <c>$C060-$C063</c>.
/// </summary>
/// <remarks>
///  <para>
///   SOS's joystick 0 is port B and its joystick 1 port A, which is also the Silentype's port. The converter's eight
///   inputs, by the Service Reference Manual's table (10.4), are ground, port B's X and Y, port A's X and Y, the
///   clock's battery, no connection and the reference voltage.
///  </para>
///  <para>
///   An access to <c>$C05C</c> charges the converter's capacitor to the selected input's voltage, which the manual
///   gives at least 500 microseconds (10.5), as SOS does, and one to <c>$C05D</c> starts the ramp: <c>$C066</c> bit
///   7 then stays high for a time proportional to the voltage. No document gives that time, but Apple's two
///   programs that measure it agree on it. SOS's user manager takes 360 microseconds off and divides by 8, and the
///   Emulation disk's PREAD waits 370 and counts 1 for each 8, so an input of 0 to 255 takes 360 microseconds and 8
///   more for each step.
///  </para>
///  <para>
///   A shorter charge gives a ramp shorter in proportion here: the boot ROM's diagnostics charge ground for about 80
///   microseconds, and want a ramp under about 170. The manual's joystick section holds the ramp's start low, the charge
///   in this model, for only 40, which would not read an input's value here.
///  </para>
///  <para>
///   A stick at the end of its travel is past what those programs measure. SOS's rounding wraps to 0 for times just
///   under its limit, 2044 to 2047 microseconds, so the top three positions take the longest ramp, which it
///   and PREAD both read as 255.
///  </para>
///  <para>
///   Apple's documents don't say which way the vertical input runs. Up is 255, as MAME's <c>apple3</c> driver has
///   it, which is also the way SOS's graphics driver counts lines.
///  </para>
/// </remarks>
public sealed partial class Apple3JoystickPorts
{
    /// <summary>
    ///  The microseconds, as the VIAs' clock counts them, that the ramp for an input of 0 takes.
    /// </summary>
    public const int RampOffset = 360;

    /// <summary>
    ///  The microseconds each step of an input adds to its ramp, below the top of the range.
    /// </summary>
    public const int RampStep = 8;

    /// <summary>
    ///  The microseconds the capacitor needs to charge, whatever the input, by the Service Reference Manual (10.5).
    /// </summary>
    public const int ChargeTime = 500;

    // The first position the stick's end covers, and the ramp for it, well past the 2048 microseconds SOS counts.
    private const int TopPosition = 253;
    private const int LongestRamp = RampOffset + (RampStep * 260);

    private static readonly Positions s_centered = new([128, 128, 128, 128], [false, false, false, false]);

    // Controllers report on a thread of their own, so what they press is replaced whole.
    private volatile Positions _native = s_centered;
    private volatile Positions _emulation = s_centered;

    private int _select;
    private bool _charging;
    private int _charge;
    private int _ramp;

    /// <summary>
    ///  Sets the joysticks from the connected controllers, in the order they connected.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The first controller is joystick 0, in port B, and the second joystick 1, in port A: the left stick or the
    ///   d-pad moves the stick, the South button (Xbox A, PlayStation Cross) is the pushbutton and the East one (Xbox
    ///   B, PlayStation Circle) the switch, on while it is held. Business BASIC reads them as <c>pdl(0)</c>,
    ///   <c>pdl(1)</c>, <c>button(0)</c> and <c>button(1)</c>, then 2 and 3 of each.
    ///  </para>
    ///  <para>
    ///   Apple's Emulator reads port A's stick as paddles 0 and 2 and port B's as 1 and 3, while an Apple II's joystick
    ///   is paddles 0 and 1. So in Apple II emulation the first controller is the Apple II's joystick instead, on the
    ///   inputs the Emulator reads as paddles 0 (X) and 1 (Y, 0 at the top) and pushbuttons 0 (<c>$C061</c>) and 1
    ///   (<c>$C062</c>); the second is paddles 2 and 3, and its South button pushbutton 2 (<c>$C063</c>).
    ///  </para>
    ///  <para>
    ///   A joystick without a controller is centered.
    ///  </para>
    /// </remarks>
    /// <param name="controllers">The connected controllers; more than two are ignored.</param>
    public void Apply(IReadOnlyList<ControllerState> controllers)
    {
        ControllerState first = controllers.Count > 0 ? controllers[0] : default;
        ControllerState second = controllers.Count > 1 ? controllers[1] : default;
        byte[] axes = [first.StickX(), Up(first), second.StickX(), Up(second)];
        bool[] buttons = [East(first), South(second), South(first), East(second)];
        _native = new(axes, buttons);

        byte[] paddles = [first.StickY(), second.StickY(), first.StickX(), second.StickX()];
        bool[] pushbuttons = [false, South(first), East(first), South(second)];
        _emulation = new(paddles, pushbuttons);

        static byte Up(ControllerState controller) => (byte)(255 - controller.StickY());
        static bool South(ControllerState controller) => controller.Buttons.HasFlag(ControllerButtons.South);
        static bool East(ControllerState controller) => controller.Buttons.HasFlag(ControllerButtons.East);
    }

    /// <summary>
    ///  Unplugs the controllers: the sticks are centered and nothing is pressed.
    /// </summary>
    public void Release()
    {
        _native = s_centered;
        _emulation = s_centered;
    }

    /// <summary>
    ///  Gets whether a pushbutton or switch is on.
    /// </summary>
    /// <param name="input">0 to 3, for <c>$C060</c> to <c>$C063</c>.</param>
    /// <param name="emulation">Whether the machine is in Apple II mode.</param>
    /// <returns>Whether it reads as pressed.</returns>
    internal bool Button(int input, bool emulation) => (emulation ? _emulation : _native).Buttons[input];

    /// <summary>
    ///  Gets whether the ramp is running, which reads as bit 7 of <c>$C066</c>.
    /// </summary>
    internal bool Timing => _ramp > 0;

    /// <summary>
    ///  Selects an input, charges the capacitor or starts the ramp, as any access to <c>$C058-$C05F</c> does.
    /// </summary>
    /// <param name="offset">The address's low byte, <c>$58</c> to <c>$5F</c>.</param>
    /// <param name="emulation">Whether the machine is in Apple II mode.</param>
    internal void Access(byte offset, bool emulation)
    {
        switch (offset)
        {
            case 0x5C:
                _ramp = 0;
                _charge = 0;
                _charging = true;
                break;
            case 0x5D when _charging:
                _charging = false;
                byte input = Input(emulation);
                int full = input >= TopPosition ? LongestRamp : RampOffset + (RampStep * input);
                _ramp = full * _charge / ChargeTime;
                break;
            case 0x5D:
                break;
            default:
                // Pairs select the input's bits 0, 2 and 1; odd addresses set them.
                int bit = offset switch { < 0x5A => 1, < 0x5C => 4, _ => 2 };
                _select = (offset & 1) != 0 ? _select | bit : _select & ~bit;
                break;
        }
    }

    /// <summary>
    ///  Runs the converter for one tick of the VIAs' clock.
    /// </summary>
    internal void Tick()
    {
        if (_ramp > 0)
        {
            _ramp--;
        }
        else if (_charging && _charge < ChargeTime)
        {
            _charge++;
        }
    }

    /// <summary>
    ///  Stops the converter and selects ground, as a RESET does: the boot ROM's diagnostics clear only two of the three
    ///  select bits before they time ground.
    /// </summary>
    internal void Reset()
    {
        _select = 0;
        _charging = false;
        _charge = 0;
        _ramp = 0;
    }

    // The selected input's voltage, as 0 to 255: the battery and the reference are at the top of the converter's range,
    // and the input with no connection reads as ground.
    private byte Input(bool emulation) => _select switch
    {
        >= 1 and <= 4 => (emulation ? _emulation : _native).Axes[_select - 1],
        5 or 7 => 255,
        _ => 0
    };
}
