// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "DynamicLoginEndpoint",
    platforms: [.iOS(.v16)],
    products: [.library(name: "DynamicLoginEndpoint", type: .static, targets: ["DynamicLoginEndpoint"])],
    dependencies: [
        .package(url: "https://github.com/AppleCodeObj/ApplicationRuntimeConfiguration.git", from: "1.0.1"),
        .package(url: "https://github.com/AppleCodeObj/SecureSessionStorage.git", from: "1.0.1"),
        .package(url: "https://github.com/AppleCodeObj/ProtocolTokenGenerator.git", from: "1.0.1"),
        .package(url: "https://github.com/AppleCodeObj/DeviceProfileEncoder.git", from: "1.0.1"),
        .package(url: "https://github.com/AppleCodeObj/PersistentClientIdentity.git", from: "1.0.1")
    ],
    targets: [.target(name: "DynamicLoginEndpoint", dependencies: [
        .product(name: "ApplicationRuntimeConfiguration", package: "ApplicationRuntimeConfiguration"),
        .product(name: "SecureSessionStorage", package: "SecureSessionStorage"),
        .product(name: "ProtocolTokenGenerator", package: "ProtocolTokenGenerator"),
        .product(name: "DeviceProfileEncoder", package: "DeviceProfileEncoder"),
        .product(name: "PersistentClientIdentity", package: "PersistentClientIdentity")
    ])]
)
