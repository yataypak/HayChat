# HayChat — Ürün ve Teknik Yol Haritası

Bu belge, HayChat'i Android öncelikli, çoklu platforma genişleyebilen, güvenlik ve performans odaklı bir mesajlaşma ürünü olarak geliştirmek için kapsamı ve kabul ölçütlerini tanımlar.

## Ürün ilkeleri
- Önce güvenli ve güvenilir bire bir mesajlaşma; ardından gruplar, topluluklar, durumlar ve aramalar.
- Offline-first: bağlantı kesilse de taslaklar ve gönderim kuyruğu korunur; bağlantı gelince çakışma kontrollü senkronizasyon yapılır.
- Uçtan uca şifreleme varsayılan olmalı; sunucu mesaj içeriğini okuyamamalı.
- Kullanıcıya açık izin, görünür durum ve anlaşılır hata mesajları.
- Erişilebilirlik, düşük donanımlı cihazlar ve değişken mobil ağlar ilk günden hesaba katılır.
- Uygulama güncellemesi Android güvenlik modelini aşmaya çalışmaz.

## Kullanıcı özellikleri

### Hesap ve cihazlar
- Telefon/e-posta ile kayıt ve giriş; OTP kötüye kullanımına karşı hız sınırı ve risk kontrolleri.
- Profil fotoğrafı, görünen ad, kullanıcı adı, biyografi ve QR/bağlantı ile kişi ekleme.
- Çoklu cihaz oturumları, cihaz listesi, uzaktan oturum kapatma ve yeni cihaz doğrulaması.
- Hesap dışa aktarma, devre dışı bırakma ve silme akışları.
- İsteğe bağlı passkey/biometrik uygulama kilidi.

### Mesajlaşma
- Bire bir ve grup sohbetleri; metin, emoji, tepki, yanıtla, ilet, düzenle ve herkesten sil.
- Yazıyor, çevrimiçi/son görülme, okundu ve teslim edildi bilgileri için ayrı gizlilik kontrolleri.
- Sesli mesaj, fotoğraf, video, belge, konum ve kişi kartı paylaşımı.
- Mesaj sabitleme, yıldızlama, arama, sohbet içi medya/dosya galerisi.
- Kaybolan mesajlar, sohbet kilidi, arşiv, sessize alma ve özel bildirim sesi.
- Büyük dosya yüklemelerinde devam ettirme, küçük önizleme ve kalite seçimi.
- Taslaklar, gönderim kuyruğu, tekrar dene ve çevrimdışı kullanım.

### Durumlar ve topluluklar
- Fotoğraf/video/metin durumları; görüntüleyenler ve süre/izleyici gizliliği.
- Grup rolleri, davet bağlantıları, duyurular, konu başlıkları ve moderasyon.
- Kanallar/duyuru akışı, takip etme ve spam/şikâyet mekanizması.
- Keşfet alanında kategori, arama, öneri ve yaşa/hesaba uygun içerik kontrolleri.

### Sesli ve görüntülü iletişim
- Bire bir ve grup sesli/görüntülü arama.
- WebRTC, STUN/TURN, ağ değişiminde yeniden bağlanma, kulaklık/Bluetooth yönlendirme.
- Mikrofon/kamera izinleri, arama geçmişi, sessize alma, kamera çevirme ve ekran paylaşımı.
- Ağ kalitesi göstergesi ve düşük bant genişliği modu.
- Arama içeriği ve sinyalleşme güvenliği; E2EE medya anahtar yönetimi.

### Gizlilik ve güvenlik
- Signal Protocol tabanlı bire bir E2EE; grup şifrelemesi için MLS değerlendirmesi.
- Güvenlik numarası/QR ile anahtar doğrulama, yeni cihaz uyarısı ve anahtar değişim bildirimi.
- Şifreli yerel veritabanı, Android Keystore, güvenli yedekleme anahtarı.
- Engellenen kişiler, raporlama, spam önleme, ekran görüntüsü/önizleme kontrolleri.
- İzin panosu, veri indirme/silme, gizlilik merkezi ve oturum denetimi.
- Telemetri varsayılan olarak asgari; hassas mesaj içeriği loglanmaz.

### Bildirimler ve kişiselleştirme
- Mesaj, grup, arama, durum ve güvenlik bildirimleri ayrı ayrı ayarlanabilir.
- Sohbet/kişi bazlı sessize alma ve özel bildirim.
- Sessiz saatler, rahatsız etmeyin, öncelikli kişiler ve bildirim önizlemesi.
- Açık/koyu/sistem teması, vurgu rengi, yazı boyutu, sohbet duvar kâğıdı.
- Dil, titreşim, ses, animasyon azaltma, veri tasarrufu ve erişilebilirlik seçenekleri.

