# Rehber: HY300 (Amlogic t950s_be311)

[English](guide.en.md)

Bu belge tek bir cihazda, tek bir gecede yapılanların düzenlenmiş halidir. Her bölümde önce ne gözlemlendiği, sonra ne yapıldığı yazıyor. Denenip işe yaramayanlar da duruyor, çünkü aynı yollarda vakit kaybetmemen için en az çözümler kadar işe yararlar.

Komutlarda `$PROJ_IP` projektörün IP adresidir: `export PROJ_IP=192.168.x.x`.

## 1. Cihaz

| | |
|---|---|
| `ro.product.model` | `t950s_be311` |
| Platform | Amlogic `txhd2`, DroidLogic katmanı |
| Android | 13, `userdebug` derlemesi |
| RAM | 1 GB (`MemTotal` 980576 kB) |
| Panel | 1280×720 |
| Üretici özellikleri | `ro.jm.board.name=X10T`, `ro.jm.model.name=C201`, `persist.sys.wtv.brand=Jiumao` |
| ADB | Ağ üzerinden açık, `adb shell id` → `uid=0(root)` |
| Doğrulama | `ro.boot.veritymode=disabled`, `verifiedbootstate=orange`, `/system`, `/vendor`, `/product` overlayfs |

Son iki satır önemli: fabrika çıkışı sistemde doğrulama kapalı ve sistem bölümleri overlay üzerinden yazılabilir. Rehberdeki kalıcı değişiklikler bu sayede mümkün.

## 2. Bağlantı

Geliştirici seçeneklerini açmaya gerek kalmadı, ADB zaten açıktı:

```
adb connect $PROJ_IP:5555
adb devices          # "device" yazmalı
```

**macOS tuzağı:** `ping` çalışıyor ama `adb connect` "No route to host" diyorsa sorun projektörde değil. Terminal uygulamasının *Sistem Ayarları → Gizlilik ve Güvenlik → Yerel Ağ* izni yok ya da adb sunucusu bu izni kaybetmiş. İzni verip terminali yeniden başlat. Aynı hata saatler sonra tekrar çıkarsa `adb kill-server` yazıp yeniden bağlanmak yetiyor. (ADB servisi gerçekten kapalı olsaydı hata "Connection refused" olurdu.)

**scrcpy:** `scrcpy` projektörün ekranını bilgisayarda açar ve fare/klavyeyle yönetmeni sağlar. Kumandası olmayan biri için en rahat yol. `Cmd/Ctrl+H` ana ekran, `Cmd/Ctrl+B` geri. Şifre gibi metinleri buradan yazmak, `adb shell input text` kullanmaktan iyidir (kabuk geçmişine düşmez).

## 3. Kumandasız kontrol

USB klavye takılınca yön tuşları ve Enter çalışıyor, ama:

