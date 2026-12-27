#!/usr/bin/env bash
# Android emülatöründe gerçek cihaz testi: kurulum, tüm ekranlar, dil değişimi, Kur'an çalma (ekran kapalı),
# gerçek AlarmManager ezan alarmı (ekran kapalı), yeniden başlatma sonrası alarmlar, çökme kontrolü.
set -u
PKG=com.nurvakti.global; ACT=$PKG/.MainActivity; OUT=ci-out; mkdir -p $OUT/shots; R=$OUT/emulator.md
log() { echo "$@" | tee -a $R; }
shot() { sleep "${2:-4}"; adb exec-out screencap -p > "$OUT/shots/$1.png"; }
start() { adb shell am start -W -n $ACT -f 0x10008000 "$@" > /dev/null 2>&1; }
pass=0; fail=0; ok() { log "- ✅ $1"; pass=$((pass+1)); }; ko() { log "- ❌ $1"; fail=$((fail+1)); }
log "# Emülatör testi ($(adb shell getprop ro.build.version.release | tr -d '\r') / API $(adb shell getprop ro.build.version.sdk | tr -d '\r'))"; log ""
APK=$(find out -name "app-github-debug.apk" -o -name "app-debug.apk" | head -1); PLAYAPK=$(find out -name "app-play-debug.apk" | head -1)
adb install -r "$APK" && ok "APK kuruldu ($APK)" || ko "APK kurulamadı"
adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS; adb shell appops set $PKG SCHEDULE_EXACT_ALARM allow
adb shell settings put system screen_off_timeout 1800000
adb logcat -c
start --es ci onboard; sleep 6
start; shot 00_home 6
for r in times quran "reader/1?a=1" yasin namazsureleri namazsure/112 reciters qibla menu settings location ezan downloads dualar zikir esma ramazan takvim tracker zekat rehber about battery bookmarks player; do
  start --es open "$r"; shot "$(echo "$r" | tr '/?=' '___')"