### Depolama, ağ ve yedekleme
- Depolama kullanım paneli; sohbet/kişi bazında medya boyutu ve güvenli toplu temizleme.
- Medyayı otomatik indirme: mobil veri/Wi-Fi/dolaşım ayrı.
- Veri tasarrufu, yükleme kalitesi ve arka plan veri seçenekleri.
- Uçtan uca şifreli yedekleme; kullanıcı kurtarma anahtarı olmadan sunucu yedeği çözülemez.
- Yerel dışa aktarma ve açık onaylı geri yükleme.

### Güncelleme ve güvenilirlik
- Play dağıtımında Google Play In-App Updates.
- Play dışı dağıtımda imza doğrulamalı, sürüm düşürmeyi engelleyen ve kullanıcı onayıyla Android Package Installer'a devreden güncelleme.
- Zorunlu güvenlik güncellemesi uyarısı, sürüm notları, kademeli yayın ve geri alma.
- Android uygulaması standart kurulumda kendi kendini sessizce kuramaz; sessiz kurulum yalnızca uygun kurumsal Device Owner/MDM yönetiminde mümkündür.
- Crash raporu, performans ölçümü, çevrimdışı kuyruk ve bağlantı sağlığı.

## Önerilen teknik mimari

### Mobil istemci
- Flutter UI ve uygulama katmanı; özellik bazlı modüller ve repository/use-case ayrımı.
- Yerel şifreli veritabanı ve kalıcı gönderim kuyruğu.
- Platform köprüleri: Android bildirim kanalları, biyometri, dosya seçici, arka plan görevleri, Play güncelleme API'si.
- WebRTC katmanı; medya izinleri ve yaşam döngüsü testleri.

### Sunucu
- API Gateway + kimlik/oturum servisi.
- Gerçek zamanlı mesajlaşma servisi (WebSocket), kalıcı mesaj deposu (PostgreSQL) ve Redis ile presence/ephemeral state.
- Nesne depolama (S3 uyumlu) ve CDN; yükleme öncesi şifreleme ve süreli erişim URL'leri.
- Push gateway (FCM; iOS aşamasında APNs), teslimat/okundu makbuzları.
- Arama sinyalleşmesi ve STUN/TURN altyapısı.
- Abuse/rate-limit, raporlama, moderasyon ve yönetim paneli.
- Gözlemlenebilirlik: yapılandırılmış log, metrik, iz ve alarm; mesaj içeriği loglanmaz.

### Şifreleme tasarımı
- Kriptografik protokoller elle tasarlanmaz; denetlenmiş, bakımı sürdürülen kütüphane ve protokoller kullanılır.
- Anahtar üretimi ve saklama cihazda yapılır; sunucu yalnızca gerekli açık anahtar/prekey materyalini taşır.
- Çoklu cihaz, anahtar yenileme, cihaz kaybı ve güvenli yedekleme ayrı tehdit modeline tabi tutulur.
- E2EE tamamlanmadan ürün "uçtan uca şifreli" diye tanıtılmaz.

## Geliştirme aşamaları ve tamamlanma ölçütleri

1. **Temel istemci:** tasarım sistemi, gezinme, ayarlar, profil, yerel veri modeli, otomatik testler.
2. **Hesap ve gerçek mesajlaşma:** kimlik, kişi ekleme, WebSocket, kalıcı mesaj, teslim/okundu, offline kuyruk.
3. **Güvenlik:** E2EE, cihaz yönetimi, güvenli yerel depolama, güvenlik testleri.
4. **Medya ve durum:** yükleme, şifreli medya, sesli mesaj, durum akışı.
5. **Gruplar ve topluluklar:** roller, davetler, moderasyon, kanallar.
6. **Aramalar:** WebRTC, TURN, ağ geçişleri, arama kalite testleri.
7. **Operasyon ve yayın:** push, izleme, yedekleme, kademeli sürüm, güncelleme sistemi, mağaza hazırlığı.

Her aşama; analiz, birim/widget/integration testleri, güvenlik kontrolleri ve Android release derlemesi geçmeden tamamlanmış sayılmaz.

