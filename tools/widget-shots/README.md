# Widget screenshots and overflow check (Paparazzi)

Renders the v2 widgets (`android/app/src/main/kotlin/com/kulmis/salaad/widget/v2`) with the real
Android layout engine (layoutlib), no phone needed: every widget × 10 home-screen sizes (1x1 … 4x4,
5x2), plus the "no location yet" state. The test **fails** if any text is cut, ellipsised, wrapped or
taller than its box.

Needs JDK 17 and an Android SDK (platform 35). Then:

```
cd tools/widget-shots
echo "sdk.dir=/path/to/Android/Sdk" > local.properties
./gradlew recordPaparazziDebug -Dshots.locale=ar -Dshots.theme=light -Dshots.fontScale=2.0
```

- `shots.locale`: en, ar, so, am, om · `shots.theme`: dark, light · `shots.fontScale`: 1.0, 1.3, 2.0
- Images: `src/test/snapshots/images/` · problems: `build/w2-problems-*.txt`
- `./matrix.sh "en dark 1.0" "so dark 2.0" …` runs several; `python3 sheet.py "<glob>" out.png` makes a contact sheet.
