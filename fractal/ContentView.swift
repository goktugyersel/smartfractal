import SwiftUI
import UniformTypeIdentifiers

// --- 1. EKLENTİLER (Görüntü İşleme) ---
extension NSImage {
    func fixDPI() -> NSImage {
        guard let cgImage = self.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return self }
        // DPI bilgisini yoksay, saf piksel boyutunu al
        return NSImage(cgImage: cgImage, size: NSSize(width: CGFloat(cgImage.width), height: CGFloat(cgImage.height)))
    }
    
    func crop(to rect: CGRect) -> NSImage? {
        guard let cgImage = self.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let intRect = CGRect(x: round(rect.origin.x), y: round(rect.origin.y), width: round(rect.width), height: round(rect.height))
        guard intRect.width > 0 && intRect.height > 0 else { return nil }
        guard let cropped = cgImage.cropping(to: intRect) else { return nil }
        return NSImage(cgImage: cropped, size: intRect.size)
    }
    
    func savePNG(to url: URL) {
        guard let tiff = self.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff), let png = bitmap.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: url)
    }
    
    func pngData() -> Data? {
        guard let tiff = self.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else { return nil }
        return png
    }
    
    // ROI'yi analiz için alpha'siz 8-bit grayscale PNG'ye dönüştür.
    func flattenedGrayscalePNGData() -> Data? {
        guard let cgImage = self.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let width = cgImage.width
        let height = cgImage.height
        let colorSpace = CGColorSpaceCreateDeviceGray()
        
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return nil }
        
        // Transparan pikselleri siyaha bastır.
        ctx.setFillColor(gray: 0, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.interpolationQuality = .none
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        
        guard let grayCG = ctx.makeImage() else { return nil }
        let rep = NSBitmapImageRep(cgImage: grayCG)
        return rep.representation(using: .png, properties: [:])
    }
    
    func flattenedGrayscaleImage() -> NSImage? {
        guard let data = flattenedGrayscalePNGData() else { return nil }
        return NSImage(data: data)
    }
    
    func rotate90Degrees() -> NSImage {
        return rotate(byDegrees: -90)
    }
    
    func rotate(byDegrees degrees: CGFloat) -> NSImage {
        guard let tiff = self.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff) else { return self }
        
        let radians = degrees * .pi / 180.0
        let sinVal = abs(sin(radians))
        let cosVal = abs(cos(radians))
        
        // Calculate new dimensions suitable for the rotated image
        let newW = floor(bitmap.size.width * cosVal + bitmap.size.height * sinVal)
        let newH = floor(bitmap.size.width * sinVal + bitmap.size.height * cosVal)
        
        let newSize = NSSize(width: newW, height: newH)
        
        guard let newRep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(newW),
            pixelsHigh: Int(newH),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return self }
        
        newRep.size = newSize
        
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: newRep)
        
        let context = NSGraphicsContext.current?.cgContext
        
        // Move origin to center of new image
        context?.translateBy(x: newW / 2, y: newH / 2)
        // Rotate
        context?.rotate(by: -radians)
        // Draw image centered at origin
        self.draw(in: NSRect(x: -bitmap.size.width / 2, y: -bitmap.size.height / 2, width: bitmap.size.width, height: bitmap.size.height),
                  from: NSRect(x: 0, y: 0, width: self.size.width, height: self.size.height),
                  operation: .copy,
                  fraction: 1.0)
        
        NSGraphicsContext.restoreGraphicsState()
        
        let newImage = NSImage(size: newSize)
        newImage.addRepresentation(newRep)
        return newImage
    }
}

// --- 2. VERİ TİPLERİ ---
enum Gender: String, CaseIterable, Identifiable {
    case male = "Erkek"
    case female = "Kadın"
    case unknown = "Seçiniz"
    var id: String { self.rawValue }

    var localizationKey: String {
        switch self {
        case .male: return "enum.gender.male"
        case .female: return "enum.gender.female"
        case .unknown: return "enum.gender.unknown"
        }
    }
}

enum RadioType: String, CaseIterable, Identifiable {
    case pan = "Panoramik"
    case peri = "Periapikal"
    case unknown = "Bilinmiyor"
    var id: String { self.rawValue }

    var localizationKey: String {
        switch self {
        case .pan: return "enum.radiotype.pan"
        case .peri: return "enum.radiotype.peri"
        case .unknown: return "enum.radiotype.unknown"
        }
    }
}

enum JawType: String, CaseIterable, Identifiable {
    case upper = "Üst Çene"
    case lower = "Alt Çene"
    var id: String { self.rawValue }

    var localizationKey: String {
        switch self {
        case .upper: return "enum.jaw.upper"
        case .lower: return "enum.jaw.lower"
        }
    }
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case turkish = "tr"
    case english = "en"

    var id: String { rawValue }

    var localizationKey: String {
        switch self {
        case .turkish: return "enum.language.turkish"
        case .english: return "enum.language.english"
        }
    }
}

struct ImageMetadata {
    var gender: Gender = .unknown
    var type: RadioType = .unknown
    var jaw: JawType = .upper // Manuel Çene Seçimi
    var toothNumber: String = ""
    var patientName: String = ""
    var age: String = ""
}

struct ImageFile: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    var isProcessed: Bool = false
    var name: String { url.deletingPathExtension().lastPathComponent }
}

struct CropPreview: Identifiable {
    let id = UUID()
    let label: String
    let image: NSImage
    let width: Int
    let height: Int
    
    // OpenCV Çıktıları
    let skeletonImage: NSImage?
    let binaryImage: NSImage?
    
    // Bilimsel Metrikler
    var fd: Double
    var lacunarity: Double
    var contrast: Double
    var correlation: Double
    var asm: Double
    var idm: Double
    var entropy: Double
    var glcmDistanceMM: Double
    var glcmOffsetPx: Int
    var glcmDistanceMMActual: Double
}

// --- 3. ANA UYGULAMA ---
struct ContentView: View {
    var body: some View {
        SmartCropApp()
            .preferredColorScheme(.dark)
    }
}

