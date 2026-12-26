// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What is plugged into the first control port of a 64 or a 128: the launch's <c>controllerType</c>.
/// </summary>
internal enum CommodoreController
{
    /// <summary>
    ///  A joystick.
    /// </summary>
    Joystick,

    /// <summary>
    ///  A KoalaPad.
    /// </summary>
    KoalaPad,

    /// <summary>
    ///  A 1351 mouse in proportional mode.
    /// </summary>
    Mouse,

    /// <summary>
    ///  A 1351 mouse in joystick mode.
    /// </summary>
    MouseAsJoystick
}
