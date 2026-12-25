# Zenit

App personal para iPhone que lee los datos de Salud del Apple Watch y calcula recuperación, sueño, esfuerzo, estrés y edad corporal.

- `Nucleo/`: cálculos en Swift puro, sin nada de iPhone. Se prueban en Linux.
- `App/`: pantallas (SwiftUI) y lectura de Salud.
- `Compartido/`: lo que usan la app y los widgets.
- `Widgets/`: widgets de inicio y pantalla de bloqueo.
- `CLI/`: pruebas de los cálculos, con datos inventados.
- `sidestore/` e `iloader/`: cambios para que ambos pidan el permiso de Salud con una cuenta gratis.
- `.github/workflows/`: compilan la app sin Mac.

Los datos de salud no se guardan en este repositorio.
