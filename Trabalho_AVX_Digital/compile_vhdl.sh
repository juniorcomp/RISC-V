#!/bin/bash
# Script para compilar os componentes VHDL da Atividade Pratica AVX na biblioteca work
# Execute este script na pasta Trabalho_AVX_Digital
# GHDL deve estar no PATH do sistema

cd "$(dirname "$0")"

echo "Verificando GHDL..."
if ! command -v ghdl &> /dev/null; then
    echo "ERRO: GHDL nao encontrado no PATH do sistema!"
    echo "Instale o GHDL e adicione ao PATH."
    exit 1
fi

echo "Limpando biblioteca anterior..."
rm -f work-obj08.cf

echo "Compilando modulos VHDL AVX (CLA hierarquico)..."
ghdl -a --std=08 --ieee=synopsys cla_4bit.vhd || exit 1
ghdl -a --std=08 --ieee=synopsys cla_lookahead_unit.vhd || exit 1
ghdl -a --std=08 --ieee=synopsys avx_adder_core.vhd || exit 1
ghdl -a --std=08 --ieee=synopsys avx_adder_subtractor.vhd || exit 1
ghdl -a --std=08 --ieee=synopsys tb_avx_adder.vhd || exit 1

echo ""
echo "========================================"
echo "Compilacao concluida com sucesso!"
echo "Para executar o testbench:"
echo "  ghdl -r --std=08 --ieee=synopsys tb_avx_adder"
echo "No Digital, use avx_adder_subtractor.vhd como Code File."
echo "========================================"
