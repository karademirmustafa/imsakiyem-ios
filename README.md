# İmsakiyem iOS SDK

iOS 15+ için Swift istemcisi. Günlük, haftalık, aylık ve yıllık namaz vakitlerine
doğrudan erişin. API anahtarı, Firebase ve kendi sunucunuz gerekmez.

## Kurulum

Xcode'da **File > Add Package Dependencies** ile
`https://github.com/karademirmustafa/imsakiyem-ios.git` adresini, 1.0.0 sürümünü
ve **Imsakiyem** ürününü seçin. Alternatif olarak `Package.swift` dosyanızın
`dependencies` dizisine ekleyin:

```swift
.package(
    url: "https://github.com/karademirmustafa/imsakiyem-ios.git",
    from: "1.0.0"
)
```

Hedefinizin bağımlılıklarına `.product(name: "Imsakiyem", package: "imsakiyem-ios")` ekleyin.

## Kullanım

Yüksekova (9509) için bugünün imsak saati:

```swift
import Foundation
import Imsakiyem

private let api = Imsakiyem()

func imsak() async throws -> String? {
    struct Response: Decodable {
        struct Day: Decodable { let imsak: String }
        struct Schedule: Decodable { let times: [Day] }
        let data: Schedule
    }
    let json = try await api.prayerTimes(district: "9509")
    let response = try JSONDecoder().decode(Response.self, from: json)
    return response.data.times.first?.imsak
}
```

`try await api.prayerTimes(district: "9509", date: "2027-02-01", period: .monthly)`
ham JSON içeren `Data` döndürür. Dönem: `.daily` (varsayılan), `.weekly`,
`.monthly`, `.yearly`. HTTP hatalarında `SDKError.http`, kota aşımında
`SDKError.retryAfter` (saniye) yakalayın.

## Test

Swift 5.9 veya üzeriyle macOS üzerinde `swift test` çalıştırın.

## Kota ve önbellek

İstemci örneğini yeniden kullanın. Tarih verilmiş son başarılı yanıt, sunucunun
izin verdiği süreyle sınırlı olarak en fazla 5 dakika bellekte saklanır. Tarihsiz,
`no-store` veya `no-cache` yanıtları bu önbelleğe girmez. Yönlendirmeler takip edilmez.
Canlı API'nin IP başına 5 dakikalık ortak sınırı 3.000 toplam istek ve bunların
içinde en fazla 600 önbellek dışı istektir. 429 yanıtından sonra aynı istemci
`Retry-After` boyunca yeni ağ isteği göndermez. Otomatik tekrar yapılmaz.

[Geliştirici portalı](https://developer.imsakiyem.com/sdk) · [API ve ilçe kimlikleri](https://ezanvakti.imsakiyem.com/api-docs/) · [Gizlilik](https://ezanvakti.imsakiyem.com/privacy)

SDK kodu [MIT](LICENSE) lisanslıdır. Namaz vakitlerinin kaynağı Diyanet İşleri Başkanlığı'dır.
