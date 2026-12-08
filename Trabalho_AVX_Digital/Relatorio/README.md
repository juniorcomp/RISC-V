# Relatório — Atividade Prática AVX (Somador/Subtrator Vetorial)

- **Fonte LaTeX:** [LaTeX/main.tex](LaTeX/main.tex)
- **Recursos necessários:** `LaTeX/poli-logo.pdf` (o diagrama da arquitetura CLA hierárquica é vetorial gerado diretamente via TikZ no `main.tex`).

## Compilação (`pdflatex`)

```powershell
Set-Location LaTeX
New-Item -ItemType Directory -Force build
pdflatex -interaction=nonstopmode -halt-on-error -output-directory=build main.tex
pdflatex -interaction=nonstopmode -halt-on-error -output-directory=build main.tex
Copy-Item -LiteralPath build/main.pdf -Destination '../SomadorVetorialAVX.pdf' -Force
```
