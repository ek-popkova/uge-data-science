# Settings read by `latexmk`: it reruns pdflatex and bibtex until references are stable.
$pdf_mode   = 1;        # pdflatex -> PDF
$out_dir    = 'build';  # keep all generated files out of the source folders
$pdflatex   = 'pdflatex -interaction=nonstopmode -file-line-error -synctex=1 %O %S';
$bibtex_use = 2;        # run bibtex when the .bib changes; `latexmk -c` also removes the .bbl
