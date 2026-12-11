<p align="center">
  <img src="docs/logo.png" width="160" alt="Logo Lumen">
</p>

<h1 align="center">Lumen</h1>

<p align="center">
  Żywa, animowana tapeta i wygaszacz ekranu dla macOS.<br>
  macOS 14+ · Apple Silicon i Intel · działa w pasku menu
</p>

> Dawniej **MacGlow**. Po instalacji Lumen przenosi ustawienia tapety automatycznie, a przy instalacji wygaszacza usuwa stary „MacGlow.saver” — styl wygaszacza trzeba wybrać ponownie. Starą aplikację możesz usunąć.

---

## Co robi

Animowane tło pod ikonami pulpitu, w 13 wbudowanych stylach:

| Styl | Opis |
|---|---|
| **Mgławica** | Wirujące obłoki i migoczące gwiazdy, liczone na GPU (Metal) |
| **Zorza** | Falujące wstęgi światła z pionowymi promieniami, na GPU (Metal) |
| **Fale** | Świecące, przesuwające się warstwy fal, na GPU (Metal) |
| **Kryształy** | Fioletowe kryształy powoli unoszące się wśród iskier |
| **Kryształowa jaskinia** | Kępy pulsujących kryształów u dołu i u góry ekranu, unoszący się pył |
| **Konstelacja** | Dryfujące gwiazdy łączące się liniami |
| **Deszcz kodu** | Kolumny spadających znaków (Metal) |
| **Czarna dziura** | Dysk akrecyjny, pierścień fotonowy i soczewkowane gwiazdy (Metal) |
| **Lampa lawa** | Metakule powoli unoszące się i opadające (Metal) |
| **Pikselowy ocean** | Niebo, księżyc i fale w stylu pixel art (Metal) |
| **Galaktyka** | Spiralne ramiona obracające się wokół jądra (Metal) |
| **Synthwave** | Słońce w paski, góry i siatka do horyzontu (Metal) |
| **Zegar z cząsteczek** | Cząsteczki układają się w godzinę i przepływają przy zmianie minuty |

Do tego:
- **Własne kolory** — dwa kolory z próbnika, zapisane palety i kod do udostępniania (`LUMEN-B79CFF-6A3CF0`).
- **Własne wideo lub GIF** — w pętli, bez dźwięku, wypełnia ekran i zatrzymuje się razem z tapetą.
- **Edytor shaderów** — piszesz shader Metal i od razu widzisz efekt; błędy kompilacji z numerami linii.
- **Galeria stylów** — shadery od innych z folderu [`Gallery`](Gallery) tego repozytorium; swój dodasz pull requestem.

- Regulowana prędkość, gęstość i liczba klatek (15/30/60 kl./s).
- **Oszczędza energię:** zatrzymuje się, gdy pulpit jest zasłonięty (np. aplikacją na pełnym ekranie), gdy ekran śpi i w trybie niskiego zużycia energii, a opcjonalnie także na baterii. Mgławica renderuje się w obniżonej rozdzielczości — jest miękka, więc różnicy nie widać.
- Wyłączenie tapety przywraca zwykłą tapetę systemową.

Lumen nie wysyła telemetrii. Z GitHubem łączy się w celu sprawdzenia aktualizacji oraz po otwarciu galerii stylów.

### ✦ Wygaszacz ekranu

Wbudowane style, w tym Zegar z cząsteczek, działają także jako wygaszacz ekranu, widoczny też na ekranie blokady. W **Ustawieniach Lumen** kliknij **„Zainstaluj wygaszacz”**, a potem wybierz **Lumen** w Ustawieniach systemowych → Wygaszacz ekranu. Styl i kolory zmienisz przyciskiem **Opcje…**.

### ✦ Aktualizacje i język

- Lumen sprawdza na GitHubie dostępność aktualizacji przy uruchomieniu i co 6 godzin. Domyślnie pobiera i instaluje aktualizacje automatycznie. Sprawdzanie i automatyczną instalację można zmienić w ustawieniach.
- Interfejs jest po polsku i po angielsku; język wybiera się automatycznie według ustawień systemu.

## Instalacja

### Sposób 1: skrypt instalacyjny (zalecany)