## Gerçekleştirme notu
Mevcut depo Flutter istemci prototipidir. Sohbet alanında etkileşimli bir yerel demo akışı, mesaj/konuşma domain modelleri, repository sözleşmesi ve taslak gerçek zamanlı API protokolü bulunur. Demo mesajları uygulama belleğinde tutulur; başka cihaza gönderilmez ve kalıcı/şifreli depolama değildir. Henüz gerçek hesap, sunucu, mesaj teslimi, E2EE, push veya arama altyapısı yoktur. Bu yol haritası bu özelliklerin var olduğunu iddia etmez; geliştirme kapsamını ve sıralamasını tanımlar. Sunucu kurulumu, alan adı, push anahtarları ve yayın imzalama sırları gibi kullanıcıya/işletmeye ait bilgiler güvenli yapılandırma gerektirir ve Git deposuna yazılmamalıdır.

### Uygulanan istemci temeli
- `lib/features/chat/domain/`: mesaj, ek dosya ve konuşma veri modelleri; JSON serileştirme; repository sözleşmesi.
- `lib/features/chat/data/`: yalnızca arayüz geliştirme ve test için kullanılan bellek içi demo repository.
- `lib/features/chat/presentation/`: mesaj yazılabilen önizleme sohbet ekranı.
- `docs/REALTIME_API.md`: WebSocket olay zarfı, gönderim/teslim/read/typing olayları, idempotency, senkronizasyon ve güvenlik gereksinimleri.
- Domain ve widget testleri: model serileştirme, boş mesaj doğrulaması ve demo sohbet ekranı davranışları.

Bu katman henüz production transport, güvenli yerel veritabanı veya kriptografik protokol değildir. Demo repository gerçek uygulama verisi için kullanılmamalıdır.

## Açık kaynak ve lisans politikası

HayChat'in kendi kaynak kodu **Apache License 2.0** ile yayımlanır. Lisans metni depo kökündeki [LICENSE](../LICENSE) dosyasındadır. Lisans; telif hakkı ve patent lisansı hükümleri ile yeniden dağıtım koşullarını içerir.

- Kaynak kodunu kullanma, değiştirme, dağıtma ve ticari amaçla kullanma Apache-2.0 koşullarına tabidir.
- Dağıtımlarda lisans metni ve gerekli telif hakkı/NOTICE bildirimleri korunmalıdır.
- Üçüncü taraf paketler, SDK'lar, fontlar, görseller ve diğer varlıklar kendi lisanslarına tabidir; ana projenin lisansı onları otomatik olarak kapsamaz.
- AGPL/GPL gibi copyleft lisanslı bağımlılıklar otomatik olarak yasak değildir; ancak lisans etkileri ve dağıtım biçimi incelenmeden projeye eklenmemelidir. Her bağımlılık için lisans uyumluluğu kontrolü yapılmalıdır.
- Sürümlerde mümkün olduğunda SBOM, lisans taraması ve üçüncü taraf bildirimleri üretilmelidir.
- Katkı gönderenler, gönderdikleri kodu Apache-2.0 altında yayımlama hakkına sahip olduklarını teyit etmelidir. Büyük katkılar için DCO veya CLA politikası ayrıca belirlenebilir.

### SDK ve mimari değerlendirme notu
- Matrix SDK'larının lisansları birbirinden farklı olabilir. Matrix Rust SDK Apache-2.0, Matrix Dart SDK AGPL-3.0-only olarak yayımlanmıştır; seçim yapılırken kullanılan sürümün güncel lisans dosyası doğrulanmalıdır.
- Matrix Rust SDK + Flutter FFI köprüsü teknik prototip olarak değerlendirilebilir; Android performansı, E2EE, çoklu cihaz ve bakım yükü kanıtlanmadan kesin bağımlılık olarak sabitlenmeyecektir.
- Sunucu seçimi ayrı lisans kapısıdır. İstemci SDK'sının lisansı sunucu yazılımının lisansını otomatik olarak belirlemez.
- Alternatif özel backend (Go/Rust), PostgreSQL, Redis, WebSocket, S3 uyumlu şifreli medya depolama, FCM/APNs ve WebRTC mimarisi de değerlendirilebilir. E2EE kriptografisi sıfırdan yazılmaz; denetlenmiş protokol ve kütüphane kullanılır.

### Açık kaynak geliştirme ve yayın
- Hata bildirimleri, özellik talepleri ve katkılar GitHub Issues/Pull Requests üzerinden yürütülebilir.
- CI içinde format, analiz, test, lisans kontrolü ve bağımlılık güvenlik taraması bulunmalıdır.
- Üretim sırları, servis hesapları ve Android imzalama anahtarları Git'e konmaz; CI secret veya güvenli imza altyapısında tutulur.
- Play Store yayınında Play App Signing ve In-App Updates; Play dışı dağıtımda imza doğrulamalı, kullanıcı onaylı Android yükleme akışı kullanılır.
