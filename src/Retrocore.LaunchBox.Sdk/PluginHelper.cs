// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Unbroken.LaunchBox.Plugins.Data;

namespace Unbroken.LaunchBox.Plugins;

/// <summary>
///  What LaunchBox gives its plugins.
/// </summary>
public static class PluginHelper
{
    /// <summary>
    ///  Gets or sets LaunchBox's data, which LaunchBox sets before it uses a plugin.
    /// </summary>
    public static IDataManager? DataManager { get; set; }
}
