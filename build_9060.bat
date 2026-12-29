@echo off
rem Local build of the NemoChonk HIP engine for the RX 9060 XT (gfx1200). First argument: build folder name.
setlocal
if not defined SRC set "SRC=C:\strata-src"
set "B=%SRC%\%~1"
if not defined ROCM_VENV set "ROCM_VENV=%SRC%\.rocm-win"
if not exist "%ROCM_VENV%\Scripts\python.exe" py -3 -m venv "%ROCM_VENV%" || exit /b 1
if not exist "%ROCM_VENV%\ok.txt" (
  "%ROCM_VENV%\Scripts\python.exe" -m pip install -q --disable-pip-version-check --index-url https://nightly.repo.amd.com/rocm/whl-next/ "rocm[libraries,devel,device-gfx1200]==10.2.0a20260930" || exit /b 2
  "%ROCM_VENV%\Scripts\rocm-sdk.exe" init || exit /b 3
  echo ok>"%ROCM_VENV%\ok.txt"
)
for /f "delims=" %%R in ('"%ROCM_VENV%\Scripts\rocm-sdk.exe" path --root') do set "ROCM=%%R"
set "R=%ROCM:\=/%"
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat" >nul || exit /b 4
set "HIP_PLATFORM=amd"
set "HIP_PATH=%ROCM%"
set "ROCM_PATH=%ROCM%"
set "PATH=%ROCM%\bin;%ROCM%\lib\llvm\bin;%PATH%"
echo ROCm at %ROCM%
if not exist "%B%\build.ninja" cmake -G Ninja -S "%SRC%\engine\src\nemochonk\hip" -B "%B%" -DCMAKE_BUILD_TYPE=Release -DNC_HIP_ARCH=gfx1200 -DCMAKE_HIP_ARCHITECTURES=gfx1200 "-DCMAKE_C_COMPILER=%R%/lib/llvm/bin/clang.exe" "-DCMAKE_CXX_COMPILER=%R%/lib/llvm/bin/clang++.exe" "-DCMAKE_HIP_COMPILER=%R%/lib/llvm/bin/clang++.exe" "-DCMAKE_HIP_COMPILER_ROCM_ROOT=%R%" "-DCMAKE_PREFIX_PATH=%R%" "-DCMAKE_HIP_FLAGS=--rocm-path=%R% --rocm-device-lib-path=%R%/lib/llvm/amdgcn/bitcode" || exit /b 5
cmake --build "%B%" --target ncx -j 6 || exit /b 6
echo BUILD OK
