//
//  OpenCVWrapper.mm
//  DentalFractalAnalysis
//

#ifdef NO
#undef NO
#endif

#ifdef __cplusplus
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdocumentation"
#include <algorithm>
#include <cmath>
#include <limits>
#include <numeric>
#import <opencv2/opencv.hpp>
#include <vector>
#pragma clang diagnostic pop
#endif

#import "OpenCVWrapper.h"
#import <AppKit/AppKit.h>
#import <Foundation/Foundation.h>

@implementation FractalAnalysisResult
@end

@implementation RadiomicsSettings
@end

@implementation OpenCVWrapper

// --- GLCM HESAPLAMA (Genel - N Bin) ---
// discreteImg: CV_32S tipinde, değerler [0, n_bins-1] aralığında olmalı
void calculateGLCM(const cv::Mat &discreteImg, int n_bins, double &entropy,
                   double &contrast, double &homogeneity, double &correlation,
                   double &asm_val, int distancePx) {
  if (discreteImg.empty() || discreteImg.type() != CV_32S || n_bins <= 0) {
    entropy = 0;
    contrast = 0;
    homogeneity = 0;
    correlation = 0;
    asm_val = 0;
    return;
  }

  // 1. Histogram (Co-occurrence) - 4 Yönlü ve Simetrik
  // n_bins x n_bins matris oluştur
  cv::Mat glcm = cv::Mat::zeros(n_bins, n_bins, CV_64F);
  double totalPairs = 0;

  if (distancePx < 1)
    distancePx = 1;

  int offsets[4][2] = {
      {0, distancePx},
      {distancePx, distancePx},
      {distancePx, 0},
      {distancePx, -distancePx}}; // 0, 45, 90, 135

  for (int y = 0; y < discreteImg.rows; y++) {
    for (int x = 0; x < discreteImg.cols; x++) {
      int i = discreteImg.at<int>(y, x);
      if (i < 0 || i >= n_bins)
        continue; // Güvenlik

      for (int k = 0; k < 4; k++) {
        int ny = y + offsets[k][0];
        int nx = x + offsets[k][1];

        if (ny >= 0 && ny < discreteImg.rows && nx >= 0 &&
            nx < discreteImg.cols) {
          int j = discreteImg.at<int>(ny, nx);
          if (j < 0 || j >= n_bins)
            continue;

          glcm.at<double>(i, j)++;
          glcm.at<double>(j, i)++;
          totalPairs += 2;
        }
      }
    }
  }

  if (totalPairs == 0)
    return;
  glcm /= totalPairs; // Normalize

  // 2. İstatistikler
  entropy = 0.0;
  contrast = 0.0;
  homogeneity = 0.0;
  asm_val = 0.0;

  // Means ve Stdevs için
  double mean_i = 0, mean_j = 0;

  for (int i = 0; i < n_bins; i++) {
    for (int j = 0; j < n_bins; j++) {
      double p = glcm.at<double>(i, j);
      if (p > 0) {
        entropy -= p * std::log(p);
        contrast += std::pow(i - j, 2) * p;
        homogeneity +=
            p / (1.0 +
                 std::abs(i - j)); // IBSI Dissimilarity? or Inverse Difference?
        // Std IBSI: Inverse Difference Moment (IDM) uses squared diff: 1 / (1 +
        // (i-j)^2) Kodda daha önce (1 + pow(i-j,2)) kullaniliyordu, aynen devam
        // edelim Ancak std IBSI "Homogeneity" genelde IDM degil, Inverse
        // Difference (1/(1+|i-j|)) dir. IDM = 1/(1+(i-j)^2). OpenCV
        // implementation usually keeps this. Ben onceki koda sadik kalacagim:
      }
    }
  }

  // Homogeneity (IDM) Recalc for clarity inside loop if wanted, but lets check
  // prev code Prev code: homogeneity += p / (1.0 + std::pow(i - j, 2)); matches
  // IDM.

  homogeneity = 0.0;
  for (int i = 0; i < n_bins; i++) {
    for (int j = 0; j < n_bins; j++) {
      double p = glcm.at<double>(i, j);
      if (p > 0) {
        homogeneity += p / (1.0 + std::pow(i - j, 2));
        asm_val += std::pow(p, 2);
        mean_i += i * p;
        mean_j += j * p;
      }
    }
  }

  // Correlation
  correlation = 0.0;
  double var_i = 0, var_j = 0;

  for (int i = 0; i < n_bins; i++) {
    for (int j = 0; j < n_bins; j++) {
      double p = glcm.at<double>(i, j);
      if (p > 0) {
        var_i += p * std::pow(i - mean_i, 2);
        var_j += p * std::pow(j - mean_j, 2);
      }
    }
  }
  double stdev_i = std::sqrt(var_i);
  double stdev_j = std::sqrt(var_j);

  if (stdev_i * stdev_j > 0) {
    for (int i = 0; i < n_bins; i++) {
      for (int j = 0; j < n_bins; j++) {
        double p = glcm.at<double>(i, j);
        if (p > 0) {
          correlation += ((i - mean_i) * (j - mean_j) * p);
        }
      }
    }
    correlation /= (stdev_i * stdev_j);
  }
}

