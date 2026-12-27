// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "KhutbaCore", products: [.library(name: "KhutbaCore", targets: ["KhutbaCore"])], targets: [.target(name: "KhutbaCore", path: "Sources/KhutbaConnect", exclude: ["ContentView.swift", "KhutbaConnectApp.swift"], sources: ["Qibla.swift"]), .testTarget(name: "KhutbaCoreTests", dependencies: ["KhutbaCore"])])