Wymaga **Xcode** (z App Store) i [Homebrew](https://brew.sh) (skrypt sam doinstaluje XcodeGen).

```bash
git clone https://github.com/gaddlyfr/Lumen.git
cd Lumen
./scripts/install.sh
```

Skrypt zbuduje wersję Release (universal: Apple Silicon + Intel) w katalogu tymczasowym, skopiuje ją do `/Applications` (albo `~/Applications`) i uruchomi. W pasku menu pojawi się ikona **✦**.

### Sposób 2: gotowa aplikacja z Releases

1. Pobierz `Lumen-<wersja>.zip` z [**Releases**](https://github.com/gaddlyfr/Lumen/releases/latest), rozpakuj i przeciągnij `Lumen.app` do **Aplikacji**.
2. Aplikacja nie jest notaryzowana przez Apple, więc przy pierwszym uruchomieniu macOS ją zablokuje. Otwórz **Ustawienia systemowe → Prywatność i ochrona**, przewiń do sekcji **Ochrona** i kliknij **„Otwórz mimo to”**.

### Sposób 3: ręczne budowanie

```bash
brew install xcodegen
xcodegen generate
xcodebuild -scheme Lumen -configuration Debug build
open build/Debug/Lumen.app
```

Testy: `xcodebuild -scheme Lumen test` albo `./scripts/check.sh` (generowanie + build + testy).

## Używanie

- Kliknij **✦** w pasku menu: włącznik tapety, wybór stylu i jednej z 6 palet kolorów (Fiolet, Ametyst, Ocean, Zorza, Zachód, Róż).
- **Ustawienia…** (⌘,): podgląd stylów na żywo, prędkość, gęstość, liczba klatek, oszczędzanie baterii, uruchamianie po zalogowaniu.
- **Zakończ** (⌘Q) przywraca zwykłą tapetę systemową.

### Profile, automatyzacja i eksport

- Zapisz bieżący wbudowany styl jako profil. Przypisz go do konkretnego monitora albo użyj we wspólnym harmonogramie lub rotacji ulubionych. Przypisanie monitora ma pierwszeństwo. Profile stylu, kolorów, prędkości i gęstości można eksportować i importować jako JSON.
- Import wideo lub GIF kopiuje plik do lokalnej biblioteki Lumena. Eksport PNG odtwarza styl monitora w jego proporcjach, do 6144 px na dłuższej krawędzi. Dla aktywnego wideo i GIF-u zapisuje klatkę z aktualnego miejsca odtwarzania.
- Tapeta może reagować na kursor, kliknięcia i poziom dźwięku. W ustawieniach wybierz mikrofon albo dźwięk systemu i zatwierdź dostęp w macOS. Lumen wykorzystuje tylko poziom sygnału i nie zapisuje próbek.
- Na tapecie można wyświetlić zegar, datę i poziom baterii. Zegar można też nałożyć na dowolny wbudowany styl wygaszacza. Przycisk **Podgląd i opcje wygaszacza** pozwala skonfigurować i obejrzeć go w Lumenie.
- Z menu można wstrzymać animację na 30 minut. Ustawienia zawierają statyczną tapetę na baterii. Aby pauzować animację w wybranym trybie skupienia, dodaj filtr **Animacja tapety Lumena** w ustawieniach tego trybu.

### Skróty macOS i adresy URL

W aplikacji **Skróty** wyszukaj Lumen. Dostępne akcje to wstrzymanie animacji na określony czas, wznowienie i ustawienie zapisanego profilu po nazwie.

Adresy obsługiwane przez aplikację:

- `lumen://pause?minutes=30`, `lumen://resume`
- `lumen://profile?name=Nocna%20zorza`, `lumen://style?name=aurora`
- `lumen://enable`, `lumen://disable`

### Paczka Release

`scripts/release.sh KATALOG_WYNIKOWY` tworzy lokalnie ZIP dla Apple Silicon i Intela oraz sprawdza podpis i oblicza sumę SHA-256. Do podpisu Developer ID i notaryzacji podaj nazwę tożsamości w `LUMEN_DEVELOPER_ID` i nazwę profilu z Pęku kluczy w `LUMEN_NOTARY_PROFILE`. Skrypt podpisuje też pakiet wygaszacza i dołącza bilet notaryzacji do aplikacji.

## Rozwiązywanie problemów

- **`resource fork, Finder information, or similar detritus not allowed` przy budowaniu** — projekt leży w folderze synchronizowanym z iCloud (Biurko, Dokumenty). Użyj `./scripts/install.sh` (buduje w katalogu tymczasowym) albo sklonuj projekt poza iCloud, np. do `~/Developer`.
- **Ikona w Docku/Finderze jest pustym szablonem** — macOS ma starą wersję w pamięci podręcznej:
  ```bash
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f /Applications/Lumen.app
  ```
- **Tapeta nie rusza się** — sprawdź, czy nie jest włączony tryb niskiego zużycia energii albo opcja „Wstrzymuj, gdy Mac pracuje na baterii” (w okienku z paska menu pojawia się wtedy informacja).

## Jak to działa

- Na każdym ekranie jest okno na poziomie pulpitu (pod ikonami), które nie przechwytuje kliknięć. Mgławica to shader Metal kompilowany w trakcie działania (`MTLDevice.makeLibrary(source:)`), więc do budowania nie trzeba Metal Toolchain. Kryształy i konstelacja to `Canvas` w SwiftUI, a ich pozycje są czystymi funkcjami czasu.

## Struktura

```
Lumen/
├── project.yml                 konfiguracja XcodeGen
├── Lumen/
│   ├── App/                    LumenApp (pasek menu), AppController
│   ├── Wallpaper/              mgławica (Metal), kryształy, konstelacja, monitor zasilania
│   ├── Settings/               ustawienia, okienko z paska menu, okno ustawień
│   ├── Theme/                  paleta i komponenty
│   └── Resources/              Assets.xcassets, Info.plist
├── LumenTests/               testy jednostkowe
└── scripts/
    ├── install.sh              buduje Release i instaluje w /Applications
    ├── check.sh                generowanie projektu + build + testy
    └── generate_icon.swift     generuje ikonę aplikacji
```

## Licencja

MIT — szczegóły w pliku [LICENSE](LICENSE).