// --- YARDIMCI FONKSİYONLAR ---
+ (cv::Mat)cvMatFromNSImage:(NSImage *)image {
  if (!image)
    return cv::Mat();

  NSData *tiffData = [image TIFFRepresentation];
  if (!tiffData)
    return cv::Mat();

  // Grayscale kaynaklarda CoreGraphics yeniden çizimi küçük ton farkları
  // üretebiliyor. Mümkünse bitmap verisini doğrudan kullan.
  NSBitmapImageRep *bitmapRep =
      [NSBitmapImageRep imageRepWithData:tiffData];
  if (bitmapRep && ![bitmapRep isPlanar] && [bitmapRep bitsPerSample] == 8 &&
      [bitmapRep bitmapData]) {
    const int width = (int)[bitmapRep pixelsWide];
    const int height = (int)[bitmapRep pixelsHigh];
    const int bytesPerRow = (int)[bitmapRep bytesPerRow];
    const int samplesPerPixel = (int)[bitmapRep samplesPerPixel];
    unsigned char *data = [bitmapRep bitmapData];

    if (width > 0 && height > 0 && bytesPerRow > 0) {
      if (samplesPerPixel == 1) {
        cv::Mat gray(height, width, CV_8UC1, data, bytesPerRow);
        return gray.clone();
      }
      if (samplesPerPixel == 2) {
        cv::Mat grayAlpha(height, width, CV_8UC2, data, bytesPerRow);
        std::vector<cv::Mat> channels;
        cv::split(grayAlpha, channels);
        if (!channels.empty())
          return channels[0].clone();
      }
    }
  }

  CGImageSourceRef source =
      CGImageSourceCreateWithData((CFDataRef)tiffData, NULL);
  if (!source)
    return cv::Mat();

  CGImageRef cgImage = CGImageSourceCreateImageAtIndex(source, 0, NULL);
  if (!cgImage) {
    CFRelease(source);
    return cv::Mat();
  }

  size_t width = CGImageGetWidth(cgImage);
  size_t height = CGImageGetHeight(cgImage);
  if (width == 0 || height == 0) {
    CGImageRelease(cgImage);
    CFRelease(source);
    return cv::Mat();
  }

  cv::Mat grayMat((int)height, (int)width, CV_8UC1, cv::Scalar(0));
  CGColorSpaceRef grayColorSpace = CGColorSpaceCreateDeviceGray();
  CGContextRef context = CGBitmapContextCreate(
      grayMat.data, width, height, 8, grayMat.step[0], grayColorSpace,
      kCGImageAlphaNone);

  if (!context) {
    CGColorSpaceRelease(grayColorSpace);
    CGImageRelease(cgImage);
    CFRelease(source);
    return cv::Mat();
  }

  CGContextDrawImage(context, CGRectMake(0, 0, width, height), cgImage);
  CGContextRelease(context);
  CGColorSpaceRelease(grayColorSpace);
  CGImageRelease(cgImage);
  CFRelease(source);

  return grayMat;
}

+ (NSImage *)nsImageFromGrayscaleMat:(const cv::Mat &)mat {
  if (mat.empty() || mat.type() != CV_8UC1)
    return nil;
  NSData *data = [NSData dataWithBytes:mat.data
                                length:mat.elemSize() * mat.total()];
  CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceGray();
  CGDataProviderRef provider =
      CGDataProviderCreateWithCFData((__bridge CFDataRef)data);
  CGImageRef imageRef = CGImageCreate(mat.cols, mat.rows, 8, 8, mat.step[0],
                                      colorSpace, kCGImageAlphaNone, provider,
                                      NULL, false, kCGRenderingIntentDefault);
  NSImage *finalImage = [[NSImage alloc] initWithCGImage:imageRef
                                                    size:NSZeroSize];
  CGImageRelease(imageRef);
  CGDataProviderRelease(provider);
  CGColorSpaceRelease(colorSpace);
  return finalImage;
}

// --- IMAGEJ GAUSSIAN BLUR PORTU ---
struct ImageJGaussianKernel {
  std::vector<float> kernel;     // Kernel değerleri
  std::vector<float> runningSum; // Uç düzeltme için kümülatif toplam
};

