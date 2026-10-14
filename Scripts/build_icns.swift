import Foundation

let root = URL(fileURLWithPath: CommandLine.arguments[1])
let iconset = root.appendingPathComponent("Resources/AppIcon.iconset", isDirectory: true)
let output = root.appendingPathComponent("Resources/AppIcon.icns")

let chunks: [(String, String)] = [
    ("icp4", "icon_16x16.png"),
    ("icp5", "icon_16x16@2x.png"),
    ("icp6", "icon_32x32@2x.png"),
    ("ic07", "icon_128x128.png"),
    ("ic08", "icon_128x128@2x.png"),
    ("ic09", "icon_256x256@2x.png"),
    ("ic10", "icon_512x512@2x.png")
]

func bigEndianData(_ value: UInt32) -> Data {
    var big = value.bigEndian
    return Data(bytes: &big, count: MemoryLayout<UInt32>.size)
}

var body = Data()
for (type, fileName) in chunks {
    let png = try Data(contentsOf: iconset.appendingPathComponent(fileName))
    guard let typeData = type.data(using: .ascii), typeData.count == 4 else {
        throw NSError(domain: "ICNS", code: 1)
    }
    body.append(typeData)
    body.append(bigEndianData(UInt32(png.count + 8)))
    body.append(png)
}

var result = Data()
result.append("icns".data(using: .ascii)!)
result.append(bigEndianData(UInt32(body.count + 8)))
result.append(body)
try result.write(to: output)
