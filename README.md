# Autoclicker (macOS 27)

Minimale SwiftUI-App: klickt wiederholt mit der linken Maustaste an der aktuellen Mausposition.
Keine externen Abhängigkeiten.

## Bauen

1. `Autoclicker.xcodeproj` in Xcode öffnen und das Schema **Autoclicker** wählen.
2. Mit ⌘R starten (oder ⌘B zum Bauen). Deployment-Target: macOS 27.3.

Die App-Sandbox ist für dieses Target bewusst **deaktiviert** (`ENABLE_APP_SANDBOX = NO`),
da sandboxed Apps keine Klicks an andere Programme senden können.

## Berechtigung (einmalig)

Zum Senden von Klicks verlangt macOS die Bedienungshilfen-Berechtigung:

1. In der App „Einstellungen öffnen“ wählen (oder manuell *Systemeinstellungen › Datenschutz & Sicherheit › Bedienungshilfen*).
2. **Autoclicker** dort selbst aktivieren (bei Start aus Xcode ggf. Xcode bzw. die gebaute App).
3. Zurück zur App wechseln; der Hinweis verschwindet.

Die App ändert keine Systemeinstellungen selbst. Ohne Berechtigung startet sie nicht.

## Bedienung

- **Intervall** in Sekunden eingeben (Minimum 0,05 s).
- **Start**: 3 Sekunden Wartezeit zum Positionieren der Maus, danach wird an der jeweils aktuellen Mausposition geklickt.
- **Stopp**: Schaltfläche „Stopp“ oder global **⌃⌥⌘S** (funktioniert in jeder App).
- Fenster schließen oder App beenden (⌘Q) stoppt das Klicken immer.
- Wird die Berechtigung während des Laufs entzogen, stoppt die App.

Start wird verweigert, falls die Stopp-Tastenkombination nicht registriert werden konnte.
