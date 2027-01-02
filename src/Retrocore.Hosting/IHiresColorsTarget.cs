// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A machine whose hi-res graphics can be shown in its own colors or in an Apple IIe's, which the launch's
///  <c>hiresColors</c> option and the <c>retro/hiresColors</c> request choose.
/// </summary>
internal interface IHiresColorsTarget
{
    /// <summary>
    ///  The Apple IIgs's own colors.
    /// </summary>
    const string IIgs = "iigs";

    /// <summary>
    ///  The colors of an Apple IIe on a composite monitor.
    /// </summary>
    const string IIe = "iie";

    /// <summary>
    ///  Gets or sets whose colors hi-res has: <see cref="IIgs"/>, the default, or <see cref="IIe"/>.
    /// </summary>
    /// <exception cref="ArgumentException">The value is neither.</exception>
    string HiresColors { get; set; }
}
