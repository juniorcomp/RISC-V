# Relatório — Somador Vetorial VHDL (Atividade Prática AVX)

- **PDF final:** [Somador Vetorial.pdf](Somador%20Vetorial.pdf)
- **Fonte LaTeX:** [LaTeX/main.tex](LaTeX/main.tex)
- **Recursos necessários:** `LaTeX/poli-logo.pdf` (o diagrama da arquitetura CLA é vetorial gerado diretamente via TikZ no `main.tex`).

## Compilação (`pdflatex`)

```powershell
Set-Location LaTeX
New-Item -ItemType Directory -Force build
pdflatex -interaction=nonstopmode -halt-on-error -output-directory=build main.tex
pdflatex -interaction=nonstopmode -halt-on-error -output-directory=build main.tex
Copy-Item -LiteralPath build/main.pdf -Destination '../Somador Vetorial.pdf' -Force
```