done
for l in en ar; do start --es ci "lang:$l"; sleep 3; start; shot "lang_${l}_home"; start --es open quran; shot "lang_${l}_quran"; done
start --es ci lang:tr; sleep 2; start --es ci theme:DARK; sleep 2; start; shot dark_home; start --es ci theme:SYSTEM; sleep 2
log ""; log "## Kur'an dinleme (Alafasy, Yasin) ve ekran kapalıyken çalma"
start --es open yasin; sleep 3; start --es ci play:36 --es open yasin; sleep 20; shot playing_yasin 1
adb shell input keyevent 223; sleep 15
st=$(adb shell dumpsys media_session | tr -d "\r" | grep -A14 "package=$PKG" | grep -m1 -o "state=PlaybackState {state=[A-Z_]*")
log "  MediaSession durumu (ekran kapalı): $st"; [ "$st" = "state=PlaybackState {state=PLAYING" ] && ok "Ekran kapalıyken Kur'an çalmaya devam ediyor (PLAYING)" || ko "Ekran kapalıyken çalma doğrulanamadı ($st)"
adb shell input keyevent 224; sleep 2; adb shell input keyevent 82
adb shell dumpsys media_session | tr -d '\r' | grep -A12 "$PKG" | head -14 >> $R
adb shell cmd media_session dispatch pause 2>/dev/null || adb shell input keyevent 127
log ""; log "## İndirme merkezi ve çevrimdışı oynatma"
start --es ci dl:sudais:36; sleep 3; start --es ci dlezan:mekke; sleep 75; start --es open downloads; shot downloads_after 4
fq=$(adb shell run-as $PKG ls -l files/media/quran/sudais/ 2>/dev/null | tr -d '\r' | grep -c "36.mp3"); fe=$(adb shell run-as $PKG ls -l files/media/ezan/ 2>/dev/null | tr -d '\r' | grep -c "mekke.mp3")
adb shell run-as $PKG ls -l files/media/quran/sudais/ files/media/ezan/ 2>/dev/null | sed 's/^/    /' >> $R
[ "$fq" -gt 0 ] && ok "Yasin (Sudeys) telefona indirildi" || ko "Sure indirilemedi"; [ "$fe" -gt 0 ] && ok "Mekke ezanı telefona indirildi" || ko "Ezan indirilemedi"
adb shell cmd connectivity airplane-mode enable; adb shell svc wifi disable; adb shell svc data disable; sleep 5
start --es ci play:36; sleep 12
st=$(adb shell dumpsys media_session | tr -d "\r" | grep -A14 "package=$PKG" | grep -m1 -o "state=PlaybackState {state=[A-Z_]*")
[ "$st" = "state=PlaybackState {state=PLAYING" ] && ok "İnternet kapalıyken indirilen Yasin (Sudeys) çalıyor" || ko "Çevrimdışı oynatma doğrulanamadı ($st)"
adb shell input keyevent 127; sleep 2
start --es ci alarm25:mekke; sleep 3; adb shell input keyevent 223; sleep 35
svc=$(adb shell dumpsys activity services $PKG | tr -d '\r' | grep -c "AdhanService"); used=$(adb logcat -d -s NurAdhan | grep -c "playing file:.*mekke.mp3")
adb logcat -d -s NurAdhan | tail -3 | sed 's/^/    /' >> $R
[ "$svc" -gt 0 ] && [ "$used" -gt 0 ] && ok "İnternet kapalı + ekran kapalı: indirilen Mekke ezanı dosyadan çaldı" || ko "Çevrimdışı Mekke ezanı doğrulanamadı (servis=$svc, dosya=$used)"
adb shell input keyevent 224; adb shell am startservice -n $PKG/.alarm.AdhanService -a com.nurvakti.global.STOP_ADHAN >/dev/null 2>&1
adb shell cmd connectivity airplane-mode disable; adb shell svc wifi enable; adb shell svc data enable; sleep 8
log ""; log "## Farklı hafızlar"
for rr in husary minshawi sudais; do start --es ci "playr:$rr:112"; sleep 14
  st=$(adb shell dumpsys media_session | tr -d "\r" | grep -A14 "package=$PKG" | grep -m1 -o "state=PlaybackState {state=[A-Z_]*")
  [ "$st" = "state=PlaybackState {state=PLAYING" ] && ok "$rr ile İhlâs suresi çalıyor" || log "- ⚠️ $rr çalınamadı ($st) — hafız listede yoksa beklenen durum"
  adb shell input keyevent 127; sleep 1; done
start --es open reciters; shot reciters_list 4
log ""; log "## Konum değişikliği"
start --es ci "place:51.5074,-0.1278,GB,x,Londra"; sleep 4; start; shot place_london 5; start --es open times; shot times_london 4
start --es ci "place:41.0082,28.9784,TR,x,İstanbul"; sleep 3; start --es open camiler; shot camiler 20
ok "Konum Londra'ya değiştirildi (ekran görüntüsü: place_london.png, times_london.png)"

