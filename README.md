<p align="center">
  <img src="docs/logo.png" width="160" alt="Logo MacGlow">
</p>

<h1 align="center">MacGlow</h1>

<p align="center">
  Świecąca ramka wokół aktywnego okna i żywa tapeta dla macOS — w czarno-fioletowym stylu.<br>
  macOS 14+ · Apple Silicon i Intel · działa w pasku menu
</p>

---

## Co robi

### ✦ Podświetlenie aktywnego okna
- Świecąca ramka z gradientem wokół okna, w którym pracujesz. Przy zmianie okna płynnie się przesuwa, podczas przeciągania i zmiany rozmiaru podąża za oknem.
- Opcjonalnie przyciemnia wszystko poza aktywnym oknem (tryb skupienia).
- Grubość, zaokrąglenie, poświata i 6 palet kolorów: Fiolet, Ametyst, Ocean, Zorza, Zachód, Róż.
- **Nie wymaga żadnych uprawnień** — pozycje okien odczytuje z publicznego API `CGWindowList`. Nie rysuje ramki wokół okien na pełnym ekranie.

### ✦ Żywa tapeta
Animowane tło pod ikonami pulpitu, w trzech stylach:

| Styl | Opis |
|---|---|
| **Mgławica** | Wirujące obłoki i migoczące gwiazdy, liczone na GPU (Metal) |
| **Kryształy** | Fioletowe kryształy powoli unoszące się wśród iskier |
| **Konstelacja** | Dryfujące gwiazdy łączące się liniami |

- Regulowana prędkość, gęstość i liczba klatek (15/30/60 kl./s).
- **Oszczędza energię:** zatrzymuje się, gdy pulpit jest zasłonięty (np. aplikacją na pełnym ekranie), gdy ekran śpi i w trybie niskiego zużycia energii, a opcjonalnie także na baterii. Mgławica renderuje się w obniżonej rozdzielczości — jest miękka, więc różnicy nie widać.
- Wyłączenie tapety przywraca zwykłą tapetę systemową.

Bez telemetrii i bez połączeń z internetem.

## Instalacja

### Sposób 1: skrypt instalacyjny (zalecany)

Wymaga **Xcode** (z App Store) i [Homebrew](https://brew.sh) (skrypt sam doinstaluje XcodeGen).

```bash
git clone <adres-repozytorium> MacGlow
cd MacGlow
./scripts/install.sh
```

Skrypt zbuduje wersję Release (universal: Apple Silicon + Intel) w katalogu tymczasowym, skopiuje ją do `/Applications` (albo `~/Applications`) i uruchomi. W pasku menu pojawi się ikona **✦**.

### Sposób 2: gotowa aplikacja z Releases

1. Pobierz `MacGlow-<wersja>.zip` z zakładki **Releases**, rozpakuj i przeciągnij `MacGlow.app` do **Aplikacji**.
2. Aplikacja nie jest notaryzowana przez Apple, więc przy pierwszym uruchomieniu macOS ją zablokuje. Otwórz **Ustawienia systemowe → Prywatność i ochrona**, przewiń do sekcji **Ochrona** i kliknij **„Otwórz mimo to”**. Albo w Terminalu:
   ```bash
   xattr -dr com.apple.quarantine /Applications/MacGlow.app
   ```

### Sposób 3: ręczne budowanie

```bash
brew install xcodegen
xcodegen generate
xcodebuild -scheme MacGlow -configuration Debug build
open build/Debug/MacGlow.app
```

Testy: `xcodebuild -scheme MacGlow test` albo `./scripts/check.sh` (generowanie + build + testy).

## Używanie

- Kliknij **✦** w pasku menu: przełączniki ramki i tapety, wybór stylu i kolorów.
- **Ustawienia…** (⌘,): grubość i zaokrąglenie ramki, poświata, przyciemnianie, prędkość, gęstość, liczba klatek, oszczędzanie baterii, uruchamianie po zalogowaniu.
- **Zakończ** (⌘Q) usuwa ramkę i przywraca zwykłą tapetę.

**Wskazówka:** jeśli ramka nie pasuje idealnie do rogów okien, dopasuj „Zaokrąglenie rogów” w ustawieniach (okna w nowszych wersjach macOS mają większe zaokrąglenie).

## Rozwiązywanie problemów

- **`resource fork, Finder information, or similar detritus not allowed` przy budowaniu** — projekt leży w folderze synchronizowanym z iCloud (Biurko, Dokumenty). Użyj `./scripts/install.sh` (buduje w katalogu tymczasowym) albo sklonuj projekt poza iCloud, np. do `~/Developer`.
- **Ikona w Docku/Finderze jest pustym szablonem** — macOS ma starą wersję w pamięci podręcznej:
  ```bash
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/MacGlow.app
  ```
- **Tapeta nie rusza się** — sprawdź, czy nie jest włączony tryb niskiego zużycia energii albo opcja „Wstrzymuj, gdy Mac pracuje na baterii” (w okienku z paska menu pojawia się wtedy informacja).

## Jak to działa

- **Ramka:** przezroczyste okno na każdym ekranie, nad zwykłymi oknami, ale pod paskiem menu i Dockiem. Nie przechwytuje kliknięć. Aktywne okno to najwyższe okno warstwy 0 należące do aktywnej aplikacji (`CGWindowListCopyWindowInfo`). Odczyt jest częsty (60 Hz) tylko przy wciśniętym przycisku myszy, w spoczynku 5 razy na sekundę, a natychmiast po przełączeniu aplikacji.
- **Tapeta:** okno na poziomie pulpitu (pod ikonami). Mgławica to shader Metal kompilowany w trakcie działania (`MTLDevice.makeLibrary(source:)`), więc do budowania nie trzeba Metal Toolchain. Kryształy i konstelacja to `Canvas` w SwiftUI, a ich pozycje są czystymi funkcjami czasu.

## Struktura

```
MacGlow/
├── project.yml                 konfiguracja XcodeGen
├── MacGlow/
│   ├── App/                    MacGlowApp (pasek menu), AppController
│   ├── Highlight/              śledzenie okna, nakładka z ramką, geometria ekranów
│   ├── Wallpaper/              mgławica (Metal), kryształy, konstelacja, monitor zasilania
│   ├── Settings/               ustawienia, okienko z paska menu, okno ustawień
│   ├── Theme/                  paleta i komponenty
│   └── Resources/              Assets.xcassets, Info.plist
├── MacGlowTests/               testy jednostkowe
└── scripts/
    ├── install.sh              buduje Release i instaluje w /Applications
    ├── check.sh                generowanie projektu + build + testy
    └── generate_icon.swift     generuje ikonę aplikacji
```
