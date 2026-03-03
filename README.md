# SmartFractal (macOS)

SmartFractal is a macOS desktop application designed for standardized ROI-based quantitative analysis of dental radiographs, with emphasis on periapical and panoramic imaging workflows.

## Overview

This repository provides the application source code, project configuration, and required runtime libraries for local execution in Xcode. The software supports a semi-automated workflow for:

- Landmark-based image alignment
- Standardized ROI placement
- Quantitative feature extraction (e.g., fractal and texture-related metrics)

## Methodological Scope

SmartFractal was developed to support reproducible measurement workflows in dental imaging research. It is intended for research and methodological standardization, not for standalone clinical diagnosis.

## Repository Structure

- `fractal/`: SwiftUI application code, assets, and localization files
- `fractal.xcodeproj/`: Xcode project definition
- `OpenCVWrapper.h`, `OpenCVWrapper.mm`, `fractal-Bridging-Header.h`: C++/Swift bridging layer
- `lib*.dylib`: bundled runtime dependencies required by the app
- `fractalTests/`, `fractalUITests/`: unit and UI test targets

## Requirements

- macOS
- Xcode (recent stable version)
- OpenCV headers available at:
  - `/opt/homebrew/include/opencv4`

## Build and Run

1. Open `fractal.xcodeproj` in Xcode.
2. Select the `fractal` scheme/target.
3. Build and run the project.

## Reproducibility Note

To preserve reproducibility across systems, use the same project settings, bundled dynamic libraries, and analysis parameterization used in the study workflow.
