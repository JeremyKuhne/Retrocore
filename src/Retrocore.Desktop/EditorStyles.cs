// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Markup.Xaml;
using Avalonia.Styling;

namespace Retrocore.Desktop;

/// <summary>
///  The text editor control's styles.
/// </summary>
internal sealed partial class EditorStyles : Styles
{
    /// <summary>
    ///  Loads the styles.
    /// </summary>
    public EditorStyles() => AvaloniaXamlLoader.Load(this);
}