static ImageJGaussianKernel makeGaussianKernelImageJ(double sigma,
                                                     double accuracy,
                                                     int maxRadius) {
  ImageJGaussianKernel out;
  if (sigma <= 0.0 || !std::isfinite(sigma)) {
    out.kernel = {1.0f};
    out.runningSum = {0.0f};
    return out;
  }

  int kRadius = (int)std::ceil(sigma * std::sqrt(-2.0 * std::log(accuracy))) + 1;
  if (maxRadius < 50)
    maxRadius = 50;
  if (kRadius > maxRadius)
    kRadius = maxRadius;
  if (kRadius < 1)
    kRadius = 1;

  out.kernel.assign(kRadius, 0.0f);
  out.runningSum.assign(kRadius, 0.0f);

  for (int i = 0; i < kRadius; i++) {
    out.kernel[i] = (float)std::exp(-0.5 * i * i / sigma / sigma);
  }

  if (kRadius < maxRadius && kRadius > 3) {
    double sqrtSlope = std::numeric_limits<double>::max();
    int r = kRadius;
    while (r > kRadius / 2) {
      r--;
      double a = std::sqrt((double)out.kernel[r]) / (kRadius - r);
      if (a < sqrtSlope)
        sqrtSlope = a;
      else
        break;
    }
    for (int r1 = r + 2; r1 < kRadius; r1++) {
      out.kernel[r1] =
          (float)((kRadius - r1) * (kRadius - r1) * sqrtSlope * sqrtSlope);
    }
  }

  double sum = 0.0;
  if (kRadius < maxRadius) {
    sum = out.kernel[0];
    for (int i = 1; i < kRadius; i++)
      sum += 2.0 * out.kernel[i];
  } else {
    sum = sigma * std::sqrt(2.0 * CV_PI);
  }

  double rsum = 0.5 + 0.5 * out.kernel[0] / sum;
  for (int i = 0; i < kRadius; i++) {
    double v = out.kernel[i] / sum;
    out.kernel[i] = (float)v;
    rsum -= v;
    out.runningSum[i] = (float)rsum;
  }

  return out;
}

static std::vector<float> makeDownscaleKernelImageJ(int unitLength) {
  const int mid = unitLength * 3 / 2;
  std::vector<float> kernel(3 * unitLength, 0.0f);

  for (int i = 0; i <= unitLength / 2; i++) {
    double x = i / (double)unitLength;
    float v = (float)((0.75 - x * x) / unitLength);
    kernel[mid - i] = v;
    kernel[mid + i] = v;
  }
  for (int i = unitLength / 2 + 1; i < (unitLength * 3 + 1) / 2; i++) {
    double x = i / (double)unitLength;
    float v = (float)((0.125 + 0.5 * (x - 1.0) * (x - 2.0)) / unitLength);
    kernel[mid - i] = v;
    kernel[mid + i] = v;
  }
  return kernel;
}

static std::vector<float> makeUpscaleKernelImageJ(int unitLength) {
  std::vector<float> kernel(4 * unitLength, 0.0f);
  const int mid = 2 * unitLength;
  kernel[0] = 0.0f;

  for (int i = 0; i < unitLength; i++) {
    double x = i / (double)unitLength;
    float v = (float)(2.0 / 3.0 - x * x * (1.0 - 0.5 * x));
    kernel[mid + i] = v;
    kernel[mid - i] = v;
  }
  for (int i = unitLength; i < 2 * unitLength; i++) {
    double x = i / (double)unitLength;
    float v = (float)(std::pow(2.0 - x, 3.0) / 6.0);
    kernel[mid + i] = v;
    kernel[mid - i] = v;
  }
  return kernel;
}

static void downscaleLineImageJ(const float *pixels, std::vector<float> &cache,
                                const std::vector<float> &kernel, int reduceBy,
                                int pixel0, int unscaled0, int length,
                                int pointInc, int newLength) {
  int p = pixel0 + pointInc * (unscaled0 - reduceBy * 3 / 2);
  const int pLast = pixel0 + pointInc * (length - 1);

  for (int xout = -1; xout <= newLength; xout++) {
    float sum0 = 0.0f, sum1 = 0.0f, sum2 = 0.0f;
    for (int x = 0; x < reduceBy; x++, p += pointInc) {
      int pp = p < pixel0 ? pixel0 : (p > pLast ? pLast : p);
      float v = pixels[pp];
      sum0 += v * kernel[x + 2 * reduceBy];
      sum1 += v * kernel[x + reduceBy];
      sum2 += v * kernel[x];
    }
    if (xout > 0)
      cache[xout - 1] += sum0;
    if (xout >= 0 && xout < newLength)
      cache[xout] += sum1;
    if (xout + 1 < newLength)
      cache[xout + 1] = sum2;
  }
}

static void convolveLineImageJ(const std::vector<float> &input, float *pixels,
                               const ImageJGaussianKernel &kernel,
                               int writeFrom, int writeTo, int point0,
                               int pointInc) {
  const int length = (int)input.size();
  const float first = input[0];
  const float last = input[length - 1];
  const std::vector<float> &kern = kernel.kernel;
  const std::vector<float> &kernSum = kernel.runningSum;
  const float kern0 = kern[0];
  const int kRadius = (int)kern.size();
  const int firstPart = kRadius < length ? kRadius : length;

  int p = point0 + writeFrom * pointInc;
  int i = writeFrom;
  for (; i < firstPart; i++, p += pointInc) {
    float result = input[i] * kern0;
    result += kernSum[i] * first;
    if (i + kRadius > length)
      result += kernSum[length - i - 1] * last;
    for (int k = 1; k < kRadius; k++) {
      float v = 0.0f;
      if (i - k >= 0)
        v += input[i - k];
      if (i + k < length)
        v += input[i + k];
      result += kern[k] * v;
    }
    pixels[p] = result;
  }

  const int iEndInside = (length - kRadius < writeTo) ? (length - kRadius) : writeTo;
  for (; i < iEndInside; i++, p += pointInc) {
    float result = input[i] * kern0;
    for (int k = 1; k < kRadius; k++)
      result += kern[k] * (input[i - k] + input[i + k]);
    pixels[p] = result;
  }

  for (; i < writeTo; i++, p += pointInc) {
    float result = input[i] * kern0;
    if (i < kRadius)
      result += kernSum[i] * first;
    if (i + kRadius >= length)
      result += kernSum[length - i - 1] * last;
    for (int k = 1; k < kRadius; k++) {
      float v = 0.0f;
      if (i - k >= 0)
        v += input[i - k];
      if (i + k < length)
        v += input[i + k];
      result += kern[k] * v;
    }
    pixels[p] = result;
  }
}

