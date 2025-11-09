# Ocean Current RGB Pipeline - AI Assistant Instructions

## Project Overview
This is a 3-stage pipeline for processing RTOFS (Real-Time Ocean Forecast System) oceanographic data into RGB visualization images:
1. **Data Fetch** (`01_fetch_ocean_vector.sh`) - Downloads RTOFS NetCDF data and converts to GRIB2
2. **PNG Generation** (`02_create_png.sh`) - Converts GRIB2 vector data to RGB PNG images  
3. **Pipeline Orchestration** (`pipeline.sh`) - Runs both stages with error handling and logging

## Key Architecture Patterns

### Docker-Based Processing Chain
All data processing uses containerized tools:
- `alexgleith/cdo` - Climate Data Operators for NetCDF→GRIB2 conversion and regridding
- `ghcr.io/naogify/wgrib2` - GRIB2 manipulation and extraction
- `osgeo/gdal` - Geospatial data conversion and PNG generation

### GRIB2 Parameter Conventions
Ocean current data uses specific GRIB2 encoding:
- U-component (eastward): `discipline=10, category=1, number=194` → `UBARO`
- V-component (northward): `discipline=10, category=1, number=195` → `VBARO`
- Always remapped to `global_0.25` degree resolution using bilinear interpolation

### File Naming Patterns
- Input: `rtofs_glo_2ds_n{HHH}_diag.nc` (NetCDF from AWS S3)
- Intermediate: `ocean_current_{YYYYMMDD}_{HHH}.grb2` (merged U+V GRIB2)
- Output: `ocean_current_{YYYYMMDD}_{HHH}.png` (RGB visualization)

### RGB Channel Mapping
PNG generation maps vector components to RGB channels using `grib2uv2png.sh`:
- Red channel: U-component (`:UBARO:`)
- Green & Blue channels: V-component (`:VBARO:`)
- Default scale: `-3.5` to `3.5` m/s → `0-255` pixel values

## Critical Workflows

### Data Source Integration
Downloads from NOAA's public S3 bucket: `s3://noaa-nws-rtofs-pds/rtofs.{DATE}/`
- Uses `--no-sign-request` flag for anonymous access
- Processes forecast hours `n000` through `n024` (0-24 hour forecasts)

### External Dependencies
Scripts auto-download processing utilities:
```bash
curl -O https://raw.githubusercontent.com/naogify/grib2png.sh/main/grib2info.sh
curl -O https://raw.githubusercontent.com/naogify/grib2png.sh/main/grib2uv2png.sh
```

### Error Handling Pattern
All scripts follow consistent validation:
- Argument validation with usage functions
- File existence checks before processing
- Docker command error propagation (`set -e`)
- Cleanup of temporary files after processing

## Development Guidelines

### Script Parameters
All scripts accept date/time range parameters:
- `DATE`: YYYYMMDD format (defaults to current date)
- `START_HOUR`/`END_HOUR`: 0-24 range (defaults to full day)
- Use `printf "%03d"` for zero-padded hour formatting

### Working with GRIB2 Data
- Use `./grib2info.sh file.grb2` to inspect GRIB2 structure
- Match patterns like `:UBARO:` for field extraction
- Always specify coordinate system (`-a_srs EPSG:4326`) for geospatial outputs

### Container Volume Mounting
Standard pattern for all Docker operations:
```bash
docker run --rm -u "$(id -u)":"$(id -g)" -v "$PWD":/work -w /work [image] [command]
```
- Preserves file permissions with user/group ID matching
- Mounts current directory as `/work` working directory

### Temporary File Management
Use consistent naming pattern: `tmp_${RANDOM}_${component}.{ext}`
Always clean up temporary files in same script that creates them.