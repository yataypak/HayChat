# HayChat

<p align="center">
  <img src="assets/logo/vector/logo_standalone.svg" alt="HayChat — HC sohbet logosu" width="560">
</p>

<p align="center"><strong>Özgürce konuş. Güvende kal.</strong></p>

HayChat; özel sohbetleri, grup konuşmalarını, kanalları ve toplulukları tek bir yerde bir araya getirmeyi hedefleyen, gizlilik ve kullanıcı kontrolü odaklı bir mesajlaşma uygulamasıdır.

## Mevcut geliştirme odağı

İlk geliştirme ve test aşaması **Android telefonlar ve tabletler** içindir. Android TV / Mi Box sürümü şimdilik ertelenmiştir.

## Ürün yapısı

1. **Mesajlar** — birebir ve grup sohbetleri.
2. **Kanallar ve Topluluklar** — duyuru, tartışma ve topluluk alanları.
3. **Keşfet** — herkese açık kanalları ve toplulukları bulma.
4. **Dosyalarım** — sohbetlerde paylaşılan dosyalara erişim.
5. **Profil ve Ayarlar** — hesap, gizlilik, güvenlik ve uygulama tercihleri.

## Marka kimliği

- Ad: **HayChat**
- Slogan: **Özgürce konuş. Güvende kal.**
- Ana renk: lacivert `#00102B`
- Vurgu rengi: camgöbeği `#00BFEF`
- Logo: konuşma balonuna entegre, iç içe geçmiş HC işareti.
- Görsel dil: sade, yumuşak, profesyonel ve tamamen düz 2D. 3D, kabartma, metalik efekt veya gölge kullanılmaz.

## Gizlilik ve güvenlik yaklaşımı

Proje, kaynak tabandaki Matrix uçtan uca şifreleme ve cihaz doğrulama özelliklerini korumayı hedefler. Yedekleme yöntemi kullanıcı tercihine göre tasarlanır: yerel dışa aktarma, desteklenen kişisel bulut veya HayChat tarafından sağlanan şifreli yedekleme.

**Önemli:** HayChat'e ait üretim sunucusu, alan adı, TLS, kayıt politikası, bildirim altyapısı, medya depolaması ve yedekleme servisi henüz canlı hizmet olarak yapılandırılmış değildir. Bu nedenle depodaki istemciyi çalışan, herkese açık HayChat hizmeti olarak değerlendirmeyin.

## Android derleme

Kaynak kod Flutter tabanlıdır. CI iş akışı Android telefon/tablet için ARM64 ve ARM32 release APK'ları üretmek üzere yapılandırılmıştır. Test imzasıyla oluşturulan APK'lar Play Store'a yayımlanmaya hazır değildir; üretim için özel imzalama anahtarı gerekir.

## Lisans ve kaynak tabanı

HayChat'in mevcut istemci kaynak tabanı FluffyChat projesinden türetilmiştir ve **AGPL-3.0-or-later** lisans koşullarına tabidir. Lisans ve upstream telif bildirimleri korunmalıdır. Ayrıntılar için [LICENSE](LICENSE) ve [HAYCHAT_PROJECT.md](HAYCHAT_PROJECT.md) dosyalarına bakın.

## Proje belgeleri

- [Marka rehberi](HAYCHAT_BRAND.md)
- [Mimari ve kararlar](HAYCHAT_PROJECT.md)
- [Android derleme notları](ANDROID_BUILD.md)
- [Gizlilik yaklaşımı](PRIVACY.md)
- [Güvenlik bildirimleri](SECURITY.md)