- Esc ve Home hiçbir şey yapmıyor, Android'in `Meta+Enter`, `Meta+H`, `Meta+Backspace` kısayolları da çalışmıyor.
- F tuşları üreticinin atadığı kısayollar (bu cihazda F10 Miracast'i açıyordu).
- Klavye US düzeninde görünüyor ve TV ayarlarında fiziksel klavye düzeni seçme ekranı yok (`android.settings.HARD_KEYBOARD_SETTINGS` çözümlenmiyor).

Çözüm, `/data` altına o klavyeye özel iki dosya yazmak. İkisi de yeniden başlatmada korunur:

```
adb shell dumpsys input | grep -B8 KeyLayoutFile | grep Identifier   # vendor ve product kimliği
scripts/30-keyboard.sh 046d 408a turkish
```

1. **Tuş düzeni** (`/data/system/devices/keylayout/Vendor_XXXX_Product_XXXX.kl`): `Generic.kl` kopyalanır, üç satır değişir: Esc → `BACK`, Home → `HOME`, F12 → `TV_INPUT`. Alıcıyı çıkarıp takınca devreye girer.
2. **Klavye dili** (`/data/system/input-manager-state.xml`): Android bu ayarı klavyenin ondalık üretici ve ürün numarasıyla saklar (`vendor:1133,product:16522` gibi). Dosyayı elle yazıp yeniden başlatınca Türkçe Q düzeni geldi.

Not: `HOME` tuşu §6'daki ana ekran değişikliği yapılana kadar üreticinin ana ekranına gider.

## 4. Parlaklık

**Belirti:** ana ekran parlak, YouTube ve HDMI görüntüsü belirgin şekilde sönük.

**İşe yaramayanlar:**

| Denenen | Sonuç |
|---|---|
| `settings put system screen_brightness 255` (ve 100) | Fark yok |
| `/sys/class/backlight/aml-bl/brightness` (24/255 okunuyor; 1, 64, 128 yazıldı) | Fark yok. LED buradan sürülmüyor |
| Gelişmiş ekran ayarlarında HDR10/HLG'yi elle kapatmak | Belirgin fark yok |
| DroidLogic hızlı ayar paneli (`ShortCutActivity`) | Uygulama üstünde açılmıyor |
| `persist.vendor.sys.aipq` | Zaten `false` |

Tam beyaz bir video da sönük çıktığı için sorun dinamik karartma değil, video katmanının işlenmesiydi. Amlogic'te menüler (OSD) ve video ayrı katmanlardır.

**İşe yarayan:** `/sys/class/amvecm/` altındaki düğümler.

| Düğüm | Etkilediği | Kullanılan değer |
|---|---|---|
| `contrast` | Yalnızca video katmanı (SmartTube, tabii; HDMI için aşağıya bak) | 450 |
| `contrast2` | Katmanlar birleştikten sonra, yani tarayıcı ve menüler dahil her şey | 100 |
| `brightness2` | Her şey | 45 |

Gözlemler:

- `contrast` −500'de görüntü karardı, 0 varsayılan, 250–700 arası giderek parladı. 500 üstünde beyazlarda az detay kaybı başladı.
- Tam beyaz ekranda kontrast farkı görülmez (beyaz zaten tavanda). Normal bir sahneyle dene.
- Tarayıcıda (WebView) oynayan video `contrast` ve `brightness`'tan **etkilenmedi**, çünkü video katmanını kullanmıyor. Onu yalnızca sonu `2` ile biten düğümler etkiledi.
- `contrast2=127` renkleri kırmızıya kaydırdı. 100'de sorun yoktu.
- `saturation_hue_post` (`"30 0"`) denendi, normal hali daha iyi bulundu.
- `gamma` ve `wb` düğümleri kullanım bilgisi vermedi, denenmedi. Karanlık içerik için asıl doğru araç muhtemelen gamma.

Bu ayarlar LED'in verdiği ışığı artırmaz, sinyali parlatır. Kazanç gerçek ama sınırlı.

**Kalıcılık:** `/sys` değerleri güç kesilince sıfırlanır. `/system/etc/init/` altına bir `init` kuralı eklendi (overlay sayesinde orijinal bölüme dokunmadan):

```
on property:sys.boot_completed=1
    write /sys/class/amvecm/contrast 450
    write /sys/class/amvecm/contrast2 100
    write /sys/class/amvecm/brightness2 45
```

```
scripts/40-picture.sh set 450 100 45       # dene
scripts/40-picture.sh persist 450 100 45   # açılışta da uygula
```

`dmesg` içinde kuralın açılışın 33. saniyesinde işlendiği görüldü.

**Doğrulanmadı:** bu ayarların HDMI girişindeki etkisi gerçek sinyalle test edilmedi.

## 5. Paket temizliği

Hiçbir şey silinmedi. `pm disable-user --user 0 <paket>` uygulamayı durdurur ve gizler, `pm enable <paket>` geri getirir.

Paketler `packages/` altında dört gruba ayrıldı:

| Grup | İçerik | Not |
|---|---|---|
| `core.txt` | Reklam oynatıcı, üretici mağazaları, fazla yetkili üretici servisleri, OTA | Kapatmak hiçbir şeyi bozmadı |
| `optional.txt` | Projektörde gereksiz ya da yerine başkası konan uygulamalar, Bluetooth | Kullandıklarını listeden çıkar |
| `google.txt` | Play Hizmetleri, GSF, Play Store | En büyük bellek kazancı, en büyük bedel |
| `launcher-chain.txt` | `com.jm.jmlauncher`, `com.htc.htclauncherhighenglishd08` | **Yalnızca §6'dan sonra** |

```
scripts/10-disable-packages.sh core optional
```

Dikkat edilecekler:

- **Geri açılan paket.** `com.overseas.store.appstore` kapatıldıktan sonra, kullanıcı müdahalesi olmadan yeniden etkin görüldü. O sırada kurulum/silme izni olan üretici servisleri hâlâ açıktı. Hangisinin yaptığı saptanmadı, ama onlar da kapatıldıktan sonra hiçbir paket geri açılmadı. Kapattıktan sonra yeniden başlat ve `pm list packages -d | wc -l` sayısını birkaç dakika sonra tekrar kontrol et.
- **Bluetooth.** `svc bluetooth disable` yalnızca bir sonraki açılışa kadar etkili, sistem her açılışta yeniden açıyor. Kalıcı kapatmak için `com.android.bluetooth` paketi devre dışı bırakıldı. Sistem bunu sorunsuz karşıladı. Bluetooth ses cihazı kullanıyorsan dokunma.
- **Otomatik yamuk düzeltme** (`com.softwinner.tcorrection`) iki süreçle yaklaşık 100 MB tutuyor ve boşta da işlemci kullanıyor. Cihaz sürekli yer değiştirdiği için açık bırakıldı.
- **Play Hizmetleri** kapatıldığında SmartTube ve tabii çalışmaya devam etti, uyarı çıkmadı. Play Store kullanılamaz, uygulamalar `adb install` ile kurulur.

Sonuç: stok paketlerden 37'si, artı denenip bırakılan bir launcher, toplam 38 kapalı paket.

## 6. Ana ekran ve HOME.JM

Rehberin en özgün kısmı bu.

**Belirtiler:**

- `com.jm.jmlauncher` kapatılınca cihaz açılış ekranında kaldı. `adb` çalışıyordu, `dumpsys activity` en üstte `com.android.tv.settings/.system.FallbackHome` gösteriyordu, `logcat` sürekli `User unlocked but no home` yazıyordu.
- Başka bir launcher kurup `cmd package set-home-activity` ile varsayılan yapmak işe yaramadı. Home tuşu yine eski ana ekrana gitti.
- Tek aday yeni launcher olduğunda bile açılış yine bekleme ekranında kaldı.

**Sebep:** `logcat`'te Home'a basıldığında başlatılan intent:

```
START u0 {act=android.intent.action.MAIN cat=[android.intent.category.HOME.JM] ...}
```

Üretici Android çerçevesini değiştirmiş: sistem ana ekranı standart `HOME` kategorisiyle değil, `android.intent.category.HOME.JM` ile arıyor. Stok sistemde bu kategoriyi yalnızca iki bileşen taşıyor:

```
adb shell cmd package query-activities --brief --components \
  -a android.intent.action.MAIN -c android.intent.category.HOME.JM
# com.jm.jmlauncher/.Launcher
# com.android.tv.settings/.system.FallbackHome
```

`JmLauncher.apk` 25 KB'lık bir aracı (kod dosyası 7 KB). Açılışta ve Home tuşunda devreye girip asıl ana ekranı (`com.htc.htclauncherhighenglishd08`) başlatıyor. Asıl ana ekran kapalıyken jmlauncher kendi ekranında ("Smart Projector") takılı kaldı.

**Çözüm:** temiz bir launcher'ın manifest'ine aynı kategoriyi eklemek.

```
export ANDROID_BUILD_TOOLS=~/Library/Android/sdk/build-tools/<sürüm>
scripts/20-patch-launcher.sh
scripts/10-disable-packages.sh launcher-chain
```

Betik F-Droid'deki [TV Launcher](https://f-droid.org/packages/com.tvlauncher/)'ı (GPL-3.0, ~1 MB) indirir, `apktool` ile açar, `HOME` kategorisinin yanına `HOME.JM` satırını ekler, yeniden paketleyip yerel debug anahtarıyla imzalar ve kurar. Sonrasında Home tuşu ve açılış doğrudan yeni launcher'a gidiyor.

Bedeli: imza değiştiği için F-Droid güncellemeleri bu kopyanın üstüne kurulamaz. Güncellemek için betiği yeniden çalıştır.

**Takılırsan:** ekran boş kalsa da adb çalışır.

```
adb shell am start -n com.tvlauncher/.MainActivity     # ana ekranı elle aç
scripts/11-enable-packages.sh launcher-chain            # eski zinciri geri getir
```

Kaba bellek karşılaştırması (`ps` RSS sütunu, paylaşılan belleği de sayar): eski zincir jmlauncher 66 MB + htclauncher 103 MB + indirme servisi 60 MB. TV Launcher tek süreç, 87–100 MB. Projectivy Launcher de denendi, kurulum ekranındayken 127 MB tutuyordu.

## 7. HDMI girişi

Stok ana ekrandaki HDMI kutucuğu bir uygulama değil, şu zinciri başlatan bir kısayoldu (kutucuğa basılırken `logcat`'ten okundu):

```
com.android.tv.action.VIEW_INPUTS → com.droidlogic.tv.settings/.TvSourceActivity
                                  → com.droidlogic.android.tv/com.android.tv.MainActivity
```

Stok ana ekran olmadan üç yol da çalıştı:

```
adb shell input keyevent 178       # KEYCODE_TV_INPUT, en pratiği
adb shell am start -a com.android.tv.action.VIEW_INPUTS -n com.droidlogic.tv.settings/.TvSourceActivity
adb shell am start -a android.intent.action.VIEW \
  -d "content://android.media.tv/passthrough/com.droidlogic.tvinput%2F.services.Hdmi1InputService%2FHW5" \
  -n com.droidlogic.android.tv/com.android.tv.MainActivity
```

§3'teki tuş düzeni F12'yi `TV_INPUT` yapıyor. `shell/aliases.zsh` içindeki `hdmi` komutu da aynı tuşu gönderir. `com.droidlogic.tvinput`, `com.droidlogic.tv.settings` ve `com.droidlogic.android.tv` paketlerine dokunma, HDMI bunlara bağlı.

Test "sinyal yok" ekranıyla yapıldı, gerçek kaynakla değil.

## 8. Uygulamalar

- **SmartTube** (resmi YouTube yerine): GitHub sürümünden `adb install` ile. Ayarlar: 720p (panel zaten 720p), müzik ve ambiyans için 30 fps, VP9, AV1 kapalı, video arabelleği düşük, kart önizlemeleri kapalı. Play Hizmetleri olmadan çalışıyor.
- **TV Bro** (tarayıcı): GitHub sürümlerindeki `generic-geckoExcluded` dosyası. Sistem WebView'ını kullandığı için hafif (4 MB). GeckoView'lı sürümler bu cihaz için ağır.
- 1 GB RAM'de tarayıcıdan video izlemek cihazın yapabildiği en ağır iş. Videoyu tam ekran yap, kalite seçilebiliyorsa 720p seç.

Diğer küçük ayarlar:

```
adb shell settings put global window_animation_scale 0.5
adb shell settings put global transition_animation_scale 0.5
adb shell settings put global animator_duration_scale 0.5
```

## 9. Açılış görselleri

Açılışta iki ayrı katman var ve ikisi farklı yerlerde duruyor.

### Açılış animasyonu

`/product/media/bootanimation.zip`. `desc.txt` içeriği `1280 720 10`, kareler JPEG. Overlay üzerinden değiştirildi, orijinal altta duruyor.

```
cd scripts
python3 60-bootanimation.py /tmp/bootanimation.zip
./62-install-boot-assets.sh animation /tmp/bootanimation.zip
```

Zip girdileri sıkıştırılmamış (stored) olmalı. Betik bunu kendisi yapar.

Not: cihaza yüklenen ilk sürümde arka plan ilk karelerde yavaşça beliriyordu. Depodaki sürüm, sabit logodan geçişte kararma olmasın diye arka planı baştan tam parlak çiziyor. Bu küçük fark cihazda ayrıca denenmedi.

### Önyükleyici logosu

Android'den önce görünen sabit resim. u-boot ortamından (`strings /dev/block/by-name/env`):

```
load_bmp_logo_base=if rdext4pic ${board_logo_part} $loadaddr; then bmp display $logoLoadAddr;
                   else if imgread pic logo bootup $loadaddr; then bmp display $bootup_offset; fi; fi;
board_logo_part=odm_ext
ext4LogoPath=/logo_files/bootup.bmp
ext4LogoSz=1c2048
```

Yani logo önce `odm_ext` bölümündeki sıradan bir dosyadan okunuyor, olmazsa `logo` bölümündeki Amlogic kaynak paketine (`AML_RES!`) dönülüyor. İki okuma da başarısız olursa betik logo göstermeden devam ediyor.

Dikkat edilecek üç şey:

1. **Boyut sabit.** `ext4LogoSz` = 1.843.272 bayt. Yeni dosya aynı boyutta ve aynı BMP biçiminde olmalı (bu cihazda 1280×720, 16 bit RGB565, alttan yukarı, 70 baytlık başlık).
2. **Overlay'e yazmak işe yaramaz.** `/mnt/vendor/odm_ext` Android'de overlay ile bağlı. u-boot alttaki gerçek ext4 bölümünü okur. Dosya gerçek bölüme, aynı boyutta ve yerinde (`dd conv=notrunc`) yazıldı.
3. **Önce kendi u-boot ortamına bak.** Başka bir yazılım sürümünde betik farklıysa (logo hatasında duruyorsa) risk de farklıdır.

```
cd scripts
./62-install-boot-assets.sh fetch-logo /tmp/bootup-orig.bmp   # orijinali bilgisayara al (yedek)
python3 61-bootlogo.py /tmp/bootup-orig.bmp /tmp/bootup-new.bmp
# /tmp/bootup-new.bmp ile .preview.png aynı görünmeli
./62-install-boot-assets.sh logo /tmp/bootup-new.bmp
```

`61-bootlogo.py` orijinalin başlığını bayt bayt korur, yalnızca pikselleri değiştirir. Kurulum betiği boyut ya da başlık farklıysa yazmadan durur ve yazdıktan sonra parmak izini karşılaştırır. `logo` bölümüne hiç dokunulmadı.

Tasarım: sabit logoda yıldızlar, köşe çerçeveleri ve bekleyen bir imleç var. Animasyon aynı gökyüzüyle devralıp yazıyı harf harf yazıyor. Yazıyı değiştirmek için `scripts/pixelart.py` içindeki `BRAND` ve `GLYPHS`'i düzenle.

## 10. Ölçümler

Aşağıdaki rakamlar farklı koşullarda alındı, birebir karşılaştırma değildir.

| An | Koşul | `MemAvailable` | Kullanılan takas |
|---|---|---|---|
| Başlangıç | YouTube oynarken | 227 MB | 308 MB / 605 MB |
| İlk temizlikten sonra (9 paket) | Ana ekranda, SmartTube arka planda | 379 MB | 250 MB |
| Sonda (36 paket) | Açılıştan 1 dk sonra, boşta | 362 MB | 93 MB |

Adil bir "önce/sonra" için son durumda, video oynarken ve en az on dakika kullanımdan sonra ölçüm alınmalı. Bu yapılmadı.

Diğer gözlemler: Android açılışı (`sys.boot_completed`) yaklaşık 33 saniye. Öznel değerlendirme: menüler ve açılış belirgin şekilde hızlandı.

Temizlik sonrası 5 dakikalık boşta ağ gözlemi (`scripts/50-monitor.sh`):

- Dinleyen tek TCP portu 5555 (`adbd`). Diğerleri mDNS ve DHCP.
- Kurulan bağlantıların tamamı Google'a ait görünen adreslere: `com.google.android.gms`, `com.android.vending`, `com.android.remoteprovisioner`.
- Tek DNS sorgusu: `play.googleapis.com`.

Temizlik öncesi aynı ölçüm alınmadı, yani elimizde ağ açısından bir "önce" tablosu yok.

## 11. Geri alma

| Değişiklik | Geri alma |
|---|---|
| Kapatılan paketler | `scripts/11-enable-packages.sh all` |
| Ana ekran | `11-enable-packages.sh launcher-chain`, sonra `adb uninstall com.tvlauncher` |
| Tuş düzeni | `adb shell rm /data/system/devices/keylayout/Vendor_*.kl` |
| Klavye dili | `adb shell rm /data/system/input-manager-state.xml`, yeniden başlat |
| Görüntü kuralı | `scripts/40-picture.sh unpersist` |
| Animasyon ölçeği | Üç ayarı `1` yap |
| Açılış animasyonu | `scripts/62-install-boot-assets.sh restore-animation` |
| Önyükleyici logosu | `scripts/62-install-boot-assets.sh restore-logo` |

Yedekler cihazda `/data/local/` altında (`bootanimation-orijinal.zip`, `bootup-orijinal.bmp`, `logo-orijinal.img`). Fabrika ayarlarına dönüş bunları siler, orijinal logonun bir kopyasını bilgisayarında tut.

## 12. Yapılmayanlar ve bilinmeyenler

- HDMI girişinde gerçek sinyalle kontrast ve F12 testi.
- `gamma` ve beyaz dengesi ayarları.
- Uzun süreli ağ gözlemi ve temizlik öncesi karşılaştırma.
- Üretici sistem uygulamalarının kod düzeyinde incelenmesi ([bulgular](bulgular.md)).
- Linux ya da özel ROM. Bulunan HY300 projelerinin hepsi Allwinner H713 varyantı için. Bu Amlogic varyantı için hazır bir şey bulunamadı.