struct SmartCropApp: View {
    @State private var files: [ImageFile] = []
    @State private var selectedId: UUID?
    @State private var outputFolder: URL?
    @AppStorage("appLanguage") private var appLanguageCode: String = AppLanguage.turkish.rawValue
    
    @State private var currentImage: NSImage?
    @State private var originalImage: NSImage? // Orijinal yedeği
    @State private var metadata = ImageMetadata()
    
    // Zoom/Pan
    @State private var currentZoom: CGFloat = 1.0
    @State private var lastZoom: CGFloat = 1.0
    @State private var currentPan: CGSize = .zero
    @State private var lastPan: CGSize = .zero
    @State private var viewSize: CGSize = .zero
    
    // ROI (Piksel, mm'den hesaplanacak)
    @State private var targetW: Double = 64
    @State private var targetH: Double = 64
    @State private var lesionPos: CGSize = CGSize(width: 0, height: 0)
    
    // --- KALİBRASYON AYARLARI (Kalıcı Hafıza) ---
    // Varsayılan değerleri düşürdüm ve slider aralıklarını genişlettim.
    @AppStorage("scalePeri") private var scalePeri: Double = 10.0 // Başlangıç 10, ama 1'e kadar inebilir
    @AppStorage("scalePan") private var scalePan: Double = 5.0    // Başlangıç 5
    
    @State private var targetSizeMM: Double = 5.0 // Varsayılan ROI: 5mm x 5mm
    
    @State private var showSettings: Bool = false
    @State private var showToast: Bool = false
    @State private var autoAnalysisMsg: String = ""
    @State private var showConfirmation: Bool = false
    @State private var previews: [CropPreview] = []
    
    // YENİ: Yarı-Otomatik Apex Modu
    @State private var isApexMode: Bool = false
    
    var body: some View {
        NavigationSplitView {
            sidebarView
        } detail: {
            mainEditorView
        }
        .environment(\.locale, Locale(identifier: appLanguage.rawValue))
        .sheet(isPresented: $showConfirmation) {
            confirmationView
        }
        .sheet(isPresented: $showSettings) {
            settingsView // Ayarlar Penceresi
        }
        .onChange(of: selectedId) { newId in
            if let id = newId, let file = files.first(where: { $0.id == id }) {
                load(file: file)
            }
        }
        // Değişiklikleri anlık uygula
        .onChange(of: targetSizeMM) { _ in updateROIPixels() }
        .onChange(of: scalePeri) { _ in updateROIPixels() }
        .onChange(of: scalePan) { _ in updateROIPixels() }
        .onChange(of: metadata.type) { _ in updateROIPixels() }
    }

    private var appLanguage: AppLanguage {
        AppLanguage(rawValue: appLanguageCode) ?? .turkish
    }

    private var localizationBundle: Bundle {
        guard let path = Bundle.main.path(forResource: appLanguage.rawValue, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return .main
        }
        return bundle
    }

    private func localized(_ key: String) -> String {
        localizationBundle.localizedString(forKey: key, value: key, table: nil)
    }

    private func localized(_ key: String, _ args: CVarArg...) -> String {
        let format = localized(key)
        guard !args.isEmpty else { return format }
        return String(format: format, locale: Locale(identifier: appLanguage.rawValue), arguments: args)
    }
    
    // MARK: - GÖRÜNÜMLER
    
