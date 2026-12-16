# HY300 (Amlogic t950s) temizlik ve ayar rehberi

[English](README.en.md)

Ucuz "HY300" projektörlerin Amlogic çipli bir varyantını (`t950s_be311`, Android 13) kumandasız, sadece ADB ile kullanılır hale getirme notları: parlaklık düzeltmesi, gömülü reklam ve üretici yazılımlarının devre dışı bırakılması, üreticinin kilitlediği ana ekranın değiştirilmesi ve açılış görsellerinin özelleştirilmesi.

![Açılış animasyonundan bir kare](assets/boot-animation-frame.jpg)

> **Önce bunu oku.** Buradaki her şey tek bir cihazda denendi. "HY300" adı altında birbirinden tamamen farklı donanımlar satılıyor (Allwinner H713, Rockchip RK3326, Amlogic). Bu rehber yalnızca Amlogic `t950s_be311` içindir. Başka bir varyanta uygulamak işe yaramaz, bazı adımlar zarar verebilir. Yapacağın her şeyin sorumluluğu sende.

## Bu cihaz mı?

```
adb connect <projektör-ip>:5555
adb shell getprop ro.product.model        # t950s_be311
adb shell getprop ro.board.platform       # txhd2
adb shell getprop ro.build.version.release  # 13
```

Ya da `export PROJ_IP=<ip>` yazıp `scripts/01-check-device.sh` çalıştır.

## Ne çözüldü

| Sorun | Çözüm | Nerede |
|---|---|---|
| Videoda görüntü ana ekrana göre sönük | Amlogic `amvecm` kontrast ve parlaklık ayarları, açılışta kalıcı | [Rehber §4](docs/rehber.md#4-parlaklık) |
| Kumanda yok | USB klavyeye Home / Geri / HDMI tuşları, Türkçe Q düzeni, `scrcpy` | [§3](docs/rehber.md#3-kumandasız-kontrol) |
| Reklam oynatıcı, üretici mağazaları, fazla yetkili servisler | `pm disable-user` ile 38 paket kapatıldı (geri alınabilir) | [§5](docs/rehber.md#5-paket-temizliği) |
| Ana ekran değiştirilemiyor, eskisi kapatılınca cihaz boş ekranda kalıyor | Üretici `HOME.JM` adlı özel bir kategori kullanıyor. Açık kaynak bir launcher'a bu kategori eklendi | [§6](docs/rehber.md#6-ana-ekran-ve-homejm) |
| Yeni ana ekranda HDMI kutucuğu yok | Kaynak tuşu (`keyevent 178`) klavyeye ve kabuk kısayoluna bağlandı | [§7](docs/rehber.md#7-hdmi-girişi) |
| Açılışta "Smart Projector" | Kendi açılış animasyonu ve önyükleyici logosu | [§9](docs/rehber.md#9-açılış-görselleri) |

Cihazda neler bulduğumuz ve neyi kanıtlayıp neyi kanıtlayamadığımız: [docs/bulgular.md](docs/bulgular.md).

## Hızlı başlangıç

Gerekenler: `adb`, isteğe bağlı `scrcpy`. Launcher yaması için `apktool`, bir JDK ve Android build-tools. Açılış görselleri için Python ve Pillow.

```
export PROJ_IP=192.168.x.x
scripts/01-check-device.sh                    # salt okunur kontrol
scripts/40-picture.sh persist 450 100 45      # parlaklık, kalıcı
scripts/30-keyboard.sh 046d 408a turkish      # kendi klavyenin kimliğiyle
scripts/10-disable-packages.sh core           # önce packages/core.txt dosyasını oku
scripts/20-patch-launcher.sh                  # HOME.JM'li ana ekran
scripts/10-disable-packages.sh launcher-chain # ancak yama kurulduktan sonra
```

Sırayı ve her adımın neden öyle yapıldığını [rehberde](docs/rehber.md) oku. Betikler orada anlatılan adımların derli toplu hali, kör çalıştırmak için değil.

## Depo yapısı

```
docs/rehber.md, docs/guide.en.md        adım adım rehber
docs/bulgular.md, docs/findings.en.md   cihazda bulunanlar, kanıt ve sınırlar
packages/*.txt                          kapatılan paketler, gruplara ayrılmış ve açıklamalı
scripts/                                betikler (numaralar önerilen sırayı gösterir)
shell/aliases.zsh                       günlük kısayollar: projeksiyon, hdmi
```

## Güvenlik notları

- Bu cihaz fabrikadan **ağ üzerinden, şifresiz, root yetkili ADB açık** geliyor (TCP 5555). Aynı ağdaki herkes cihazı tümüyle yönetebilir. Yalnızca güvendiğin bir ağda, mümkünse misafir ağında kullan.
- Cihaza ana Google hesabınla giriş yapma.
- Paketleri kapatmak riski azaltır, cihazı "güvenilir" yapmaz. Üretici Android çerçevesinin kendisini değiştirmiş.

## Geri alma

Hiçbir paket silinmedi. `scripts/11-enable-packages.sh all` hepsini geri açar. Diğer değişikliklerin geri alma adımları: [Rehber §11](docs/rehber.md#11-geri-alma). Fabrika ayarlarına dönüş `/data` altındaki her şeyi (klavye düzeni, yedekler) siler.

## Daha fazla

Projenin kısa anlatımı ve ekran görüntüleri: [canberkmansuroglu.com/atolye/projektor](https://canberkmansuroglu.com/atolye/projektor/)

## Lisans

Betikler ve belgeler [MIT](LICENSE). Depo üçüncü taraf APK ya da üreticiye ait görsel içermez. `scripts/20-patch-launcher.sh`, GPL-3.0 lisanslı [TV Launcher](https://f-droid.org/packages/com.tvlauncher/) uygulamasını F-Droid'den indirip senin makinende yamalar.
