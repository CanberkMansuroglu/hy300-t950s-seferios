# Bulgular: fabrika yazılımında ne var

[English](findings.en.md)

Bu belge cihazın fabrika çıkışı yazılımında gözlemlenenleri, her birinin nasıl gözlemlendiğini ve bu gözlemlerin neyi kanıtlayıp neyi kanıtlamadığını listeler. Tek bir cihaz (`t950s_be311`, Android 13) incelendi. İnceleme cihazın üzerindeki araçlarla (`dumpsys`, `logcat`, `strings`, `unzip`) yapıldı, kod çözümlemesi (decompile) yapılmadı.

## Özet

Belgelenebilenler:

1. Ağ üzerinden, kimlik doğrulamasız, root yetkili ADB açık.
2. Bir reklam oynatıcı kullanıcı uygulaması olarak önceden kurulu. Bir reklam platformuna cihaz kaydı yapan ve şifresiz HTTP üzerinden "güncelleme ayarı" çeken uç adresler içeriyor.
3. Stok ana ekran içeriğini şifresiz HTTP üzerinden üretici sunucusundan çekiyor, bir Çin analiz servisine hata kaydı gönderen kod ve çalışma anında kod yamalayabilen bir çerçeve (Tencent Tinker) içeriyor.
4. Birden fazla üretici sistem uygulaması sessiz paket kurma/silme, erişilebilirlik servisi ve açılışta başlama izinlerine sahip.
5. Üretici, Android'in ana ekran seçme mekanizmasını değiştirmiş. Kendi aracı uygulaması kapatılınca cihaz ana ekrana ulaşamıyor.
6. Kapatılan bir üretici mağazası, kullanıcı müdahalesi olmadan yeniden etkin hale geldi.

Belgelenemeyenler:

- Bu yazılımların zararlı bir yük indirdiği ya da kişisel veri çaldığı. Gözlenen şey yetenek ve altyapıdır, eylem değil.
- Sunuculara tam olarak hangi verinin gittiği ve sunucuların ne döndürdüğü.

