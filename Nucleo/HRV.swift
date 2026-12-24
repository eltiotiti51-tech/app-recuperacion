import Foundation

enum RMSSD {
    /// `tiempos`: segundos de cada latido; `cortes`: latidos con un vacío antes.
    static func calcular(_ tiempos: [Double], cortes: [Bool]) -> Double? {
        var rr: [Double?] = []
        for i in 1..<max(1, tiempos.count) {
            let d = (tiempos[i] - tiempos[i - 1]) * 1000
            rr.append(cortes[i] || d < 300 || d > 2200 ? nil : d)
        }
        var suma = 0.0, n = 0
        for (x, y) in zip(rr, rr.dropFirst()) {
            // Un salto mayor a 300 ms suele ser un latido mal leído.
            if let x, let y, abs(y - x) < 300 { suma += (y - x) * (y - x); n += 1 }
        }
        return n >= 15 ? (suma / Double(n)).squareRoot() : nil
    }
}
