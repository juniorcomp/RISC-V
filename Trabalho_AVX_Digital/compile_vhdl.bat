@echo off
REM Script para compilar os componentes VHDL da Atividade Pratica AVX na biblioteca work
REM Execute este script na pasta Trabalho_AVX_Digital
REM GHDL deve estar no PATH do sistema

cd /d "%~dp0"

echo Verificando GHDL...
where ghdl >nul 2>&1
if errorlevel 1 (
    echo ERRO: GHDL nao encontrado no PATH do sistema!
    echo Instale o GHDL e adicione ao PATH.
    pause
    exit /b 1
)

echo Limpando biblioteca anterior...
del work-obj08.cf 2>nul

echo Compilando modulos VHDL AVX (CLA hierarquico)...
ghdl -a --std=08 --ieee=synopsys cla_4bit.vhd
if errorlevel 1 goto error
ghdl -a --std=08 --ieee=synopsys cla_lookahead_unit.vhd
if errorlevel 1 goto error
ghdl -a --std=08 --ieee=synopsys avx_adder_core.vhd
if errorlevel 1 goto error
ghdl -a --std=08 --ieee=synopsys avx_adder_subtractor.vhd
if errorlevel 1 goto error
ghdl -a --std=08 --ieee=synopsys tb_avx_adder.vhd
if errorlevel 1 goto error

echo.
echo ========================================
echo Compilacao concluida com sucesso!
echo Para executar o testbench:
echo   ghdl -r --std=08 --ieee=synopsys tb_avx_adder
echo No Digital, use avx_adder_subtractor.vhd como Code File.
echo ========================================
pause
goto end

:error
echo.
echo ERRO: Falha na compilacao!
pause
exit /b 1

:end
