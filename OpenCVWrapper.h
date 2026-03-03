//
//  OpenCVWrapper.h
//  DentalFractalAnalysis
//

#import <AppKit/AppKit.h>
#import <Foundation/Foundation.h>

@interface FractalAnalysisResult : NSObject

// Fraktal & Lakunarite
@property(nonatomic, assign) double fractalDimension;
@property(nonatomic, assign) double lacunarity;

// GLCM Doku Analizi (5 Parametre)
@property(nonatomic, assign) double glcmEntropy;
@property(nonatomic, assign) double glcmContrast;
@property(nonatomic, assign) double glcmHomogeneity; // IDM
@property(nonatomic, assign) double glcmCorrelation;
@property(nonatomic, assign)
    double glcmASM; // YENİ: Angular Second Moment (Energy)
@property(nonatomic, assign)
    NSInteger glcmDistancePixels; // Fiziksel mesafeden türetilen piksel offset
@property(nonatomic, assign)
    double glcmDistanceMMRequested; // Kullanıcının istediği fiziksel mesafe (mm)
@property(nonatomic, assign)
    double glcmDistanceMMActual; // Offset_px * analizde kullanılan mm/pixel

// Görsel Çıktılar
@property(nonatomic, strong) NSImage *blurredImage;
@property(nonatomic, strong) NSImage *subtractedImage;
@property(nonatomic, strong) NSImage *binaryImage;
@property(nonatomic, strong) NSImage *skeletonImage;

// Grafik Verileri
@property(nonatomic, strong) NSArray<NSNumber *> *logBoxSizes;
@property(nonatomic, strong) NSArray<NSNumber *> *logCounts;

@end

@interface RadiomicsSettings : NSObject
@property(nonatomic, assign) double pixelPitch; // mm/pixel (Mevcut)
@property(nonatomic, assign)
    double targetPixelPitch; // mm/pixel (Hedef standardizasyon). 0 ise
                             // resampling yapma.
@property(nonatomic, assign)
    BOOL useZScoreNormalization; // Z-Score (Mean=0, Std=1)
@property(nonatomic, assign)
    NSInteger binCount; // Fixed Bin Count (örn: 64). Öncelikli.
@property(nonatomic, assign)
    double binWidth; // Fixed Bin Width. (Eğer binCount <= 0 ise bunu kullan)
@property(nonatomic, assign)
    double glcmDistanceMM; // Fiziksel komsuluk mesafesi (mm), örn 0.10
@end

@interface OpenCVWrapper : NSObject
+ (FractalAnalysisResult *)performFullFractalAnalysis:(NSImage *)image
                                             settings:
                                                 (RadiomicsSettings *)settings;
@end