static void upscaleLineImageJ(const std::vector<float> &cache, float *pixels,
                              const std::vector<float> &kernel, int reduceBy,
                              int pixel0, int unscaled0, int writeFrom,
                              int writeTo, int pointInc) {
  int p = pixel0 + pointInc * writeFrom;
  for (int xout = writeFrom; xout < writeTo; xout++, p += pointInc) {
    int xin = (xout - unscaled0 + reduceBy - 1) / reduceBy;
    int x = reduceBy - 1 - (xout - unscaled0 + reduceBy - 1) % reduceBy;
    pixels[p] = cache[xin - 2] * kernel[x] +
                cache[xin - 1] * kernel[x + reduceBy] +
                cache[xin] * kernel[x + 2 * reduceBy] +
                cache[xin + 1] * kernel[x + 3 * reduceBy];
  }
}

static void blur1DirectionImageJ(cv::Mat &img32f, double sigma, double accuracy,
                                 bool xDirection) {
  if (sigma <= 0.0)
    return;
  CV_Assert(img32f.type() == CV_32F);

  if (!img32f.isContinuous())
    img32f = img32f.clone();

  static const int kUpscaleKernelRadius = 2;
  static const double kMinDownscaledSigma = 4.0;

  float *pixels = img32f.ptr<float>();
  const int width = img32f.cols;
  const int height = img32f.rows;
  const int length = xDirection ? width : height;
  const int pointInc = xDirection ? 1 : width;
  const int lineInc = xDirection ? width : 1;
  const int lineFrom = 0;
  const int lineTo = xDirection ? height : width;
  const int writeFrom = 0;
  const int writeTo = length;

  const bool doDownscaling = sigma > 2.0 * kMinDownscaledSigma + 0.5;
  int reduceBy = doDownscaling
                     ? std::min((int)std::floor(sigma / kMinDownscaledSigma),
                                length)
                     : 1;
  if (reduceBy < 1)
    reduceBy = 1;

  const double sigmaGauss =
      doDownscaling
          ? std::sqrt(std::max(0.0, sigma * sigma / (reduceBy * reduceBy) -
                                        1.0 / 3.0 - 1.0 / 4.0))
          : sigma;

  const int maxLength =
      doDownscaling ? (length + reduceBy - 1) / reduceBy +
                          2 * (kUpscaleKernelRadius + 1)
                    : length;
  const ImageJGaussianKernel gaussKernel =
      makeGaussianKernelImageJ(sigmaGauss, accuracy, maxLength);

  const int kRadius = (int)gaussKernel.kernel.size() * reduceBy;
  const int readFrom = std::max(0, writeFrom - kRadius);
  const int readTo = std::min(length, writeTo + kRadius);
  const int newLength =
      doDownscaling
          ? (readTo - readFrom + reduceBy - 1) / reduceBy +
                2 * (kUpscaleKernelRadius + 1)
          : length;
  const int unscaled0 = readFrom - (kUpscaleKernelRadius + 1) * reduceBy;

  const std::vector<float> downscaleKernel =
      doDownscaling ? makeDownscaleKernelImageJ(reduceBy) : std::vector<float>();
  const std::vector<float> upscaleKernel =
      doDownscaling ? makeUpscaleKernelImageJ(reduceBy) : std::vector<float>();

  std::vector<float> cache1(newLength, 0.0f);
  std::vector<float> cache2(doDownscaling ? newLength : 0, 0.0f);

  for (int line = lineFrom; line < lineTo; line++) {
    const int pixel0 = line * lineInc;

    if (doDownscaling) {
      // Each line must start from a clean cache (ImageJ behavior).
      // Otherwise accumulated values from previous lines bias the blur result.
      std::fill(cache1.begin(), cache1.end(), 0.0f);
      std::fill(cache2.begin(), cache2.end(), 0.0f);
      downscaleLineImageJ(pixels, cache1, downscaleKernel, reduceBy, pixel0,
                          unscaled0, length, pointInc, newLength);
      convolveLineImageJ(cache1, cache2.data(), gaussKernel, 1, newLength - 1,
                         0, 1);
      upscaleLineImageJ(cache2, pixels, upscaleKernel, reduceBy, pixel0,
                        unscaled0, writeFrom, writeTo, pointInc);
    } else {
      int p = pixel0 + readFrom * pointInc;
      for (int i = readFrom; i < readTo; i++, p += pointInc) {
        cache1[i] = pixels[p];
      }
      convolveLineImageJ(cache1, pixels, gaussKernel, writeFrom, writeTo,
                         pixel0, pointInc);
    }
  }
}