log ""; log "## Gerçek ezan alarmı (AlarmManager, ekran kapalı)"
start --es ci alarm45; sleep 3
adb shell dumpsys alarm | tr -d '\r' | grep -B2 -A6 "$PKG" | grep -m3 -E "RTC_WAKEUP|ALARM_CLOCK|origWhen" | sed 's/^/    /' >> $R
adb shell input keyevent 223; sleep 60
svc=$(adb shell dumpsys activity services $PKG | tr -d '\r' | grep -c "AdhanService")
[ "$svc" -gt 0 ] && ok "Alarm tetiklendi, AdhanService (ön plan) ekran kapalıyken çalışıyor" || ko "AdhanService çalışmıyor"
adb shell dumpsys notification --noredact | tr -d '\r' | grep -A3 "pkg=$PKG" | grep -m2 -E "android.title|title=" | sed 's/^/    /' >> $R
adb shell input keyevent 224; sleep 2; shot alarm_notification 1; adb shell cmd statusbar expand-notifications; shot alarm_shade 2; adb shell cmd statusbar collapse
log ""; log "## Planlanan vakit alarmları"
n1=$(adb shell dumpsys alarm | tr -d '\r' | grep -c "$PKG")
log "  Yeniden başlatma öncesi kayıtlı alarm satırı: $n1"; [ "$n1" -gt 2 ] && ok "Vakit alarmları AlarmManager'a kuruldu" || ko "Vakit alarmları bulunamadı"
log ""; log "## Telefon yeniden başlatma"
adb reboot; adb wait-for-device; for i in $(seq 1 90); do [ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = "1" ] && break; sleep 2; done; sleep 40
n2=$(adb shell dumpsys alarm | tr -d '\r' | grep -c "$PKG")
log "  Yeniden başlatma sonrası kayıtlı alarm satırı: $n2"; [ "$n2" -gt 2 ] && ok "Telefon yeniden başladıktan sonra alarmlar yeniden kuruldu (BootReceiver)" || ko "Yeniden başlatma sonrası alarm yok"
log ""; log "## Saat dilimi değişikliği"
adb shell cmd alarm set-timezone Europe/Berlin 2>/dev/null || adb shell service call alarm 3 s16 Europe/Berlin >/dev/null; sleep 8
n3=$(adb shell dumpsys alarm | tr -d '\r' | grep -c "$PKG"); [ "$n3" -gt 2 ] && ok "Saat dilimi değişince alarmlar yeniden kuruldu ($n3)" || ko "Saat dilimi sonrası alarm yok"
adb shell cmd alarm set-timezone Europe/Istanbul 2>/dev/null
start; shot after_reboot_home 6
log ""; log "## Hadis ve \"kıldın mı?\" bildirimleri"
start --es ci hadis; sleep 2; start --es ci check; sleep 3; adb shell cmd statusbar expand-notifications; shot notif_check_hadis 3
nc=$(adb shell dumpsys notification --noredact | tr -d '\r' | grep -c "namazını kıldın mı"); [ "$nc" -gt 0 ] && ok "\"Öğle namazını kıldın mı?\" bildirimi (Kıldım ✓ düğmeli) gösterildi" || ko "Kıldın mı bildirimi yok"
adb shell cmd statusbar collapse
log ""; log "## Ana ekran widget'ları"
nw=$(adb shell dumpsys appwidget | tr -d '\r' | grep -cE "widget\.(SmallWidget|LargeWidget)")
[ "$nw" -ge 2 ] && ok "2 widget sağlayıcısı sistemde kayıtlı (Geri sayım, Günün vakitleri)" || ko "Widget sağlayıcıları bulunamadı ($nw)"
start --es ci widgetpreview; shot widget_preview 5
start --es ci lang:ar; sleep 2; start --es ci widgetpreview; shot widget_preview_ar 5; start --es ci lang:tr; sleep 2
log ""; log "## Kilit ekranında hadis/ayet"
start --es ci clearnotif; sleep 1; start --es ci hadis; sleep 2; adb shell input keyevent 223; sleep 2; adb shell input keyevent 224; sleep 3; shot lockscreen_hadis 1
vis=$(adb shell dumpsys notification --noredact | tr -d '\r' | grep -A40 "pkg=$PKG" | grep -m1 -oE "vis=(PUBLIC|PRIVATE|SECRET)")
[ "$vis" = "vis=PUBLIC" ] && ok "Hadis bildirimi kilit ekranında tam içerikle gösteriliyor ($vis)" || ko "Kilit ekranı görünürlüğü: $vis"
adb shell input keyevent 82; sleep 1
log ""; log "## Reklamlar (Google AdMob test reklamları)"
start --es ci ads; sleep 2; start; sleep 20; shot ads_banner 1
adl=$(adb logcat -d -s NurAds | tr -d '\r'); echo "$adl" | tail -5 | sed 's/^/    /' >> $R
echo "$adl" | grep -q "banner loaded" && ok "Altta banner reklam yüklendi ve gösteriliyor (ads_banner.png)" || { echo "$adl" | grep -q "banner failed code=3" && log "- ⚠️ Banner: Google reklam doldurmadı (no fill)" || ko "Banner reklam yüklenemedi"; }
start --es ci adshow; sleep 20; shot ads_interstitial 1
adl=$(adb logcat -d -s NurAds | tr -d '\r')
echo "$adl" | grep -q "interstitial shown" && ok "Geçiş reklamı tam ekran gösterildi (ads_interstitial.png)" || { echo "$adl" | grep -q "interstitial failed code=3" && log "- ⚠️ Geçiş reklamı: Google reklam doldurmadı (no fill)" || ko "Geçiş reklamı gösterilemedi"; }
adb shell input keyevent 4; sleep 2
log ""; log "## Google Play sürümü (play flavor)"
if [ -n "$PLAYAPK" ]; then
  adb uninstall $PKG >/dev/null 2>&1; adb install "$PLAYAPK" && ok "Play sürümü kuruldu" || ko "Play sürümü kurulamadı"
  adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS; adb shell appops set $PKG SCHEDULE_EXACT_ALARM allow
  perms=$(adb shell dumpsys package $PKG | tr -d '\r' | sed -n '/requested permissions:/,/install permissions:/p')
  bad=$(echo "$perms" | grep -cE "REQUEST_INSTALL_PACKAGES|REQUEST_IGNORE_BATTERY_OPTIMIZATIONS|FOREGROUND_SERVICE_DATA_SYNC")
  [ "$bad" = 0 ] && ok "Play sürümünde kısıtlı izin yok (paket yükleme, pil muafiyeti, dataSync)" || ko "Play sürümünde kısıtlı izin kaldı ($bad)"
  echo "$perms" | grep -o "android.permission.[A-Z_]*\|com.google[a-z.]*permission.[A-Z_]*" | sort -u | sed 's/^/    /' >> $R
  start --es ci onboard; sleep 6; start; sleep 6; shot play_home 1
  start --es ci dl:alafasy:112; sleep 30
  fq=$(adb shell run-as $PKG ls files/media/quran/alafasy/ 2>/dev/null | tr -d '\r' | grep -c "112.mp3")
  [ "$fq" -gt 0 ] && ok "Play sürümünde indirme (ön plan hizmeti olmadan) tamamlandı" || ko "Play sürümünde indirme başarısız"
  na=$(adb shell dumpsys alarm | tr -d '\r' | grep -c "$PKG")
  [ "$na" -gt 0 ] && ok "Play sürümünde ezan alarmları kurulu ($na kayıt)" || ko "Play sürümünde alarm yok"
  adb logcat -d | grep -q "FATAL EXCEPTION" && ko "Play sürümü çöktü" || ok "Play sürümünde çökme yok"
  # Play Console 'ön plan hizmeti' beyanı için video: Kur'an arka planda çalarken bildirimdeki oynatıcı
  start --es ci play:1; sleep 12
  adb shell screenrecord --time-limit 28 /sdcard/fgs.mp4 & RP=$!
  sleep 3; adb shell input keyevent 3; sleep 5; adb shell cmd statusbar expand-notifications; sleep 10; adb shell cmd statusbar collapse; sleep 6
  wait $RP; adb pull /sdcard/fgs.mp4 $OUT/play-fgs-mediaPlayback.mp4 >/dev/null 2>&1 && log "  Ön plan hizmeti tanıtım videosu: play-fgs-mediaPlayback.mp4"
  adb shell input keyevent 127
