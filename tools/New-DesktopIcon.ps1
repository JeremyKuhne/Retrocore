# Copyright (c) 2025 Jeremy W Kuhne
# SPDX-License-Identifier: MIT
# See LICENSE file in the project root for full license information

<#
.SYNOPSIS
    Draws Retrocore Desktop's icon, src/Retrocore.Desktop/Assets/app.ico.
.DESCRIPTION
    An old monitor with green text, in the sizes Windows uses for title bars, the taskbar and Start at each display scale
    (https://learn.microsoft.com/windows/apps/design/iconography/app-icon-construction), and 28 for a title bar at 175%.
    Each size is drawn on its own whole pixels, as scaling one drawing blurs the edges
    at the sizes a title bar and the taskbar use: 16 and 24 pixels at 100%. At 16 and 20 pixels there is room for two
    lines of text, and from 24 there are three. 48 pixels and up are smaller drawings enlarged by whole numbers.
.PARAMETER Path
    The .ico file to write.
.PARAMETER Preview
    A folder to also write each size to as a .png file.
#>
[CmdletBinding()]
param(
    [string] $Path = (Join-Path $PSScriptRoot '..\src\Retrocore.Desktop\Assets\app.ico'),
    [string] $Preview
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

# Edges are left, top, right, bottom. Lip is where the case's darker foot starts. Stand is its top's left and right, its
# bottom's left and right, and its bottom. Lines are left, top, width, height.
$drawings = @{
    16 = @{ Case = 1, 1, 15, 13; Lip = 11; Screen = 3, 3, 13, 10; Stand = 5, 11, 4, 12, 15
            Lines = (4, 4, 6, 2), (4, 7, 3, 2) }
    20 = @{ Case = 1, 2, 19, 16; Lip = 14; Screen = 3, 4, 17, 13; Stand = 6, 14, 5, 15, 18
            Lines = (5, 6, 8, 2), (5, 9, 4, 2) }
    24 = @{ Case = 1, 2, 23, 19; Lip = 16; Screen = 3, 4, 21, 15; Stand = 7, 17, 6, 18, 22
            Lines = (5, 5, 8, 2), (5, 8, 11, 2), (5, 11, 3, 2) }
    28 = @{ Case = 2, 3, 26, 23; Lip = 20; Screen = 4, 5, 24, 19; Stand = 9, 19, 8, 20, 26
            Lines = (7, 7, 8, 2), (7, 11, 12, 2), (7, 15, 3, 2) }
    30 = @{ Case = 2, 3, 28, 25; Lip = 22; Screen = 5, 6, 25, 20; Stand = 10, 20, 9, 21, 28
            Lines = (8, 8, 8, 2), (8, 12, 12, 2), (8, 16, 3, 2) }
    32 = @{ Case = 2, 3, 30, 25; Lip = 22; Screen = 5, 6, 27, 20; Stand = 10, 22, 9, 23, 29
            Lines = (8, 8, 9, 2), (8, 12, 13, 2), (8, 16, 3, 2) }
    36 = @{ Case = 2, 3, 34, 29; Lip = 25; Screen = 5, 6, 31, 23; Stand = 12, 24, 10, 26, 33
            Lines = (9, 8, 10, 3), (9, 13, 15, 3), (9, 18, 4, 3) }
    40 = @{ Case = 3, 4, 37, 31; Lip = 27; Screen = 6, 8, 34, 26; Stand = 13, 27, 11, 29, 36
            Lines = (10, 10, 11, 3), (10, 15, 16, 3), (10, 20, 4, 3) }
}

# Each size in the file, and the drawing it is made from.
$sizes = [ordered]@{
    16 = 16; 20 = 20; 24 = 24; 28 = 28; 30 = 30; 32 = 32; 36 = 36; 40 = 40
    48 = 24; 60 = 30; 64 = 32; 72 = 36; 80 = 40; 96 = 32; 256 = 32
}

$case = [Drawing.ColorTranslator]::FromHtml('#D9CFB4')
$shade = [Drawing.ColorTranslator]::FromHtml('#A89C7C')
$glass = [Drawing.ColorTranslator]::FromHtml('#0E1A12')
$text = [Drawing.ColorTranslator]::FromHtml('#5BE37D')

function New-RoundedPath([single[]] $Edges, [single] $Radius) {
    $left, $top, $right, $bottom = $Edges
    $across = 2 * $Radius
    $path = [Drawing.Drawing2D.GraphicsPath]::new()
    $path.AddArc($left, $top, $across, $across, 180, 90)
    $path.AddArc($right - $across, $top, $across, $across, 270, 90)
    $path.AddArc($right - $across, $bottom - $across, $across, $across, 0, 90)
    $path.AddArc($left, $bottom - $across, $across, $across, 90, 90)
    $path.CloseFigure()
    $path
}

function New-Image([int] $Size, [int] $From) {
    $drawing = $drawings[$From]
    $image = [Drawing.Bitmap]::new($Size, $Size, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $graphics = [Drawing.Graphics]::FromImage($image)
    try {
        $graphics.SmoothingMode = 'AntiAlias'

        # Whole numbers are then the pixels' edges.
        $graphics.PixelOffsetMode = 'Half'
        $graphics.ScaleTransform($Size / $From, $Size / $From)

        $stand = $drawing.Stand
        $base = $drawing.Case[3]
        $graphics.FillPolygon([Drawing.SolidBrush]::new($shade), [Drawing.PointF[]]@(
            [Drawing.PointF]::new($stand[0], $base), [Drawing.PointF]::new($stand[1], $base),
            [Drawing.PointF]::new($stand[3], $stand[4]), [Drawing.PointF]::new($stand[2], $stand[4])))

        # The case's foot is the same shape, drawn darker below the lip.
        $body = New-RoundedPath $drawing.Case ($From * 0.11)
        $graphics.SetClip([Drawing.RectangleF]::new(0, 0, $From, $drawing.Lip))
        $graphics.FillPath([Drawing.SolidBrush]::new($case), $body)
        $graphics.SetClip([Drawing.RectangleF]::new(0, $drawing.Lip, $From, $From))
        $graphics.FillPath([Drawing.SolidBrush]::new($shade), $body)
        $graphics.ResetClip()

        $graphics.FillPath([Drawing.SolidBrush]::new($glass), (New-RoundedPath $drawing.Screen ($From * 0.07)))
        foreach ($line in $drawing.Lines) {
            $graphics.FillRectangle([Drawing.SolidBrush]::new($text), $line[0], $line[1], $line[2], $line[3])
        }

        $png = [IO.MemoryStream]::new()
        $image.Save($png, [Drawing.Imaging.ImageFormat]::Png)
        , $png.ToArray()
    }
    finally {
        $graphics.Dispose()
        $image.Dispose()
    }
}

$images = foreach ($size in $sizes.Keys) { [pscustomobject]@{ Size = $size; Png = (New-Image $size $sizes[[object]$size]) } }

$file = [IO.MemoryStream]::new()
$writer = [IO.BinaryWriter]::new($file)
$writer.Write([uint16]0)
$writer.Write([uint16]1)
$writer.Write([uint16]$images.Count)
$offset = 6 + 16 * $images.Count
foreach ($image in $images) {
    # 0 is 256.
    $writer.Write([byte]($image.Size % 256))
    $writer.Write([byte]($image.Size % 256))
    $writer.Write([uint16]0)
    $writer.Write([uint16]1)
    $writer.Write([uint16]32)
    $writer.Write([uint32]$image.Png.Length)
    $writer.Write([uint32]$offset)
    $offset += $image.Png.Length
}

foreach ($image in $images) { $writer.Write([byte[]]$image.Png) }
[IO.File]::WriteAllBytes([IO.Path]::GetFullPath($Path), $file.ToArray())

if ($Preview) {
    New-Item -ItemType Directory -Force $Preview | Out-Null
    foreach ($image in $images) { [IO.File]::WriteAllBytes((Join-Path $Preview "$($image.Size).png"), $image.Png) }
}

"$($images.Count) sizes, $offset bytes: $([IO.Path]::GetFullPath($Path))"