static void imageJGaussianBlurFloat(cv::Mat &img32f, double sigmaX,
                                    double sigmaY, double accuracy) {
  if (sigmaX > 0)
    blur1DirectionImageJ(img32f, sigmaX, accuracy, true);
  if (sigmaY > 0)
    blur1DirectionImageJ(img32f, sigmaY, accuracy, false);
}

static void imageJGaussianBlurU8(const cv::Mat &src8u, cv::Mat &dst8u,
                                 double sigmaX, double sigmaY,
                                 double accuracy = 0.002) {
  CV_Assert(src8u.type() == CV_8UC1);
  cv::Mat fp;
  src8u.convertTo(fp, CV_32F);
  imageJGaussianBlurFloat(fp, sigmaX, sigmaY, accuracy);
  fp.convertTo(dst8u, CV_8U);
}

// --- İSKELETLEŞTİRME ---
// ImageJ BinaryProcessor.skeletonize() LUT tabloları
static const int kImageJSkeletonTable[256] = {
    0,0,0,0,0,0,1,3,0,0,3,1,1,0,1,3,0,0,0,0,0,0,0,0,0,0,2,0,3,0,3,3,
    0,0,0,0,0,0,0,0,3,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,0,0,3,0,2,2,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    2,0,0,0,0,0,0,0,2,0,0,0,2,0,0,0,3,0,0,0,0,0,0,0,3,0,0,0,3,0,2,0,
    0,0,3,1,0,0,1,3,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,
    3,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    2,3,1,3,0,0,1,3,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    2,3,0,1,0,0,0,1,0,0,0,0,0,0,0,0,3,3,0,1,0,0,0,0,2,2,0,0,2,0,0,0
};

static const int kImageJSkeletonTable2[256] = {
    0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,2,2,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,2,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
};

bool hasEdgeForeground(const cv::Mat &img, int foreground) {
  if (img.empty()) return false;
  for (int x = 0; x < img.cols; x++) {
    if (img.at<uchar>(0, x) == foreground) return true;
    if (img.at<uchar>(img.rows - 1, x) == foreground) return true;
  }
  for (int y = 0; y < img.rows; y++) {
    if (img.at<uchar>(y, 0) == foreground) return true;
    if (img.at<uchar>(y, img.cols - 1) == foreground) return true;
  }
  return false;
}

int imageJThinPass(cv::Mat &img, int pass, const int table[256], int foreground) {
  const int background = foreground == 255 ? 0 : 255;
  cv::Mat src = img.clone();
  int removed = 0;

  for (int y = 1; y < img.rows - 1; y++) {
    for (int x = 1; x < img.cols - 1; x++) {
      uchar center = src.at<uchar>(y, x);
      uchar out = center;

      if (center != background) {
        uchar p1 = src.at<uchar>(y - 1, x - 1);
        uchar p2 = src.at<uchar>(y - 1, x);
        uchar p3 = src.at<uchar>(y - 1, x + 1);
        uchar p4 = src.at<uchar>(y, x - 1);
        uchar p6 = src.at<uchar>(y, x + 1);
        uchar p7 = src.at<uchar>(y + 1, x - 1);
        uchar p8 = src.at<uchar>(y + 1, x);
        uchar p9 = src.at<uchar>(y + 1, x + 1);

        int index = 0;
        if (p1 != background) index |= 1;
        if (p2 != background) index |= 2;
        if (p3 != background) index |= 4;
        if (p6 != background) index |= 8;
        if (p9 != background) index |= 16;
        if (p8 != background) index |= 32;
        if (p7 != background) index |= 64;
        if (p4 != background) index |= 128;

        int code = table[index];
        if ((pass & 1) == 1) { // odd pass
          if (code == 2 || code == 3) {
            out = (uchar)background;
            removed++;
          }
        } else { // even pass
          if (code == 1 || code == 3) {
            out = (uchar)background;
            removed++;
          }
        }
      }
      img.at<uchar>(y, x) = out;
    }
  }
  return removed;
}

void imageJSkeletonize(const cv::Mat &src, cv::Mat &dst, int foreground = 255) {
  if (src.empty() || src.type() != CV_8UC1) {
    dst = src.clone();
    return;
  }

  const int background = 255 - foreground;
  const bool edgePixels = hasEdgeForeground(src, foreground);
  cv::Mat work;

  if (edgePixels) {
    work = cv::Mat(src.rows + 2, src.cols + 2, CV_8UC1, cv::Scalar(background));
    src.copyTo(work(cv::Rect(1, 1, src.cols, src.rows)));
  } else {
    work = src.clone();
  }

  // ImageJ gibi sınırı background'a sabitle
  work.row(0).setTo(background);
  work.row(work.rows - 1).setTo(background);
  work.col(0).setTo(background);
  work.col(work.cols - 1).setTo(background);

  int pass = 0;
  int removed;
  do {
    removed = imageJThinPass(work, pass++, kImageJSkeletonTable, foreground);
    removed += imageJThinPass(work, pass++, kImageJSkeletonTable, foreground);
  } while (removed > 0);

  do { // ImageJ table2: stuck pixel temizliği
    removed = imageJThinPass(work, pass++, kImageJSkeletonTable2, foreground);
    removed += imageJThinPass(work, pass++, kImageJSkeletonTable2, foreground);
  } while (removed > 0);

  if (edgePixels) {
    dst = work(cv::Rect(1, 1, src.cols, src.rows)).clone();
  } else {
    dst = work;
  }
}

