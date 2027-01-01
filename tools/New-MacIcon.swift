// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// Draws the 16 and 32 pixel drawings of tools/New-DesktopIcon.ps1 at the sizes of a macOS icon. On a Mac:
//   swift tools/New-MacIcon.swift app.iconset
//   iconutil -c icns app.iconset -o src/Retrocore.Desktop/Assets/app.icns
import AppKit
let out = CommandLine.arguments[1]
struct D { var n: CGFloat; var c: [CGFloat]; var lip: CGFloat; var s: [CGFloat]; var st: [CGFloat]; var l: [[CGFloat]] }
let d16 = D(n:16,c:[1,1,15,13],lip:11,s:[3,3,13,10],st:[5,11,4,12,15],l:[[4,4,6,2],[4,7,3,2]])
let d32 = D(n:32,c:[2,3,30,25],lip:22,s:[5,6,27,20],st:[10,22,9,23,29],l:[[8,8,9,2],[8,12,13,2],[8,16,3,2]])
func col(_ h: UInt32) -> CGColor { CGColor(srgbRed: CGFloat(h>>16&255)/255, green: CGFloat(h>>8&255)/255, blue: CGFloat(h&255)/255, alpha: 1) }
func draw(_ px: Int) -> Data {
  let g = CGContext(data:nil,width:px,height:px,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
  g.translateBy(x:0,y:CGFloat(px)); g.scaleBy(x:1,y:-1)
  let p = CGFloat(px)
  let d = px == 16 ? d16 : d32
  g.scaleBy(x:p/d.n,y:p/d.n)
  func rr(_ e:[CGFloat],_ r:CGFloat)->CGPath { CGPath(roundedRect:CGRect(x:e[0],y:e[1],width:e[2]-e[0],height:e[3]-e[1]),cornerWidth:r,cornerHeight:r,transform:nil) }
  let b = d.c[3]
  g.setFillColor(col(0xA89C7C)); g.move(to:CGPoint(x:d.st[0],y:b)); g.addLine(to:CGPoint(x:d.st[1],y:b)); g.addLine(to:CGPoint(x:d.st[3],y:d.st[4])); g.addLine(to:CGPoint(x:d.st[2],y:d.st[4])); g.fillPath()
  for (c,y0,y1) in [(0xD9CFB4 as UInt32,0 as CGFloat,d.lip),(0xA89C7C,d.lip,d.n)] { g.saveGState(); g.clip(to:CGRect(x:0,y:y0,width:d.n,height:y1-y0)); g.addPath(rr(d.c,d.n*0.11)); g.setFillColor(col(c)); g.fillPath(); g.restoreGState() }
  g.addPath(rr(d.s,d.n*0.07)); g.setFillColor(col(0x0E1A12)); g.fillPath()
  g.setFillColor(col(0x5BE37D)); for l in d.l { g.fill(CGRect(x:l[0],y:l[1],width:l[2],height:l[3])) }
  return NSBitmapImageRep(cgImage:g.makeImage()!).representation(using:.png,properties:[:])!
}
try! FileManager.default.createDirectory(atPath:out,withIntermediateDirectories:true)
for (n,px) in [("16x16",16),("16x16@2x",32),("32x32",32),("32x32@2x",64),("128x128",128),("128x128@2x",256),("256x256",256),("256x256@2x",512),("512x512",512),("512x512@2x",1024)] { try! draw(px).write(to:URL(fileURLWithPath:"\(out)/icon_\(n).png")) }