    var sidebarView: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Vaka Listesi").font(.headline)
                Spacer()
                Text("\(files.filter{$0.isProcessed}.count)/\(files.count)")
                    .font(.caption).padding(4).background(Capsule().fill(.white.opacity(0.1)))
            }
            .padding()
            
            if files.isEmpty {
                VStack {
                    Button("Klasör Seç") { selectFolder() }.controlSize(.large)
                    Text("Otomatik Analiz Formatı:\n'Ad_Cinsiyet_Dis_Tur.jpg'").font(.caption).multilineTextAlignment(.center).padding()
                }
                .frame(maxHeight: .infinity)
            } else {
                List(selection: $selectedId) {
                    ForEach(files) { file in
                        HStack {
                            Circle().fill(file.isProcessed ? Color.green : Color.gray).frame(width: 8)
                            Text(file.name).font(.system(size: 13))
                            Spacer()
                            if file.isProcessed { Image(systemName: "checkmark").foregroundColor(.green) }
                        }
                        .tag(file.id)
                    }
                }
            }
        }
        .navigationSplitViewColumnWidth(min: 220, ideal: 260)
    }
    
    var mainEditorView: some View {
        HStack(spacing: 0) {
            ZStack {
                Color(NSColor.windowBackgroundColor)
                if let img = currentImage {
                    GeometryReader { geo in
                        ZStack {
                            // 1. Resim
                            Image(nsImage: img)
                                .resizable()
                                .interpolation(.none)
                                .aspectRatio(contentMode: .fit)
                                .id(imageID) // Refresh ID
                                .scaleEffect(currentZoom)
                                .offset(currentPan)
                                .gesture(
                                    DragGesture()
                                        .onChanged { val in
                                            currentPan = CGSize(width: lastPan.width + val.translation.width,
                                                                height: lastPan.height + val.translation.height)
                                        }
                                        .onEnded { val in lastPan = currentPan }
                                )
                                .gesture(
                                    MagnificationGesture()
                                        .onChanged { val in currentZoom = max(0.5, min(10.0, lastZoom * val)) }
                                        .onEnded { val in lastZoom = currentZoom }
                                )
                            
                            // 2. ROI Kutusu
                            let fitScale = min(geo.size.width / img.size.width, geo.size.height / img.size.height)
                            let totalScale = fitScale * currentZoom
                            let dW = targetW * totalScale
                            let dH = targetH * totalScale
                            let cx = geo.size.width / 2
                            let cy = geo.size.height / 2
                            
                            ProROIBox(color: .red, label: "LEZYON", w: dW, h: dH,
                                      rawPos: $lesionPos,
                                      zoom: currentZoom,
                                      pan: currentPan,
                                      centerOffset: CGPoint(x: cx, y: cy))
                            
                        }
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .onAppear { viewSize = geo.size }
                        .onChange(of: geo.size) { viewSize = $0 }
                        // TIKLAMA JESTİ
                        .onTapGesture { location in
                            if isApexMode {
                                handleApexTap(at: location, in: geo.size)
                            } else if isStandardizationMode {
                                handleStandardizationTap(at: location, in: geo.size)
                            }
                        }
                        
                        // Bildirimler
                        if !autoAnalysisMsg.isEmpty {
                            Text(autoAnalysisMsg)
                                .font(.caption).bold().padding(6)
                                .background(.ultraThinMaterial).cornerRadius(6)
                                .position(x: geo.size.width/2, y: 30)
                        }
                        
                        // NOT: Bildirim mesajı std. msg ile çakışabilir, o yüzden stdMsg'yi de gösterelim
                        if !standardizationMsg.isEmpty && isStandardizationMode {
                             Text(standardizationMsg)
                                .font(.headline).bold().padding(8)
                                .background(.ultraThinMaterial).cornerRadius(8)
                                .foregroundColor(.yellow)
                                .position(x: geo.size.width/2, y: 70)
                        }
                        
                        // APEX MODU BUTONU (SOL ALT)
                        Button(action: { 
                            isApexMode.toggle()
                            if isApexMode { isStandardizationMode = false; standardizationPoints.removeAll(); standardizationMsg = "" }
                        }) {
                            HStack {
                                Image(systemName: isApexMode ? "scope" : "hand.tap")
                                Text(isApexMode ? "Apex Modu: Aktif" : "Apex Modu: Pasif")
                            }
                            .padding(8).background(isApexMode ? AnyShapeStyle(Color.red.opacity(0.8)) : AnyShapeStyle(.ultraThinMaterial)).cornerRadius(8)
                        }
                        .position(x: 80, y: geo.size.height - 40)
                        
                        // STANDARDİZASYON BUTONU (Apex Yanı)
                        Button(action: {
                            isStandardizationMode.toggle()
                            if isStandardizationMode { 
                                isApexMode = false
                                standardizationPoints.removeAll()
                                standardizationMsg = localized("1. Adım: Kuron (Diş) Tepesine Tıklayın")
                            } else {
                                standardizationPoints.removeAll()
                                standardizationMsg = ""
                            }
                        }) {
                            HStack {
                                Image(systemName: isStandardizationMode ? "ruler" : "ruler.fill")
                                Text(isStandardizationMode ? "Std. Modu: Aktif" : "Std. Modu: Pasif")
                            }
                            .padding(8).background(isStandardizationMode ? AnyShapeStyle(Color.green.opacity(0.8)) : AnyShapeStyle(.ultraThinMaterial)).cornerRadius(8)
                        }
                        .position(x: 240, y: geo.size.height - 40)
                        
                        Button(action: resetView) {
                            Image(systemName: "arrow.counterclockwise").padding(8).background(.ultraThinMaterial).clipShape(Circle())
                        }.position(x: geo.size.width - 40, y: 40)
                        
                        // DÖNDÜRME BUTONU (SAĞ ÜST - RESET'İN ALTI)
                        Button(action: rotateImageAction) {
                            Image(systemName: "rotate.right").padding(8).background(.ultraThinMaterial).clipShape(Circle())
                        }.position(x: geo.size.width - 40, y: 90)
                        

                        
                        if showToast {
                            VStack {
                                Image(systemName: "checkmark.circle.fill").font(.largeTitle).foregroundColor(.green)
                                Text("KAYDEDİLDİ").font(.headline)
                            }.padding().background(.ultraThinMaterial).cornerRadius(16)
                                .position(x: geo.size.width/2, y: geo.size.height/2)
                        }
                    }
                } else {
                    Text("Görüntü Seçiniz").font(.title).foregroundColor(.gray)
                }
            }
            
            // SAĞ KENAR
            metadataFormView
        }
    }
    
    var metadataFormView: some View {
        VStack(alignment: .leading, spacing: 15) {
            // BAŞLIK VE AYARLAR
            HStack {
                Text("HASTA BİLGİLERİ").font(.caption).bold().foregroundColor(.secondary)
                Spacer()
                Button(action: { showSettings = true }) {
                    Image(systemName: "gearshape.fill").foregroundColor(.blue)
                }
                .buttonStyle(.plain)
                .help("Ölçek Ayarları")
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Dosya Adı / Hasta").font(.caption2)
                TextField("İsim", text: $metadata.patientName).textFieldStyle(.roundedBorder)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Yaş").font(.caption2)
                TextField("Örn: 25", text: $metadata.age).textFieldStyle(.roundedBorder)
            }
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tür").font(.caption2)
                    Picker("", selection: $metadata.type) {
                        ForEach(RadioType.allCases) { t in
                            Text(LocalizedStringKey(t.localizationKey)).tag(t)
                        }
                    }.labelsHidden()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Cinsiyet").font(.caption2)
                    Picker("", selection: $metadata.gender) {
                        ForEach(Gender.allCases) { g in
                            Text(LocalizedStringKey(g.localizationKey)).tag(g)
                        }
                    }.labelsHidden()
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Diş No").font(.caption2)
                HStack {
                    Image(systemName: "mouth")
                    TextField("Örn: 36", text: $metadata.toothNumber).textFieldStyle(.roundedBorder)
                }
            }
            
            // ÇENE SEÇİMİ (Manuel)
            VStack(alignment: .leading, spacing: 2) {
                Text("Çene (Apex Yönü İçin)").font(.caption2)
                Picker("Çene", selection: $metadata.jaw) {
                    ForEach(JawType.allCases) { j in
                        Text(LocalizedStringKey(j.localizationKey)).tag(j)
                    }
                }
                .pickerStyle(.segmented)
            }
            
            Divider()
            
            // ROI AYARLARI (MM Cinsinden)
            VStack(alignment: .leading, spacing: 5) {
                Text("HEDEF BOYUT (MM)").font(.caption).bold().foregroundColor(.secondary)
                
                // Aktif ölçek bilgisini DETAYLI göster
                if metadata.type == .pan {
                    Text(localized("Panoramik (Pitch: %@, Mag: %@x)",
                                   String(format: "%.3f", panPixelPitch),
                                   String(format: "%.2f", panMag)))
                        .font(.caption2).foregroundColor(.green)
                } else if metadata.type == .peri {
                    Text(localized("Periapikal (Pitch: %@, Mag: %@x)",
                                   String(format: "%.3f", periPixelPitch),
                                   String(format: "%.2f", periMag)))
                        .font(.caption2).foregroundColor(.green)
                }
                
                HStack {
                    TextField("mm", value: $targetSizeMM, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 60)
                    Text("mm (Kare)")
                }
                
                // Gerçek piksel karşılığını göster
                Text(localized("Hesaplanan: %d x %d px", Int(targetW), Int(targetH)))
                    .font(.caption2).foregroundColor(.gray)
            }
            
            Spacer()
            
            Button(action: prepareForConfirmation) {
                HStack { Text("ANALİZ ET & KAYDET"); Image(systemName: "arrow.right") }
                    .frame(maxWidth: .infinity).padding(8)
            }
            .buttonStyle(.borderedProminent).tint(.blue)
            .disabled(currentImage == nil)
            .keyboardShortcut(.return, modifiers: [])
        }
        .padding()
        .frame(width: 250)
        .background(Color(NSColor.controlBackgroundColor))
    }
    
    // --- AYARLAR PENCERESİ (DÜZELTİLDİ) ---
    // --- AYARLAR PENCERESİ (BİLİMSEL) ---

    
    // --- AYARLAR PENCERESİ v2 ---
    var settingsView: some View {
        TabView {
            // TAB 1: KALİBRASYON
            VStack(spacing: 20) {
                Text("Cihaz Kalibrasyon Ayarları").font(.title2).bold()
                Text("Piksel boyutu (Pitch) ve Büyütme (Magnification) faktörlerini giriniz.")
                    .font(.caption).foregroundColor(.gray)
                
                Divider()
                
                HStack(alignment: .top, spacing: 30) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Periapikal").bold()
                        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
                            GridRow { Text("Pitch (mm):"); TextField("0.035", value: $periPixelPitch, format: .number).textFieldStyle(.roundedBorder).frame(width: 70) }
                            GridRow { Text("Mag (x):"); TextField("1.05", value: $periMag, format: .number).textFieldStyle(.roundedBorder).frame(width: 70) }
                        }
                    }
                    Divider()
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Panoramik").bold()
                        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
                            GridRow { Text("Pitch (mm):"); TextField("0.096", value: $panPixelPitch, format: .number).textFieldStyle(.roundedBorder).frame(width: 70) }
                            GridRow { Text("Mag (x):"); TextField("1.20", value: $panMag, format: .number).textFieldStyle(.roundedBorder).frame(width: 70) }
                        }
                    }
                }
                Spacer()
                Button("Kapat") { showSettings = false; updateROIPixels() }.buttonStyle(.borderedProminent)
            }
            .padding().tabItem { Label("Kalibrasyon", systemImage: "ruler") }
            
            // TAB 2: RADYOMİKS (YENİ)
            VStack(alignment: .leading, spacing: 20) {
                Text("Radiomics Preprocessing").font(.title2).bold()
                
                Form {
                    Section(header: Text("Standardizasyon (IBSI)")) {
                        Toggle("Z-Score Normalization (Mean=0, SD=1)", isOn: $useZScore)
                        
                        Picker("Discretization (Bin Count)", selection: $glcmBinCount) {
                            Text("16").tag(16)
                            Text("32").tag(32)
                            Text("64").tag(64)
                            Text("128").tag(128)
                            Text("256").tag(256)
                        }
                    }

                    Section(header: Text("GLCM Komşuluk Mesafesi (Fiziksel)")) {
                        Text("Offset piksel cinsinden değil mm cinsinden tanımlanır.").font(.caption).foregroundColor(.gray)
                        HStack {
                            Text("Distance (mm):")
                            TextField("0.10", value: $glcmDistanceMM, format: .number)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 90)
                            Text(localized("Önizleme: %d px", glcmOffsetPixelsPreview()))
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                        HStack(spacing: 8) {
                            Button("0.05 mm") { glcmDistanceMM = 0.05 }.buttonStyle(.bordered)
                            Button("0.10 mm") { glcmDistanceMM = 0.10 }.buttonStyle(.bordered)
                            Button("0.20 mm") { glcmDistanceMM = 0.20 }.buttonStyle(.bordered)
                        }
                    }
                    
                    Section(header: Text("Resampling (Spatial)")) {
                        Text("Görüntüyü standart bir piksel boyutuna yeniden örnekler.").font(.caption).foregroundColor(.gray)
                        HStack {
                            Text("Hedef Pitch (mm/px):")
                            TextField("0.0 = Kapalı", value: $targetResampling, format: .number)
                                .textFieldStyle(.roundedBorder)
                            Text("(Örn: 0.05)")
                        }
                    }
                }
                .formStyle(.grouped)
                
                HStack { Spacer(); Button("Kapat") { showSettings = false; updateROIPixels() }.buttonStyle(.borderedProminent); Spacer() }
            }
            .padding().tabItem { Label("Radyomiks", systemImage: "waveform.path.ecg") }

            VStack(alignment: .leading, spacing: 20) {
                Text("Dil Seçimi").font(.title2).bold()
                Text("Uygulama arayüz dilini seçin.")
                    .font(.caption)
                    .foregroundColor(.gray)

                Picker("Dil", selection: $appLanguageCode) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(LocalizedStringKey(language.localizationKey)).tag(language.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                Spacer()

                HStack {
                    Spacer()
                    Button("Kapat") { showSettings = false; updateROIPixels() }
                        .buttonStyle(.borderedProminent)
                    Spacer()
                }
            }
            .padding().tabItem { Label("Dil", systemImage: "globe") }
        }
        .frame(minWidth: 500, minHeight: 400)
    }
    // ONAY EKRANI
    var confirmationView: some View {
        VStack(spacing: 20) {
            Text("Analiz Sonuçları").font(.title2).bold()
            
            HStack(spacing: 15) {
                Label(metadata.patientName, systemImage: "person")
                Label(metadata.toothNumber, systemImage: "mouth")
                Label(localized(metadata.type.localizationKey), systemImage: "photo")
            }
            .padding().background(Color.white.opacity(0.1)).cornerRadius(8)
            
            if let item = previews.first {
                HStack(alignment: .top, spacing: 30) {
                    VStack {
                        Image(nsImage: item.image)
                            .resizable().interpolation(.none).aspectRatio(contentMode: .fit)
                            .frame(width: 140, height: 140)
                            .border(Color.red.opacity(0.5), width: 2)
                        Text(localized("ROI (%d x %d px)", item.width, item.height))
                            .font(.caption2)
                            .foregroundColor(.gray)
                    }
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Fraktal Analiz").font(.headline).underline()
                        metricRow(label: "Fractal Dimension", value: item.fd)
                        metricRow(label: "Lacunarity", value: item.lacunarity)
                        Divider()
                        Text("GLCM (Doku)").font(.headline).underline()
                        metricRow(label: "Contrast", value: item.contrast)
                        metricRow(label: "Entropy", value: item.entropy)
                        metricRow(label: "Homogeneity", value: item.idm)
                        metricRow(label: "GLCM Distance (mm)", value: item.glcmDistanceMMActual)
                        metricRow(label: "GLCM Offset (px)", value: Double(item.glcmOffsetPx))
                    }
                    .padding().background(Color.black.opacity(0.3)).cornerRadius(8)
                }
            }
            
            HStack(spacing: 20) {
                Button("Geri") { showConfirmation = false }
                Button("KAYDET") { confirmAndSave() }.buttonStyle(.borderedProminent).tint(.green)
            }
        }
        .padding(30)
        .frame(minWidth: 600, minHeight: 450)
    }
    
    func metricRow(label: String, value: Double) -> some View {
        HStack {
            Text(localized(label) + ":")
            Spacer()
            Text(String(format: "%.4f", value)).bold().foregroundColor(.yellow)
        }
        .frame(width: 220)
    }
    
    // MARK: - FONKSİYONLAR
    
    func selectFolder() {
        let panel = NSOpenPanel(); panel.canChooseDirectories = true; panel.canChooseFiles = false
        if panel.runModal() == .OK, let url = panel.url {
            let contents = try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
            let imgs = contents?.filter { ["png", "jpg", "jpeg", "tif"].contains($0.pathExtension.lowercased()) }
                .sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) ?? []
            self.files = imgs.map { ImageFile(url: $0) }
            
            let out = url.appendingPathComponent("HAZIR_VERISETI")
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            self.outputFolder = out
            
            if let first = files.first { selectedId = first.id; load(file: first) }
        }
    }
    
    func load(file: ImageFile) {
        guard let img = NSImage(contentsOf: file.url) else { return }
        let fixedImg = img.fixDPI()
        self.currentImage = fixedImg
        self.originalImage = fixedImg
        resetView()
        
        let rawName = file.name
        self.metadata.patientName = rawName
        if let range = rawName.range(of: "[1-4][0-8]", options: .regularExpression) {
            self.metadata.toothNumber = String(rawName[range])
        }
        let lower = rawName.lowercased()
        if lower.contains("erkek") || lower.contains("male") || lower.contains("_e_") || lower.contains("_m_") {
            self.metadata.gender = .male
        } else if lower.contains("kadın") || lower.contains("kadin") || lower.contains("female") || lower.contains("_k_") || lower.contains("_f_") {
            self.metadata.gender = .female
        }
        
        // Boyut Bazlı Tür Tespiti
        if img.size.width > 2000 {
            self.metadata.type = .pan
        } else if img.size.width < 1000 {
            self.metadata.type = .peri
        } else {
            let ratio = img.size.width / img.size.height
            self.metadata.type = ratio > 1.8 ? .pan : .peri
        }
        
        updateROIPixels()
        
        withAnimation {
            self.autoAnalysisMsg = localized("Tespit: %@", localized(self.metadata.type.localizationKey))
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.autoAnalysisMsg = "" }
    }
    
    // --- KALİBRASYON DEĞİŞKENLERİ ---
    @AppStorage("periPixelPitch") private var periPixelPitch: Double = 0.035 // mm
    @AppStorage("periMag") private var periMag: Double = 1.05          // Katsayı (örn 1.05)
    
    @AppStorage("panPixelPitch") private var panPixelPitch: Double = 0.096 // mm
    @AppStorage("panMag") private var panMag: Double = 1.20          // Katsayı (örn 1.20)
    
    // Radyomiks Ayarları
    @AppStorage("targetResampling") private var targetResampling: Double = 0.0 // 0 = Kapalı
    @AppStorage("useZScore") private var useZScore: Bool = true
    @AppStorage("glcmBinCount") private var glcmBinCount: Int = 64
    @AppStorage("glcmDistanceMM") private var glcmDistanceMM: Double = 0.10

    // MM -> Piksel Dönüşümü (Bilimsel Formül)
    // Required Pixels = (Target Real Size_mm * Magnification Factor) / Pixel Pitch_mm
    func calculateRoiPixels(targetMM: Double, pitch: Double, mag: Double) -> Double {
        guard pitch > 0 else { return 0 }
        return (targetMM * mag) / pitch
    }

    func currentEffectivePitchMMPerPixel() -> Double {
        let currentPitch = (metadata.type == .pan) ? panPixelPitch : periPixelPitch
        let currentMag = (metadata.type == .pan) ? panMag : periMag
        let effectivePitch = (currentMag > 0) ? (currentPitch / currentMag) : currentPitch
        if targetResampling > 0 {
            return targetResampling
        }
        return effectivePitch
    }

    func glcmOffsetPixelsPreview() -> Int {
        let pitch = currentEffectivePitchMMPerPixel()
        guard pitch > 0 else { return 1 }
        return max(1, Int((glcmDistanceMM / pitch).rounded()))
    }

    func updateROIPixels() {
        let newSize: Double
        
        if metadata.type == .pan {
            // Panoramik: Planmeca Promax (Default)
            // Pitch: 0.096 mm, Mag: 1.20x
            newSize = calculateRoiPixels(targetMM: targetSizeMM, pitch: panPixelPitch, mag: panMag)
            
            // Kullanıcıya bilgi ver (Console log yerine UI'da gösterilebilir)
            // print("PAN Calculation: (\(targetSizeMM)mm * \(panMag)) / \(panPixelPitch) = \(newSize) px")
            
        } else {
            // Periapikal: Digora Optime (Default)
            // Pitch: 0.035 mm, Mag: 1.05x
            newSize = calculateRoiPixels(targetMM: targetSizeMM, pitch: periPixelPitch, mag: periMag)
            
            // print("PERI Calculation: (\(targetSizeMM)mm * \(periMag)) / \(periPixelPitch) = \(newSize) px")
        }
        
        withAnimation {
            targetW = newSize
            targetH = newSize
        }
    }
    
    func resetView() {
        if let orig = originalImage {
            self.currentImage = orig
            self.imageID = UUID() // Görseli yenile
        }
        withAnimation { currentZoom = 1.0; lastZoom = 1.0; currentPan = .zero; lastPan = .zero; lesionPos = .zero }
        
        // Modları da sıfırla
        isApexMode = false
        isStandardizationMode = false
        standardizationPoints.removeAll()
        standardizationMsg = ""
    }
    
    // MARK: - 2-Point Standardization Logic
    func performStandardization() {
        guard standardizationPoints.count == 2, let img = currentImage else { return }
        
        let pCrown = standardizationPoints[0] // Image coordinates
        let pApex = standardizationPoints[1]  // Image coordinates
        
        // 1. Calculate Vector and Angle
        let dx = pApex.x - pCrown.x
        let dy = pApex.y - pCrown.y
        
        let angleRadians = atan2(dy, dx)
        let angleDegrees = angleRadians * 180 / .pi
        
        // Target is Vertical (90 degrees relative to X-axis in standard Math)
        // Rotation needed = Target - Current = 90 - angleDegrees.
        let rotationAngle = 90.0 - angleDegrees
        
        // 2. Rotate Image
        let rotatedImg = img.rotate(byDegrees: rotationAngle)
        
        // 3. Update Image
        self.currentImage = rotatedImg
        self.imageID = UUID()
        
        // 4. Transform Apex Point to New Coordinate System
        // We stick to standard 2D rotation matrix logic for point transformation
        let w = img.size.width
        let h = img.size.height
        let cx = w / 2.0
        let cy = h / 2.0
        
        // Vector from center to Apex
        let vx = pApex.x - cx
        let vy = pApex.y - cy
        
        // Convert rotation angle to radians for calculation (using negative for standard rotation direction math)
        let theta = -rotationAngle * .pi / 180.0
        let cosT = cos(theta)
        let sinT = sin(theta)
        
        let newVx = vx * cosT - vy * sinT
        let newVy = vx * sinT + vy * cosT
        
        // New Image Center
        let newW = rotatedImg.size.width
        let newH = rotatedImg.size.height
        let newCx = newW / 2.0
        let newCy = newH / 2.0
        
        let newApexX = newCx + newVx
        let newApexY = newCy + newVy
        
        // 5. Place ROI 1mm below new Apex
        let currentPitch = (metadata.type == .pan) ? panPixelPitch : periPixelPitch
        let currentMag = (metadata.type == .pan) ? panMag : periMag
        
        let targetSizeMM: CGFloat = 1.0
        let pixelsFor1mm = (targetSizeMM * CGFloat(currentMag)) / CGFloat(currentPitch)
        
        let totalOffset = pixelsFor1mm + (targetH / 2.0)
        
        lesionPos = CGSize(
             width: (newApexX - (newW / 2.0)) * currentZoom,
             height: (newApexY - (newH / 2.0) + totalOffset) * currentZoom // Apex'in altına
         )
        
        // Reset Mode
        isStandardizationMode = false
        standardizationPoints.removeAll()
        standardizationMsg = ""
        autoAnalysisMsg = localized("Std. Tamamlandı. ROI Konumlandı.")
        
        // Reset View to center the new action area
        // currentPan = .zero // Optional: maybe keep user focused?
    }
    
    // MARK: - Handle Tap for Standardization
    func handleStandardizationTap(at location: CGPoint, in viewSize: CGSize) {
        guard let img = currentImage else { return }
        
        // 1. Reverse Zoom and Pan to get coordinates relative to the unzoomed view center
        let centerX = viewSize.width / 2
        let centerY = viewSize.height / 2
        
        // Calculate offset from center, correcting for zoom and pan
        let dxFromCenter = ((location.x - centerX) - currentPan.width) / currentZoom
        let dyFromCenter = ((location.y - centerY) - currentPan.height) / currentZoom
        
        // 2. Convert to Image Coordinates
        // The image is centered and scaled to fit (AspectFit)
        let fitScale = min(viewSize.width / img.size.width, viewSize.height / img.size.height)
        
        let scaledW = img.size.width * fitScale
        let scaledH = img.size.height * fitScale
        
        // Coordinates of the image top-left corner relative to view center (when unzoomed)
        let imgOriginX_FromCenter = -scaledW / 2
        let imgOriginY_FromCenter = -scaledH / 2
        
        // Check if tap is within image bounds
        if dxFromCenter < imgOriginX_FromCenter || dxFromCenter > -imgOriginX_FromCenter ||
           dyFromCenter < imgOriginY_FromCenter || dyFromCenter > -imgOriginY_FromCenter {
            return
        }
        
        // Calculate Pixel Coordinates
        let imgX = (dxFromCenter - imgOriginX_FromCenter) / fitScale
        let imgY = (dyFromCenter - imgOriginY_FromCenter) / fitScale
        
        // Add Point
        standardizationPoints.append(CGPoint(x: imgX, y: imgY))
        
        if standardizationPoints.count == 1 {
            standardizationMsg = localized("2. Adım: Kök Ucuna (Apeks) Tıklayın")
        } else if standardizationPoints.count == 2 {
            performStandardization()
        }
    }
    
    func generateCrop(pos: CGSize) -> NSImage? {
        guard let img = currentImage else { return nil }
        let fitScale = min(viewSize.width / img.size.width, viewSize.height / img.size.height)
        let cropCx = (img.size.width / 2) + (pos.width / fitScale)
        let cropCy = (img.size.height / 2) + (pos.height / fitScale)
        let rect = CGRect(x: cropCx - (targetW/2), y: cropCy - (targetH/2), width: targetW, height: targetH)
        return img.crop(to: rect)
    }
    
    // --- APEX HEDEFLEME LOJİĞİ ---
    func handleApexTap(at location: CGPoint, in size: CGSize) {
        guard let img = currentImage else { return }
        
        // 1. Zoom ve Pan etkisini tersine çevir (View Raw Coord)
        let centerX = size.width / 2
        let centerY = size.height / 2
        let rawDx = ((location.x - centerX) - currentPan.width) / currentZoom
        let rawDy = ((location.y - centerY) - currentPan.height) / currentZoom
        
        // 2. 1 MM Piksel Değeri (Image Space)
        let currentPitch = (metadata.type == .pan) ? panPixelPitch : periPixelPitch
        let currentMag = (metadata.type == .pan) ? panMag : periMag
        
        let pixelsPerMM_Image = calculateRoiPixels(targetMM: 1.0, pitch: currentPitch, mag: currentMag)
        
        // 3. Yön ve Mesafe Hesabı
        // Amaç: ROI kutusunun *kenarını* 1mm uzaktan başlatmak.
        // Bu yüzden merkeze (1mm + yarı_kutu_boyutu) kadar gitmeliyiz.
        let roiRadius_Image = targetH / 2.0
        let totalOffset_Image = pixelsPerMM_Image + roiRadius_Image
        
        // Görüntü Skalasına Çevir (View Space Offset)
        let fitScale = min(size.width / img.size.width, size.height / img.size.height)
        let totalOffset_View = totalOffset_Image * fitScale
        
        // Üst Çene mi Alt Çene mi?
        // ARTIK KULLANICI SEÇER
        let isUpperJaw = (metadata.jaw == .upper)
        
        // 4. Yeni Konumu Hesapla ve Ata
        let finalDy: CGFloat
        let directionStr: String
        
        if isUpperJaw {
            // Üst Çene: Kök yukarı bakar -> Apex'in ÜSTÜNE (Y ekseninde negatif) gitmeliyiz
            // Bone is above the apex
            finalDy = rawDy - totalOffset_View
            directionStr = localized("Yukarı (Üst Çene)")
        } else {
            // Alt Çene: Kök aşağı bakar -> Apex'in ALTINA (Y ekseninde pozitif) gitmeliyiz
            // Bone is below the apex
            finalDy = rawDy + totalOffset_View
            directionStr = localized("Aşağı (Alt Çene)")
        }
        
        withAnimation(.spring()) {
            lesionPos = CGSize(width: rawDx, height: finalDy)
            
            // Kullanıcıya bilgi ver
            let targetMessage = localized("Hedeflendi: 1mm %@", directionStr)
            autoAnalysisMsg = targetMessage
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                if self.autoAnalysisMsg == targetMessage { self.autoAnalysisMsg = "" }
            }
        }
    }
    
    // --- GÖRÜNTÜ DÖNDÜRME ---
    @State private var isStandardizationMode = false
    @State private var standardizationPoints: [CGPoint] = [] // [0]: Crown, [1]: Apex
    @State private var standardizationMsg: String = "" // User instructions
    
    // Existing states...
    @State private var imageID = UUID() // Refresh için
    
    func rotateImageAction() {
        guard let img = currentImage else { return }
        withAnimation {
            self.currentImage = img.rotate90Degrees()
            self.imageID = UUID() // Zorla yenile
            resetView() 
            autoAnalysisMsg = localized("Görüntü 90° Döndürüldü")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { self.autoAnalysisMsg = "" }
        }
    }
    
    func prepareForConfirmation() {
        previews.removeAll()
        let settings = RadiomicsSettings()
        // Efektif Pixel Pitch = Sensor Pitch / Magnification
        let currentPitch = (metadata.type == .pan) ? panPixelPitch : periPixelPitch
        let currentMag = (metadata.type == .pan) ? panMag : periMag
        let effectivePitch = (currentMag > 0) ? (currentPitch / currentMag) : currentPitch
        
        settings.pixelPitch = effectivePitch
        settings.targetPixelPitch = targetResampling
        settings.useZScoreNormalization = useZScore
        settings.binCount = glcmBinCount
        settings.glcmDistanceMM = glcmDistanceMM
        
        if let rawCrop = generateCrop(pos: lesionPos) {
            let imgL = rawCrop.flattenedGrayscaleImage() ?? rawCrop
            guard let result = OpenCVWrapper.performFullFractalAnalysis(imgL, settings: settings) else { return }
            
            let preview = CropPreview(
                label: "LEZYON", image: imgL, width: Int(imgL.size.width), height: Int(imgL.size.height),
                skeletonImage: result.skeletonImage, binaryImage: result.binaryImage,
                fd: result.fractalDimension, lacunarity: result.lacunarity,
                contrast: result.glcmContrast, correlation: result.glcmCorrelation,
                asm: result.glcmASM, idm: result.glcmHomogeneity, entropy: result.glcmEntropy,
                glcmDistanceMM: result.glcmDistanceMMRequested,
                glcmOffsetPx: result.glcmDistancePixels,
                glcmDistanceMMActual: result.glcmDistanceMMActual
            )
            previews.append(preview)
            if let selId = selectedId {
                _ = saveROIToSourceFolder(image: imgL, for: selId)
            }
            showConfirmation = true
        }
    }
    
    @discardableResult
    func saveROIToSourceFolder(image: NSImage, for selId: UUID) -> Bool {
        guard let selectedFile = files.first(where: { $0.id == selId }) else { return false }
        guard let pngData = image.flattenedGrayscalePNGData() ?? image.pngData() else {
            autoAnalysisMsg = localized("ROI kaydedilemedi (PNG dönüştürülemedi).")
            return false
        }
        
        let sourceFolder = selectedFile.url.deletingLastPathComponent()
        let roiFolder = sourceFolder.appendingPathComponent("ROIs", isDirectory: true)
        let sourceBaseName = selectedFile.url.deletingPathExtension().lastPathComponent
        let roiURL = roiFolder.appendingPathComponent("\(sourceBaseName)_ROI.png")
        
        do {
            try FileManager.default.createDirectory(at: roiFolder, withIntermediateDirectories: true)
            try pngData.write(to: roiURL, options: .atomic)
            let successMessage = localized("ROI kaydedildi: %@", roiURL.path)
            autoAnalysisMsg = successMessage
            print("ROI saved to: \(roiURL.path)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                if self.autoAnalysisMsg == successMessage {
                    self.autoAnalysisMsg = ""
                }
            }
            return true
        } catch {
            autoAnalysisMsg = localized("ROI kaydedilemedi: %@", error.localizedDescription)
            return false
        }
    }
    
    func confirmAndSave() {
        guard let selId = selectedId, let item = previews.first else { return }
        _ = saveROIToSourceFolder(image: item.image, for: selId)
        
        let typeCode = metadata.type == .pan ? "Pan" : "Peri"
        let baseName = "\(metadata.patientName)_\(metadata.toothNumber)_\(typeCode).png"
        
        if let out = outputFolder {
            // Mevcut veri seti akışını da koru.
            let roiFolder = out.appendingPathComponent("ROIs")
            let skelFolder = out.appendingPathComponent("Skeletons")
            try? FileManager.default.createDirectory(at: roiFolder, withIntermediateDirectories: true)
            try? FileManager.default.createDirectory(at: skelFolder, withIntermediateDirectories: true)
            
            if let roiData = item.image.flattenedGrayscalePNGData() {
                try? roiData.write(to: roiFolder.appendingPathComponent(baseName), options: .atomic)
            } else {
                item.image.savePNG(to: roiFolder.appendingPathComponent(baseName))
            }
            
            if let skel = item.skeletonImage {
                skel.savePNG(to: skelFolder.appendingPathComponent("Skel_" + baseName))
            }
            
            // CSV'ye "Aktif Ölçek (px/mm)" bilgisini de ekliyoruz
            let currentPitch = (metadata.type == .pan) ? panPixelPitch : periPixelPitch
            let currentMag = (metadata.type == .pan) ? panMag : periMag
            
            let csvPath = out.appendingPathComponent("sonuclar.csv")
            let headerV2 = "Dosya,Tur,FD,Lacunarity,Contrast,Entropy,PikselBoyut,PixelPitch(mm),Magnification(x),GLCM_Distance_mm,GLCM_Offset_px,GLCM_Distance_mm_Actual\n"
            let headerV1 = "Dosya,Tur,FD,Lacunarity,Contrast,Entropy,PikselBoyut,PixelPitch(mm),Magnification(x)\n"
            var useLegacyFormat = false

            if !FileManager.default.fileExists(atPath: csvPath.path) {
                try? headerV2.write(to: csvPath, atomically: true, encoding: .utf8)
            } else if let firstLine = try? String(contentsOf: csvPath, encoding: .utf8).split(separator: "\n").first {
                useLegacyFormat = !firstLine.contains("GLCM_Distance_mm")
            }

            let csvLineV2 = "\(baseName),\(metadata.type.rawValue),\(item.fd),\(item.lacunarity),\(item.contrast),\(item.entropy),\(item.width),\(currentPitch),\(currentMag),\(item.glcmDistanceMM),\(item.glcmOffsetPx),\(item.glcmDistanceMMActual)\n"
            let csvLineV1 = "\(baseName),\(metadata.type.rawValue),\(item.fd),\(item.lacunarity),\(item.contrast),\(item.entropy),\(item.width),\(currentPitch),\(currentMag)\n"

            if useLegacyFormat {
                // Eski CSV ile satır sayısını/kolon sayısını bozmamak için legacy formatta devam et.
                if let handle = try? FileHandle(forWritingTo: csvPath), let data = csvLineV1.data(using: .utf8) {
                    handle.seekToEndOfFile()
                    handle.write(data)
                    handle.closeFile()
                }
                if let firstLine = try? String(contentsOf: csvPath, encoding: .utf8).split(separator: "\n").first,
                   firstLine == headerV1.trimmingCharacters(in: .newlines) {
                    autoAnalysisMsg = localized("Not: Eski CSV formatı kullanılıyor. Yeni GLCM mesafe kolonları için yeni dataset klasörü açın.")
                }
            } else {
                if let handle = try? FileHandle(forWritingTo: csvPath), let data = csvLineV2.data(using: .utf8) {
                    handle.seekToEndOfFile()
                    handle.write(data)
                    handle.closeFile()
                }
            }
        }
        
        showConfirmation = false
        if let idx = files.firstIndex(where: { $0.id == selId }) {
            files[idx].isProcessed = true
            showToast = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                showToast = false
                if idx < files.count - 1 {
                    let nextFile = files[idx + 1]
                    selectedId = nextFile.id
                    load(file: nextFile)
                }
            }
        }
    }
    
    struct ProROIBox: View {
        let color: Color; let label: String; let w, h: CGFloat
        @Binding var rawPos: CGSize
        let zoom: CGFloat; let pan: CGSize; let centerOffset: CGPoint
        @State private var dragOffset: CGSize = .zero
        
        var body: some View {
            let visualX = (rawPos.width * zoom) + pan.width
            let visualY = (rawPos.height * zoom) + pan.height
            ZStack {
                Rectangle().fill(Color.white.opacity(0.001)).frame(width: w, height: h)
                Rectangle().strokeBorder(style: StrokeStyle(lineWidth: 2/zoom, dash: [5])).foregroundColor(color)
                // Etiket kaldırıldı: Görüş alanını kapatmaması için.
                // Text(label).font(.system(size: 10)).padding(2).background(color).offset(y: -h/2 - 15)
            }
            .frame(width: w, height: h)
            .position(x: centerOffset.x + visualX + dragOffset.width, y: centerOffset.y + visualY + dragOffset.height)
            .highPriorityGesture(DragGesture().onChanged{ dragOffset = $0.translation }
                .onEnded{ rawPos.width += $0.translation.width/zoom; rawPos.height += $0.translation.height/zoom; dragOffset = .zero })
        }
    }
}
