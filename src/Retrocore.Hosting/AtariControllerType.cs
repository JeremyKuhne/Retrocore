// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What is plugged into the Atari's controller ports: the launch's <c>controllerType</c>.
/// </summary>
internal enum AtariControllerType
{
    /// <summary>
    ///  Joysticks.
    /// </summary>
    Joystick,

    /// <summary>
    ///  Pairs of paddles.
    /// </summary>
    Paddles,

    /// <summary>
    ///  A light pen in port 1, and joysticks in the others.
    /// </summary>
    LightPen,

    /// <summary>
    ///  A KoalaPad in port 1, and joysticks in the others.
    /// </summary>
    KoalaPad
}
