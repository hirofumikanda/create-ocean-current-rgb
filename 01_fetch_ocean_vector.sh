#!/bin/bash

# rtofs:Real-Time Ocean Forecast System
# 0p25:0.25度間隔
# n000-n024:0-24時の実況データ

# 引数の説明を表示する関数
show_usage() {
    echo "Usage: $0 [DATE] [START_HOUR] [END_HOUR]"
    echo "  DATE: 日付（YYYYMMDD形式、デフォルト: 今日）"
    echo "  START_HOUR: 開始時間（0-24、デフォルト: 0）"
    echo "  END_HOUR: 終了時間（0-24、デフォルト: 23）"
    echo "  例: $0 20251101 0 12  # 2025年11月1日の0時から12時まで"
    echo "  例: $0 $(date +%Y%m%d) 6 18  # 今日の6時から18時まで"
}

# ヘルプオプションの処理
if [[ "$1" == "-h" || "$1" == "--help" ]]; then
    show_usage
    exit 0
fi

# 引数の設定
DATE=${1:-$(date +%Y%m%d)}
START_HOUR=${2:-0}
END_HOUR=${3:-23}

# 引数の検証
if ! [[ "$START_HOUR" =~ ^[0-9]+$ ]] || ! [[ "$END_HOUR" =~ ^[0-9]+$ ]]; then
    echo "エラー: START_HOURとEND_HOURは数値で指定してください"
    show_usage
    exit 1
fi

if [[ $START_HOUR -gt $END_HOUR ]]; then
    echo "エラー: START_HOUR ($START_HOUR) はEND_HOUR ($END_HOUR) より小さくする必要があります"
    show_usage
    exit 1
fi

if [[ $START_HOUR -lt 0 || $END_HOUR -gt 24 ]]; then
    echo "エラー: 時間は0-24の範囲で指定してください"
    show_usage
    exit 1
fi

echo "Processing GFS data for date: $DATE (hours: $START_HOUR to $END_HOUR)"

# grib2ディレクトリを作成
mkdir -p grib2

# 指定された時間範囲で繰り返し処理
for ((i=START_HOUR; i<=END_HOUR; i++)); do
    hour=$(printf "%03d" $i)
    echo "Processing n${hour}..."
    
    # RTOFSデータをダウンロード
    aws s3 cp s3://noaa-nws-rtofs-pds/rtofs.${DATE}/rtofs_glo_2ds_n${hour}_diag.nc \
        rtofs_glo_2ds_n${hour}_diag.nc --no-sign-request

    # Barotropic U だけ抜く：discipline=10, category=1, number=194 → UBARO
    docker run --rm -u "$(id -u)":"$(id -g)" \
        -v "$PWD":/work -w /work alexgleith/cdo cdo -s -P 4 -f grb2 \
        -setname,UBARO -setparam,194.1.10 \
        -remapbil,global_0.25 -selname,u_barotropic_velocity \
        rtofs_glo_2ds_n${hour}_diag.nc grib2/ubaro_${DATE}_${hour}.grb2

    # Barotropic V だけ抜く：discipline=10, category=1, number=195 → VBARO
    docker run --rm -u "$(id -u)":"$(id -g)" \
        -v "$PWD":/work -w /work alexgleith/cdo cdo -s -P 4 -f grb2 \
        -setname,VBARO -setparam,195.1.10 \
        -remapbil,global_0.25 -selname,v_barotropic_velocity \
        rtofs_glo_2ds_n${hour}_diag.nc grib2/vbaro_${DATE}_${hour}.grb2

    # Barotropic UとVをマージ
    docker run --rm -u "$(id -u)":"$(id -g)" \
        -v "$PWD":/work -w /work alexgleith/cdo \
        cdo -s -O merge grib2/ubaro_${DATE}_${hour}.grb2 grib2/vbaro_${DATE}_${hour}.grb2 \
        grib2/ocean_current_${DATE}_${hour}.grb2

    # 一時ファイルを削除
    rm -f rtofs_glo_2ds_n${hour}_diag.nc grib2/ubaro_${DATE}_${hour}.grb2 grib2/vbaro_${DATE}_${hour}.grb2

    echo "Completed f${hour}"
done

echo "All forecast hours (f${START_HOUR}-f${END_HOUR}) processed successfully!"