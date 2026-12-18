// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  What kind of output a <see cref="IDisplay"/> is.
/// </summary>
internal enum DisplayKind
{
    /// <summary>
    ///  A raster screen a beam draws, such as a television or monitor.
    /// </summary>
    Raster,

    /// <summary>
    ///  A liquid crystal display, such as the Model 100's.
    /// </summary>
    Lcd
}
