// swift-tools-version:5.9
import PackageDescription

// Solo para probar los cálculos en un computador. La app usa los mismos archivos de Nucleo.
let package = Package(
    name: "motor",
    targets: [
        .executableTarget(name: "motor", path: ".",
                          exclude: ["App", "Compartido", "Widgets", "Reloj", "sidestore", "iloader", "README.md", "project.yml"],
                          sources: ["Nucleo", "CLI"])
    ]
)
