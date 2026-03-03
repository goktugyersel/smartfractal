# SmartFractal (macOS)

Bu klasör GitHub'a yüklemek için sadeleştirilmiş proje içeriğidir.

## İçerik
- `fractal/` uygulama kaynakları (SwiftUI, assets, localization)
- `fractal.xcodeproj/` Xcode proje dosyası
- `OpenCVWrapper.h`, `OpenCVWrapper.mm`, `fractal-Bridging-Header.h`
- Çalışma zamanında kullanılan `.dylib` bağımlılıkları
- `fractalTests/`, `fractalUITests/`

## Açma/Çalıştırma
1. Xcode ile `fractal.xcodeproj` dosyasını açın.
2. `fractal` target'ını seçip build/run alın.

## Not
- Projede OpenCV için `HEADER_SEARCH_PATHS = /opt/homebrew/include/opencv4` ayarı bulunur.
