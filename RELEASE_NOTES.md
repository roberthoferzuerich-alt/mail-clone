# Release Notes – Aether Mail (mail-clone)

## v1.0.0 (2026-12-09) – Aether Mail Erstes Release

### Neu
- Modernes Material-3-Design (**Aether Mail**) mit Indigo/Slate Light & Dark Mode sowie adaptiver 3-Spalten-Ansicht (Desktop/Tablet) und schlankem Mobile-Layout.
- Einklappbare und stufenlos verschiebbare Inbox-Spalte mit echten Datumsgruppen (*Heute*, *Gestern*, *Diese Woche*, *Letzte Woche*, *Älter*).
- Multi-Account IMAP/SMTP-Verwaltung mit automatischem 60-Sekunden-Hintergrund-Sync, Ordner-Verschieben-Menü und konfigurierbarer Laravel-Backend-URL.
- Neu gestalteter Kalender mit Tages-Agenda, lokalen Terminen (inkl. Farbkategorien, Uhrzeit, Ort, Notizen) und Geräte-Kalender-Sync.
- Integrierter Release-Screen (`Releases & Neuerungen`) mit direkter Web-Route (`#/releases` & `?view=releases`).

### Verbessert
- Typisierte Datenmodelle (`EmailModel`, `MailAccount`), zentraler `ApiService` und sauberer MIME-Betreff-Decoder (`UTF-8`, `Windows-1252`, `Base64`).
- Bereinigte HTML-Vorschau ohne Steuerzeichen oder HTML-Entities.

### Behoben
- Einheitlicher `isRead`-Status inkl. SQLite-Cache-Update, ID-basierte Aktionen statt fehlerhafter Filter-Indizes.
- Dauerhaftes, kopierbares Fehler-Banner beim E-Mail-Versand sowie klare IMAP-Sync-Rückmeldungen.
- Android Gradle (`9.3.1`) und AGP (`9.1.1`) für aktuelle Flutter-Builds aktualisiert.
