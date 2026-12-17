@echo off
setlocal
cd /d "%~dp0"

echo ============================================================
echo  Retail Operational Analytics ^& Power BI - Project Runner
echo ============================================================

echo.
echo [1/3] Running unit tests (pytest)...
python -m pytest -v
if errorlevel 1 (
    echo ERROR: Unit tests failed. Aborting pipeline.
    exit /b 1
)

echo.
echo [2/3] Generating synthetic CSV datasets...
python -m src.generate_data
if errorlevel 1 (
    echo ERROR: Dataset generation failed.
    exit /b 1
)

echo.
echo [3/3] Running Python ETL pipeline to SQL Server...
python -m src.pipeline
if errorlevel 1 (
    echo ERROR: ETL pipeline failed. Check .env and SQL Server connectivity.
    exit /b 1
)

echo.
echo ============================================================
echo  Completed successfully! Check logs\pipeline.log for details.
echo ============================================================
endlocal