void thinningIteration(cv::Mat &img, int iter) {
  cv::Mat marker = cv::Mat::zeros(img.size(), CV_8UC1);
  for (int i = 1; i < img.rows - 1; i++) {
    for (int j = 1; j < img.cols - 1; j++) {
      uchar p2 = img.at<uchar>(i - 1, j);
      uchar p3 = img.at<uchar>(i - 1, j + 1);
      uchar p4 = img.at<uchar>(i, j + 1);
      uchar p5 = img.at<uchar>(i + 1, j + 1);
      uchar p6 = img.at<uchar>(i + 1, j);
      uchar p7 = img.at<uchar>(i + 1, j - 1);
      uchar p8 = img.at<uchar>(i, j - 1);
      uchar p9 = img.at<uchar>(i - 1, j - 1);
      int A = (p2 == 0 && p3 == 1) + (p3 == 0 && p4 == 1) +
              (p4 == 0 && p5 == 1) + (p5 == 0 && p6 == 1) +
              (p6 == 0 && p7 == 1) + (p7 == 0 && p8 == 1) +
              (p8 == 0 && p9 == 1) + (p9 == 0 && p2 == 1);
      int B = p2 + p3 + p4 + p5 + p6 + p7 + p8 + p9;
      int m1 = iter == 0 ? (p2 * p4 * p6) : (p2 * p4 * p8);
      int m2 = iter == 0 ? (p4 * p6 * p8) : (p2 * p6 * p8);
      if (A == 1 && (B >= 2 && B <= 6) && m1 == 0 && m2 == 0)
        marker.at<uchar>(i, j) = 1;
    }
  }
  img &= ~marker;
}
void zhangSuenThinning(const cv::Mat &src, cv::Mat &dst) {
  dst = src.clone();
  dst /= 255;
  cv::Mat prev = cv::Mat::zeros(dst.size(), CV_8UC1);
  cv::Mat diff;
  do {
    thinningIteration(dst, 0);
    thinningIteration(dst, 1);
    cv::absdiff(dst, prev, diff);
    dst.copyTo(prev);
  } while (cv::countNonZero(diff) > 0);
  dst *= 255;
}

