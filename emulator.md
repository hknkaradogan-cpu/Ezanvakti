# Emülatör testi (14 / API 34)

- ✅ APK kuruldu (out/github/debug/app-github-debug.apk)

## Kur'an dinleme (Alafasy, Yasin) ve ekran kapalıyken çalma
  MediaSession durumu (ekran kapalı): state=PlaybackState {state=PLAYING
- ✅ Ekran kapalıyken Kur'an çalmaya devam ediyor (PLAYING)
  Media button session is com.nurvakti.global/androidx.media3.session.id. (userId=0)
  Sessions Stack - have 8 sessions:
    androidx.media3.session.id. com.nurvakti.global/androidx.media3.session.id. (userId=0)
      ownerPid=2467, ownerUid=10192, userId=0
      package=com.nurvakti.global
      launchIntent=PendingIntent{e6c5723: PendingIntentRecord{57c1e89 com.nurvakti.global startActivity (allowlist: 10888e2:+30s0ms/0/NOTIFICATION_SERVICE/NotificationManagerService)}}
      mediaButtonReceiver=null
      active=true
      flags=7
      rating type=0
      controllers: 8
      state=PlaybackState {state=PLAYING(3), position=36173, buffered position=130638, speed=1.0, updated=243183, actions=7339995, custom actions=[], active item id=0, error=null}
      audioAttrs=AudioAttributes: usage=USAGE_MEDIA content=CONTENT_TYPE_MUSIC flags=0x800 tags= bundle=null
      volumeType=LOCAL, controlType=ABSOLUTE, max=0, current=0, volumeControlId=null

## İndirme merkezi ve çevrimdışı oynatma
    files/media/ezan:
    total 2164
    -rw------- 1 u0_a192 u0_a192 2208716 2026-12-28 07:08 mekke.mp3
    
    files/media/quran/sudais:
    total 12428
    -rw------- 1 u0_a192 u0_a192 12718649 2026-12-28 07:08 36.mp3
- ✅ Yasin (Sudeys) telefona indirildi
- ✅ Mekke ezanı telefona indirildi
- ✅ İnternet kapalıyken indirilen Yasin (Sudeys) çalıyor
    --------- beginning of main
    12-28 07:10:41.187  2467  2467 I NurAdhan: playing file:///data/user/0/com.nurvakti.global/files/media/ezan/mekke.mp3
- ✅ İnternet kapalı + ekran kapalı: indirilen Mekke ezanı dosyadan çaldı

## Farklı hafızlar
- ✅ husary ile İhlâs suresi çalıyor
- ✅ minshawi ile İhlâs suresi çalıyor
- ✅ sudais ile İhlâs suresi çalıyor

## Konum değişikliği
- ✅ Konum Londra'ya değiştirildi (ekran görüntüsü: place_london.png, times_london.png)

## Gerçek ezan alarmı (AlarmManager, ekran kapalı)
        RTC_WAKEUP #6: Alarm{19f7d38 type 0 origWhen 1798441996991 whenElapsed 527451 com.nurvakti.global}
          type=RTC_WAKEUP origWhen=2026-12-28 07:13:16.991 window=0 exactAllowReason=permission repeatInterval=0 count=0 flags=0x3
        ELAPSED_WAKEUP #7: Alarm{41b2d4d type 2 origWhen 567220 whenElapsed 567220 android}
- ✅ Alarm tetiklendi, AdhanService (ön plan) ekran kapalıyken çalışıyor

## Planlanan vakit alarmları
  Yeniden başlatma öncesi kayıtlı alarm satırı: 119
- ✅ Vakit alarmları AlarmManager'a kuruldu

## Telefon yeniden başlatma
  Yeniden başlatma sonrası kayıtlı alarm satırı: 87
- ✅ Telefon yeniden başladıktan sonra alarmlar yeniden kuruldu (BootReceiver)

## Saat dilimi değişikliği
- ✅ Saat dilimi değişince alarmlar yeniden kuruldu (97)

## Hadis ve "kıldın mı?" bildirimleri
- ✅ "Öğle namazını kıldın mı?" bildirimi (Kıldım ✓ düğmeli) gösterildi

## Ana ekran widget'ları
- ✅ 2 widget sağlayıcısı sistemde kayıtlı (Geri sayım, Günün vakitleri)

## Kilit ekranında hadis/ayet
- ✅ Hadis bildirimi kilit ekranında tam içerikle gösteriliyor (vis=PUBLIC)

## Google Play sürümü (play flavor)
- ✅ Play sürümü kuruldu
- ✅ Play sürümünde kısıtlı izin yok (paket yükleme, pil muafiyeti, dataSync)
    android.permission.ACCESS_COARSE_LOCATION
    android.permission.ACCESS_FINE_LOCATION
    android.permission.ACCESS_NETWORK_STATE
    android.permission.FOREGROUND_SERVICE
    android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK
    android.permission.INTERNET
    android.permission.POST_NOTIFICATIONS
    android.permission.RECEIVE_BOOT_COMPLETED
    android.permission.SCHEDULE_EXACT_ALARM
    android.permission.VIBRATE
    android.permission.WAKE_LOCK
- ✅ Play sürümünde indirme (ön plan hizmeti olmadan) tamamlandı
- ✅ Play sürümünde ezan alarmları kurulu (115 kayıt)
- ✅ Play sürümünde çökme yok
  Ön plan hizmeti tanıtım videosu: play-fgs-mediaPlayback.mp4

## Namaz sureleri: ayet ayet ses ve altyazı
          state=PlaybackState {state=PLAYING(3), position=11, buffered position=2768, speed=1.0, updated=216047, actions=7340027, custom actions=[], active item id=
          metadata: size=14, description=İhlâs Suresi · 3. ayet, Abdurrahman es-Südeys, Namaz sureleri
- ✅ İhlâs suresi ayet ayet çalıyor (namazsure_playing.png)

## Uygulamada reklam olmamalı
- ✅ Reklam kimliği izni ve reklam SDK izinleri yok

## Çökme kontrolü
- ✅ Tüm ekran gezintisi, dil/tema değişimi, oynatma ve alarm boyunca çökme yok

**Sonuç: 25 başarılı, 0 başarısız**
Play Store görselleri üretildi: ci-out/store
