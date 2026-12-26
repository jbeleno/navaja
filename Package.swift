// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Navaja",
    platforms: [.macOS("14.2")],
    targets: [
        .executableTarget(
            name: "Navaja",
            path: "Sources/Navaja",
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("Vision"),
            ]
        ),
        .testTarget(name: "NavajaTests", dependencies: ["Navaja"], path: "Tests/NavajaTests"),
    ],
    swiftLanguageModes: [.v6]
)
