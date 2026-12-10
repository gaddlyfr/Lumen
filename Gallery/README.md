# Galeria stylów Lumen

Shadery widoczne w Lumen → Ustawienia → Galeria stylów.

## Jak dodać swój shader
1. Napisz shader w edytorze Lumen (Ustawienia → Edytor shaderów) i sprawdź, czy się kompiluje.
2. Zapisz kod jako `nazwa.metal` w tym folderze. Funkcja musi nazywać się `lumenFragment`.
3. Dopisz wpis do `index.json` (`id`, `name`, `author`, `description`, `file`).
4. Wyślij pull request.

Dostępne w shaderze: `u.size`, `u.time`, `u.density`, `u.primary`, `u.secondary`, `hash21`, `valueNoise`, `fbm`.
Plik nie może mieć więcej niż 64 KB.