// --- ANA FONKSİYON ---
+ (FractalAnalysisResult *)performFullFractalAnalysis:(NSImage *)image
                                             settings:
                                                 (RadiomicsSettings *)settings {
  try {
    FractalAnalysisResult *result = [[FractalAnalysisResult alloc] init];
    // Defaultlar
    result.fractalDimension = 0.0;
    result.lacunarity = 0.0;
    result.glcmEntropy = 0.0;
    result.glcmContrast = 0.0;
    result.glcmHomogeneity = 0.0;
    result.glcmCorrelation = 0.0;
    result.glcmASM = 0.0;
    result.glcmDistancePixels = 1;
    result.glcmDistanceMMRequested = 0.10;
    result.glcmDistanceMMActual = 0.0;

    if (!image)
      return result;
    cv::Mat original = [self cvMatFromNSImage:image];
    if (original.empty())
      return result;

    // --- 0. Preprocessing & Standardization ---
    cv::Mat processedMat = original.clone();

    // A) Resampling (Pixel Size Standardization)
    if (settings && settings.targetPixelPitch > 0 && settings.pixelPitch > 0) {
      double scale = settings.pixelPitch / settings.targetPixelPitch;
      // Sadece anlamlı bir fark varsa resize yap (%1 tolerans)
      if (std::abs(scale - 1.0) > 0.01) {
        cv::resize(original, processedMat, cv::Size(), scale, scale,
                   cv::INTER_LINEAR);
      }
    }

    // B) Intensity Normalization (Z-Score) & Discretization
    cv::Mat glcmInput;
    int n_bins = 256;

    if (settings) {
      cv::Mat floatImg;
      processedMat.convertTo(floatImg, CV_32F);

      // Intensity Normalization
      if (settings.useZScoreNormalization) {
        cv::Scalar mean, stddev;
        cv::meanStdDev(floatImg, mean, stddev);
        if (stddev[0] > 1e-6) {
          floatImg = (floatImg - mean[0]) / stddev[0];
        } else {
          floatImg = floatImg - mean[0]; // Std 0 ise sadece ortala
        }
      }

      // Discretization
      glcmInput = cv::Mat(floatImg.size(), CV_32S);

      if (settings.binCount > 0) {
        // Fixed Bin Count (FBC)
        n_bins = (int)settings.binCount;
        double minVal, maxVal;
        cv::minMaxLoc(floatImg, &minVal, &maxVal);

        if (maxVal > minVal) {
          // IBSI formülü: X_d = floor( N_g * (X - X_min) / (X_max - X_min) ) +
          // 1 1-based index (1..Ng) genellikle kullanılır ama biz 0-based
          // yapalım (0..Ng-1) floor( (X - min) / (max - min) * Ng ) Note: Max
          // değerde index Ng çıkabilir, bunu Ng-1'e çekmeliyiz.

          float range = maxVal - minVal;
          for (int r = 0; r < floatImg.rows; r++) {
            const float *ptrF = floatImg.ptr<float>(r);
            int *ptrI = glcmInput.ptr<int>(r);
            for (int c = 0; c < floatImg.cols; c++) {
              int bin = (int)std::floor(((ptrF[c] - minVal) / range) * n_bins);
              if (bin >= n_bins)
                bin = n_bins - 1;
              if (bin < 0)
                bin = 0;
              ptrI[c] = bin;
            }
          }
        } else {
          glcmInput.setTo(0); // Düz renk
        }
      } else if (settings.binWidth > 0) {
        // Fixed Bin Width (FBW)
        // IBSI: X_d = floor( (X - X_min) / binWidth ) + 1
        double minVal;
        cv::minMaxLoc(
            floatImg, &minVal,
            NULL); // Min değeri al (veya Z-score sonrası global range kullan)

        // Re-offset if using Z-score? Usually yes, relative to min in ROI.
        double bw = settings.binWidth;
        double maxIdx = 0;

        for (int r = 0; r < floatImg.rows; r++) {
          const float *ptrF = floatImg.ptr<float>(r);
          int *ptrI = glcmInput.ptr<int>(r);
          for (int c = 0; c < floatImg.cols; c++) {
            int bin = (int)std::floor((ptrF[c] - minVal) / bw);
            if (bin < 0)
              bin = 0;
            ptrI[c] = bin;
            if (bin > maxIdx)
              maxIdx = bin;
          }
        }
        n_bins = (int)maxIdx + 1;
      } else {
        // No custom binning logic provided, use default
        if (settings.useZScoreNormalization) {
          // Z-Score var ama binning yok -> Default 64 bin?
          // Ya da scale back to 0-255?
          // Scale back to 0-255 is safer as fallback
          double minVal, maxVal;
          cv::minMaxLoc(floatImg, &minVal, &maxVal);
          floatImg = (floatImg - minVal) / (maxVal - minVal) * 255.0;
          floatImg.convertTo(glcmInput, CV_32S);
          n_bins = 256;
        } else {
          // Raw image (0-255)
          processedMat.convertTo(glcmInput, CV_32S);
          n_bins = 256;
        }
      }

    } else {
      // No settings provided - legacy behavior
      processedMat.convertTo(glcmInput, CV_32S);
      n_bins = 256;
    }

    // 1. GLCM (İşlenmiş Görüntü)
    // Fiziksel mesafeyi (mm) piksele çevir:
    // offset_px = round(distance_mm / effective_mm_per_pixel)
    double requestedDistanceMM = 0.10;
    double analysisPixelPitchMM = 0.0;
    int glcmDistancePx = 1;
    double actualDistanceMM = 0.0;

    if (settings) {
      if (settings.glcmDistanceMM > 0 && std::isfinite(settings.glcmDistanceMM))
        requestedDistanceMM = settings.glcmDistanceMM;

      if (settings.targetPixelPitch > 0 &&
          std::isfinite(settings.targetPixelPitch)) {
        // Resampling açıksa artık analiz bu çözünürlükte.
        analysisPixelPitchMM = settings.targetPixelPitch;
      } else if (settings.pixelPitch > 0 && std::isfinite(settings.pixelPitch)) {
        // Resampling yoksa mevcut efektif çözünürlük.
        analysisPixelPitchMM = settings.pixelPitch;
      }
    }

    if (analysisPixelPitchMM > 0) {
      glcmDistancePx =
          std::max(1, (int)std::llround(requestedDistanceMM / analysisPixelPitchMM));
      actualDistanceMM = glcmDistancePx * analysisPixelPitchMM;
    } else {
      glcmDistancePx = 1;
      actualDistanceMM = requestedDistanceMM;
    }

    double ent = 0, con = 0, hom = 0, cor = 0, asm_val = 0;
    calculateGLCM(glcmInput, n_bins, ent, con, hom, cor, asm_val,
                  glcmDistancePx);
    result.glcmEntropy = ent;
    result.glcmContrast = con;
    result.glcmHomogeneity = hom;
    result.glcmCorrelation = cor;
    result.glcmASM = asm_val;
    result.glcmDistancePixels = glcmDistancePx;
    result.glcmDistanceMMRequested = requestedDistanceMM;
    result.glcmDistanceMMActual = actualDistanceMM;

    // 2. Pre-Processing & Skeletonization (Fractal Analysis)
    // NOTE: Fractal analysis uses binary image.
    // Should we use 'processedMat' (resampled) or 'original'?
    // Usually spatial resolution affects Fractal Dimension.
    // USE PROCESSED MAT (Resampled) for consistency.

    cv::Mat blurred, subtracted, binary, skeleton;
    // ImageJ GaussianBlur.java algoritmasının C++ portu (sigma=35, accuracy=0.002)
    imageJGaussianBlurU8(processedMat, blurred, 35.0, 35.0, 0.002);
    result.blurredImage = [self nsImageFromGrayscaleMat:blurred];

    cv::Mat originalFloat, blurredFloat, resultFloat;
    processedMat.convertTo(originalFloat, CV_32F);
    blurred.convertTo(blurredFloat, CV_32F);
    resultFloat = originalFloat - blurredFloat + 128.0;
    resultFloat.convertTo(subtracted, CV_8U);
    result.subtractedImage = [self nsImageFromGrayscaleMat:subtracted];

    cv::threshold(subtracted, binary, 128, 255, cv::THRESH_BINARY);
    cv::Mat kernel = cv::getStructuringElement(cv::MORPH_RECT, cv::Size(3, 3));
    // Match ImageJ binary edge handling (outside ROI treated as background=0).
    cv::erode(binary, binary, kernel, cv::Point(-1, -1), 1, cv::BORDER_CONSTANT,
              cv::Scalar(0));
    cv::dilate(binary, binary, kernel, cv::Point(-1, -1), 1,
               cv::BORDER_CONSTANT, cv::Scalar(0));
    result.binaryImage = [self nsImageFromGrayscaleMat:binary];

    imageJSkeletonize(binary, skeleton, 255);
    result.skeletonImage = [self nsImageFromGrayscaleMat:skeleton];

    // 3. Box Counting & Lacunarity
    std::vector<int> boxSizes = {2, 3, 4, 6, 8, 12, 16, 32, 64};
    NSMutableArray<NSNumber *> *logSizesObjC = [NSMutableArray array];
    NSMutableArray<NSNumber *> *logCountsObjC = [NSMutableArray array];
    std::vector<double> logSizesCpp, logCountsCpp;
    std::vector<double> lacunarityValues;

    int width = skeleton.cols;
    int height = skeleton.rows;
    int minDimension = std::min(width, height);

    for (int s : boxSizes) {
      if (s > minDimension || s <= 1)
        continue;
      int boxCount = 0;
      std::vector<double> boxMasses;

      for (int y = 0; y < height; y += s) {
        for (int x = 0; x < width; x += s) {
          int pixels = 0;
          int x_end = std::min(x + s, width);
          int y_end = std::min(y + s, height);
          for (int j = y; j < y_end; j++) {
            const uchar *ptr = skeleton.ptr<uchar>(j);
            for (int i = x; i < x_end; i++)
              if (ptr[i] > 0)
                pixels++;
          }
          boxMasses.push_back((double)pixels);
          if (pixels > 0)
            boxCount++;
        }
      }

      if (boxCount > 0) {
        double logS = -std::log(s);
        double logC = std::log(boxCount);
        logSizesCpp.push_back(logS);
        logCountsCpp.push_back(logC);
        [logSizesObjC addObject:@(logS)];
        [logCountsObjC addObject:@(logC)];
      }

      if (!boxMasses.empty()) {
        double sum = std::accumulate(boxMasses.begin(), boxMasses.end(), 0.0);
        double mean = sum / boxMasses.size();
        double sqSum = std::inner_product(boxMasses.begin(), boxMasses.end(),
                                          boxMasses.begin(), 0.0);
        double stdev = std::sqrt(sqSum / boxMasses.size() - mean * mean);
        if (mean > 0)
          lacunarityValues.push_back(std::pow(stdev / mean, 2) + 1.0);
      }
    }

    result.logBoxSizes = logSizesObjC;
    result.logCounts = logCountsObjC;

    double n = logSizesCpp.size();
    result.fractalDimension = 0.0;
    if (n >= 2) {
      double sumX = 0, sumY = 0, sumXY = 0, sumX2 = 0;
      for (size_t i = 0; i < n; i++) {
        sumX += logSizesCpp[i];
        sumY += logCountsCpp[i];
        sumXY += logSizesCpp[i] * logCountsCpp[i];
        sumX2 += logSizesCpp[i] * logSizesCpp[i];
      }
      result.fractalDimension =
          (n * sumXY - sumX * sumY) / (n * sumX2 - sumX * sumX);
    }

    result.lacunarity = 0.0;
    if (!lacunarityValues.empty()) {
      double total = std::accumulate(lacunarityValues.begin(),
                                     lacunarityValues.end(), 0.0);
      result.lacunarity = total / lacunarityValues.size();
    }

    return result;
  } catch (const cv::Exception &e) {
    NSLog(@"[OpenCVWrapper] OpenCV Exception: %s", e.what());
    return nil;
  } catch (const std::exception &e) {
    NSLog(@"[OpenCVWrapper] Standard Exception: %s", e.what());
    return nil;
  } catch (...) {
    NSLog(@"[OpenCVWrapper] Unknown Exception detected.");
    return nil;
  }
}
@end
