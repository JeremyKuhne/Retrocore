// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Drawing;

namespace Unbroken.LaunchBox.Plugins;

/// <summary>
///  An item in LaunchBox's Tools menu.
/// </summary>
public interface ISystemMenuItemPlugin
{
    /// <summary>
    ///  Gets the item's text.
    /// </summary>
    string Caption { get; }

    /// <summary>
    ///  Gets the item's icon.
    /// </summary>
    Image? IconImage { get; }

    /// <summary>
    ///  Gets whether LaunchBox shows the item.
    /// </summary>
    bool ShowInLaunchBox { get; }

    /// <summary>
    ///  Gets whether Big Box shows the item.
    /// </summary>
    bool ShowInBigBox { get; }

    /// <summary>
    ///  Gets whether Big Box shows the item while it is locked.
    /// </summary>
    bool AllowInBigBoxWhenLocked { get; }

    /// <summary>
    ///  Called when the item is selected.
    /// </summary>
    void OnSelected();
}