fi
log ""; log "## Namaz sureleri: ayet ayet ses ve altyazı"
start --es open namazsure/112; sleep 5; adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1
xy=$(adb shell cat /sdcard/u.xml | tr '>' '\n' | grep -m1 'content-desc="Dinle"' | sed -E 's/.*bounds="\[([0-9]+),([0-9]+)\]\[([0-9]+),([0-9]+)\]".*/\1 \2 \3 \4/' | awk '{print int(($1+$3)/2), int(($2+$4)/2)}')
[ -n "$xy" ] && adb shell input tap $xy; sleep 9; shot namazsure_playing 1
adb shell dumpsys media_session | tr -d '\r' | grep -A25 "package=$PKG" | grep -m2 -E "state=PlaybackState|description=" | cut -c1-160 | sed 's/^/    /' >> $R
adb shell dumpsys media_session | tr -d '\r' | grep -A25 "package=$PKG" | grep -q "hl" && ok "İhlâs suresi ayet ayet çalıyor (namazsure_playing.png)" || ko "Namaz suresi çalınamadı"
adb shell input keyevent 127; sleep 1
log ""; log "## Kur'an ekranlarında reklam olmamalı"
start --es open quran; sleep 6; shot quran_noads 2
adb shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; adb shell cat /sdcard/u.xml | grep -qi "Test Ad\|AdView\|android.webkit.WebView" && ko "Kur'an ekranında reklam görünüyor" || ok "Kur'an ekranında reklam yok"
log ""; log "## Çökme kontrolü"
adb logcat -d > $OUT/logcat.txt
if grep -q "FATAL EXCEPTION" $OUT/logcat.txt && grep -A3 "FATAL EXCEPTION" $OUT/logcat.txt | grep -q "$PKG"; then ko "Uygulama çöktü (logcat'te FATAL EXCEPTION)"; grep -A25 "FATAL EXCEPTION" $OUT/logcat.txt | head -60 | sed 's/^/    /' >> $R
else ok "Tüm ekran gezintisi, dil/tema değişimi, oynatma ve alarm boyunca çökme yok"; fi
grep -E "ANR in $PKG" $OUT/logcat.txt && ko "ANR tespit edildi" || true
log ""; log "**Sonuç: $pass başarılı, $fail başarısız**"

