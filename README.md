# Mail Clone - Flutter Client

![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-iOS%20%7C%20Android%20%7C%20Web%20%7C%20Windows%20%7C%20macOS-blue?style=for-the-badge)

**Mail Clone** ist eine moderne, leistungsstarke und plattformübergreifende E-Mail-Client-Anwendung, inspiriert vom Design und den Funktionen von Microsoft Outlook. Sie bietet umfassende Unterstützung für mehrere E-Mail-Konten, Offline-Caching via SQLite, Ordnerverwaltung, E-Mail-Erstellung mit Dateianhängen sowie einen integrierten Kalender.

---

## 📑 Inhaltsverzeichnis

- [Features](#-features)
- [Architektur & Tech Stack](#-architektur--tech-stack)
- [Projektstruktur](#-projektstruktur)
- [Voraussetzungen](#-voraussetzungen)
- [Installation & Einrichtung](#-installation--einrichtung)
- [Konfiguration](#-konfiguration)
- [Backend-Anbindung](#-backend-anbindung)
- [Lizenz](#-lizenz)

---

## ✨ Features

- ✉️ **Multi-Account Verwaltung**: Nahtloses Hinzufügen, Bearbeiten und Wechseln zwischen mehreren IMAP/SMTP-E-Mail-Konten.
- 🎨 **Modernes Outlook-Design**: Elegantes Interface in *Outlook Blue* mit Unterstützung für hellen und dunklen Modus (Light/Dark Theme).
- ⚡ **Offline-Cache & Synchronisation**: Lokale SQLite-Datenbank speichert E-Mails ab, sodass der Zugriff auch ohne bestehende Internetverbindung rasend schnell bleibt.
- 📂 **Ordner- & Statusverwaltung**:
  - Filterung nach Ordnern (*Posteingang*, *Gesendet*, *Entwürfe*, *Papierkorb*, *Spam*, *Archiv*).
  - Statusanzeige (gelesen / ungelesen) und Schnellaktionen (Verschieben, Löschen).
- ✍️ **E-Mail-Verfassung & Anhänge**:
  - Komfortabler Editor zum Verfassen von E-Mails.
  - Dateiauswahl via `file_picker` zum Anhängen von Dokumenten und Bildern.
- 📖 **Flexible Detailansicht**: Rendering von HTML-formatierten E-Mails (`flutter_widget_from_html`) sowie Markdown-Unterstützung (`flutter_markdown`).
- 📅 **Integrierter Kalender**: Kalenderübersicht (`table_calendar`) mit Anbindung an lokale Geräte-Kalender (`device_calendar`).
- 🔒 **Sichere Authentifizierung**: Sichere Speicherung der API-Tokens mittels `flutter_secure_storage`.
- 🔍 **Live-Suche**: Schnelles Durchsuchen von Betreff, Absender und Nachrichtentext.

---

## 🛠 Architektur & Tech Stack

- **Framework**: [Flutter](https://flutter.dev/) (Dart SDK ^3.12.2)
- **Sicherer Speicher**: `flutter_secure_storage` für Authentifizierungs-Tokens
- **Lokale Datenbank**: `sqflite` für hochperformantes Caching
- **Netzwerk**: `http`, `http_parser` für REST-API-Kommunikation
- **UI & Layout**: Material Design 3, `table_calendar`, `flutter_widget_from_html`, `flutter_markdown`
- **Datei-Handling**: `file_picker`, `path`

---

## 📁 Projektstruktur

```
lib/
├── main.dart                   # Anwendungs-Einstiegspunkt, Theme-Handling & Routing
├── models/                     # Datenmodelle (E-Mail, Konto etc.)
├── screens/                    # UI-Bildschirme
│   ├── main_screen.dart        # Hauptbereich mit Bottom Navigation Bar
│   ├── email_list_screen.dart  # E-Mail-Listenansicht & Suche
│   ├── email_detail_screen.dart# Detailansicht für ausgewählte E-Mail
│   ├── compose_email_screen.dart # E-Mail verfassen & Anhänge
│   ├── accounts_screen.dart    # Liste der verbundenen E-Mail-Konten
│   ├── add_account_screen.dart # Konto hinzufügen / Serverkonfiguration
│   ├── calendar_screen.dart    # Kalender- & Terminansicht
│   ├── login_screen.dart       # Anmeldebildschirm
│   └── settings_screen.dart    # App-Einstellungen
├── services/                   # Geschäftslogik & Schnittstellen
│   ├── auth_service.dart       # Login, Logout & Token-Verwaltung
│   └── database_service.dart   # SQLite Offline-Datenbankoperationen
├── theme/                      # Farbschemata & Styling
└── widgets/                    # Wiederverwendbare UI-Komponenten
    └── mail_drawer.dart        # Navigationsleiste für Ordner
```

---

## 📋 Voraussetzungen

Vor dem Start müssen folgende Tools installiert sein:

1. **Flutter SDK**: `>= 3.12.2` ([Installationsanleitung](https://docs.flutter.dev/get-started/install))
2. **Dart SDK**: Im Flutter SDK enthalten
3. **IDE**: VS Code oder Android Studio mit Flutter Plugin
4. **Android SDK / Xcode**: Für die Ausführung auf Mobilgeräten oder Emulatoren

---

## 🚀 Installation & Einrichtung

1. **Repository klonen**:
   ```bash
   git clone https://github.com/roberthoferzuerich-alt/mail-clone.git
   cd mail_clone
   ```

2. **Abhängigkeiten installieren**:
   ```bash
   flutter pub get
   ```

3. **Anwendung starten**:
   ```bash
   # Auf angeschlossenem Gerät oder Emulator
   flutter run

   # Für eine bestimmte Plattform (z.B. Chrome / Windows / iOS / Android)
   flutter run -d chrome
   flutter run -d windows
   ```

---

## ⚙️ Konfiguration

Die API-Endpunkte für die Verbindung zum Backend sind in `lib/main.dart` sowie `lib/services/auth_service.dart` definiert:

```dart
const String apiUrl = 'https://rhz.internet-box.ch:8444/api';
```

Falls Sie eine lokale Backend-Instanz ausführen, passen Sie diese URL entsprechend an (z. B. `http://localhost:8000/api` oder `http://10.0.2.2:8000/api` für Android-Emulatoren).

---

## 🔗 Backend-Anbindung

Dieser Flutter-Client arbeitet nahtlos mit dem Laravel-REST-API-Backend [**`mail-clone-backend`**](https://github.com/roberthoferzuerich-alt/mail-clone-backend) zusammen. Das Backend steuert die IMAP-Synchronisation mit echten Mailservern sowie den SMTP-Versand.

---

## 📄 Lizenz

Dieses Projekt ist unter der MIT-Lizenz veröffentlicht.
