# Ocean Current RGB Pipeline

RTOFS（Real-Time Ocean Forecast System）の海流データをRGB画像に変換する3段階のデータ処理パイプライン

## 概要

このプロジェクトは、NOAA（アメリカ海洋大気庁）のRTOFS海流予測データを取得し、視覚化のためのRGB画像に変換する自動化パイプラインです。海流の東西成分（U）と南北成分（V）をRGBチャンネルにマッピングして、海流パターンを直感的に理解できる画像を生成します。

## 主な機能

- 🌊 RTOFS海流データの自動ダウンロード（AWS S3から）
- 🔄 NetCDFからGRIB2形式への変換とリグリッド処理
- 🎨 海流ベクトルをRGB画像に変換
- ⏰ 時系列データの一括処理（0-24時間の予測データ）
- 🐳 完全にDockerコンテナ化された処理環境

## 処理フロー

```
RTOFS NetCDF → GRIB2変換 → PNG画像生成
     ↓              ↓           ↓
  AWS S3から    CDO/wgrib2    GDAL変換
  ダウンロード    による処理    (RGB出力)
```

## 必要な環境

- Docker
- AWS CLI（認証不要、パブリックデータアクセス）

## ディレクトリ構造

```
create-ocean-current-rgb/
├── 01_fetch_ocean_vector.sh    # データ取得・GRIB2変換
├── 02_create_png.sh             # PNG画像生成
├── pipeline.sh                  # 全体パイプライン
├── grib2/                       # GRIB2データ格納
└── png/                         # 生成されたPNG画像
```

## 使用方法

### 1. 基本的な使用（全パイプライン実行）

```bash
# 今日のデータを全時間（0-23時）処理
./pipeline.sh

# 特定の日付を処理
./pipeline.sh 20251101

# 特定の日付と時間範囲を処理
./pipeline.sh 20251101 0 12
```

### 2. 個別ステップの実行

#### データ取得のみ
```bash
# 今日のデータを取得
./01_fetch_ocean_vector.sh

# 特定日付の6-18時のデータを取得
./01_fetch_ocean_vector.sh 20251101 6 18
```

#### PNG生成のみ
```bash
# 全GRIB2ファイルからPNG生成
./02_create_png.sh

# 特定日付のデータからPNG生成
./02_create_png.sh 20251101
```

## データ仕様

### 入力データ
- **ソース**: NOAA RTOFS (s3://noaa-nws-rtofs-pds/)
- **形式**: NetCDF (rtofs_glo_2ds_n{HHH}_diag.nc)
- **解像度**: 元データから0.25度格子にリグリッド
- **変数**: 
  - u_barotropic_velocity (東西海流成分)
  - v_barotropic_velocity (南北海流成分)

### 出力画像
- **形式**: PNG (24bit RGB)
- **投影**: EPSG:4326 (経度緯度座標系)
- **チャンネル配置**:
  - Red: U成分（東西海流）
  - Green: V成分（南北海流）
- **値の範囲**: -3.5〜3.5 m/s → 0〜255 (ピクセル値)

## 技術詳細

### 使用するDockerイメージ
- `alexgleith/cdo`: Climate Data Operators（NetCDF処理）
- `ghcr.io/naogify/wgrib2`: GRIB2データ操作
- `osgeo/gdal`: 地理空間データ変換

### GRIB2パラメータ設定
- U成分: discipline=10, category=1, number=194 → UBARO
- V成分: discipline=10, category=1, number=195 → VBARO

## データ可視化例
出力したPNG画像は[WeatherLayers GL](https://docs.weatherlayers.com/weatherlayers-gl)で可視化することができます。

スクリプト例は以下のとおりです。
```js
import { MapboxOverlay } from '@deck.gl/mapbox';
import maplibregl from 'maplibre-gl';
import 'maplibre-gl/dist/maplibre-gl.css';
import * as WeatherLayers from 'weatherlayers-gl';

const map = new maplibregl.Map({
  container: 'map',
  style: './style/style.json',
  center: [136.51, 37.88],
  zoom: 2.8,
  attributionControl: {
    customAttribution: '<a href="https://registry.opendata.aws/noaa-rtofs/" target="_blank">Processed from NOAA Global Real-Time Ocean Forecast System (Global RTOFS) data accessed on 20251101</a>',
  }
});

map.on('load', async () => {

  const image = await WeatherLayers.loadTextureData('./img/ocean_current_20251101_000.png');

  const deckOverlay = new MapboxOverlay({
    interleaved: true,
    layers: [
      new WeatherLayers.ParticleLayer({
        id: 'particle',
        numParticles: 5000,
        maxAge: 10,
        speedFactor: 30,
        width: 2.0,
        opacity: 0.05,
        image: image,
        bounds: [-180, -90, 180, 90],
        imageUnscale: [-3.5, 3.5],
      }),
    ]
  });

  map.addControl(deckOverlay);
});
```

## ライセンス

このプロジェクトはMITライセンスの下で公開されています。

## データについて

使用している海流データは、NOAA（アメリカ海洋大気庁）のReal-Time Ocean Forecast System (RTOFS)によって提供されるパブリックデータです。データの使用については、[NOAA のデータポリシー](https://www.weather.gov/disclaimer)に従ってください。

## 関連リンク

- [NOAA RTOFS](https://polar.ncep.noaa.gov/global/)
- [naogify/grib2png.sh](https://github.com/naogify/grib2png.sh)