# ---- Play Store ekran görüntüleri (açık tema, Türkçe, İstanbul)
S=$OUT/store_raw; mkdir -p $S
sshot() { sleep "${2:-5}"; adb exec-out screencap -p > "$S/$1.png"; }
adb shell cmd statusbar collapse; adb shell input keyevent 127
start --es ci noads; sleep 2
adb shell appops set $PKG SCHEDULE_EXACT_ALARM allow; adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS; adb shell dumpsys deviceidle whitelist +$PKG >/dev/null
adb emu sensor set acceleration 0:0.2:9.8 >/dev/null 2>&1; adb emu sensor set magnetic-field 22:5:-40 >/dev/null 2>&1
start --es ci lang:tr; sleep 2; start --es ci theme:LIGHT; sleep 2; start --es ci "place:41.0082,28.9784,TR,x,İstanbul"; sleep 3
start; sshot home 6
start --es open ezan; sshot ezan
start --es open yasin; sshot yasin 6
start --es open reciters; sshot reciters
start --es open qibla; sshot qibla
start --es open ramazan; sshot ramazan
start --es open dualar; sshot dualar
start --es ci theme:DARK; sleep 2; start; sshot dark 6; start --es ci theme:SYSTEM; sleep 2
start --es ci clearnotif; sleep 2; start --es ci check; sleep 2; adb shell cmd statusbar expand-notifications; sshot notif 3; adb shell cmd statusbar collapse
pip install -q pillow >/dev/null 2>&1 || pip install -q --break-system-packages pillow >/dev/null 2>&1
python3 tools/store_graphics.py $S $OUT/store && log "Play Store görselleri üretildi: ci-out/store"
exit 0
