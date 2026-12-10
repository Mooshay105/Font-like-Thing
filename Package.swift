// swift-tools-version: 5.10

import PackageDescription

let package: Package = Package(
    name: "Font-like Thing",
    products: [
        .library(name: "FontLikeThing", targets: ["FontLikeThing"]),
        .executable(name: "font-like-thing", targets: ["font-like-thing"]),
    ],
    targets: [
        .target(name: "FontLikeThing"),
        .executableTarget(
            name: "font-like-thing",
            dependencies: ["FontLikeThing"]
        ),
        .testTarget(
            name: "FontLikeThingTests",
            dependencies: ["FontLikeThing"]
        ),
    ]
)