Bu nedenle bu belgede "zararlı yazılım" değil, "önceden kurulu reklam yazılımı, uzaktan yapılandırma altyapısı ve aşırı yetkili üretici servisleri" ifadesi kullanılıyor. Aynı model için "fabrika yazılımı enfekte" diyen bağımsız bir [kullanıcı raporu](https://www.reddit.com/r/AndroidQuestions/comments/1j82ice/) var. O raporda anlatılanların bir kısmı (uygulamalara çok geniş izinler verilmiş olması) burada üretici uygulamalarında da görüldü. Bir kısmı (çok sayıda açık port, dışarı giden şüpheli trafik) bu cihazda, temizlikten sonra yapılan kısa gözlemde görülmedi. Temizlik öncesi ağ gözlemi yapılmadı.

## 1. Açık root ADB

```
adb connect <ip>:5555      # geliştirici seçeneklerini açmak gerekmedi
adb shell id               # uid=0(root) gid=0(root) ...
adb shell getprop ro.build.type     # userdebug
adb shell getprop ro.debuggable     # 1
```

`netstat -tulnp` çıktısında `adbd` tüm arayüzlerde 5555'i dinliyor. Aynı ağdaki herhangi bir cihaz tam yetkiyle bağlanabilir. Ayrıca `ro.boot.veritymode=disabled` ve sistem bölümleri overlayfs ile yazılabilir durumda, yani yapılan değişiklikler kalıcı olabilir.

## 2. Reklam oynatıcı

Paket: `com.jiumao.screen.systemadplayer` (`/data/app` altında, yani sistem bölümünde değil, önceden kurulmuş kullanıcı uygulaması).

Kod dosyasındaki düz metin adresler:

```
http://api.360mads.com/api/device/activation
http://api.360mads.com/api/device/getUpdateConfig?versionCode=
```

Yanında Google'ın reklam SDK'larına ait adresler (`googleads.g.doubleclick.net`, `pagead2.googlesyndication.com`, `imasdk.googleapis.com`).

Temizlikten önce ekran koruyucuda "AD" etiketli bir kutu görüldü. Hangi paketin çizdiği saptanmadı. Sonraki kontrollerde ekran koruyucu olarak Android'in kendi `com.android.dreams.basic` bileşeni çalışıyordu. Reklam kutusunun kaybolduğu ayrıca doğrulanmadı.

## 3. Stok ana ekran

Paket: `com.htc.htclauncherhighenglishd08` (`/system/app/HTCLauncher`). "htc" adı HTC firmasıyla ilişkili görünmüyor.

Düz metin adresler:

```
http://txy.jiumaoos.com:8089/api/desk/getData
http://txy.jiumaoos.com:8089/api/language/getList
http://otyfastapi.dangsfly.com/v1/weather?type=1
https://errlog.umeng.com/api/crashsdk/logcollect
```

Açılırken `logcat`'e düşen kayıtlar:

```
BaseRequest: {"app_version":"250808","isProjector":"false","channel":"barrel950gg_jiumaoos","model":"SMART TV","pkg":"com.htc.htclauncherhighenglishd08","chipId":""}
Tinker.TinkerLoader: tryLoadPatchFiles:patch dir not exist:/data/user/0/com.htc.htclauncherhighenglishd08/tinker
```

İlki ana ekranın bir sunucu isteği için cihaz bilgisi hazırladığını, ikincisi Tinker'ın etkin olduğunu ve o an yüklü bir yama bulunmadığını gösterir. Ayrı bir süreçte çalışan bir dosya indirme servisi de var (`com.liulishuo.filedownloader`).

Kod içinde 2017 tarihli bir `.apk` bağlantısı (`cdn.llscdn.com/.../LLS-5.7-...apk`) geçiyor. Bu büyük olasılıkla indirme kütüphanesinin örnek adresidir, bir yük indirme ucu olduğuna dair kanıt yok.

Diğer iki mağaza uygulamasında bulunanlar: `com.master.tv.market` içinde `http://txy.jiumaoos.com/` ve aynı indirme kütüphanesi; `com.overseas.store.appstore` içinde Tencent Bugly ve Umeng hata raporlama adresleri ile bir resim sunucusu (`pic.weesunday.com`). Bir uygulama mağazası için olağan şeyler.

**Değerlendirme:** şifresiz HTTP üzerinden uzaktan içerik, çalışma anında kod yamalama yeteneği ve (sıradaki bölümdeki) sessiz kurulum izinleri bir arada, kötü niyet olmasa bile ağdaki bir saldırganın kullanabileceği bir zincir oluşturur. Bu zincirin fiilen kullanıldığı gözlenmedi.

## 4. Aşırı yetkili üretici uygulamaları

`dumpsys package` çıktısından:

| Paket | Dosya | Dikkat çeken izinler |
|---|---|---|
| `com.define.shellservice` | `ShellService.apk` (1,4 MB) | `INSTALL_PACKAGES`, `DELETE_PACKAGES`, `BIND_ACCESSIBILITY_SERVICE`, `SYSTEM_ALERT_WINDOW`, `RECEIVE_BOOT_COMPLETED`, `INTERNET`; `WRITE_SECURE_SETTINGS` isteniyor |
| `com.fb` | `JMFactory.apk` (10,8 MB) | Aynı küme, `WRITE_SECURE_SETTINGS` verilmiş |
| `com.jm.jmlauncher` | `JmLauncher.apk` (25 KB) | Aynı küme |
| `com.master.accessibility` | `NetflixMouse.apk` (1,4 MB) | Aynı küme; `RemoteMouseService` adlı erişilebilirlik servisi; çalışır durumdaydı |
| `com.master.apps` | `AllApp.apk` (4 MB) | Yalnızca `RECEIVE_BOOT_COMPLETED`, `SYSTEM_ALERT_WINDOW` |

Dosya adları daha sıradan amaçlara işaret ediyor: `JMFactory` muhtemelen fabrika test aracı, `NetflixMouse` kumandayla fare imleci sağlayan bir yardımcı, `AllApp` uygulama listesi. Bunlar yetkilerin genişliğini açıklamaya yardım eder ama gereksiz olduklarını değiştirmez.

Kod dosyalarındaki düz metin taraması (cihazda `unzip -p | strings`):

- `NetflixMouse.apk`: `pm install -r ` dizgisi. Neyi, nereden kurduğu bilinmiyor.
- `JMFactory.apk`: `persist.sys.jmservice.enable`.
- `ShellService.apk`, `AllApp.apk`, `JmLauncher.apk`: düz metin adres ya da komut bulunamadı. Bu, ağ kullanmadıkları anlamına gelmez (adresler çalışma anında üretiliyor ya da gizlenmiş olabilir).

Açık erişilebilirlik servisi ayarı (`enabled_accessibility_services`) `null` idi.

## 5. Değiştirilmiş ana ekran mekanizması

Ayrıntı: [Rehber §6](rehber.md#6-ana-ekran-ve-homejm). Özetle sistem ana ekranı `android.intent.category.HOME.JM` kategorisiyle arıyor ve stok sistemde bu kategoriyi yalnızca `com.jm.jmlauncher` taşıyor. Sonuç: standart yollarla (ayarlardan, `set-home-activity` ile) başka bir ana ekran seçilemiyor ve üreticinin aracı uygulaması kapatılırsa cihaz ana ekrana ulaşamıyor. Bunun kasıtlı bir kilit mi yoksa özensiz bir özelleştirme mi olduğu bilinmiyor. Etkisi aynı.

## 6. Kendiliğinden geri açılan paket

`com.overseas.store.appstore`, `pm disable-user` ile kapatıldı (`new state: disabled-user`). Yaklaşık 25 dakika ve bir yeniden başlatma sonra `pm list packages -d` çıktısında yoktu. Bu sırada §4'teki paketler etkindi. Onlar da kapatıldıktan sonra, birkaç yeniden başlatma boyunca kapalı paket sayısı değişmedi. Hangi bileşenin geri açtığı saptanmadı.

## 7. Üretici sistem özellikleri

```
[persist.sys.jm.url]: [https://apk.v8ying.com]
[persist.sys.jm.active.count]: [2]
[persist.sys.jm.active.date]: [<gün>]
[persist.sys.wtv.brand]: [Jiumao]
[ro.jm.board.name]: [X10T]
[ro.jm.customer.name]: [YKJ]
[ro.jm.model.name]: [C201]
```

`apk.v8ying.com` adı bir APK sunucusuna işaret ediyor. Kök adresi hata döndürdü, incelenen dokuz paketin hiçbirinde düz metin olarak geçmiyor ve hakkında herkese açık bir kayıt bulunamadı. Bu özelliği hangi bileşenin okuduğu bilinmiyor.

## 8. Dosya parmak izleri (SHA-256)

Cihazda `sha256sum` ile alındı. Dosyalar depoda yok.

| Paket | SHA-256 |
|---|---|
| `com.define.shellservice` | `238f7ec92ff528cff77cd6e9ccc859a18b7c9ba792405cc0fea64334871e9a43` |
| `com.fb` | `bfa1871242dcc3af9632f999d020e92cac24c801e794a0087cb6bf063bb23e37` |
| `com.jm.jmlauncher` | `9bd4b06586da9ed27ffbdde972841a682fe3ec8fb7600a39522e1393ba0e7ef2` |
| `com.master.accessibility` | `45cf1cb78d5885875a28270ae799b9da9801c53d8564742347de089e8e648bbf` |
| `com.master.apps` | `caa8c9d50b4ce14bde03810fa77099d4d0f05d53ed17d71222f9af03ac39b065` |
| `com.jiumao.screen.systemadplayer` | `2320ce2251f08578035036cb5558df484283e7e0e2455cfbfaf4696357164073` |
| `com.master.tv.market` | `9e91311a25d2be08f41897c3a13f9efaec53d5d98bea610a1037fec2e5d4540f` |
| `com.htc.htclauncherhighenglishd08` | `a54f5ff5ee85e8218b08b55f6605da644548285c9269d74c804ef8292f1e7016` |
| `com.overseas.store.appstore` | `94822e02b71361438ae768ccbfbe0b5f09b434fb50419b9b48a56475bf434327` |

Bu değerler herkese açık tarama servislerinde aranmadı.

## 9. Yöntemin sınırları

- Tek cihaz. Aynı model adıyla satılan başka cihazlarda yazılım farklı olabilir.
- Dizgi taraması yalnızca düz metni bulur. Gizlenmiş ya da çalışma anında oluşturulan adresleri kaçırır.
- Ağ gözlemi 5 dakika sürdü, cihaz boştaydı ve şüpheli paketler zaten kapalıydı. Seyrek yapılan bağlantıları yakalamaz ve "önce" durumunu göstermez.
- Kod çözümlemesi yapılmadı. `ShellService`, `NetflixMouse` ve `JMFactory`'nin gerçekte ne yaptığını söylemek için gerekli.

## Sıradaki adımlar

1. Paketleri ayrı bir makinede `jadx` ile açıp `ShellService` ve `NetflixMouse` kurulum akışını okumak.
2. Şüpheli paketler açıkken, cihaz yalıtılmış bir ağdayken trafik kaydı almak.
3. Parmak izlerini herkese açık tarama servislerinde aratmak.
